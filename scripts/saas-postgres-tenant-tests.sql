-- Runtime assertions for the tenant authorization helper draft.
insert into public.organizaciones(nombre,slug) values ('Beta Test','beta-test');
insert into public.sedes(organizacion_id,clave,nombre)
select id,'beta-central','Beta Central' from public.organizaciones where slug='beta-test';

update public.integrantes
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where id=1004;
update public.organizacion_miembros
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where integrante_id=1004;

do $tests$
declare
  alpha uuid;
  beta uuid;
begin
  select id into alpha from public.organizaciones where slug='ipuc-m3';
  select id into beta from public.organizaciones where slug='beta-test';

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: admin cannot view own site'; end if;
  if not public.soundteam_puede_ver_sede(alpha,'sur') then raise exception 'FAIL: org admin cannot view another site'; end if;
  if not public.soundteam_puede_gestionar_sede(alpha,'sur') then raise exception 'FAIL: org admin cannot manage another site'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: leader cannot view own site'; end if;
  if public.soundteam_puede_ver_sede(alpha,'sur') then raise exception 'FAIL: leader crossed site boundary'; end if;
  if not public.soundteam_puede_gestionar_sede(alpha,'norte') then raise exception 'FAIL: leader cannot manage own site'; end if;
  if public.soundteam_puede_gestionar_sede(alpha,'sur') then raise exception 'FAIL: leader managed another site'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: member cannot view own site'; end if;
  if public.soundteam_puede_gestionar_sede(alpha,'norte') then raise exception 'FAIL: member can manage site'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000004',true);
  if not public.soundteam_puede_ver_sede(beta,'beta-central') then raise exception 'FAIL: Beta admin cannot view Beta'; end if;
  if public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: Beta admin crossed organization boundary'; end if;
  if public.soundteam_es_admin_plataforma() then raise exception 'FAIL: ordinary Beta admin treated as platform admin'; end if;
end
$tests$;

select 'OK: organization and site authorization runtime assertions passed' as result;
