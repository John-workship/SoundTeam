-- SoundTeam SaaS: tenant-safe repertoire and team mutations using selected actor.
-- DRAFT ONLY. Depends on tenant foundation, selected-profile validation,
-- assignment normalization, and soundteam_v2_actor_gestiona_sede.
-- No hard deletion of team profiles: historical references must be preserved.
-- Intentionally ends in ROLLBACK.

begin;

create or replace function public.soundteam_guardar_cancion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_repertorio_id bigint,
  p_titulo text,
  p_artista text,
  p_tono text,
  p_bpm text,
  p_etiquetas text[],
  p_letra text,
  p_tipo_set text,
  p_compas text
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_es_gestor boolean;
  v_puede_agregar boolean;
  v_id bigint;
  v_titulo text := pg_catalog.btrim(coalesce(p_titulo,''));
begin
  if v_titulo = '' or pg_catalog.char_length(v_titulo) > 180 then
    raise exception 'El título debe tener entre 1 y 180 caracteres.';
  end if;
  if coalesce(pg_catalog.cardinality(p_etiquetas),0) > 30 then
    raise exception 'Una canción no puede tener más de 30 etiquetas.';
  end if;
  if p_compas is not null and p_compas not in ('2/4','3/4','4/4','6/8','12/8') then
    raise exception 'El compás no es válido.';
  end if;
  if p_tipo_set is not null and p_tipo_set not in ('lenta','rapida','adoracion','alabanza') then
    raise exception 'El tipo de set no es válido.';
  end if;

  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id,
         (om.rol in ('propietario','admin','lider'))
    into v_sede,v_es_gestor
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id
    and i.id=p_actor_integrante_id;

  if not found then raise exception 'Perfil activo no encontrado.'; end if;

  if p_repertorio_id is null then
    select v_es_gestor or exists (
      select 1
      from public.servicio_asignaciones sa
      join public.servicios s
        on s.id=sa.servicio_id and s.organizacion_id=sa.organizacion_id
      where sa.organizacion_id=p_organizacion_id
        and sa.integrante_id=p_actor_integrante_id
        and s.sede_id=v_sede
    ) into v_puede_agregar;
    if not coalesce(v_puede_agregar,false) then
      raise exception 'Solo gestores o músicos con asignación vigente pueden agregar canciones.';
    end if;

    insert into public.repertorio(
      organizacion_id,sede_id,titulo,artista,tono,bpm,etiquetas,letra,tipo_set,compas
    ) values (
      p_organizacion_id,v_sede,v_titulo,
      nullif(pg_catalog.btrim(coalesce(p_artista,'')),''),
      nullif(pg_catalog.btrim(coalesce(p_tono,'')),''),
      nullif(pg_catalog.btrim(coalesce(p_bpm,'')),''),
      coalesce(p_etiquetas,'{}'::text[]),coalesce(p_letra,''),
      coalesce(p_tipo_set,'lenta'),coalesce(p_compas,'4/4')
    ) returning id into v_id;
    return v_id;
  end if;

  if not coalesce(v_es_gestor,false) then
    raise exception 'La edición del repertorio está reservada a administradores y líderes.';
  end if;

  update public.repertorio r
  set titulo=v_titulo,
      artista=nullif(pg_catalog.btrim(coalesce(p_artista,'')),''),
      tono=nullif(pg_catalog.btrim(coalesce(p_tono,'')),''),
      bpm=nullif(pg_catalog.btrim(coalesce(p_bpm,'')),''),
      etiquetas=coalesce(p_etiquetas,'{}'::text[]),
      letra=coalesce(p_letra,''),
      tipo_set=coalesce(p_tipo_set,'lenta'),
      compas=coalesce(p_compas,'4/4')
  where r.id=p_repertorio_id
    and r.organizacion_id=p_organizacion_id
    and r.sede_id=v_sede
  returning r.id into v_id;

  if v_id is null then raise exception 'La canción no existe en tu organización y sede.'; end if;
  return v_id;
end;
$function$;

