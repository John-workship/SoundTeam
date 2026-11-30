-- SoundTeam: manifiesto remoto de solo lectura para preflight SaaS.
-- Solo SELECT sobre catálogos; no inspecciona filas de negocio ni ejecuta funciones.
-- Ejecutar únicamente en el proyecto de inspección autorizado.

-- A. Columnas y defaults del esquema legacy.
select table_name, ordinal_position, column_name, data_type, udt_name,
       is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name in ('integrantes','servicios','repertorio','mensajes')
order by table_name, ordinal_position;

-- B. Tablas, RLS y FORCE RLS.
select n.nspname as schema_name, c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as force_rls,
       pg_get_userbyid(c.relowner) as owner
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by c.relname;

-- C. Políticas completas. Importante: las permisivas se combinan con OR.
select schemaname, tablename, policyname, permissive, roles, cmd,
       qual as using_expression, with_check as check_expression
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

-- D. SECURITY DEFINER: propietario, search_path y privilegios efectivos.
select n.nspname as schema_name, p.proname,
       pg_get_function_identity_arguments(p.oid) as arguments,
       pg_get_userbyid(p.proowner) as owner,
       p.prosecdef as security_definer,
       p.proconfig as function_config,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosecdef
order by p.proname, arguments;

-- E. Triggers de usuario, sin ejecutar sus funciones.
select n.nspname as schema_name, c.relname as table_name,
       t.tgname, pg_get_triggerdef(t.oid) as trigger_definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and not t.tgisinternal
order by c.relname, t.tgname;

-- F. Constraints e índices únicos que condicionan la vinculación multiperfil.
select c.conrelid::regclass as table_name, c.conname,
       c.contype, pg_get_constraintdef(c.oid) as definition
from pg_constraint c
join pg_class t on t.oid = c.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
  and t.relname in ('integrantes','servicios','repertorio','mensajes')
order by table_name::text, c.conname;

select schemaname, tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename in ('integrantes','servicios','repertorio','mensajes')
order by tablename, indexname;
