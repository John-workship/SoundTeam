-- SoundTeam SaaS: foundation for organization isolation
-- DRAFT ONLY. Do not apply to production until client/RLS/RPC changes and rollback plan are reviewed.
-- This migration intentionally does not create plans, subscriptions, invoices, payment methods or payment integrations.

begin;

create table if not exists public.organizaciones (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  slug text not null unique,
  estado text not null default 'activa' check (estado in ('activa','suspendida','archivada')),
  created_at timestamptz not null default now()
);

create table if not exists public.sedes (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null references public.organizaciones(id) on delete restrict,
  clave text not null,
  nombre text not null,
  activa boolean not null default true,
  created_at timestamptz not null default now(),
  constraint sedes_org_clave_unique unique (organizacion_id, clave),
  constraint sedes_org_id_id_unique unique (organizacion_id, id)
);

create table if not exists public.organizacion_miembros (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null references public.organizaciones(id) on delete restrict,
  auth_user_id uuid not null references auth.users(id) on delete cascade,
  integrante_id bigint not null references public.integrantes(id) on delete restrict,
  rol text not null default 'miembro' check (rol in ('propietario','admin','admin_sede','lider','miembro')),
  estado text not null default 'activo' check (estado in ('activo','invitado','suspendido')),
  created_at timestamptz not null default now(),
  constraint organizacion_miembros_perfil_unique unique (organizacion_id, integrante_id)
);

create index if not exists organizacion_miembros_user_org_idx
  on public.organizacion_miembros (auth_user_id, organizacion_id)
  where estado = 'activo';

create index if not exists organizacion_miembros_org_role_idx
  on public.organizacion_miembros (organizacion_id, rol, estado);

create table if not exists public.administradores_plataforma (
  auth_user_id uuid primary key references auth.users(id) on delete restrict,
  activo boolean not null default true,
  created_at timestamptz not null default now()
);

-- Fail closed until tenant-aware policies and reviewed RPCs are installed.
-- No direct API role receives table privileges in this foundation phase.
alter table public.organizaciones enable row level security;
alter table public.sedes enable row level security;
alter table public.organizacion_miembros enable row level security;
alter table public.administradores_plataforma enable row level security;

revoke all on table public.organizaciones, public.sedes,
  public.organizacion_miembros, public.administradores_plataforma
from anon, authenticated;

alter table public.integrantes add column if not exists organizacion_id uuid;
alter table public.servicios add column if not exists organizacion_id uuid;
alter table public.repertorio add column if not exists organizacion_id uuid;
alter table public.mensajes add column if not exists organizacion_id uuid;

-- The existing church is migrated as one tenant. Existing IDs and sede labels are preserved.
insert into public.organizaciones (nombre, slug)
values ('IPUC M3', 'ipuc-m3')
on conflict (slug) do update set nombre = excluded.nombre;

-- Seed the four confirmed IPUC M3 sites even when one currently has no profiles or songs.
-- Also preserve any additional legacy key found in the represented data.
-- The immediately following normalization migration merges legacy 'principal' into 'general'.
insert into public.sedes (organizacion_id, clave, nombre)
select o.id, x.clave, x.nombre
from public.organizaciones o
cross join (
  select 'general'::text as clave, 'General'::text as nombre
  union all select 'norte', 'Norte'
  union all select 'sur', 'Sur'
  union all select 'occidente', 'Occidente'
  union
  select sede_id, sede_id from public.integrantes where sede_id is not null
  union
  select sede_id, sede_id from public.servicios where sede_id is not null
  union
  select sede_id, sede_id from public.repertorio where sede_id is not null
) x
where o.slug = 'ipuc-m3'
on conflict (organizacion_id, clave) do nothing;

update public.integrantes i
set organizacion_id = o.id
from public.organizaciones o
where o.slug = 'ipuc-m3' and i.organizacion_id is null;

update public.servicios s
set organizacion_id = o.id
from public.organizaciones o
where o.slug = 'ipuc-m3' and s.organizacion_id is null;

update public.repertorio r
set organizacion_id = o.id
from public.organizaciones o
where o.slug = 'ipuc-m3' and r.organizacion_id is null;

-- Messages inherit tenant ownership from their parent service.
update public.mensajes m
set organizacion_id = s.organizacion_id
from public.servicios s
where m.servicio_id = s.id
  and m.organizacion_id is null;

