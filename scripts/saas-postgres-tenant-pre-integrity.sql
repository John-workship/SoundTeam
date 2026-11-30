-- Add a second tenant before installing composite tenant foreign keys.
insert into public.organizaciones(nombre,slug) values ('Beta Test','beta-test');
insert into public.sedes(organizacion_id,clave,nombre)
select id,'beta-central','Beta Central' from public.organizaciones where slug='beta-test';

update public.integrantes
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where id=1004;
update public.organizacion_miembros
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where integrante_id=1004;
