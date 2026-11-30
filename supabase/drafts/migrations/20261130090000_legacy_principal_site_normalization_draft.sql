-- SoundTeam SaaS: normalize the legacy "principal" site into "general".
-- DRAFT ONLY. Preserve all business records and their primary keys.
-- Safe to re-run; the disposable CI runner commits this only in ephemeral PostgreSQL.
begin;

do $normalize$
declare
  v_org uuid;
begin
  select id into v_org
  from public.organizaciones
  where slug = 'ipuc-m3';

  if v_org is null then
    raise exception 'Tenant ipuc-m3 is missing; refusing to normalize legacy site data.';
  end if;

  -- Ensure the canonical destination exists before moving any records.
  insert into public.sedes (organizacion_id, clave, nombre, activa)
  values (v_org, 'general', 'General', true)
  on conflict (organizacion_id, clave) do nothing;

  -- Preserve IDs and all content; only normalize the old site key.
  update public.integrantes
  set sede_id = 'general'
  where organizacion_id = v_org and sede_id = 'principal';

  update public.servicios
  set sede_id = 'general',
      sede = case when sede = 'principal' then 'general' else sede end
  where organizacion_id = v_org
    and (sede_id = 'principal' or sede = 'principal');

  update public.repertorio
  set sede_id = 'general'
  where organizacion_id = v_org and sede_id = 'principal';

  update public.mensajes
  set sede = 'general'
  where organizacion_id = v_org and sede = 'principal';

  -- The old key is now redundant. The tenant/site composite FKs point to
  -- (organizacion_id, clave), not to the surrogate sedes.id.
  delete from public.sedes
  where organizacion_id = v_org and clave = 'principal';

  if exists (
    select 1 from public.integrantes
    where organizacion_id = v_org and sede_id = 'principal'
  ) or exists (
    select 1 from public.servicios
    where organizacion_id = v_org and (sede_id = 'principal' or sede = 'principal')
  ) or exists (
    select 1 from public.repertorio
    where organizacion_id = v_org and sede_id = 'principal'
  ) or exists (
    select 1 from public.mensajes
    where organizacion_id = v_org and sede = 'principal'
  ) or exists (
    select 1 from public.sedes
    where organizacion_id = v_org and clave = 'principal'
  ) then
    raise exception 'Legacy principal site references remain after normalization.';
  end if;
end;
$normalize$;

rollback;
