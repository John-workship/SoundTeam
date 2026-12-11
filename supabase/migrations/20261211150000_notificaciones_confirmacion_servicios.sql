-- Notificaciones individuales y confirmación de participación en servicios.
alter table public.servicio_asignaciones
  add column if not exists respuesta text not null default 'pendiente',
  add column if not exists respondido_en timestamptz;

alter table public.servicio_asignaciones
  drop constraint if exists servicio_asignaciones_respuesta_check;
alter table public.servicio_asignaciones
  add constraint servicio_asignaciones_respuesta_check
  check (respuesta in ('pendiente','aceptado','no_puede_asistir'));

create table if not exists public.notificaciones (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null,
  sede_id text not null,
  destinatario_integrante_id bigint not null,
  servicio_id bigint,
  asignacion_id bigint,
  tipo text not null check (tipo in ('nueva_asignacion','servicio_actualizado','servicio_cancelado')),
  titulo text not null,
  mensaje text not null,
  respuesta text not null default 'pendiente'
    check (respuesta in ('pendiente','aceptado','no_puede_asistir','informativa')),
  leida_en timestamptz,
  respondida_en timestamptz,
  creado_en timestamptz not null default now(),
  constraint notificaciones_destinatario_fk
    foreign key (organizacion_id,destinatario_integrante_id)
    references public.integrantes(organizacion_id,id) on delete cascade,
  constraint notificaciones_servicio_fk
    foreign key (organizacion_id,servicio_id)
    references public.servicios(organizacion_id,id) on delete cascade,
  constraint notificaciones_asignacion_fk
    foreign key (asignacion_id)
    references public.servicio_asignaciones(id) on delete set null
);

create index if not exists notificaciones_destinatario_fecha_idx
  on public.notificaciones(organizacion_id,destinatario_integrante_id,creado_en desc);
create index if not exists servicio_asignaciones_respuesta_idx
  on public.servicio_asignaciones(organizacion_id,servicio_id,respuesta);

alter table public.notificaciones enable row level security;
revoke all on public.notificaciones from anon, authenticated;
grant select on public.notificaciones to authenticated;
create policy notificaciones_solo_destinatario
  on public.notificaciones for select to authenticated
  using (
    exists (
      select 1 from public.integrantes i
      where i.id = notificaciones.destinatario_integrante_id
        and i.organizacion_id = notificaciones.organizacion_id
        and i.user_id = (select auth.uid())
    )
  );

do $$
begin
  if exists (select 1 from pg_publication where pubname='supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname='supabase_realtime' and schemaname='public' and tablename='notificaciones'
     ) then
    alter publication supabase_realtime add table public.notificaciones;
  end if;
end;
$$;

create or replace function public.soundteam_notificar_asignacion_insertada()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_nombre text;
  v_user_id uuid;
  v_servicio public.servicios%rowtype;
begin
  select i.nombre,i.user_id into v_nombre,v_user_id
  from public.integrantes i
  where i.id = new.integrante_id
    and i.organizacion_id = new.organizacion_id;

  -- Mantener los campos visibles del servicio sincronizados con las asignaciones normalizadas.
  if new.rol = 'vozPrincipal' then
    update public.servicios
    set voces = jsonb_set(
      jsonb_set(coalesce(voces,'{}'::jsonb),'{principal}',to_jsonb(v_nombre),true),
      '{principal_user_id}',coalesce(to_jsonb(v_user_id::text),'null'::jsonb),true
    )
    where id=new.servicio_id and organizacion_id=new.organizacion_id;
  elsif new.rol = 'coros' then
    update public.servicios
    set voces = jsonb_set(
      coalesce(voces,'{}'::jsonb),'{coros}',
      to_jsonb(case
        when coalesce(voces->>'coros','Sin asignar') in ('','Sin asignar') then v_nombre
        else (voces->>'coros') || ', ' || v_nombre
      end),true
    )
    where id=new.servicio_id and organizacion_id=new.organizacion_id;
  else
    update public.servicios
    set instrumentos=jsonb_set(coalesce(instrumentos,'{}'::jsonb),array[new.rol],to_jsonb(v_nombre),true)
    where id=new.servicio_id and organizacion_id=new.organizacion_id;
  end if;

  -- Una postulación hecha por el propio integrante no debe notificarse a sí mismo.
  if v_user_id is null or v_user_id = new.creado_por then
    return new;
  end if;

  select s.* into v_servicio
  from public.servicios s
  where s.id = new.servicio_id
    and s.organizacion_id = new.organizacion_id;

  insert into public.notificaciones(
    organizacion_id,sede_id,destinatario_integrante_id,servicio_id,asignacion_id,
    tipo,titulo,mensaje,respuesta
  ) values (
    new.organizacion_id,v_servicio.sede_id,new.integrante_id,new.servicio_id,new.id,
    'nueva_asignacion','Nueva programación',
    'Te programaron para ' || coalesce(v_servicio.titulo,'un servicio') ||
      ' (' || coalesce(v_servicio.fecha,'fecha por confirmar') || '). Puesto: ' || new.rol || '.',
    'pendiente'
  );
  return new;
