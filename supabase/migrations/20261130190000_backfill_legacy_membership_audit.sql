-- Idempotent backfill of legacy membership audit events into the unified trail.
-- Existing events already captured by the new trigger are left untouched.
begin;

insert into public.soundteam_auditoria (
  organizacion_id,
  actor_auth_user_id,
  actor_integrante_id,
  actor_nombre,
  entidad,
  entidad_id,
  objetivo_integrante_id,
  objetivo_nombre,
  sede_id,
  accion,
  created_at
)
select
  h.organizacion_id,
  h.actor_auth_user_id,
  h.actor_integrante_id,
  coalesce(actor.nombre, 'Historial anterior'),
  'membresia',
  h.integrante_id::text,
  h.integrante_id,
  objetivo.nombre,
  objetivo.sede_id,
  h.accion,
  h.created_at
from public.soundteam_membresia_audit h
left join public.integrantes actor
  on actor.organizacion_id = h.organizacion_id
 and actor.id = h.actor_integrante_id
left join public.integrantes objetivo
  on objetivo.organizacion_id = h.organizacion_id
 and objetivo.id = h.integrante_id
where not exists (
  select 1
  from public.soundteam_auditoria a
  where a.organizacion_id = h.organizacion_id
    and a.actor_auth_user_id is not distinct from h.actor_auth_user_id
    and a.actor_integrante_id is not distinct from h.actor_integrante_id
    and a.objetivo_integrante_id = h.integrante_id
    and a.entidad = 'membresia'
    and a.accion = h.accion
    and a.created_at = h.created_at
);

commit;