-- Fail closed on stale/mismatched Auth links before creating memberships.
do $preflight$
begin
  if exists (
    select 1
    from public.integrantes i
    left join auth.users u on u.id = i.user_id
    where i.user_id is not null
      and (
        u.id is null
        or (i.email is not null and u.email is not null
            and lower(i.email) <> lower(u.email))
      )
  ) then
    raise exception 'Backfill detenido: hay perfiles con Auth inexistente o correo distinto; revisar manualmente.';
  end if;

  if exists (
    select 1
    from public.integrantes i
    join public.organizacion_miembros om
      on om.organizacion_id = i.organizacion_id
     and om.integrante_id = i.id
    where i.user_id is not null
      and om.auth_user_id <> i.user_id
  ) then
    raise exception 'Backfill detenido: una membresía existente apunta a otra cuenta Auth.';
  end if;
end;
$preflight$;

-- Only create memberships for profiles linked to an existing Auth user.
-- Legacy admin stays organization admin; leader stays leader; all others are members.
-- No legacy role is promoted to propietario automatically.
insert into public.organizacion_miembros
  (organizacion_id, auth_user_id, integrante_id, rol, estado)
select i.organizacion_id,
       i.user_id,
       i.id,
       case
         when lower(coalesce(i.rol_acceso,'')) in ('admin','administrador') then 'admin'
         when lower(coalesce(i.rol_acceso,'')) in ('lider','líder') then 'lider'
         else 'miembro'
       end,
       'activo'
from public.integrantes i
join auth.users u on u.id = i.user_id
where i.organizacion_id is not null
  and i.user_id is not null
on conflict (organizacion_id, integrante_id) do nothing;

-- The explicitly confirmed initial owner is the unique legacy organization admin
-- assigned to the canonical General site. Do not select by display name: names can repeat.
-- Abort if the designation is ambiguous, unlinked, or conflicts with another owner.
do $owner_designation$
declare
  v_org uuid;
  v_owner_profile bigint;
  v_owner_auth uuid;
  v_candidates integer;
begin
  select id into v_org from public.organizaciones where slug='ipuc-m3';
  select count(*) into v_candidates
  from public.integrantes i
  where i.organizacion_id=v_org
    and i.sede_id='general'
    and lower(coalesce(i.rol_acceso,'')) in ('admin','administrador')
    and i.user_id is not null;

  if v_candidates <> 1 then
    raise exception 'Designación de propietario detenida: se esperaba exactamente un admin legacy vinculado en General; encontrados %.', v_candidates;
  end if;

  select i.id, i.user_id into v_owner_profile, v_owner_auth
  from public.integrantes i
  join auth.users u on u.id=i.user_id
  where i.organizacion_id=v_org
    and i.sede_id='general'
    and lower(coalesce(i.rol_acceso,'')) in ('admin','administrador');

  if exists (
    select 1 from public.organizacion_miembros om
    where om.organizacion_id=v_org
      and om.rol='propietario'
      and om.auth_user_id<>v_owner_auth
  ) then
    raise exception 'Designación de propietario detenida: ya existe otro propietario para IPUC M3.';
  end if;

  update public.organizacion_miembros
  set rol='propietario'
  where organizacion_id=v_org
    and integrante_id=v_owner_profile
    and auth_user_id=v_owner_auth;

  if not found then
    raise exception 'Designación de propietario detenida: no existe la membresía Auth esperada para el perfil confirmado.';
  end if;
end;
$owner_designation$;

-- Existing memberships for the same Auth identity are preserved on rerun.
-- The confirmed General-site legacy admin is explicitly designated as owner.
-- All other legacy administrators retain their admin role.

-- Indexes aid tenant-scoped reads; they do not replace RLS.
create index if not exists integrantes_org_sede_idx
  on public.integrantes (organizacion_id, sede_id);
create index if not exists servicios_org_sede_fecha_idx
  on public.servicios (organizacion_id, sede_id, fecha);
create index if not exists repertorio_org_sede_idx
  on public.repertorio (organizacion_id, sede_id);
create index if not exists mensajes_org_servicio_idx
  on public.mensajes (organizacion_id, servicio_id);

-- DRAFT SAFETY: this file must not persist changes when reviewed manually.
rollback;