end;
$$;

drop trigger if exists servicio_asignaciones_notificar_insert on public.servicio_asignaciones;
create trigger servicio_asignaciones_notificar_insert
after insert on public.servicio_asignaciones
for each row execute function public.soundteam_notificar_asignacion_insertada();

create or replace function public.soundteam_notificar_cambios_servicio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tipo text;
  v_titulo text;
  v_mensaje text;
begin
  if old.archivado_at is null and new.archivado_at is not null then
    v_tipo := 'servicio_cancelado';
    v_titulo := 'Servicio cancelado';
    v_mensaje := 'Se canceló ' || coalesce(old.titulo,'el servicio') ||
      ' programado para ' || coalesce(old.fecha,'fecha por confirmar') || '.';
  elsif old.fecha is distinct from new.fecha or old.titulo is distinct from new.titulo or old.observaciones is distinct from new.observaciones then
    v_tipo := 'servicio_actualizado';
    v_titulo := 'Servicio actualizado';
    v_mensaje := 'La programación cambió. Nuevo servicio: ' ||
      coalesce(new.titulo,'Servicio') || ' (' || coalesce(new.fecha,'fecha por confirmar') || ').';
  else
    return new;
  end if;

  insert into public.notificaciones(
    organizacion_id,sede_id,destinatario_integrante_id,servicio_id,asignacion_id,
    tipo,titulo,mensaje,respuesta
  )
  select sa.organizacion_id,new.sede_id,sa.integrante_id,new.id,sa.id,
    v_tipo,v_titulo,v_mensaje,'informativa'
  from public.servicio_asignaciones sa
  join public.integrantes i
    on i.organizacion_id=sa.organizacion_id and i.id=sa.integrante_id
  where sa.organizacion_id=new.organizacion_id
    and sa.servicio_id=new.id
    and i.user_id is not null;
  return new;
end;
$$;

drop trigger if exists servicios_notificar_cambios on public.servicios;
create trigger servicios_notificar_cambios
after update of fecha,titulo,observaciones,archivado_at on public.servicios
for each row execute function public.soundteam_notificar_cambios_servicio();

create or replace function public.soundteam_asignar_integrante_servicio_v1(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint,
  p_rol text
) returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_servicio public.servicios%rowtype;
  v_asignacion_id bigint;
  v_objetivo_sede text;
  v_roles jsonb;
  v_cupos integer;
begin
  if p_rol not in ('vozPrincipal','coros','piano','guitarra','bajo','bateria') then
    raise exception 'Rol musical no válido.';
  end if;
  select * into v_servicio from public.servicios s
  where s.id=p_servicio_id for update;
  if not found or v_servicio.organizacion_id is null or v_servicio.archivado_at is not null then
    raise exception 'Servicio no disponible.';
  end if;
  if not public.soundteam_v2_actor_autorizado_servicio(p_servicio_id,p_actor_integrante_id,true) then
    raise exception 'No tienes permiso para programar integrantes en este servicio.';
  end if;
  select i.sede_id,i.roles_musicales into v_objetivo_sede,v_roles
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
   and om.estado='activo'
  where i.organizacion_id=v_servicio.organizacion_id
    and i.id=p_objetivo_integrante_id;
  if not found or v_objetivo_sede is distinct from v_servicio.sede_id then
    raise exception 'El integrante no pertenece a la sede del servicio o no está activo.';
  end if;
  if not exists (
    select 1 from pg_catalog.jsonb_array_elements_text(
      case when pg_catalog.jsonb_typeof(coalesce(v_roles,'[]'::jsonb))='array'
        then v_roles else '[]'::jsonb end
    ) r(rol) where r.rol=p_rol
  ) then
    raise exception 'El integrante no tiene habilitado ese rol musical.';
  end if;
  if exists (
    select 1 from public.servicio_asignaciones sa
    where sa.organizacion_id=v_servicio.organizacion_id
      and sa.servicio_id=p_servicio_id and sa.rol=p_rol
      and (p_rol<>'coros' or sa.integrante_id=p_objetivo_integrante_id)
  ) and p_rol<>'coros' then
    raise exception 'Ese puesto ya está ocupado.';
  end if;
  if p_rol='coros' then
    select count(*) into v_cupos from public.servicio_asignaciones sa
    where sa.organizacion_id=v_servicio.organizacion_id
      and sa.servicio_id=p_servicio_id and sa.rol='coros';
    if v_cupos >= coalesce(v_servicio.cupos_coros,0) then
      raise exception 'No hay más cupos disponibles para coros.';
    end if;
  end if;
  insert into public.servicio_asignaciones(
    organizacion_id,servicio_id,integrante_id,rol,actor_integrante_id,creado_por
  ) values (
    v_servicio.organizacion_id,p_servicio_id,p_objetivo_integrante_id,p_rol,
    p_actor_integrante_id,(select auth.uid())
  ) returning id into v_asignacion_id;
  return v_asignacion_id;
