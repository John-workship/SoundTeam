-- SoundTeam SaaS: assignment RPC v2 with explicit actor profile IDs
-- DRAFT ONLY. Depends on tenant foundation, composite tenant keys,
-- and 20261128235000_service_assignments_normalized_draft.sql.
-- Intentionally ends in ROLLBACK. Never apply to production as-is.

begin;

-- Internal authorization helper. The actor is always the exact profile selected
-- by the client; membership/role is re-derived and checked against auth.uid().
create or replace function public.soundteam_v2_actor_autorizado_servicio(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_requiere_gestion boolean default false
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select auth.uid()) is not null
    and (select public.soundteam_acceso_habilitado())
    and exists (
      select 1
      from public.servicios s
      join public.organizaciones o
        on o.id = s.organizacion_id
      join public.integrantes i
        on i.id = p_actor_integrante_id
       and i.organizacion_id = s.organizacion_id
       and i.user_id = (select auth.uid())
      join public.organizacion_miembros om
        on om.organizacion_id = s.organizacion_id
       and om.integrante_id = i.id
       and om.auth_user_id = (select auth.uid())
       and om.estado = 'activo'
      where s.id = p_servicio_id
        and s.organizacion_id is not null
        and o.estado = 'activa'
        and (
          (
            coalesce(p_requiere_gestion, false)
            and (
              om.rol in ('propietario', 'admin')
              or (om.rol in ('admin_sede','lider') and i.sede_id = s.sede_id)
            )
          )
          or
          (
            not coalesce(p_requiere_gestion, false)
            and i.sede_id = s.sede_id
          )
        )
    );
$function$;

revoke all on function public.soundteam_v2_actor_autorizado_servicio(bigint, bigint, boolean)
  from public, anon, authenticated;

-- Self-postulation: actor and target are the same selected profile.
create or replace function public.soundteam_postularse_servicio_v2(
  p_servicio_id bigint,
  p_integrante_id bigint,
  p_rol text
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_asignacion_id bigint;
  v_rol_valido boolean;
  v_ya_asignado boolean;
  v_cantidad_coros integer;
begin
  if p_rol not in ('vozPrincipal', 'coros', 'piano', 'guitarra', 'bajo', 'bateria') then
    raise exception 'Rol musical no válido.';
  end if;

  select * into v_servicio
  from public.servicios s
  where s.id = p_servicio_id
  for update;

  if not found or v_servicio.organizacion_id is null then
    raise exception 'El servicio no existe o no está habilitado para organizaciones.';
  end if;

  if not public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_integrante_id, false
  ) then
    raise exception 'El perfil seleccionado no está autorizado para este servicio.';
  end if;

  select
    pg_catalog.jsonb_typeof(i.roles_musicales) = 'array'
    and exists (
      select 1
      from pg_catalog.jsonb_array_elements_text(
        case when pg_catalog.jsonb_typeof(i.roles_musicales) = 'array'
          then i.roles_musicales else '[]'::jsonb end
      ) r(rol)
      where r.rol = p_rol
    )
  into v_rol_valido
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id;

  if not coalesce(v_rol_valido, false) then
    raise exception 'Tu perfil no tiene habilitado ese rol musical.';
  end if;

  if exists (
    select 1 from public.servicio_asignaciones sa
    where sa.organizacion_id = v_servicio.organizacion_id
      and sa.servicio_id = p_servicio_id
      and sa.integrante_id = p_integrante_id
      and sa.rol = p_rol
  ) then
    raise exception 'Tu perfil ya está asignado a ese puesto.';
  end if;

  if p_rol = 'coros' then
    select count(*) into v_cantidad_coros
    from public.servicio_asignaciones sa
    where sa.organizacion_id = v_servicio.organizacion_id
      and sa.servicio_id = p_servicio_id
      and sa.rol = 'coros';

    if v_cantidad_coros >= coalesce(v_servicio.cupos_coros, 0) then
      raise exception 'No hay más cupos disponibles para coros.';
    end if;
  end if;

  insert into public.servicio_asignaciones (
    organizacion_id, servicio_id, integrante_id, rol,
    actor_integrante_id, creado_por
  ) values (
    v_servicio.organizacion_id, p_servicio_id, p_integrante_id, p_rol,
    p_integrante_id, (select auth.uid())
  )
  returning id into v_asignacion_id;

  return v_asignacion_id;
exception
  when unique_violation then
    raise exception 'El puesto ya fue ocupado o la asignación ya existe.';
