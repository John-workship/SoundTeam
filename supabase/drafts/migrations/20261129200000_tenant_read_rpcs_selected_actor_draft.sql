-- SoundTeam SaaS: tenant-scoped read RPCs using the explicitly selected profile.
-- DRAFT ONLY. Requires tenant foundation + selected-profile discovery.
-- No RLS cutover and no direct table grants are changed here.
begin;

create or replace function public.soundteam_listar_servicios_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
)
returns table (
  id bigint,
  fecha text,
  titulo text,
  observaciones text,
  setlist jsonb,
  paleta_seleccionada jsonb,
  voces jsonb,
  instrumentos jsonb,
  created_at timestamptz,
  sede text,
  sede_id text,
  cupos_coros integer,
  orden_bloques_setlist text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_rol text;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id, p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id, om.rol
    into v_sede, v_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.auth_user_id = (select auth.uid())
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id;

  return query
  select s.id, s.fecha, s.titulo, s.observaciones, s.setlist,
         s.paleta_seleccionada, s.voces, s.instrumentos, s.created_at,
         s.sede, s.sede_id, s.cupos_coros, s.orden_bloques_setlist
  from public.servicios s
  where s.organizacion_id = p_organizacion_id
    and (
      v_rol in ('propietario','admin')
      or s.sede_id = v_sede
    )
  order by s.fecha, s.id;
end;
$function$;

create or replace function public.soundteam_listar_repertorio_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
)
returns table (
  id bigint,
  titulo text,
  artista text,
  tono text,
  bpm text,
  etiquetas text[],
  letra text,
  sede_id text,
  created_at timestamptz,
  tipo_set text,
  compas text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_rol text;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id, p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id,om.rol into v_sede,v_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.auth_user_id=(select auth.uid())
   and om.estado='activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id;

  return query
  select r.id, r.titulo, r.artista, r.tono, r.bpm, r.etiquetas,
         r.letra, r.sede_id, r.created_at, r.tipo_set, r.compas
  from public.repertorio r
  where r.organizacion_id = p_organizacion_id
    and (v_rol in ('propietario','admin') or r.sede_id = v_sede)
  order by r.titulo, r.id;
end;
$function$;

revoke all on function public.soundteam_listar_servicios_v2(uuid,bigint) from public, anon;
revoke all on function public.soundteam_listar_repertorio_v2(uuid,bigint) from public, anon;
grant execute on function public.soundteam_listar_servicios_v2(uuid,bigint) to authenticated;
grant execute on function public.soundteam_listar_repertorio_v2(uuid,bigint) to authenticated;

-- Runtime checks cover owner cross-site visibility, leader/member site scope,
-- tenant isolation, and rejection of an actor profile not owned by auth.uid().
rollback;
