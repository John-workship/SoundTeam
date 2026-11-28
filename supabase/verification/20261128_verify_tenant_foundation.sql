-- SoundTeam SaaS tenant foundation verification
-- Run only against a disposable/staging database after applying the draft migration.

select slug, nombre, estado from public.organizaciones order by slug;

select o.slug, s.clave, s.activa
from public.sedes s
join public.organizaciones o on o.id = s.organizacion_id
order by o.slug, s.clave;

select 'integrantes' as tabla, count(*) total, count(organizacion_id) asignados,
       count(*) filter (where organizacion_id is null) sin_organizacion
from public.integrantes
union all
select 'servicios', count(*), count(organizacion_id),
       count(*) filter (where organizacion_id is null)
from public.servicios
union all
select 'repertorio', count(*), count(organizacion_id),
       count(*) filter (where organizacion_id is null)
from public.repertorio
union all
select 'mensajes', count(*), count(organizacion_id),
       count(*) filter (where organizacion_id is null)
from public.mensajes;

select count(*) as membresias_activas,
       count(distinct auth_user_id) as usuarios,
       count(distinct organizacion_id) as organizaciones
from public.organizacion_miembros
where estado = 'activo';

-- Every message with a service must inherit the same organization.
select count(*) as mensajes_con_tenant_inconsistente
from public.mensajes m
join public.servicios s on s.id = m.servicio_id
where m.organizacion_id is distinct from s.organizacion_id;

-- Existing data must remain present; compare these counts with the pre-migration backup.
select
  (select count(*) from public.integrantes) as integrantes,
  (select count(*) from public.servicios) as servicios,
  (select count(*) from public.repertorio) as canciones,
  (select count(*) from public.mensajes) as mensajes;
