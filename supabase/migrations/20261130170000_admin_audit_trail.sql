-- Unified, append-only administrative audit trail for SoundTeam.
begin;

create table if not exists public.soundteam_auditoria (
  id bigint generated always as identity primary key,
  organizacion_id uuid not null,
  actor_auth_user_id uuid,
  actor_integrante_id bigint,
  actor_nombre text not null default 'Sistema',
  actor_rol text,
  entidad text not null check (entidad in ('integrante','membresia','invitacion')),
  entidad_id text not null,
  objetivo_integrante_id bigint,
  objetivo_nombre text,
  sede_id text,
  accion text not null,
  datos_antes jsonb,
  datos_despues jsonb,
  created_at timestamptz not null default now()
);

create index if not exists soundteam_auditoria_org_fecha_idx
  on public.soundteam_auditoria (organizacion_id, created_at desc, id desc);
create index if not exists soundteam_auditoria_org_sede_fecha_idx
  on public.soundteam_auditoria (organizacion_id, sede_id, created_at desc, id desc);
create index if not exists soundteam_auditoria_org_objetivo_idx
  on public.soundteam_auditoria (organizacion_id, objetivo_integrante_id, created_at desc);
create index if not exists soundteam_auditoria_org_accion_idx
  on public.soundteam_auditoria (organizacion_id, accion, created_at desc);

alter table public.soundteam_auditoria enable row level security;
revoke all on public.soundteam_auditoria from public, anon, authenticated;
grant all on public.soundteam_auditoria to service_role;

create or replace function public.soundteam_registrar_auditoria()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_org uuid;
  v_target_id bigint;
  v_sede text;
  v_actor uuid := (select auth.uid());
  v_actor_id bigint;
  v_actor_name text := 'Sistema';
  v_actor_role text;
  v_target_name text;
  v_action text;
  v_entity text;
  v_entity_id text;
  v_before jsonb;
  v_after jsonb;
begin
  if tg_table_name = 'integrantes' then
    v_entity := 'integrante';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.id;
      v_sede := new.sede_id;
      v_target_name := new.nombre;
      v_action := 'crear_integrante';
      v_after := jsonb_build_object(
        'nombre',new.nombre,'email',new.email,'sede_id',new.sede_id,
        'rol_acceso',new.rol_acceso,'roles_musicales',coalesce(new.roles_musicales,'[]'::jsonb)
      );
    elsif tg_op = 'UPDATE' then
      if old.nombre is not distinct from new.nombre
        and old.email is not distinct from new.email
        and old.sede_id is not distinct from new.sede_id
        and old.rol_acceso is not distinct from new.rol_acceso
        and old.roles_musicales is not distinct from new.roles_musicales
        and old.user_id is not distinct from new.user_id then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.id;
      v_sede := new.sede_id;
      v_target_name := new.nombre;
      v_action := case
        when old.user_id is distinct from new.user_id then 'vincular_cuenta_integrante'
        when old.rol_acceso is distinct from new.rol_acceso then 'cambiar_rol_acceso_integrante'
        else 'editar_integrante'
      end;
      v_before := jsonb_build_object(
        'nombre',old.nombre,'email',old.email,'sede_id',old.sede_id,
        'rol_acceso',old.rol_acceso,'roles_musicales',coalesce(old.roles_musicales,'[]'::jsonb),
        'cuenta_vinculada',(old.user_id is not null)
      );
      v_after := jsonb_build_object(
        'nombre',new.nombre,'email',new.email,'sede_id',new.sede_id,
        'rol_acceso',new.rol_acceso,'roles_musicales',coalesce(new.roles_musicales,'[]'::jsonb),
        'cuenta_vinculada',(new.user_id is not null)
      );
    else
      v_org := old.organizacion_id;
      v_target_id := old.id;
      v_sede := old.sede_id;
      v_target_name := old.nombre;
      v_action := 'eliminar_integrante';
      v_before := jsonb_build_object(
        'nombre',old.nombre,'email',old.email,'sede_id',old.sede_id,
        'rol_acceso',old.rol_acceso,'roles_musicales',coalesce(old.roles_musicales,'[]'::jsonb)
      );
    end if;
    v_entity_id := v_target_id::text;

  elsif tg_table_name = 'organizacion_miembros' then
    v_entity := 'membresia';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := 'crear_membresia';
      v_after := jsonb_build_object('rol',new.rol,'estado',new.estado);
    elsif tg_op = 'UPDATE' then
      if old.rol is not distinct from new.rol and old.estado is not distinct from new.estado then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := case
        when old.estado is distinct from new.estado and new.estado='suspendido' then 'suspender_membresia'
        when old.estado is distinct from new.estado and new.estado='activo' then 'reactivar_membresia'
        when old.estado is distinct from new.estado and new.estado='retirado' then 'retirar_membresia'
        when old.rol is distinct from new.rol then 'cambiar_rol_membresia'
        else 'actualizar_membresia'
      end;
      v_before := jsonb_build_object('rol',old.rol,'estado',old.estado);
      v_after := jsonb_build_object('rol',new.rol,'estado',new.estado);
    else
      v_org := old.organizacion_id;
      v_target_id := old.integrante_id;
      v_action := 'eliminar_membresia';
      v_before := jsonb_build_object('rol',old.rol,'estado',old.estado);
    end if;
    v_entity_id := v_target_id::text;
    select i.sede_id,i.nombre into v_sede,v_target_name
    from public.integrantes i
    where i.organizacion_id=v_org and i.id=v_target_id;

  elsif tg_table_name = 'organizacion_invitaciones' then
    v_entity := 'invitacion';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := 'crear_invitacion';
      v_after := jsonb_build_object('email',new.email_normalizado,'estado',new.estado,'expires_at',new.expires_at);
      v_actor := coalesce(v_actor,new.created_by);
    elsif tg_op = 'UPDATE' then
      if old.estado is not distinct from new.estado
        and old.email_normalizado is not distinct from new.email_normalizado
        and old.expires_at is not distinct from new.expires_at then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := case
        when old.estado is distinct from new.estado and new.estado='revocada' then 'revocar_invitacion'
        when old.estado is distinct from new.estado and new.estado='aceptada' then 'aceptar_invitacion'
        when old.estado is distinct from new.estado and new.estado='vencida' then 'vencer_invitacion'
        else 'actualizar_invitacion'
      end;
      v_before := jsonb_build_object('email',old.email_normalizado,'estado',old.estado,'expires_at',old.expires_at);
      v_after := jsonb_build_object('email',new.email_normalizado,'estado',new.estado,'expires_at',new.expires_at);
      v_actor := coalesce(v_actor,new.revoked_by,new.redeemed_by,new.created_by);
    else
      v_org := old.organizacion_id;
      v_target_id := old.integrante_id;
      v_action := 'eliminar_invitacion';
      v_before := jsonb_build_object('email',old.email_normalizado,'estado',old.estado,'expires_at',old.expires_at);
      v_actor := coalesce(v_actor,old.created_by,old.revoked_by);
    end if;
    v_entity_id := case when tg_op='DELETE' then old.id::text else new.id::text end;
    select i.sede_id,i.nombre into v_sede,v_target_name
    from public.integrantes i
    where i.organizacion_id=v_org and i.id=v_target_id;
  else
    return null;
  end if;

  if v_actor is not null then
    select i.id,i.nombre,om.rol
      into v_actor_id,v_actor_name,v_actor_role
    from public.integrantes i
    join public.organizacion_miembros om
      on om.organizacion_id=i.organizacion_id
     and om.integrante_id=i.id
     and om.auth_user_id=v_actor
     and om.estado='activo'
    where i.organizacion_id=v_org
      and i.user_id=v_actor
    order by case om.rol when 'propietario' then 1 when 'admin' then 2 when 'admin_sede' then 3 else 4 end
    limit 1;
  end if;

  insert into public.soundteam_auditoria(
    organizacion_id,actor_auth_user_id,actor_integrante_id,actor_nombre,actor_rol,
    entidad,entidad_id,objetivo_integrante_id,objetivo_nombre,sede_id,accion,
    datos_antes,datos_despues
  ) values (
    v_org,v_actor,v_actor_id,coalesce(v_actor_name,'Sistema'),v_actor_role,
    v_entity,v_entity_id,v_target_id,v_target_name,v_sede,v_action,
    v_before,v_after
  );

  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists soundteam_auditoria_integrantes on public.integrantes;
