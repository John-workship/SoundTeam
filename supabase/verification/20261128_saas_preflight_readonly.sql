-- SoundTeam SaaS preflight — READ ONLY
-- Run only as SELECT statements in a disposable/staging database when available.
-- This file intentionally contains no DDL, DML, RPC calls, SET ROLE, or writes.
-- It has NOT been executed against production.

-- 1) Tenant-related tables and their columns.
select table_name, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name in (
    'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
    'integrantes','servicios','repertorio','mensajes'
  )
order by table_name, ordinal_position;

-- 2) Constraints on profile and tenant tables.
select
  c.conrelid::regclass as table_name,
  c.conname,
  c.contype,
  pg_catalog.pg_get_constraintdef(c.oid, true) as definition
from pg_catalog.pg_constraint c
where c.conrelid in (
  select cl.oid
  from pg_catalog.pg_class cl
  join pg_catalog.pg_namespace ns on ns.oid = cl.relnamespace
  where ns.nspname = 'public'
    and cl.relname in (
      'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
      'integrantes','servicios','repertorio','mensajes'
    )
)
order by table_name::text, c.conname;

-- 3) Indexes, including global UNIQUE constraints that affect multiple profiles.
select schemaname, tablename, indexname, indexdef
from pg_catalog.pg_indexes
where schemaname = 'public'
  and tablename in (
    'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
    'integrantes','servicios','repertorio','mensajes'
  )
order by tablename, indexname;

-- 4) RLS state and policies.
select
  cl.relname as table_name,
  cl.relrowsecurity as rls_enabled,
  cl.relforcerowsecurity as force_rls
from pg_catalog.pg_class cl
join pg_catalog.pg_namespace ns on ns.oid = cl.relnamespace
where ns.nspname = 'public'
  and cl.relkind in ('r','p')
  and cl.relname in (
    'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
    'integrantes','servicios','repertorio','mensajes','soundteam_claves_temporales'
  )
order by cl.relname;

select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_catalog.pg_policies
where schemaname = 'public'
  and tablename in (
    'organizaciones','sedes','organizacion_miembros','organizacion_invitaciones',
    'integrantes','servicios','repertorio','mensajes','soundteam_claves_temporales'
  )
order by tablename, policyname;

-- 5) Triggers on tables involved in profile linking and service access.
select
  n.nspname as schema_name,
  c.relname as table_name,
  t.tgname,
  pg_catalog.pg_get_triggerdef(t.oid, true) as definition,
  p.proname as function_name
from pg_catalog.pg_trigger t
join pg_catalog.pg_class c on c.oid = t.tgrelid
join pg_catalog.pg_namespace n on n.oid = c.relnamespace
join pg_catalog.pg_proc p on p.oid = t.tgfoid
where not t.tgisinternal
  and n.nspname = 'public'
  and c.relname in ('integrantes','servicios','organizacion_miembros','organizacion_invitaciones')
order by c.relname, t.tgname;

-- 6) Relevant function signatures, security mode, search_path and execute grants.
select
  p.oid::regprocedure as signature,
  p.prosecdef as security_definer,
  p.provolatile as volatility,
  p.proconfig as function_settings,
  pg_catalog.pg_get_userbyid(p.proowner) as owner,
  p.proacl as acl
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'claim_soundteam_profile','soundteam_proteger_integrantes',
    'soundteam_es_admin_global','soundteam_es_admin_plataforma',
    'soundteam_tenant_perfil_usuario','soundteam_tenant_puede_gestionar_sede',
    'soundteam_tenant_puede_acceder_chat_servicio',
    'soundteam_actualizar_perfil','soundteam_puede_acceder_chat_servicio'
  )
order by p.proname, signature::text;

-- 7) Crypto extension and exact function signatures.
select e.extname, e.extversion, n.nspname as extension_schema
from pg_catalog.pg_extension e
join pg_catalog.pg_namespace n on n.oid = e.extnamespace
where e.extname = 'pgcrypto';

select
  p.oid::regprocedure as signature,
  pg_catalog.pg_get_userbyid(p.proowner) as owner,
  p.proacl as acl
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'extensions'
  and p.proname in ('gen_random_bytes','digest')
order by p.proname, signature::text;

-- 8) Post-foundation integrity checks are intentionally separate.
-- Do not reference tenant columns/tables here: they do not exist in the current
-- production schema. After a disposable database has the foundation migration,
-- run the dedicated post-migration verification script against that database.
-- This keeps this preflight script valid before and after tenant objects are added.

-- 9) Storage bucket configuration and object policies.
-- Supabase local includes the Storage schema; this verifies privacy and owner rules.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where id in ('avatars')
order by id;

select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_catalog.pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
order by policyname;

-- 10) Message-to-service delete behavior. The definition is important because
-- the current live FK is ON DELETE CASCADE; the tenant draft proposes SET NULL
-- on servicio_id to retain message history.
select
  c.conname,
  pg_catalog.pg_get_constraintdef(c.oid, true) as definition
from pg_catalog.pg_constraint c
where c.conrelid = 'public.mensajes'::regclass
  and c.contype = 'f'
order by c.conname;
