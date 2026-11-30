-- SoundTeam normalized service assignments verification
-- READ-ONLY diagnostics. Run only in a disposable DB after the draft has been
-- deliberately converted to a tested local migration.
-- These queries do not prove RLS/RPC authorization; those require role/session tests.

-- 1) Assignment rows with missing or cross-tenant service/profile.
select a.id, a.organizacion_id, a.servicio_id, a.integrante_id,
       s.organizacion_id as servicio_org, i.organizacion_id as integrante_org
from public.servicio_asignaciones a
left join public.servicios s
  on s.id = a.servicio_id and s.organizacion_id = a.organizacion_id
left join public.integrantes i
  on i.id = a.integrante_id and i.organizacion_id = a.organizacion_id
where s.id is null or i.id is null;

-- 2) Duplicate profile/role assignments (must return zero rows).
select organizacion_id, servicio_id, integrante_id, rol, count(*)
from public.servicio_asignaciones
group by organizacion_id, servicio_id, integrante_id, rol
having count(*) > 1;

-- 3) Multiple holders for exclusive roles (must return zero rows).
select organizacion_id, servicio_id, rol, count(*)
from public.servicio_asignaciones
where rol <> 'coros'
group by organizacion_id, servicio_id, rol
having count(*) > 1;

-- 4) Coros above configured capacity (must return zero rows).
select a.organizacion_id, a.servicio_id, count(*) as asignados,
       max(s.cupos_coros) as cupos
from public.servicio_asignaciones a
join public.servicios s
  on s.id = a.servicio_id and s.organizacion_id = a.organizacion_id
where a.rol = 'coros'
group by a.organizacion_id, a.servicio_id
having count(*) > max(s.cupos_coros);

-- 5) Profile assignments outside the service sede (must return zero rows).
select a.id, a.servicio_id, a.integrante_id, s.sede_id as servicio_sede,
       i.sede_id as perfil_sede
from public.servicio_asignaciones a
join public.servicios s
  on s.id = a.servicio_id and s.organizacion_id = a.organizacion_id
join public.integrantes i
  on i.id = a.integrante_id and i.organizacion_id = a.organizacion_id
where s.sede_id is distinct from i.sede_id;

-- 6) Role eligibility: compare assigned role with the profile's musical roles.
-- Review output; the exact JSON representation must be confirmed from fixtures.
select a.id, a.integrante_id, a.rol, i.roles_musicales
from public.servicio_asignaciones a
join public.integrantes i
  on i.id = a.integrante_id and i.organizacion_id = a.organizacion_id
where not (coalesce(i.roles_musicales, '[]'::jsonb) ? a.rol);

-- 7) Table RLS and grants. RLS must be enabled; anon/authenticated must not
-- receive direct table access until explicit policies and RPC are approved.
select c.relrowsecurity as rls_enabled, c.relforcerowsecurity as force_rls
from pg_catalog.pg_class c
where c.oid = 'public.servicio_asignaciones'::regclass;

select grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public'
  and table_name = 'servicio_asignaciones'
  and grantee in ('PUBLIC','anon','authenticated')
order by grantee, privilege_type;
