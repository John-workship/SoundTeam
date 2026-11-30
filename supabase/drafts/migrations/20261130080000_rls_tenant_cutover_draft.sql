-- SoundTeam SaaS: fail-closed tenant RLS/grant cutover.
-- DRAFT ONLY. Requires every App.js callsite to use the reviewed v2 RPCs.
-- This file intentionally ends in ROLLBACK; the CI runner commits only in
-- an ephemeral PostgreSQL database. Never apply this draft directly to prod.
begin;

do $cutover$
declare
  v_table text;
  v_policy record;
  v_function record;
  v_tables text[] := array[
    'integrantes',
    'servicios',
    'repertorio',
    'mensajes',
    'servicio_asignaciones',
    'organizaciones',
    'sedes',
    'organizacion_miembros',
    'organizacion_invitaciones',
    'administradores_plataforma',
    'soundteam_chat_moderacion_audit',
    'soundteam_membresia_audit',
    'soundteam_claves_temporales'
  ];
begin
  foreach v_table in array v_tables loop
    if to_regclass('public.' || v_table) is not null then
      for v_policy in
        select polname
        from pg_catalog.pg_policy
        where polrelid = to_regclass('public.' || v_table)
      loop
        execute pg_catalog.format(
          'drop policy %I on public.%I', v_policy.polname, v_table
        );
      end loop;

      execute pg_catalog.format(
        'alter table public.%I enable row level security', v_table
      );
      execute pg_catalog.format(
        'alter table public.%I force row level security', v_table
      );
      execute pg_catalog.format(
        'revoke all on table public.%I from public, anon, authenticated', v_table
      );
    end if;
  end loop;

  -- Remove client execution of legacy security-definer entry points and helpers.
  for v_function in
    select p.oid::regprocedure as signature
    from pg_catalog.pg_proc p
    join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prokind = 'f'
      and (
        pg_catalog.left(p.proname, 10) = 'soundteam_'
        or p.proname in ('claim_soundteam_profile','postularse_servicio','retirar_postulacion_servicio')
      )
      and p.proname !~ '_v2$'
      and p.proname <> 'soundteam_acceso_habilitado'
  loop
    execute pg_catalog.format(
      'revoke all on function %s from public, anon, authenticated',
      v_function.signature
    );
  end loop;
end;
$cutover$;

revoke all on all sequences in schema public from public, anon, authenticated;

-- This non-sensitive check is still required by the authenticated password flow.
revoke all on function public.soundteam_acceso_habilitado() from public, anon;
grant execute on function public.soundteam_acceso_habilitado() to authenticated;

rollback;