end;
$function$;

-- Removal requires an explicitly selected management actor and an exact target ID.
create or replace function public.soundteam_retirar_asignacion_servicio_v2(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint,
  p_rol text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_organizacion_id uuid;
  v_eliminadas integer;
begin
  if p_rol not in ('vozPrincipal', 'coros', 'piano', 'guitarra', 'bajo', 'bateria') then
    raise exception 'Rol musical no válido.';
  end if;

  select s.organizacion_id into v_organizacion_id
  from public.servicios s
  where s.id = p_servicio_id
  for update;

  if v_organizacion_id is null then
    raise exception 'Servicio no válido.';
  end if;

  if not public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_actor_integrante_id, true
  ) then
    raise exception 'El perfil seleccionado no puede administrar este servicio.';
  end if;

  delete from public.servicio_asignaciones sa
  where sa.organizacion_id = v_organizacion_id
    and sa.servicio_id = p_servicio_id
    and sa.integrante_id = p_objetivo_integrante_id
    and sa.rol = p_rol;

  get diagnostics v_eliminadas = row_count;
  if v_eliminadas <> 1 then
    raise exception 'No existe esa asignación en el servicio.';
  end if;

  return true;
end;
$function$;

-- Read assignments only for a manager of this service or a currently assigned
-- participant. Returned data is limited to display name, IDs and role.
create or replace function public.soundteam_listar_asignaciones_servicio_v2(
  p_servicio_id bigint,
  p_integrante_id bigint
)
returns table (
  asignacion_id bigint,
  integrante_id bigint,
  nombre text,
  rol text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_organizacion_id uuid;
  v_es_gestor boolean;
  v_es_participante boolean;
begin
  select s.organizacion_id into v_organizacion_id
  from public.servicios s
  where s.id = p_servicio_id;

  if v_organizacion_id is null then
    raise exception 'Servicio no válido.';
  end if;

  v_es_gestor := public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_integrante_id, true
  );
  if not v_es_gestor and not public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_integrante_id, false
  ) then
    raise exception 'El perfil seleccionado no tiene acceso a este servicio.';
  end if;

  select exists (
    select 1
    from public.servicio_asignaciones sa
    where sa.organizacion_id = v_organizacion_id
      and sa.servicio_id = p_servicio_id
      and sa.integrante_id = p_integrante_id
  ) into v_es_participante;

  if not v_es_gestor and not v_es_participante then
    raise exception 'Solo los gestores o participantes pueden consultar las asignaciones.';
  end if;

  return query
  select sa.id, sa.integrante_id, i.nombre, sa.rol
  from public.servicio_asignaciones sa
  join public.integrantes i
    on i.id = sa.integrante_id
   and i.organizacion_id = sa.organizacion_id
  where sa.organizacion_id = v_organizacion_id
    and sa.servicio_id = p_servicio_id
  order by case sa.rol
    when 'vozPrincipal' then 1 when 'coros' then 2
    when 'piano' then 3 when 'guitarra' then 4
    when 'bajo' then 5 when 'bateria' then 6 else 99 end,
    i.nombre, sa.integrante_id;
end;
$function$;

-- Internal helper is not a PostgREST endpoint.
revoke all on function public.soundteam_v2_actor_autorizado_servicio(bigint, bigint, boolean)
  from public, anon, authenticated;

-- Only the three versioned wrappers are callable by the authenticated client.
revoke all on function public.soundteam_postularse_servicio_v2(bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_retirar_asignacion_servicio_v2(bigint, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_listar_asignaciones_servicio_v2(bigint, bigint)
  from public, anon;

grant execute on function public.soundteam_postularse_servicio_v2(bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_retirar_asignacion_servicio_v2(bigint, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_listar_asignaciones_servicio_v2(bigint, bigint)
  to authenticated;

-- Required tests before removing ROLLBACK:
-- * Same Auth user with leader + member profiles: member ID cannot manage/remove.
-- * Foreign tenant/sede actor and target IDs are rejected.
-- * Profile role must contain the requested musical role (JSON array).
-- * Duplicate and exclusive-position races fail via unique constraints.
-- * Concurrent chorus applications serialize on the service row and respect cupos_coros.
-- * A member cannot list assignments unless assigned to this service.
-- * No output includes email, Auth UUID, PIN or temporary-password fields.
-- * Verify all function owners, ACL, default privileges, and PostgREST exposure.
-- * Run against a disposable DB with synthetic tenants; this draft is not runtime-tested.

rollback;