exception when unique_violation then
  raise exception 'El integrante ya está programado para ese puesto.';
end;
$$;

create or replace function public.soundteam_sincronizar_retiro_asignacion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_nombre text;
begin
  select i.nombre into v_nombre
  from public.integrantes i
  where i.organizacion_id=old.organizacion_id and i.id=old.integrante_id;

  if old.rol='vozPrincipal' then
    update public.servicios
    set voces=jsonb_set(
      jsonb_set(coalesce(voces,'{}'::jsonb),'{principal}',to_jsonb('Sin asignar'::text),true),
      '{principal_user_id}', 'null'::jsonb, true
    )
    where organizacion_id=old.organizacion_id and id=old.servicio_id
      and voces->>'principal'=v_nombre;
  elsif old.rol='coros' then
    update public.servicios
    set voces=jsonb_set(coalesce(voces,'{}'::jsonb),'{coros}',
      to_jsonb(coalesce(nullif(array_to_string(array_remove(
        regexp_split_to_array(coalesce(voces->>'coros',''),'\\s*,\\s*'),v_nombre
      ),', '),''),'Sin asignar')),true)
    where organizacion_id=old.organizacion_id and id=old.servicio_id;
  else
    update public.servicios
    set instrumentos=jsonb_set(coalesce(instrumentos,'{}'::jsonb),array[old.rol],
      to_jsonb('Sin asignar'::text),true)
    where organizacion_id=old.organizacion_id and id=old.servicio_id
      and instrumentos->>old.rol=v_nombre;
  end if;
  return old;
end;
$$;

drop trigger if exists servicio_asignaciones_sincronizar_retiro on public.servicio_asignaciones;
create trigger servicio_asignaciones_sincronizar_retiro
after delete on public.servicio_asignaciones
for each row execute function public.soundteam_sincronizar_retiro_asignacion();

create or replace function public.soundteam_responder_notificacion_servicio_v1(
  p_notificacion_id uuid,
  p_actor_integrante_id bigint,
  p_respuesta text
) returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_notificacion public.notificaciones%rowtype;
  v_user_id uuid := (select auth.uid());
begin
  if p_respuesta not in ('aceptado','no_puede_asistir') then
    raise exception 'Respuesta no válida.';
  end if;
  if v_user_id is null then raise exception 'Debes iniciar sesión.'; end if;
  select * into v_notificacion from public.notificaciones n
  where n.id=p_notificacion_id
    and n.destinatario_integrante_id=p_actor_integrante_id
  for update;
  if not found then raise exception 'Notificación no encontrada.'; end if;
  if not exists (
    select 1 from public.integrantes i
    join public.organizacion_miembros om
      on om.organizacion_id=i.organizacion_id and om.integrante_id=i.id
     and om.auth_user_id=v_user_id and om.estado='activo'
    where i.organizacion_id=v_notificacion.organizacion_id
      and i.id=p_actor_integrante_id and i.user_id=v_user_id
  ) then raise exception 'No puedes responder esta notificación.'; end if;
  if v_notificacion.tipo<>'nueva_asignacion' or v_notificacion.asignacion_id is null then
    raise exception 'Esta notificación no requiere confirmación.';
  end if;
  update public.servicio_asignaciones
  set respuesta=p_respuesta,respondido_en=now()
  where id=v_notificacion.asignacion_id
    and organizacion_id=v_notificacion.organizacion_id
    and integrante_id=p_actor_integrante_id;
  if not found then raise exception 'La asignación ya no está disponible.'; end if;
  update public.notificaciones
  set respuesta=p_respuesta,respondida_en=now(),leida_en=coalesce(leida_en,now())
  where id=p_notificacion_id;
  return true;
