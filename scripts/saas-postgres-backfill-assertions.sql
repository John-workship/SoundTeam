-- Assertions immediately after tenant foundation backfill in disposable PostgreSQL.
do $backfill_assertions$
declare
  v_org uuid;
  v_memberships integer;
  v_owners integer;
  v_admins integer;
  v_leaders integer;
  v_members integer;
begin
  select id into v_org from public.organizaciones where slug='ipuc-m3';
  if v_org is null then raise exception 'FAIL: IPUC M3 organization was not created'; end if;

  if not exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='general' and activa
  ) or not exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='norte' and activa
  ) or not exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='sur' and activa
  ) or not exists (
    select 1 from public.sedes
    where organizacion_id=v_org and clave='occidente' and activa
  ) then
    raise exception 'FAIL: one or more canonical IPUC M3 sites are missing';
  end if;

  select count(*) into v_memberships
  from public.organizacion_miembros where organizacion_id=v_org;
  select count(*) into v_owners
  from public.organizacion_miembros where organizacion_id=v_org and rol='propietario';
  select count(*) into v_admins
  from public.organizacion_miembros where organizacion_id=v_org and rol='admin';
  select count(*) into v_leaders
  from public.organizacion_miembros where organizacion_id=v_org and rol='lider';
  select count(*) into v_members
  from public.organizacion_miembros where organizacion_id=v_org and rol='miembro';

  if v_memberships<>4 or v_owners<>1 or v_admins<>1 or v_leaders<>1 or v_members<>1 then
    raise exception 'FAIL: unexpected confirmed owner/legacy membership mapping (total %, owner %, admin %, leader %, member %)',
      v_memberships,v_owners,v_admins,v_leaders,v_members;
  end if;
  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.integrantes i on i.id=om.integrante_id
    where om.organizacion_id=v_org
      and om.rol='propietario'
      and i.nombre='Admin Alpha'
      and i.sede_id='general'
      and lower(i.rol_acceso)='admin'
      and om.auth_user_id=i.user_id
  ) then
    raise exception 'FAIL: explicitly designated General-site admin did not become the sole owner';
  end if;
  if exists (
    select 1 from public.integrantes i
    left join public.organizacion_miembros om
      on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
    where i.organizacion_id=v_org and i.user_id is not null
      and (om.id is null or om.auth_user_id<>i.user_id)
  ) then
    raise exception 'FAIL: linked legacy profile is missing its matching Auth membership';
  end if;
  if exists (
    select 1 from public.servicios
    where organizacion_id is distinct from v_org
  ) then
    raise exception 'FAIL: a legacy service was not assigned to the tenant';
  end if;
  if exists (
    select 1 from public.repertorio
    where organizacion_id is distinct from v_org
  ) then
    raise exception 'FAIL: a legacy repertoire row was not assigned to the tenant';
  end if;
end
$backfill_assertions$;
