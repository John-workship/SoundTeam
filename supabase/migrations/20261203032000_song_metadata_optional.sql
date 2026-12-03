-- Keep optional song metadata genuinely optional.
alter table public.repertorio
  alter column compas drop not null,
  alter column compas drop default;

-- These 24 songs were imported with 4/4 only because the old schema required it.
update public.repertorio
set compas = null
where organizacion_id = '5188112d-ec7e-440b-a422-25db2bef388c'::uuid
  and sede_id = 'general'
  and titulo in (
    'Todo lo que Respire',
    'Grandes y Maravillosas Son Tus Obras',
    'Si Tuviera Fe',
    'Vamos a Adorar al Rey',
    'Celebra Victorioso',
    'Cristo Vive',
    'Así como David Danzaba',
    'Gózate Delante del Señor',
    'Remolineando',
    'El Poderoso de Israel',
    'Santo por Siempre',
    'Agnus Dei',
    'Santo es el que Vive',
    'Su Gloria Llena el Universo',
    'Jesús',
    'Canta al Señor Toda la Creación',
    'El León de Judá',
    'Vamos a Romper las Cadenas',
    'La Fortaleza de Mi Vida',
    'Delante de Tu Presencia',
    'Como el Ciervo',
    'Estoy Aquí, Desesperado por Ti',
    'Yo Navegaré',
    'Merecedor de Alabanza'
  );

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
set search_path to ''
as $function$
declare
  v_sede text;
  v_es_gestor boolean;
  v_puede_agregar boolean;
  v_id bigint;
  v_titulo text := pg_catalog.btrim(coalesce(p_titulo,''));
  v_titulo_normalizado text;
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
  else
    if not coalesce(v_es_gestor,false) then
      raise exception 'La edición del repertorio está reservada a administradores y líderes.';
    end if;
  end if;

  -- Serialize song writes per organization, regardless of sede.
  perform 1
  from public.organizaciones o
  where o.id=p_organizacion_id
  for update;
  if not found then raise exception 'La organización no existe.'; end if;

  v_titulo_normalizado := public.soundteam_normalizar_titulo_cancion(v_titulo);
  if exists (
    select 1
    from public.repertorio r
    where r.organizacion_id=p_organizacion_id
      and public.soundteam_normalizar_titulo_cancion(r.titulo)=v_titulo_normalizado
      and (p_repertorio_id is null or r.id<>p_repertorio_id)
  ) then
    raise exception 'Ya existe una canción con ese título en esta organización, aunque esté registrada en otra sede. Revisa el repertorio antes de crearla.';
  end if;

  if p_repertorio_id is null then
    insert into public.repertorio(
      organizacion_id,sede_id,titulo,artista,tono,bpm,etiquetas,letra,tipo_set,compas
    ) values (
      p_organizacion_id,v_sede,v_titulo,
      nullif(pg_catalog.btrim(coalesce(p_artista,'')),''),
      nullif(pg_catalog.btrim(coalesce(p_tono,'')),''),
      nullif(pg_catalog.btrim(coalesce(p_bpm,'')),''),
      coalesce(p_etiquetas,'{}'::text[]),coalesce(p_letra,''),
      nullif(pg_catalog.btrim(coalesce(p_tipo_set,'')),''),
      nullif(pg_catalog.btrim(coalesce(p_compas,'')),'')
    ) returning id into v_id;
    return v_id;
  end if;

  update public.repertorio r
  set titulo=v_titulo,
      artista=nullif(pg_catalog.btrim(coalesce(p_artista,'')),''),
      tono=nullif(pg_catalog.btrim(coalesce(p_tono,'')),''),
      bpm=nullif(pg_catalog.btrim(coalesce(p_bpm,'')),''),
      etiquetas=coalesce(p_etiquetas,'{}'::text[]),
      letra=coalesce(p_letra,''),
      tipo_set=nullif(pg_catalog.btrim(coalesce(p_tipo_set,'')),''),
      compas=nullif(pg_catalog.btrim(coalesce(p_compas,'')),'')
  where r.id=p_repertorio_id
    and r.organizacion_id=p_organizacion_id
    and r.sede_id=v_sede
  returning r.id into v_id;

  if v_id is null then raise exception 'La canción no existe en tu organización y sede.'; end if;
  return v_id;
exception
  when unique_violation then
    raise exception 'Ya existe una canción con ese título en esta organización, aunque esté registrada en otra sede. Revisa el repertorio antes de crearla.';
end;
$function$;