create or replace function public.soundteam_importar_repertorio_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_canciones jsonb
)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_insertadas integer;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id)
     or not public.soundteam_v2_actor_gestiona_sede(p_organizacion_id,
       (select i.sede_id from public.integrantes i
        where i.id=p_actor_integrante_id and i.organizacion_id=p_organizacion_id),
       p_actor_integrante_id) then
    raise exception 'Solo administradores o líderes autorizados pueden importar repertorio.';
  end if;

  if pg_catalog.jsonb_typeof(p_canciones) is distinct from 'array' then
    raise exception 'El lote debe ser una lista de hasta 100 canciones.';
  end if;
  if pg_catalog.jsonb_array_length(p_canciones) > 100 then
    raise exception 'El lote debe ser una lista de hasta 100 canciones.';
  end if;
  if exists (
    select 1 from pg_catalog.jsonb_array_elements(p_canciones) e(item)
    where pg_catalog.jsonb_typeof(e.item) <> 'object'
       or nullif(pg_catalog.btrim(e.item->>'titulo'),'') is null
       or pg_catalog.char_length(e.item->>'titulo') > 180
  ) then
    raise exception 'Cada canción del lote debe tener un título válido.';
  end if;

  -- Serialize imports within the organization so concurrent batches cannot duplicate titles.
  perform 1 from public.organizaciones o where o.id=p_organizacion_id for update;
  select i.sede_id into v_sede
  from public.integrantes i
  where i.id=p_actor_integrante_id and i.organizacion_id=p_organizacion_id;

  insert into public.repertorio(
    organizacion_id,sede_id,titulo,artista,tono,bpm,etiquetas,letra,tipo_set,compas
  )
  select p_organizacion_id,v_sede,
         e.titulo,
         nullif(pg_catalog.btrim(e.item->>'artista'),''),
         nullif(pg_catalog.btrim(e.item->>'tono'),''),
         nullif(pg_catalog.btrim(e.item->>'bpm'),''),
         case when pg_catalog.jsonb_typeof(e.item->'etiquetas')='array'
           then array(select pg_catalog.jsonb_array_elements_text(e.item->'etiquetas'))
           else '{}'::text[] end,
         coalesce(e.item->>'letra',''),
         coalesce(nullif(e.item->>'tipo_set',''),'lenta'),
         coalesce(nullif(e.item->>'compas',''),'4/4')
  from (
    select raw.item,
           pg_catalog.btrim(raw.item->>'titulo') as titulo,
           pg_catalog.row_number() over (
             partition by pg_catalog.regexp_replace(
               pg_catalog.lower(pg_catalog.btrim(raw.item->>'titulo')),'\s+',' ','g'
             ) order by raw.ordinality
           ) as duplicate_rank
    from pg_catalog.jsonb_array_elements(p_canciones) with ordinality as raw(item,ordinality)
  ) e
  where e.duplicate_rank=1
    and not exists (
    select 1 from public.repertorio r
    where r.organizacion_id=p_organizacion_id
      and r.sede_id=v_sede
      and pg_catalog.regexp_replace(pg_catalog.lower(pg_catalog.btrim(r.titulo)),'\s+',' ','g')
        = pg_catalog.regexp_replace(pg_catalog.lower(pg_catalog.btrim(e.item->>'titulo')),'\s+',' ','g')
  )
  on conflict do nothing;

  get diagnostics v_insertadas=row_count;
  return v_insertadas;
end;
$function$;

create or replace function public.soundteam_eliminar_cancion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_repertorio_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_eliminadas integer;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;
  select i.sede_id into v_sede
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
   and om.rol in ('propietario','admin','lider')
  where i.organizacion_id=p_organizacion_id and i.id=p_actor_integrante_id;
  if not found then raise exception 'Solo administradores y líderes pueden eliminar canciones.'; end if;

  delete from public.repertorio r
  where r.id=p_repertorio_id and r.organizacion_id=p_organizacion_id and r.sede_id=v_sede;
  get diagnostics v_eliminadas=row_count;
  if v_eliminadas<>1 then raise exception 'La canción no existe en tu organización y sede.'; end if;
  return true;
end;
$function$;

create or replace function public.soundteam_guardar_integrante_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_nombre text,
  p_email text,
  p_roles_musicales jsonb
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_rol_actor text;
  v_rol_objetivo text;
  v_user_objetivo uuid;
  v_email_objetivo text;
  v_nombre text := pg_catalog.btrim(coalesce(p_nombre,''));
  v_email text := pg_catalog.lower(pg_catalog.btrim(coalesce(p_email,'')));
  v_id bigint;
