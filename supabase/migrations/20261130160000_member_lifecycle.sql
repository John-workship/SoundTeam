-- SoundTeam SaaS: member lifecycle (suspend, reactivate, retire).
-- Applied migration: member suspension, reactivation and retirement.
-- Retirement revokes access to this organization but preserves historical rows
-- and the Auth identity, which may be used by another organization.
-- This migration changes membership lifecycle metadata and secure RPCs only.

begin;

alter table public.organizacion_miembros
  drop constraint if exists organizacion_miembros_estado_check;
alter table public.organizacion_miembros
  add constraint organizacion_miembros_estado_check
  check (estado in ('activo','invitado','suspendido','retirado'));

alter table public.soundteam_membresia_audit
  drop constraint if exists soundteam_membresia_audit_accion_check;
alter table public.soundteam_membresia_audit
  add constraint soundteam_membresia_audit_accion_check
  check (accion in ('suspender_membresia','reactivar_membresia','retirar_membresia'));

create or replace function public.soundteam_listar_integrantes_gestion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
)
returns table(
  id bigint,
  nombre text,
  email text,
  tiene_cuenta boolean,
  sede_id text,
  rol_acceso text,
  roles_musicales jsonb,
  estado_membresia text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_rol text;
  v_puede_ver_datos_contacto boolean;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol
    into v_sede,v_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id
    and i.id=p_actor_integrante_id;

  if not found or v_rol not in ('propietario','admin','admin_sede','lider') then
    raise exception 'No tienes permiso para gestionar el equipo.';
  end if;

  v_puede_ver_datos_contacto := true;

  return query
  select
    i.id,
    i.nombre,
    case when v_puede_ver_datos_contacto then i.email else null end,
    case when v_puede_ver_datos_contacto then (i.user_id is not null) else null end,
    i.sede_id,
    case
      when om.rol='propietario' then 'propietario'
      when om.rol='admin' then 'admin'
      when om.rol='admin_sede' then 'admin_sede'
      when om.rol='lider' then 'lider'
      else 'miembro'
    end,
    coalesce(i.roles_musicales,'[]'::jsonb),
    coalesce(om.estado,'sin_membresia')
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
  where i.organizacion_id=p_organizacion_id
    and (om.id is not null or i.user_id is null)
    and (v_rol in ('propietario','admin') or i.sede_id=v_sede)
  order by i.nombre,i.id;
end;
$function$;

create or replace function public.soundteam_suspender_integrante_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_sede text;
  v_actor_rol text;
  v_target_sede text;
  v_target_rol text;
  v_target_estado text;
  v_rows integer;
begin
  if p_actor_integrante_id=p_objetivo_integrante_id then
    raise exception 'No puedes suspender el perfil con el que estás administrando.';
  end if;
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil administrador seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_actor_sede,v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id and i.id=p_actor_integrante_id;

  select i.sede_id,om.rol,om.estado
    into v_target_sede,v_target_rol,v_target_estado
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
  where i.organizacion_id=p_organizacion_id and i.id=p_objetivo_integrante_id
  for update of i;

  if not found then raise exception 'El integrante no existe en esta organización.'; end if;
  if v_target_rol='propietario' then raise exception 'El perfil propietario no puede ser suspendido.'; end if;
  if v_target_estado='suspendido' then raise exception 'Este integrante ya está suspendido.'; end if;
  if v_target_estado is distinct from 'activo' then raise exception 'Solo se puede suspender una membresía activa.'; end if;

  if v_actor_rol='propietario' then
    null;
  elsif v_actor_rol='admin' then
    if v_target_rol='admin' then raise exception 'Un administrador no puede suspender a otro administrador.'; end if;
  elsif v_actor_rol in ('admin_sede','lider') then
    if v_actor_sede is distinct from v_target_sede or coalesce(v_target_rol,'miembro')<>'miembro' then
      raise exception 'Solo puedes suspender integrantes miembros de tu misma sede.';
    end if;
  else
    raise exception 'No tienes permiso para suspender integrantes.';
  end if;

  update public.organizacion_miembros
  set estado='suspendido'
  where organizacion_id=p_organizacion_id
    and integrante_id=p_objetivo_integrante_id
    and estado='activo';
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'No se encontró una membresía activa para suspender.'; end if;

  insert into public.soundteam_membresia_audit(
    organizacion_id,integrante_id,actor_integrante_id,actor_auth_user_id,accion
  ) values (
    p_organizacion_id,p_objetivo_integrante_id,p_actor_integrante_id,(select auth.uid()),'suspender_membresia'
  );
  return true;
end;
$function$;

create or replace function public.soundteam_reactivar_integrante_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_sede text;
  v_actor_rol text;
  v_target_sede text;
  v_target_rol text;
  v_target_estado text;
  v_rows integer;
begin
  if p_actor_integrante_id=p_objetivo_integrante_id then
    raise exception 'No necesitas reactivar el perfil con el que estás administrando.';
  end if;
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil administrador seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_actor_sede,v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id and i.id=p_actor_integrante_id;

  select i.sede_id,om.rol,om.estado
    into v_target_sede,v_target_rol,v_target_estado
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
  where i.organizacion_id=p_organizacion_id and i.id=p_objetivo_integrante_id
  for update of i,om;

  if not found then raise exception 'El integrante no tiene una membresía en esta organización.'; end if;
  if v_target_rol='propietario' then raise exception 'El perfil propietario no requiere reactivación.'; end if;
  if v_target_estado<>'suspendido' then raise exception 'Solo se pueden reactivar integrantes suspendidos.'; end if;

  if v_actor_rol='propietario' then
    null;
  elsif v_actor_rol='admin' then
    if v_target_rol='admin' then raise exception 'Un administrador no puede reactivar a otro administrador.'; end if;
  elsif v_actor_rol in ('admin_sede','lider') then
    if v_actor_sede is distinct from v_target_sede or coalesce(v_target_rol,'miembro')<>'miembro' then
      raise exception 'Solo puedes reactivar integrantes miembros de tu misma sede.';
    end if;
  else
    raise exception 'No tienes permiso para reactivar integrantes.';
  end if;

  update public.organizacion_miembros
  set estado='activo'
  where organizacion_id=p_organizacion_id
    and integrante_id=p_objetivo_integrante_id
    and estado='suspendido';
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'No se pudo reactivar la membresía.'; end if;

  insert into public.soundteam_membresia_audit(
    organizacion_id,integrante_id,actor_integrante_id,actor_auth_user_id,accion
  ) values (
    p_organizacion_id,p_objetivo_integrante_id,p_actor_integrante_id,(select auth.uid()),'reactivar_membresia'
  );
  return true;
end;
$function$;

create or replace function public.soundteam_retirar_integrante_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_sede text;
  v_actor_rol text;
  v_target_sede text;
  v_target_rol text;
  v_target_estado text;
  v_rows integer;
begin
  if p_actor_integrante_id=p_objetivo_integrante_id then
    raise exception 'No puedes retirarte a ti mismo desde este perfil.';
  end if;
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil administrador seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_actor_sede,v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id and i.id=p_actor_integrante_id;

  select i.sede_id,om.rol,om.estado
    into v_target_sede,v_target_rol,v_target_estado
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
  where i.organizacion_id=p_organizacion_id and i.id=p_objetivo_integrante_id
  for update of i,om;

  if not found then raise exception 'El integrante no tiene una membresía en esta organización.'; end if;
  if v_target_rol='propietario' then raise exception 'El propietario no puede ser retirado.'; end if;
  if v_target_estado='retirado' then raise exception 'Este integrante ya fue retirado.'; end if;

  if v_actor_rol='propietario' then
    null;
  elsif v_actor_rol='admin' then
    if v_target_rol='admin' then raise exception 'Un administrador no puede retirar a otro administrador.'; end if;
  elsif v_actor_rol in ('admin_sede','lider') then
    if v_actor_sede is distinct from v_target_sede or coalesce(v_target_rol,'miembro')<>'miembro' then
      raise exception 'Solo puedes retirar integrantes miembros de tu misma sede.';
    end if;
  else
    raise exception 'No tienes permiso para retirar integrantes.';
  end if;

  update public.organizacion_miembros
  set estado='retirado'
  where organizacion_id=p_organizacion_id
    and integrante_id=p_objetivo_integrante_id
    and estado in ('activo','invitado','suspendido');
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'No se pudo retirar la membresía.'; end if;

  insert into public.soundteam_membresia_audit(
    organizacion_id,integrante_id,actor_integrante_id,actor_auth_user_id,accion
  ) values (
    p_organizacion_id,p_objetivo_integrante_id,p_actor_integrante_id,(select auth.uid()),'retirar_membresia'
  );
  return true;
end;
$function$;

revoke all on function public.soundteam_listar_integrantes_gestion_v2(uuid,bigint) from public,anon;
revoke all on function public.soundteam_suspender_integrante_v2(uuid,bigint,bigint) from public,anon;
revoke all on function public.soundteam_reactivar_integrante_v2(uuid,bigint,bigint) from public,anon;
revoke all on function public.soundteam_retirar_integrante_v2(uuid,bigint,bigint) from public,anon;
grant execute on function public.soundteam_listar_integrantes_gestion_v2(uuid,bigint) to authenticated;
grant execute on function public.soundteam_suspender_integrante_v2(uuid,bigint,bigint) to authenticated;
grant execute on function public.soundteam_reactivar_integrante_v2(uuid,bigint,bigint) to authenticated;
grant execute on function public.soundteam_retirar_integrante_v2(uuid,bigint,bigint) to authenticated;

-- Verification checklist before applying:
-- * A leader/admin_sede can suspend, reactivate and retire only same-sede members.
-- * Organization admins can manage roles within their organization, never owner.
-- * Suspended/retired profiles disappear from soundteam_listar_mis_perfiles_v2.
-- * Retired rows remain available to audit/history and cannot sign in to this organization.
-- * A user's access to other organizations is unaffected.
-- * No Auth user or historical service assignment is physically deleted.

commit;
