-- Prevent duplicate song titles across all sites within one organization.
-- Normalization ignores case, accents, and repeated/leading/trailing whitespace.

create or replace function public.soundteam_normalizar_titulo_cancion(p_titulo text)
returns text
language sql
immutable
strict
set search_path = ''
as $function$
  select pg_catalog.translate(
    pg_catalog.regexp_replace(
      pg_catalog.lower(pg_catalog.btrim(p_titulo)),
      '\s+',
      ' ',
      'g'
    ),
    'áàäâãåéèëêíìïîóòöôõúùüûñç',
    'aaaaaaeeeeiiiiooooouuuunc'
  );
$function$;

create unique index if not exists repertorio_org_titulo_normalizado_uidx
on public.repertorio (
  organizacion_id,
  public.soundteam_normalizar_titulo_cancion(titulo)
)
where organizacion_id is not null;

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

  -- Serialize writes per organization so concurrent requests cannot race.
  perform 1 from public.organizaciones o where o.id=p_organizacion_id for update;
  if not found then raise exception 'La organización no existe.'; end if;

  v_titulo_normalizado := public.soundteam_normalizar_titulo_cancion(v_titulo);
  if exists (
    select 1 from public.repertorio r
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
      coalesce(p_tipo_set,'lenta'),coalesce(p_compas,'4/4')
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
      tipo_set=coalesce(p_tipo_set,'lenta'),
      compas=coalesce(p_compas,'4/4')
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

  perform 1 from public.organizaciones o where o.id=p_organizacion_id for update;
  if not found then raise exception 'La organización no existe.'; end if;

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
             partition by public.soundteam_normalizar_titulo_cancion(raw.item->>'titulo')
             order by raw.ordinality
           ) as duplicate_rank
    from pg_catalog.jsonb_array_elements(p_canciones) with ordinality as raw(item,ordinality)
  ) e
  where e.duplicate_rank=1
    and not exists (
      select 1 from public.repertorio r
      where r.organizacion_id=p_organizacion_id
        and public.soundteam_normalizar_titulo_cancion(r.titulo)
          = public.soundteam_normalizar_titulo_cancion(e.item->>'titulo')
    )
  on conflict do nothing;

  get diagnostics v_insertadas=row_count;
  return v_insertadas;
end;
$function$;
