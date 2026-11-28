-- SoundTeam SaaS — SECURITY DEFINER owner/ACL inspection
-- READ ONLY. Safe for catalog inspection in disposable local DB or authorized
-- read-only inspection of the existing project. Contains no business-row queries.
-- Do not add GRANT/REVOKE/ALTER OWNER statements to this file.

-- 1) SECURITY DEFINER functions in public/private: exact signature, owner,
--    owner privilege flags, function config and effective EXECUTE for API roles.
with api_roles as (
  select oid, rolname, rolsuper, rolbypassrls
  from pg_catalog.pg_roles
  where rolname in ('anon', 'authenticated', 'service_role', 'postgres')
),
functions as (
  select
    p.oid,
    n.nspname as schema_name,
    p.proname as function_name,
    pg_catalog.pg_get_function_identity_arguments(p.oid) as identity_arguments,
    pg_catalog.pg_get_userbyid(p.proowner) as owner_name,
    owner_role.rolsuper as owner_is_superuser,
    owner_role.rolbypassrls as owner_bypasses_rls,
    p.prosecdef as is_security_definer,
    p.provolatile as volatility,
    p.proconfig as function_settings,
    p.proacl as explicit_acl,
    pg_catalog.pg_get_functiondef(p.oid) as definition
  from pg_catalog.pg_proc p
  join pg_catalog.pg_namespace n on n.oid = p.pronamespace
  join pg_catalog.pg_roles owner_role on owner_role.oid = p.proowner
  where n.nspname in ('public', 'private')
    and p.prokind = 'f'
    and p.prosecdef = true
)
select
  f.schema_name,
  f.function_name,
  f.identity_arguments,
  f.owner_name,
  f.owner_is_superuser,
  f.owner_bypasses_rls,
  f.is_security_definer,
  f.volatility,
  f.function_settings,
  f.explicit_acl,
  r.rolname as api_role,
  case when r.oid is null then null
       else pg_catalog.has_function_privilege(r.oid, f.oid, 'EXECUTE')
  end as api_role_can_execute,
  case when r.oid is null then null
       else pg_catalog.has_schema_privilege(r.oid, f.schema_name, 'USAGE')
  end as api_role_has_schema_usage,
  f.definition
from functions f
cross join (select oid, rolname from api_roles) r
order by f.schema_name, f.function_name, f.identity_arguments, r.rolname;

-- 2) Explicit ACL entries, including PUBLIC (grantee OID 0), with grant option.
select
  n.nspname as schema_name,
  p.proname as function_name,
  pg_catalog.pg_get_function_identity_arguments(p.oid) as identity_arguments,
  coalesce(grantee.rolname, 'PUBLIC') as grantee,
  privilege.privilege_type,
  privilege.is_grantable,
  pg_catalog.pg_get_userbyid(p.proowner) as owner_name
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid = p.pronamespace
cross join lateral pg_catalog.aclexplode(
  coalesce(p.proacl, pg_catalog.acldefault('f', p.proowner))
) as privilege
left join pg_catalog.pg_roles grantee on grantee.oid = privilege.grantee
where n.nspname in ('public', 'private')
  and p.prokind = 'f'
  and p.prosecdef = true
order by n.nspname, p.proname, identity_arguments, grantee;

-- 3) Schema USAGE and exposure hints. PostgREST exposed schemas are deployment
--    configuration, not reliably inferable from pg_namespace alone.
select
  n.nspname as schema_name,
  r.rolname,
  pg_catalog.has_schema_privilege(r.oid, n.oid, 'USAGE') as has_usage,
  pg_catalog.has_schema_privilege(r.oid, n.oid, 'CREATE') as has_create
from pg_catalog.pg_namespace n
cross join pg_catalog.pg_roles r
where n.nspname in ('public', 'private')
  and r.rolname in ('anon', 'authenticated', 'service_role', 'postgres')
order by n.nspname, r.rolname;

-- 4) Report the configured PostgREST schema setting when available.
select
  current_setting('pgrst.db_schemas', true) as pgrst_exposed_schemas_setting,
  current_setting('pgrst.db_extra_search_path', true) as pgrst_extra_search_path_setting;

-- 5) Role membership paths for the API roles (inherited privileges matter).
select
  member_role.rolname as member_role,
  parent_role.rolname as granted_role,
  membership.admin_option
from pg_catalog.pg_auth_members membership
join pg_catalog.pg_roles member_role on member_role.oid = membership.member
join pg_catalog.pg_roles parent_role on parent_role.oid = membership.roleid
where member_role.rolname in ('anon', 'authenticated', 'service_role')
   or parent_role.rolname in ('anon', 'authenticated', 'service_role')
order by member_role.rolname, parent_role.rolname;