end;
$$;

create or replace function public.soundteam_listar_notificaciones_v1(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
) returns table(
  id uuid, tipo text, titulo text, mensaje text, respuesta text,
  leida_en timestamptz, creado_en timestamptz, servicio_id bigint,
  asignacion_id bigint, sede_id text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;
  return query
  select n.id,n.tipo,n.titulo,n.mensaje,n.respuesta,n.leida_en,n.creado_en,
    n.servicio_id,n.asignacion_id,n.sede_id
  from public.notificaciones n
  join public.integrantes i
    on i.organizacion_id=n.organizacion_id
   and i.id=n.destinatario_integrante_id
   and i.user_id=(select auth.uid())
  where n.organizacion_id=p_organizacion_id
    and n.destinatario_integrante_id=p_actor_integrante_id
  order by n.creado_en desc
  limit 100;
end;
$$;

create or replace function public.soundteam_marcar_notificaciones_leidas_v1(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
) returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare v_total integer;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;
  update public.notificaciones n
  set leida_en=now()
  where n.organizacion_id=p_organizacion_id
    and n.destinatario_integrante_id=p_actor_integrante_id
    and n.leida_en is null
    and exists (
      select 1 from public.integrantes i
      where i.organizacion_id=n.organizacion_id and i.id=n.destinatario_integrante_id
        and i.user_id=(select auth.uid())
    );
  get diagnostics v_total=row_count;
  return v_total;
end;
$$;

drop function if exists public.soundteam_listar_asignaciones_servicio_v2(bigint,bigint);

create or replace function public.soundteam_listar_asignaciones_servicio_v2(
  p_servicio_id bigint,
  p_integrante_id bigint
) returns table(asignacion_id bigint, integrante_id bigint, nombre text, rol text, respuesta text, respondido_en timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_organizacion_id uuid;
  v_es_gestor boolean;
  v_es_participante boolean;
begin
  select s.organizacion_id into v_organizacion_id
  from public.servicios s where s.id=p_servicio_id;
  if v_organizacion_id is null then raise exception 'Servicio no válido.'; end if;
  v_es_gestor:=public.soundteam_v2_actor_autorizado_servicio(p_servicio_id,p_integrante_id,true);
  if not v_es_gestor and not public.soundteam_v2_actor_autorizado_servicio(p_servicio_id,p_integrante_id,false) then
    raise exception 'El perfil seleccionado no tiene acceso a este servicio.';
  end if;
  select exists (
    select 1 from public.servicio_asignaciones sa
    where sa.organizacion_id=v_organizacion_id and sa.servicio_id=p_servicio_id
      and sa.integrante_id=p_integrante_id
  ) into v_es_participante;
  if not v_es_gestor and not v_es_participante then
    raise exception 'Solo los gestores o participantes pueden consultar las asignaciones.';
  end if;
  return query
  select sa.id,sa.integrante_id,i.nombre,sa.rol,sa.respuesta,sa.respondido_en
  from public.servicio_asignaciones sa
  join public.integrantes i on i.id=sa.integrante_id and i.organizacion_id=sa.organizacion_id
  where sa.organizacion_id=v_organizacion_id and sa.servicio_id=p_servicio_id
  order by case sa.rol when 'vozPrincipal' then 1 when 'coros' then 2
    when 'piano' then 3 when 'guitarra' then 4 when 'bajo' then 5 when 'bateria' then 6 else 99 end,
    i.nombre,sa.integrante_id;
end;
$$;

revoke all on function public.soundteam_listar_asignaciones_servicio_v2(bigint,bigint) from public,anon;
grant execute on function public.soundteam_listar_asignaciones_servicio_v2(bigint,bigint) to authenticated;

revoke all on function public.soundteam_asignar_integrante_servicio_v1(bigint,bigint,bigint,text) from public,anon;
revoke all on function public.soundteam_responder_notificacion_servicio_v1(uuid,bigint,text) from public,anon;
revoke all on function public.soundteam_listar_notificaciones_v1(uuid,bigint) from public,anon;
revoke all on function public.soundteam_marcar_notificaciones_leidas_v1(uuid,bigint) from public,anon;
grant execute on function public.soundteam_asignar_integrante_servicio_v1(bigint,bigint,bigint,text) to authenticated;
grant execute on function public.soundteam_responder_notificacion_servicio_v1(uuid,bigint,text) to authenticated;
grant execute on function public.soundteam_listar_notificaciones_v1(uuid,bigint) to authenticated;
grant execute on function public.soundteam_marcar_notificaciones_leidas_v1(uuid,bigint) to authenticated;
