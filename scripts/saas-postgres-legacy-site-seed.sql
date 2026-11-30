-- Ephemeral regression fixture: emulate legacy rows that still use sede "principal".
do $seed$
declare
  v_org uuid;
  v_service bigint;
begin
  select id into v_org from public.organizaciones where slug='ipuc-m3';
  if v_org is null then raise exception 'Missing ipuc-m3 tenant'; end if;

  set session_replication_role = replica;

  insert into public.sedes(organizacion_id,clave,nombre,activa)
  values(v_org,'principal','Principal',true)
  on conflict(organizacion_id,clave) do nothing;

  insert into public.integrantes(nombre,sede_id,rol_acceso,organizacion_id)
  values('__legacy_principal_mapping_test__','principal','miembro',v_org);

  insert into public.servicios(fecha,titulo,sede,sede_id,organizacion_id)
  values('2099-01-01','__legacy_principal_mapping_test__','principal','principal',v_org)
  returning id into v_service;

  insert into public.repertorio(titulo,sede_id,organizacion_id)
  values('__legacy_principal_mapping_test__','principal',v_org);

  insert into public.mensajes(autor,texto,hora,sede,servicio_id,organizacion_id)
  values('__legacy_principal_mapping_test__','__legacy_principal_mapping_test__',
         '00:00','principal',v_service,v_org);

  set session_replication_role = origin;
end
$seed$;
