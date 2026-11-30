-- SoundTeam SaaS: membership discovery and explicit profile validation
-- DRAFT ONLY. Depends on 20261128150000_saas_tenant_foundation_draft.sql.
-- Implements docs/SAAS_IDENTITY_PROFILE_LIST_RPC_CONTRACT.md.
-- Do not apply to production. This file intentionally ends in ROLLBACK.

begin;

-- No identity/organization/role parameters: the authenticated account is
-- derived exclusively from auth.uid(). Never select a profile automatically.
create or replace function public.soundteam_listar_mis_perfiles_v2()
returns table (
  organizacion_id uuid,
  organizacion_nombre text,
  organizacion_slug text,
  integrante_id bigint,
  perfil_nombre text,
  sede_id text,
  roles_musicales jsonb,
  rol_organizacion text,
  membresia_id uuid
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
    coalesce(nullif(i.nombre_perfil, ''), i.nombre),
    i.sede_id,
    i.roles_musicales,
    om.rol,
    om.id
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
  order by o.nombre, i.sede_id, i.nombre, i.id;
end;
$function$;

-- Each business RPC must validate the exact actor profile selected in the UI.
-- The selected ID is a context hint, never proof of authority by itself.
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

revoke all on function public.soundteam_listar_mis_perfiles_v2() from public, anon;
-- The validator is an internal helper, not a client-callable RPC. Business wrappers
-- invoke it under their SECURITY DEFINER owner; clients may call only the list RPC.
revoke all on function public.soundteam_validar_perfil_seleccionado(uuid, bigint)
  from public, anon, authenticated;
grant execute on function public.soundteam_listar_mis_perfiles_v2() to authenticated;

-- Local verification checklist:
-- 1. No memberships -> zero rows.
-- 2. One membership -> exactly one row.
-- 3. Multiple profiles in one/multiple organizations -> all and only active rows.
-- 4. Suspended membership/organization -> excluded.
-- 5. Inconsistent membership/profile Auth IDs -> excluded.
-- 6. Cross-org, cross-user, suspended, and nonexistent profile IDs -> false.
-- 7. Temporary-password users cannot list or validate memberships.
-- 8. Output contains no email, Auth UUID, PIN, token, or temporary-password data.
--
-- This is only the identity discovery/validation layer. Business RPCs and App.js
-- must be migrated to carry the selected integrante_id before enabling it.

rollback;
