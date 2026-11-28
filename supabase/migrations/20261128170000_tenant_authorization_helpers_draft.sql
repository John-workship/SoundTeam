-- SoundTeam SaaS: tenant authorization helpers
-- DRAFT ONLY. DO NOT EXECUTE in production or staging yet.
--
-- Preconditions:
-- 1) The foundation draft has been reviewed and applied in a disposable staging DB.
-- 2) All tenant backfills have been verified.
-- 3) Existing policies have been inventoried and a rollback plan exists.
--
-- This file intentionally does NOT DROP or CREATE policies. Policy replacement is
-- kept separate until the RPC/trigger behavior and chat participant rules are tested.
-- No payment, subscription, plan, billing or checkout objects are created.

begin;

-- Platform administration is independent of any church role.
create or replace function public.soundteam_es_admin_plataforma()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.administradores_plataforma ap
    join auth.users u on u.id = ap.auth_user_id
    where ap.auth_user_id = (select auth.uid())
      and ap.activo = true
      and u.email_confirmed_at is not null
  );
$function$;

-- A user's active membership is resolved on the server, never from a client-supplied role.
create or replace function public.soundteam_es_miembro_organizacion(p_organizacion_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select auth.uid()) is not null
    and exists (
      select 1
      from public.organizaciones o
      join public.organizacion_miembros om
        on om.organizacion_id = o.id
      where o.id = p_organizacion_id
        and o.estado = 'activa'
        and om.auth_user_id = (select auth.uid())
        and om.estado = 'activo'
    );
$function$;

-- Preserve the current same-sede visibility model for ordinary members.
-- Organization admins/owners can manage all records inside their own organization.
create or replace function public.soundteam_puede_ver_sede(
  p_organizacion_id uuid,
  p_sede_id text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select public.soundteam_es_admin_plataforma())
    or exists (
      select 1
      from public.organizaciones o
      join public.organizacion_miembros om
        on om.organizacion_id = o.id
      join public.integrantes i
        on i.id = om.integrante_id
       and i.organizacion_id = om.organizacion_id
      where o.id = p_organizacion_id
        and o.estado = 'activa'
        and om.auth_user_id = (select auth.uid())
        and om.estado = 'activo'
        and (
          om.rol in ('propietario', 'admin')
          or i.sede_id = p_sede_id
        )
    );
$function$;

create or replace function public.soundteam_puede_gestionar_sede(
  p_organizacion_id uuid,
  p_sede_id text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select public.soundteam_es_admin_plataforma())
    or exists (
      select 1
      from public.organizaciones o
      join public.organizacion_miembros om
        on om.organizacion_id = o.id
      join public.integrantes i
        on i.id = om.integrante_id
       and i.organizacion_id = om.organizacion_id
      where o.id = p_organizacion_id
        and o.estado = 'activa'
        and om.auth_user_id = (select auth.uid())
        and om.estado = 'activo'
        and (
          om.rol in ('propietario', 'admin')
          or (om.rol = 'lider' and i.sede_id = p_sede_id)
        )
    );
$function$;

-- Chat access is derived from the parent service, so a caller cannot choose a tenant
-- independently of the service ID. This is the base membership/sede gate only;
-- participant-specific rules for updating one's own messages remain a separate check.
create or replace function public.soundteam_puede_acceder_servicio_tenant(p_servicio_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.servicios s
    where s.id = p_servicio_id
      and s.organizacion_id is not null
      and (select public.soundteam_puede_ver_sede(s.organizacion_id, s.sede_id))
  );
$function$;

-- Explicitly restrict helper execution to authenticated users. SECURITY DEFINER
-- functions still validate auth.uid() and membership on every call.
revoke all on function public.soundteam_es_admin_plataforma() from public, anon;
revoke all on function public.soundteam_es_miembro_organizacion(uuid) from public, anon;
revoke all on function public.soundteam_puede_ver_sede(uuid, text) from public, anon;
revoke all on function public.soundteam_puede_gestionar_sede(uuid, text) from public, anon;
revoke all on function public.soundteam_puede_acceder_servicio_tenant(bigint) from public, anon;

grant execute on function public.soundteam_es_admin_plataforma() to authenticated;
grant execute on function public.soundteam_es_miembro_organizacion(uuid) to authenticated;
grant execute on function public.soundteam_puede_ver_sede(uuid, text) to authenticated;
grant execute on function public.soundteam_puede_gestionar_sede(uuid, text) to authenticated;
grant execute on function public.soundteam_puede_acceder_servicio_tenant(bigint) to authenticated;

-- IMPORTANT REVIEW ITEMS BEFORE ANY EXECUTION:
-- A) Validate whether organization admins should see every sede or only active sedes.
-- B) Confirm how a leader with more than one profile/sede is represented.
-- C) Add tenant-aware participant checks for chat before replacing UPDATE policies.
-- D) Review owner/role changes so a local admin cannot grant platform-admin status.
-- E) Test function ownership, RLS bypass behavior, grants, and query plans in staging.
-- F) Keep the existing access-habilitado / temporary-password gate in every applicable policy.
-- G) Do not drop old policies until replacement policies are enabled and verified.

rollback;