begin
  if v_nombre='' or pg_catalog.char_length(v_nombre)>120 then
    raise exception 'El nombre debe tener entre 1 y 120 caracteres.';
  end if;
  if v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'Ingresa un correo válido.';
  end if;
  if pg_catalog.jsonb_typeof(coalesce(p_roles_musicales,'[]'::jsonb)) is distinct from 'array' then
    raise exception 'Los roles musicales no son válidos.';
  end if;
  if pg_catalog.jsonb_array_length(coalesce(p_roles_musicales,'[]'::jsonb))>6 then
    raise exception 'Los roles musicales no son válidos.';
  end if;
  if exists (
       select 1 from pg_catalog.jsonb_array_elements_text(coalesce(p_roles_musicales,'[]'::jsonb)) r(rol)
       where r.rol not in ('vozPrincipal','coros','piano','guitarra','bajo','bateria')
     )
     or (select count(*) from pg_catalog.jsonb_array_elements_text(coalesce(p_roles_musicales,'[]'::jsonb)))
        <> (select count(distinct rol) from pg_catalog.jsonb_array_elements_text(coalesce(p_roles_musicales,'[]'::jsonb)) r(rol)) then
    raise exception 'Los roles musicales no son válidos.';
  end if;

  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_sede,v_rol_actor
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id and i.id=p_actor_integrante_id;

  if not found or v_rol_actor not in ('propietario','admin','admin_sede','lider') then
    raise exception 'No tienes permisos para gestionar el equipo.';
  end if;

  if p_integrante_id is null then
    insert into public.integrantes(
      organizacion_id,nombre,email,sede_id,rol_acceso,roles_musicales,user_id,pin
    ) values (
      p_organizacion_id,v_nombre,v_email,v_sede,'miembro',
      coalesce(p_roles_musicales,'[]'::jsonb),null,null
    ) returning id into v_id;
    return v_id;
  end if;

  select i.user_id,i.email,om.rol into v_user_objetivo,v_email_objetivo,v_rol_objetivo
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id and i.id=p_integrante_id
    and (v_rol_actor in ('propietario','admin') or i.sede_id=v_sede)
  for update of i;

  if not found then raise exception 'El integrante no existe en tu organización o sede.'; end if;
  if v_rol_actor in ('lider','admin_sede') and coalesce(v_rol_objetivo,'miembro')<>'miembro' then
    raise exception 'Un líder solo puede editar integrantes de su sede, no administradores ni otros líderes.';
  end if;
  if v_user_objetivo is not null and v_email<>pg_catalog.lower(coalesce(v_email_objetivo,'')) then
    raise exception 'El correo de un perfil vinculado no se puede cambiar desde esta operación.';
  end if;

  update public.integrantes
  set nombre=v_nombre,email=v_email,roles_musicales=coalesce(p_roles_musicales,'[]'::jsonb)
  where id=p_integrante_id and organizacion_id=p_organizacion_id
  returning id into v_id;
  return v_id;
end;
$function$;

revoke all on function public.soundteam_guardar_cancion_v2(uuid,bigint,bigint,text,text,text,text,text[],text,text,text) from public,anon;
revoke all on function public.soundteam_importar_repertorio_v2(uuid,bigint,jsonb) from public,anon;
revoke all on function public.soundteam_eliminar_cancion_v2(uuid,bigint,bigint) from public,anon;
revoke all on function public.soundteam_guardar_integrante_v2(uuid,bigint,bigint,text,text,jsonb) from public,anon;
grant execute on function public.soundteam_guardar_cancion_v2(uuid,bigint,bigint,text,text,text,text,text[],text,text,text) to authenticated;
grant execute on function public.soundteam_importar_repertorio_v2(uuid,bigint,jsonb) to authenticated;
grant execute on function public.soundteam_eliminar_cancion_v2(uuid,bigint,bigint) to authenticated;
grant execute on function public.soundteam_guardar_integrante_v2(uuid,bigint,bigint,text,text,jsonb) to authenticated;

-- Tests cover manager/member/leader scopes, assigned musician insert, tenant isolation,
-- deduplicated atomic import, profile creation without Auth linkage, and protected edits.
rollback;
