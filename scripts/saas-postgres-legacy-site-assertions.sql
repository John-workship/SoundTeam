do $assert$
declare
  v_org uuid;
begin
  select id into v_org from public.organizaciones where slug='ipuc-m3';

  if not exists (
    select 1 from public.integrantes
    where organizacion_id=v_org and nombre='__legacy_principal_mapping_test__'
      and sede_id='general'
  ) then raise exception 'FAIL: legacy principal member was not moved to general'; end if;

  if not exists (
    select 1 from public.servicios
    where organizacion_id=v_org and titulo='__legacy_principal_mapping_test__'
      and sede_id='general' and sede='general'
  ) then raise exception 'FAIL: legacy principal service was not moved to general'; end if;

  if not exists (
    select 1 from public.repertorio
    where organizacion_id=v_org and titulo='__legacy_principal_mapping_test__'
      and sede_id='general'
  ) then raise exception 'FAIL: legacy principal song was not moved to general'; end if;

  if not exists (
    select 1 from public.mensajes
    where organizacion_id=v_org and texto='__legacy_principal_mapping_test__'
      and sede='general'
  ) then raise exception 'FAIL: legacy principal message was not moved to general'; end if;

  if exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='principal'
  ) then raise exception 'FAIL: legacy principal site still exists'; end if;

  if not exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='general'
  ) then raise exception 'FAIL: canonical general site is missing'; end if;

  delete from public.mensajes
  where organizacion_id=v_org and texto='__legacy_principal_mapping_test__';
  delete from public.repertorio
  where organizacion_id=v_org and titulo='__legacy_principal_mapping_test__';
  delete from public.servicios
  where organizacion_id=v_org and titulo='__legacy_principal_mapping_test__';
  delete from public.integrantes
  where organizacion_id=v_org and nombre='__legacy_principal_mapping_test__';
end
$assert$;

select 'OK: legacy principal records were preserved and unified into general' as result;
