-- SoundTeam SaaS — RLS, grants, role, trigger and scheduler inventory
-- READ ONLY: catalog SELECT statements only. No business rows, DDL, DML,
-- SET ROLE, RPC invocation, secrets, Auth users, or Storage object names.
-- Run only in an authorized read-only session or disposable local database.

-- 1. Database and role capability snapshot.
select current_database() as database_name,
       current_user as inspection_role,
       current_setting('server_version') as postgres_version,
       current_setting('pgrst.db_schemas', true) as pgrst_exposed_schemas,
       current_setting('pgrst.db_extra_search_path', true) as pgrst_extra_search_path;

select rolname, rolsuper, rolinherit, rolcreaterole, rolcreatedb,
       rolcanlogin, rolreplication, rolbypassrls
from pg_catalog.pg_roles
where rolname in ('anon','authenticated','service_role','authenticator','postgres')
order by rolname;

-- 2. Role membership paths affecting API roles.
select member.rolname as member_role,
       granted.rolname as granted_role,
       m.admin_option
from pg_catalog.pg_auth_members m
join pg_catalog.pg_roles member on member.oid=m.member
join pg_catalog.pg_roles granted on granted.oid=m.roleid
where member.rolname in ('anon','authenticated','service_role','authenticator')
   or granted.rolname in ('anon','authenticated','service_role','authenticator')
order by member_role,granted_role;

-- 3. Schema access. This does not infer PostgREST exposure by itself.
select n.nspname as schema_name,r.rolname,
       has_schema_privilege(r.oid,n.oid,'USAGE') as can_use,
       has_schema_privilege(r.oid,n.oid,'CREATE') as can_create
from pg_catalog.pg_namespace n
cross join pg_catalog.pg_roles r
where n.nspname in ('public','private','storage','auth','extensions','cron')
  and r.rolname in ('anon','authenticated','service_role','authenticator','postgres')
order by schema_name,r.rolname;

-- 4. Exact RLS state and policies for all user tables in public/storage.
select n.nspname as schema_name,c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as force_rls,
       pg_catalog.pg_get_userbyid(c.relowner) as table_owner
from pg_catalog.pg_class c
join pg_catalog.pg_namespace n on n.oid=c.relnamespace
where n.nspname in ('public','storage')
  and c.relkind in ('r','p')
order by schema_name,table_name;

select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check
from pg_catalog.pg_policies
where schemaname in ('public','storage')
order by schemaname,tablename,policyname;

-- 5. Effective table privileges for API roles. Includes inherited grants.
select table_schema,table_name,grantee,privilege_type,is_grantable
from information_schema.role_table_grants
where table_schema in ('public','storage')
  and grantee in ('anon','authenticated','service_role')
order by table_schema,table_name,grantee,privilege_type;

-- 6. Sequence privileges.
select sequence_schema,sequence_name,grantee,privilege_type
from information_schema.role_usage_grants
where object_type='SEQUENCE'
  and sequence_schema in ('public')
  and grantee in ('anon','authenticated','service_role')
order by sequence_schema,sequence_name,grantee,privilege_type;

-- 7. Function owners, SECURITY DEFINER, settings and effective API EXECUTE.
select n.nspname as schema_name,p.proname as function_name,
       pg_catalog.pg_get_function_identity_arguments(p.oid) as identity_arguments,
       pg_catalog.pg_get_userbyid(p.proowner) as owner_name,
       owner_role.rolsuper as owner_is_superuser,
       owner_role.rolbypassrls as owner_bypasses_rls,
       p.prosecdef as security_definer,p.proconfig as function_settings,
       p.proacl as explicit_acl,
       has_function_privilege('anon',p.oid,'EXECUTE') as anon_can_execute,
       has_function_privilege('authenticated',p.oid,'EXECUTE') as authenticated_can_execute,
       has_function_privilege('service_role',p.oid,'EXECUTE') as service_role_can_execute,
       pg_catalog.pg_get_functiondef(p.oid) as definition
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid=p.pronamespace
join pg_catalog.pg_roles owner_role on owner_role.oid=p.proowner
where n.nspname in ('public','private','storage','cron')
  and p.prokind='f'
order by schema_name,function_name,identity_arguments;

-- 8. Explicit function ACL entries, including PUBLIC.
select n.nspname as schema_name,p.proname as function_name,
       pg_catalog.pg_get_function_identity_arguments(p.oid) as identity_arguments,
       coalesce(grantee.rolname,'PUBLIC') as grantee,
       x.privilege_type,x.is_grantable,
       pg_catalog.pg_get_userbyid(p.proowner) as owner_name
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid=p.pronamespace
cross join lateral pg_catalog.aclexplode(
  coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))
) x
left join pg_catalog.pg_roles grantee on grantee.oid=x.grantee
where n.nspname in ('public','private','storage','cron')
  and p.prokind='f'
order by schema_name,function_name,identity_arguments,grantee;

-- 9. Non-internal triggers and their function owners.
select n.nspname as schema_name,c.relname as table_name,t.tgname,
       pg_catalog.pg_get_triggerdef(t.oid,true) as trigger_definition,
       pn.nspname as function_schema,p.proname as function_name,
       pg_catalog.pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as function_security_definer,p.proconfig as function_settings
from pg_catalog.pg_trigger t
join pg_catalog.pg_class c on c.oid=t.tgrelid
join pg_catalog.pg_namespace n on n.oid=c.relnamespace
join pg_catalog.pg_proc p on p.oid=t.tgfoid
join pg_catalog.pg_namespace pn on pn.oid=p.pronamespace
where not t.tgisinternal
  and n.nspname in ('public','storage')
order by schema_name,table_name,t.tgname;

-- 10. Scheduler presence and extension versions; no job payloads or secrets.
select e.extname,e.extversion,n.nspname as extension_schema
from pg_catalog.pg_extension e
join pg_catalog.pg_namespace n on n.oid=e.extnamespace
where e.extname in ('pg_cron','pgcrypto','uuid-ossp','pg_stat_statements')
order by e.extname;

select n.nspname as schema_name,c.relname as relation_name,c.relkind
from pg_catalog.pg_class c
join pg_catalog.pg_namespace n on n.oid=c.relnamespace
where n.nspname='cron'
order by c.relname;

-- 11. Defaults can grant privileges to future objects; capture them explicitly.
select pg_catalog.pg_get_userbyid(d.defaclrole) as object_owner,
       n.nspname as schema_name,d.defaclobjtype,
       coalesce(grantee.rolname,'PUBLIC') as grantee,
       x.privilege_type,x.is_grantable
from pg_catalog.pg_default_acl d
left join pg_catalog.pg_namespace n on n.oid=d.defaclnamespace
cross join lateral pg_catalog.aclexplode(d.defaclacl) x
left join pg_catalog.pg_roles grantee on grantee.oid=x.grantee
where n.nspname in ('public','private','storage','cron')
order by object_owner,schema_name,d.defaclobjtype,grantee,x.privilege_type;

-- Interpretation notes:
-- * Policies, grants, function definitions and owners must be reviewed together.
-- * Policies marked PERMISSIVE are OR-combined within a command.
-- * SECURITY DEFINER owner privileges can bypass ordinary RLS protections.
-- * PostgREST exposed schemas may be configured outside PostgreSQL catalogs.
-- * Cron job definitions are intentionally not selected because command strings
--   can contain operational details. Inspect them separately with redaction.
-- * This script is read-only and does not prove runtime behavior or policy safety.
