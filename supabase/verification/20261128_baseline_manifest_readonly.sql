-- SoundTeam SaaS baseline manifest
-- READ ONLY: catalog inspection only. Safe to run against local or remote DB.
-- Does not read business rows, auth users, secrets, or storage object names.

select jsonb_pretty(jsonb_build_object(
  'public_tables', (
    select jsonb_agg(jsonb_build_object(
      'table', c.relname,
      'rls_enabled', c.relrowsecurity,
      'force_rls', c.relforcerowsecurity
    ) order by c.relname)
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind='r'
  ),
  'columns', (
    select jsonb_agg(jsonb_build_object(
      'table', c.table_name, 'column', c.column_name,
      'type', c.data_type, 'udt', c.udt_name,
      'nullable', c.is_nullable, 'default', c.column_default,
      'ordinal', c.ordinal_position
    ) order by c.table_name,c.ordinal_position)
    from information_schema.columns c where c.table_schema='public'
  ),
  'constraints', (
    select jsonb_agg(jsonb_build_object(
      'table', tc.table_name, 'name', tc.constraint_name,
      'type', tc.constraint_type, 'definition', pg_get_constraintdef(pc.oid,true)
    ) order by tc.table_name,tc.constraint_name)
    from information_schema.table_constraints tc
    join pg_namespace ns on ns.nspname=tc.constraint_schema
    join pg_class cl on cl.relname=tc.table_name and cl.relnamespace=ns.oid
    join pg_constraint pc on pc.conrelid=cl.oid and pc.conname=tc.constraint_name
    where tc.table_schema='public'
  ),
  'indexes', (
    select jsonb_agg(jsonb_build_object(
      'table', tablename, 'name', indexname, 'definition', indexdef
    ) order by tablename,indexname)
    from pg_indexes where schemaname='public'
  ),
  'policies', (
    select jsonb_agg(jsonb_build_object(
      'table', tablename, 'name', policyname, 'command',cmd,
      'roles',roles, 'using',qual, 'with_check',with_check
    ) order by tablename,policyname)
    from pg_policies where schemaname='public'
  ),
  'triggers', (
    select jsonb_agg(jsonb_build_object(
      'table', event_object_table, 'name', trigger_name,
      'event', event_manipulation, 'timing', action_timing,
      'orientation', action_orientation, 'statement', action_statement
    ) order by event_object_table,trigger_name,event_manipulation)
    from information_schema.triggers where trigger_schema='public'
  ),
  'functions', (
    select jsonb_agg(jsonb_build_object(
      'name',p.proname,'identity_arguments',pg_get_function_identity_arguments(p.oid),
      'owner',pg_get_userbyid(p.proowner),'security_definer',p.prosecdef,
      'language',l.lanname,'definition',pg_get_functiondef(p.oid)
    ) order by p.proname,pg_get_function_identity_arguments(p.oid))
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    join pg_language l on l.oid=p.prolang
    where n.nspname='public' and p.prokind='f'
  ),
  'sequences', (
    select jsonb_agg(jsonb_build_object('sequence',sequence_name,'data_type',data_type)
      order by sequence_name)
    from information_schema.sequences where sequence_schema='public'
  ),
  'extensions', (
    select jsonb_agg(jsonb_build_object('name',e.extname,'version',e.extversion,'schema',n.nspname)
      order by e.extname)
    from pg_extension e join pg_namespace n on n.oid=e.extnamespace
  ),
  'storage_buckets', (
    select jsonb_agg(jsonb_build_object(
      'id',id,'public',public,'file_size_limit',file_size_limit,
      'allowed_mime_types',allowed_mime_types
    ) order by id) from storage.buckets
  )
)) as soundteam_baseline_manifest;
