-- SoundTeam SaaS: logical service archive, preserving setlist, assignments and chat.
-- DRAFT ONLY. Archived services disappear from active lists; no physical delete occurs.
begin;

alter table public.servicios
  add column if not exists archivado_at timestamptz;

create index if not exists servicios_org_activos_fecha_idx
  on public.servicios (organizacion_id, sede_id, fecha, id)
  where archivado_at is null;

create or replace function public.soundteam_archivar_servicio_v2(
  p_servicio_id bigint,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_rows integer;
begin
  select * into v_servicio
  from public.servicios s
  where s.id = p_servicio_id
  for update;

  if not found or v_servicio.organizacion_id is null then
    raise exception 'El servicio no existe o no pertenece a una organización activa.';
  end if;

  if v_servicio.archivado_at is not null then
    raise exception 'Este servicio ya está archivado.';
  end if;

  if not public.soundteam_v2_actor_gestiona_sede(
    v_servicio.organizacion_id, v_servicio.sede_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no puede archivar este servicio.';
  end if;

  update public.servicios
  set archivado_at = now()
  where id = p_servicio_id
    and organizacion_id = v_servicio.organizacion_id
    and archivado_at is null;

  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No se pudo archivar el servicio.';
  end if;

  return true;
end;
$function$;

revoke all on function public.soundteam_archivar_servicio_v2(bigint,bigint)
  from public, anon;
grant execute on function public.soundteam_archivar_servicio_v2(bigint,bigint)
  to authenticated;



-- Archived services become read-only/inaccessible through every service RPC.
create or replace function public.soundteam_v2_actor_autorizado_servicio(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_requiere_gestion boolean default false
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select auth.uid()) is not null
    and (select public.soundteam_acceso_habilitado())
    and exists (
      select 1
      from public.servicios s
      join public.organizaciones o on o.id = s.organizacion_id
      join public.integrantes i
        on i.id = p_actor_integrante_id
       and i.organizacion_id = s.organizacion_id
       and i.user_id = (select auth.uid())
      join public.organizacion_miembros om
        on om.organizacion_id = s.organizacion_id
       and om.integrante_id = i.id
       and om.auth_user_id = (select auth.uid())
       and om.estado = 'activo'
      where s.id = p_servicio_id
        and s.organizacion_id is not null
        and s.archivado_at is null
        and o.estado = 'activa'
        and (
          (
            coalesce(p_requiere_gestion, false)
            and (
              om.rol in ('propietario', 'admin')
              or (om.rol in ('admin_sede','lider') and i.sede_id = s.sede_id)
            )
          )
          or
          (
            not coalesce(p_requiere_gestion, false)
            and i.sede_id = s.sede_id
          )
        )
    );
$function$;

revoke all on function public.soundteam_v2_actor_autorizado_servicio(bigint,bigint,boolean)
  from public, anon, authenticated;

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
    and s.archivado_at is null
    and (
      v_rol in ('propietario','admin')
      or s.sede_id = v_sede
    )
  order by s.fecha, s.id;
end;
$function$;

revoke all on function public.soundteam_listar_servicios_v2(uuid,bigint) from public, anon;
grant execute on function public.soundteam_listar_servicios_v2(uuid,bigint) to authenticated;

rollback;
