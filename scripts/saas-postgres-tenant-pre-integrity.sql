-- Add a second tenant before installing composite tenant foreign keys.
insert into public.organizaciones(nombre,slug) values ('Beta Test','beta-test');
insert into public.sedes(organizacion_id,clave,nombre)
select id,'beta-central','Beta Central' from public.organizaciones where slug='beta-test';

-- Real Beta rows make tenant isolation assertions meaningful.
insert into public.servicios(id,fecha,titulo,sede_id,organizacion_id)
select 2002,'2026-11-30','Servicio Beta','beta-central',id from public.organizaciones where slug='beta-test';
insert into public.repertorio(titulo,sede_id,organizacion_id)
select 'Canción Beta','beta-central',id from public.organizaciones where slug='beta-test';


update public.integrantes
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where id=1004;
update public.organizacion_miembros
set organizacion_id=(select id from public.organizaciones where slug='beta-test')
where integrante_id=1004;

insert into public.sedes(organizacion_id,clave,nombre)
select id,'sur','Sur' from public.organizaciones where slug='ipuc-m3'
on conflict (organizacion_id,clave) do nothing;
insert into public.servicios(id,fecha,titulo,sede_id,organizacion_id)
select 2003,'2026-11-30','Servicio Alpha Sur','sur',id from public.organizaciones where slug='ipuc-m3';
insert into public.repertorio(titulo,sede_id,organizacion_id)
select 'Canción Alpha Sur','sur',id from public.organizaciones where slug='ipuc-m3';

-- Chat fixture messages inherit tenant ownership from their parent service.
insert into public.mensajes(autor,texto,hora,canal,editado,sede,user_id,servicio_id,organizacion_id)
select 'Leader Alpha','Mensaje inicial','08:00 PM','servicio',false,'norte',
       '00000000-0000-4000-8000-000000000002',2001,o.id
from public.organizaciones o where o.slug='ipuc-m3';
insert into public.mensajes(autor,texto,hora,canal,editado,sede,user_id,servicio_id,organizacion_id)
select 'Beta Admin','Mensaje Beta','08:00 PM','servicio',false,'beta-central',
       '00000000-0000-4000-8000-000000000004',2002,o.id
from public.organizaciones o where o.slug='beta-test';


update public.integrantes set roles_musicales='["piano"]'::jsonb where id in (1001,1003);
update public.integrantes set roles_musicales='["vozPrincipal"]'::jsonb where id=1002;

-- Invitation targets and Auth identity are prepared before composite tenant FKs.
insert into auth.users(id,email,email_confirmed_at)
values ('00000000-0000-4000-8000-000000000005','invite@alpha.test',now());

insert into public.integrantes(
  id,nombre,sede_id,rol_acceso,roles_musicales,email,user_id,organizacion_id
) values
(1005,'Invited Member','norte','miembro','[]'::jsonb,'invite@alpha.test',null,
 (select id from public.organizaciones where slug='ipuc-m3')),
(1006,'Privileged Target','norte','admin','[]'::jsonb,'privileged@alpha.test',null,
 (select id from public.organizaciones where slug='ipuc-m3'));

-- Explicit fixture IDs must advance the generated identity sequence before mutation RPC tests.
select setval(pg_get_serial_sequence('public.integrantes','id'), (select max(id) from public.integrantes));
