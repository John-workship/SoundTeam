-- SoundTeam SaaS: membership discovery and explicit profile validation
-- DRAFT ONLY. Depends on 20261128150000_saas_tenant_foundation_draft.sql.
-- Do not apply to production. This file intentionally ends in ROLLBACK.

begin;

-- Returns only memberships belonging to the authenticated user. The frontend
-- must show a selector when more than one row is returned and retain the
-- selected integrante_id as the actor context for every subsequent RPC.
create or replace function public.soundteam_listar_membresias_activas()
returns table (
  organizacion_id uuid,
  organizacion_nombre text,
  organizacion_slug text,
  integrante_id bigint,
  integrante_nombre text,
  nombre_perfil text,
  sede_id text,
  rol text,
  rol_acceso text,
  roles_musicales jsonb,
  avatar_url text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if (select auth.uid()) is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  return query
  select
    o.id,
    o.nombre,
    o.slug,
    i.id,
    i.nombre,
    i.nombre_perfil,
    i.sede_id,
    om.rol,
    i.rol_acceso,
    i.roles_musicales,
    i.avatar_url
  from public.organizacion_miembros om
  join public.organizaciones o
    on o.id = om.organizacion_id
  join public.integrantes i
    on i.id = om.integrante_id
   and i.organizacion_id = om.organizacion_id
   and i.user_id = om.auth_user_id
  where om.auth_user_id = (select auth.uid())
    and om.estado = 'activo'
    and o.estado = 'activa'
  order by o.nombre, i.nombre, i.id;
end;
$function$;

-- Every tenant-aware RPC must validate the actor profile supplied by the
-- client. Never infer the actor with LIMIT 1 or aggregate permissions across
-- all profiles owned by the same Auth user.
create or replace function public.soundteam_validar_perfil_seleccionado(
  p_organizacion_id uuid,
  p_integrante_id bigint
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
      from public.organizacion_miembros om
      join public.organizaciones o
        on o.id = om.organizacion_id
      join public.integrantes i
        on i.id = om.integrante_id
       and i.organizacion_id = om.organizacion_id
       and i.user_id = om.auth_user_id
      where om.organizacion_id = p_organizacion_id
        and om.integrante_id = p_integrante_id
        and om.auth_user_id = (select auth.uid())
        and om.estado = 'activo'
        and o.estado = 'activa'
    );
$function$;

revoke all on function public.soundteam_listar_membresias_activas() from public, anon;
revoke all on function public.soundteam_validar_perfil_seleccionado(uuid, bigint) from public, anon;
grant execute on function public.soundteam_listar_membresias_activas() to authenticated;
grant execute on function public.soundteam_validar_perfil_seleccionado(uuid, bigint) to authenticated;

-- Local verification checklist:
-- 1. User with no memberships receives zero rows.
-- 2. User with one membership receives exactly one row.
-- 3. User with multiple profiles receives all and only their active profiles.
-- 4. Suspended membership and suspended organization are excluded.
-- 5. Profile belonging to another Auth user is excluded even if membership data
--    is inconsistent.
-- 6. soundteam_validar_perfil_seleccionado returns false for cross-org,
--    cross-user, suspended, and nonexistent profile IDs.
-- 7. Temporary-password users cannot list or validate memberships.
--
-- This is only the discovery/validation layer. Existing business RPCs still
-- need explicit p_organizacion_id and p_integrante_id arguments before the
-- frontend selector can be enabled.

rollback;
