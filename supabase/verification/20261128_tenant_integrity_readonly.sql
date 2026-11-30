-- SoundTeam SaaS tenant integrity verification.
-- READ-ONLY SELECT statements. Run only in a disposable database after the
-- foundation, invitation table, and relational constraints have been installed.
-- This file intentionally references tenant tables that do not exist in production yet.

-- 1. Organization coverage. Any nonzero missing count requires explicit remediation.
select 'integrantes' as tabla, count(*) filter (where organizacion_id is null) as sin_organizacion,
       count(*) as total
from public.integrantes
union all
select 'servicios', count(*) filter (where organizacion_id is null), count(*)
from public.servicios
union all
select 'repertorio', count(*) filter (where organizacion_id is null), count(*)
from public.repertorio
union all
select 'mensajes', count(*) filter (where servicio_id is not null and organizacion_id is null), count(*)
from public.mensajes;

-- 2. Membership must match both profile tenant and linked Auth user.
select om.id, om.organizacion_id, om.integrante_id, om.auth_user_id,
       i.organizacion_id as perfil_organizacion_id, i.user_id as perfil_user_id
from public.organizacion_miembros om
left join public.integrantes i on i.id = om.integrante_id
where i.id is null
   or i.organizacion_id is distinct from om.organizacion_id
   or i.user_id is distinct from om.auth_user_id;

-- 3. Profiles can repeat an Auth user, but one profile row cannot be owned by
-- multiple Auth users. This query is a diagnostic for the selected-profile model.
select user_id, count(*) as perfiles
from public.integrantes
where user_id is not null
group by user_id
having count(*) > 1
order by perfiles desc;

-- 4. No resource may point to a sede belonging to a different organization.
select 'integrantes' as tabla, i.id as registro_id, i.organizacion_id, i.sede_id
from public.integrantes i
left join public.sedes d
  on d.organizacion_id = i.organizacion_id and d.clave = i.sede_id
where i.organizacion_id is not null and d.id is null
union all
select 'servicios', s.id, s.organizacion_id, s.sede_id
from public.servicios s
left join public.sedes d
  on d.organizacion_id = s.organizacion_id and d.clave = s.sede_id
where s.organizacion_id is not null and d.id is null
union all
select 'repertorio', r.id, r.organizacion_id, r.sede_id
from public.repertorio r
left join public.sedes d
  on d.organizacion_id = r.organizacion_id and d.clave = r.sede_id
where r.organizacion_id is not null and d.id is null;

-- 5. Every message with a service must inherit the same organization.
select m.id, m.organizacion_id, m.servicio_id, s.organizacion_id as servicio_organizacion_id
from public.mensajes m
left join public.servicios s on s.id = m.servicio_id
where m.servicio_id is not null
  and (s.id is null or m.organizacion_id is distinct from s.organizacion_id);

-- 6. A profile must not have more than one pending invitation for the same
-- organization and normalized email.
select organizacion_id, integrante_id, email_normalizado, count(*) as pendientes
from public.organizacion_invitaciones
where estado = 'pendiente'
group by organizacion_id, integrante_id, email_normalizado
having count(*) > 1;

-- 7. Pending invitations already past expiry should be cleaned by the separate
-- expiry maintenance task; acceptance itself rejects them without a rolled-back UPDATE.
select id, organizacion_id, integrante_id, expires_at
from public.organizacion_invitaciones
where estado = 'pendiente' and expires_at <= now();

-- 8. RLS must remain enabled on every tenant-owned table.
select n.nspname as schema_name, c.relname as table_name, c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as force_rls
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind = 'r'
  and c.relname in (
    'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
    'integrantes','servicios','repertorio','mensajes'
  )
order by c.relname;

-- 9. Tenant composite foreign keys must exist and be validated.
select conrelid::regclass as tabla, conname, convalidated, pg_get_constraintdef(oid) as definicion
from pg_constraint
where conname in (
  'organizacion_miembros_perfil_tenant_fk',
  'organizacion_invitaciones_perfil_tenant_fk',
  'mensajes_servicio_tenant_fk',
  'integrantes_sede_tenant_fk',
  'servicios_sede_tenant_fk',
  'repertorio_sede_tenant_fk'
)
order by conname;
