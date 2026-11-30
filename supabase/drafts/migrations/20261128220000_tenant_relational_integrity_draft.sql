-- SoundTeam SaaS: relational tenant integrity constraints
-- DRAFT ONLY. Depends on the tenant foundation draft.
-- Validate all constraints in a disposable database before any real migration.
-- This file intentionally ends in ROLLBACK.

begin;

-- Composite unique keys let foreign keys verify both the row ID and its tenant.
alter table public.integrantes
  add constraint integrantes_org_id_id_unique unique (organizacion_id, id);

alter table public.servicios
  add constraint servicios_org_id_id_unique unique (organizacion_id, id);

-- A profile, membership, invitation, or message cannot point across organizations.
alter table public.organizacion_miembros
  add constraint organizacion_miembros_perfil_tenant_fk
  foreign key (organizacion_id, integrante_id)
  references public.integrantes (organizacion_id, id)
  on delete restrict;

alter table public.organizacion_invitaciones
  add constraint organizacion_invitaciones_perfil_tenant_fk
  foreign key (organizacion_id, integrante_id)
  references public.integrantes (organizacion_id, id)
  on delete restrict;

-- Invitation audit actors must also be profiles from the same organization.
alter table public.organizacion_invitaciones
  add constraint organizacion_invitaciones_creador_tenant_fk
  foreign key (organizacion_id, created_by_integrante_id)
  references public.integrantes (organizacion_id, id)
  on delete restrict;

alter table public.organizacion_invitaciones
  add constraint organizacion_invitaciones_revocador_tenant_fk
  foreign key (organizacion_id, revoked_by_integrante_id)
  references public.integrantes (organizacion_id, id)
  on delete restrict;

-- The current database has mensajes_servicio_id_fkey with ON DELETE CASCADE.
-- Replace it so deleting a service detaches messages instead of deleting history.
alter table public.mensajes
  drop constraint if exists mensajes_servicio_id_fkey;

alter table public.mensajes
  add constraint mensajes_servicio_tenant_fk
  foreign key (organizacion_id, servicio_id)
  references public.servicios (organizacion_id, id)
  on delete set null (servicio_id);

-- sede_id remains text for compatibility during the transition, but the pair
-- (organizacion_id, sede_id) must identify a sede belonging to that tenant.
alter table public.integrantes
  add constraint integrantes_sede_tenant_fk
  foreign key (organizacion_id, sede_id)
  references public.sedes (organizacion_id, clave)
  on update restrict
  on delete restrict;

alter table public.servicios
  add constraint servicios_sede_tenant_fk
  foreign key (organizacion_id, sede_id)
  references public.sedes (organizacion_id, clave)
  on update restrict
  on delete restrict;

alter table public.repertorio
  add constraint repertorio_sede_tenant_fk
  foreign key (organizacion_id, sede_id)
  references public.sedes (organizacion_id, clave)
  on update restrict
  on delete restrict;

-- Future hardening after null/orphan checks:
-- ALTER COLUMN organizacion_id SET NOT NULL must be a separate, measured step.
-- Do not force NOT NULL until every row, including historical messages, has a
-- deliberate tenant assignment and the verification queries return zero gaps.

-- Verification queries to run before removing this rollback in a disposable DB:
select i.id, i.organizacion_id, i.sede_id
from public.integrantes i
left join public.sedes d
  on d.organizacion_id = i.organizacion_id and d.clave = i.sede_id
where i.organizacion_id is not null and d.id is null;

select s.id, s.organizacion_id, s.sede_id
from public.servicios s
left join public.sedes d
  on d.organizacion_id = s.organizacion_id and d.clave = s.sede_id
where s.organizacion_id is not null and d.id is null;

select m.id, m.organizacion_id, m.servicio_id
from public.mensajes m
left join public.servicios s
  on s.organizacion_id = m.organizacion_id and s.id = m.servicio_id
where m.servicio_id is not null and s.id is null;

rollback;