create trigger soundteam_auditoria_integrantes
after insert or update or delete on public.integrantes
for each row execute function public.soundteam_registrar_auditoria();

drop trigger if exists soundteam_auditoria_membresias on public.organizacion_miembros;
create trigger soundteam_auditoria_membresias
after insert or update or delete on public.organizacion_miembros
for each row execute function public.soundteam_registrar_auditoria();

drop trigger if exists soundteam_auditoria_invitaciones on public.organizacion_invitaciones;
create trigger soundteam_auditoria_invitaciones
after insert or update or delete on public.organizacion_invitaciones
for each row execute function public.soundteam_registrar_auditoria();

revoke all on function public.soundteam_registrar_auditoria() from public, anon, authenticated;

create or replace function public.soundteam_listar_auditoria_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_sede_id text default null,
  p_limite integer default 50
)
returns table(
  id bigint,
  created_at timestamptz,
  accion text,
  entidad text,
  actor_nombre text,
  actor_rol text,
  objetivo_nombre text,
  sede_id text,
  datos_antes jsonb,
  datos_despues jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_actor_sede text;
  v_actor_rol text;
begin
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_actor_sede,v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id
    and i.id=p_actor_integrante_id;

  if not found or v_actor_rol not in ('propietario','admin','admin_sede') then
    raise exception 'Solo administradores pueden consultar la auditoría.';
  end if;

  return query
  select a.id,a.created_at,a.accion,a.entidad,a.actor_nombre,a.actor_rol,
         a.objetivo_nombre,a.sede_id,a.datos_antes,a.datos_despues
  from public.soundteam_auditoria a
  where a.organizacion_id=p_organizacion_id
    and (v_actor_rol in ('propietario','admin') or a.sede_id=v_actor_sede)
    and (p_sede_id is null or a.sede_id=p_sede_id)
  order by a.created_at desc,a.id desc
  limit greatest(1,least(coalesce(p_limite,50),100));
end;
$function$;

revoke all on function public.soundteam_listar_auditoria_v2(uuid,bigint,text,integer) from public, anon;
grant execute on function public.soundteam_listar_auditoria_v2(uuid,bigint,text,integer) to authenticated;

commit;
