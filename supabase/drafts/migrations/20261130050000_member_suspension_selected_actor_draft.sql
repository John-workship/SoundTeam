-- SoundTeam SaaS: logical member suspension, preserving profiles and history.
-- DRAFT ONLY. No physical deletion of integrantes, assignments, messages or services.
begin;

create table if not exists public.soundteam_membresia_audit (
  id bigint generated always as identity primary key,
  organizacion_id uuid not null references public.organizaciones(id) on delete restrict,
  integrante_id bigint not null references public.integrantes(id) on delete restrict,
  actor_integrante_id bigint not null references public.integrantes(id) on delete restrict,
  actor_auth_user_id uuid not null references auth.users(id) on delete restrict,
  accion text not null check (accion in ('suspender_membresia')),
  created_at timestamptz not null default now()
);

alter table public.soundteam_membresia_audit enable row level security;
alter table public.soundteam_membresia_audit force row level security;
revoke all on table public.soundteam_membresia_audit from public, anon, authenticated;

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
  if p_actor_integrante_id = p_objetivo_integrante_id then
    raise exception 'No puedes suspender el perfil con el que estás administrando.';
  end if;

  if not public.soundteam_validar_perfil_seleccionado(
    p_organizacion_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil administrador seleccionado no está autorizado.';
  end if;

  select i.sede_id, om.rol into v_actor_sede, v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.auth_user_id = (select auth.uid())
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id;

  select i.sede_id, om.rol, om.estado
    into v_target_sede, v_target_rol, v_target_estado
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
  where i.organizacion_id = p_organizacion_id
    and i.id = p_objetivo_integrante_id
  for update of i;

  if not found then raise exception 'El integrante no existe en esta organización.'; end if;
  if v_target_rol = 'propietario' then
    raise exception 'El perfil propietario no puede ser suspendido.';
  end if;
  if v_target_estado = 'suspendido' then
    raise exception 'Este integrante ya está suspendido.';
  end if;

  if v_actor_rol = 'propietario' then
    null;
  elsif v_actor_rol = 'admin' then
    if v_target_rol = 'admin' then
      raise exception 'Un administrador no puede suspender a otro administrador.';
    end if;
  elsif v_actor_rol = 'admin_sede' then
    if v_actor_sede is distinct from v_target_sede
       or coalesce(v_target_rol, 'miembro') <> 'miembro' then
      raise exception 'Solo puedes suspender integrantes miembros de tu misma sede.';
    end if;
  else
    raise exception 'No tienes permiso para suspender integrantes.';
  end if;

  update public.organizacion_miembros
  set estado = 'suspendido'
  where organizacion_id = p_organizacion_id
    and integrante_id = p_objetivo_integrante_id
    and estado = 'activo';

  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No se encontró una membresía activa para suspender.';
  end if;

  insert into public.soundteam_membresia_audit(
    organizacion_id, integrante_id, actor_integrante_id, actor_auth_user_id, accion
  ) values (
    p_organizacion_id, p_objetivo_integrante_id, p_actor_integrante_id,
    (select auth.uid()), 'suspender_membresia'
  );

  return true;
end;
$function$;

revoke all on function public.soundteam_suspender_integrante_v2(uuid,bigint,bigint)
  from public, anon;
grant execute on function public.soundteam_suspender_integrante_v2(uuid,bigint,bigint)
  to authenticated;

rollback;
