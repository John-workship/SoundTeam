-- Regression tests for tenant-aware daily service maintenance.
do $tests$
declare
  v_alpha uuid;
  v_beta uuid;
  v_old_alpha bigint;
  v_old_beta bigint;
  v_count_before bigint;
  v_count_after bigint;
begin
  select id into v_alpha from public.organizaciones where slug='ipuc-m3';
  select id into v_beta from public.organizaciones where slug='beta-test';
  if v_alpha is null or v_beta is null then
    raise exception 'FAIL: cron test organizations are missing';
  end if;

  insert into public.servicios(organizacion_id,sede_id,fecha,titulo,setlist)
  values
    (v_alpha,'norte',pg_catalog.to_char(current_date - 40,'YYYY-MM-DD'),'Expired Alpha','[]'::jsonb)
  returning id into v_old_alpha;

  insert into public.servicios(organizacion_id,sede_id,fecha,titulo,setlist)
  values
    (v_beta,'beta-central',pg_catalog.to_char(current_date - 40,'YYYY-MM-DD'),'Expired Beta','[]'::jsonb)
  returning id into v_old_beta;

  update public.organizaciones set estado='suspendida' where id=v_beta;

  perform public.soundteam_mantener_servicios_meses_v2(current_date);

  if not exists (
    select 1 from public.servicios
     where id=v_old_alpha and organizacion_id=v_alpha and archivado_at is not null
  ) then
    raise exception 'FAIL: active Alpha organization old service was not archived';
  end if;
  if not exists (
    select 1 from public.servicios
     where id=v_old_beta and organizacion_id=v_beta and archivado_at is null
  ) then
    raise exception 'FAIL: maintenance modified a suspended Beta organization';
  end if;

  select count(*) into v_count_before from public.servicios
   where organizacion_id=v_alpha and archivado_at is null;

  perform public.soundteam_mantener_servicios_meses_v2(current_date);

  select count(*) into v_count_after from public.servicios
   where organizacion_id=v_alpha and archivado_at is null;

  if v_count_after <> v_count_before then
    raise exception 'FAIL: repeated maintenance was not idempotent';
  end if;

  if exists (
    select 1
      from public.servicios s
     where s.organizacion_id=v_alpha
       and s.archivado_at is null
       and s.fecha ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
     group by s.sede_id,s.fecha
    having count(*) > 2
  ) then
    raise exception 'FAIL: maintenance created duplicate baseline services';
  end if;

  update public.organizaciones set estado='activa' where id=v_beta;
end
$tests$;

select 'OK: tenant-aware service maintenance assertions passed' as result;
