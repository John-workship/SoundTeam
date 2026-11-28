-- SoundTeam SaaS: normalized musical assignments
-- DRAFT ONLY. DO NOT EXECUTE.
-- Depends on tenant foundation + composite tenant keys.
-- Intentionally rolls back; this file is a design artifact, not a migration.
begin;

create table if not exists public.servicio_asignaciones (
  id bigint generated always as identity primary key,
  organizacion_id uuid not null,
  servicio_id bigint not null,
  integrante_id bigint not null,
  rol text not null,
  -- Perfil actor explícito: audita qué membresía ejecutó la acción.
  actor_integrante_id bigint not null,
  creado_por uuid not null,
  creado_en timestamptz not null default now(),
  constraint servicio_asignaciones_rol_check
    check (rol in ('vozPrincipal','coros','piano','guitarra','bajo','bateria')),
  constraint servicio_asignaciones_servicio_tenant_fk
    foreign key (organizacion_id, servicio_id)
    references public.servicios (organizacion_id, id) on delete cascade,
  constraint servicio_asignaciones_integrante_tenant_fk
    foreign key (organizacion_id, integrante_id)
    references public.integrantes (organizacion_id, id) on delete restrict,
  constraint servicio_asignaciones_actor_tenant_fk
    foreign key (organizacion_id, actor_integrante_id)
    references public.integrantes (organizacion_id, id) on delete restrict,
  constraint servicio_asignaciones_creador_fk
    foreign key (creado_por) references auth.users(id) on delete restrict,
  constraint servicio_asignaciones_integrante_rol_unique
    unique (organizacion_id, servicio_id, integrante_id, rol)
);

-- One principal voice and one holder per instrument role per service.
-- Coros remains multi-row; capacity is enforced transactionally by the RPC.
create unique index if not exists servicio_asignaciones_puesto_unico
  on public.servicio_asignaciones (organizacion_id, servicio_id, rol)
  where rol <> 'coros';

create index if not exists servicio_asignaciones_integrante_idx
  on public.servicio_asignaciones (organizacion_id, integrante_id, servicio_id);

create index if not exists servicio_asignaciones_servicio_idx
  on public.servicio_asignaciones (organizacion_id, servicio_id, rol);

alter table public.servicio_asignaciones enable row level security;
revoke all on table public.servicio_asignaciones from public, anon, authenticated;

-- La RPC que inserte debe verificar que actor_integrante_id pertenece a auth.uid(),
-- está activo y tiene permiso para asignar integrante_id al servicio. creado_por
-- se deriva de auth.uid() en servidor; nunca se acepta del payload del cliente.
-- No client grants or policies are added in this draft.
-- The table is deliberately inaccessible until tenant-aware RPC and RLS
-- policies are implemented and tested together.

rollback;
