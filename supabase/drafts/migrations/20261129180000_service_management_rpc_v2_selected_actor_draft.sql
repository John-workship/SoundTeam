-- SoundTeam SaaS: service creation and manager metadata RPC v2.
-- DRAFT ONLY. Depends on tenant foundation, sedes catalog and selected-profile contract.
-- Existing servicios.sede_id remains text and maps to sedes.clave during transition.
-- Multiple services on the same date and sede are intentionally allowed.
-- Intentionally ends in ROLLBACK.

begin;

create or replace function public.soundteam_v2_actor_gestiona_sede(
  p_organizacion_id uuid,
  p_sede_clave text,
  p_actor_integrante_id bigint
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
      from public.organizaciones o
      join public.sedes sd
        on sd.organizacion_id = o.id
       and sd.clave = p_sede_clave
       and sd.activa = true
      join public.integrantes actor
        on actor.id = p_actor_integrante_id
       and actor.organizacion_id = o.id
       and actor.user_id = (select auth.uid())
       and actor.sede_id = p_sede_clave
      join public.organizacion_miembros om
        on om.organizacion_id = o.id
       and om.integrante_id = actor.id
       and om.auth_user_id = (select auth.uid())
       and om.estado = 'activo'
      where o.id = p_organizacion_id
        and o.estado = 'activa'
        and (
          om.rol in ('propietario','admin')
          or (om.rol = 'lider' and actor.sede_id = p_sede_clave)
        )
    );
$function$;

revoke all on function public.soundteam_v2_actor_gestiona_sede(uuid, text, bigint)
  from public, anon, authenticated;

create or replace function public.soundteam_crear_servicio_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_sede_clave text,
  p_fecha text,
  p_titulo text,
  p_observaciones text,
  p_setlist jsonb,
  p_cupos_coros integer,
  p_orden_bloques text
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_id bigint;
  v_titulo text := btrim(coalesce(p_titulo, ''));
  v_setlist jsonb := coalesce(p_setlist, '[]'::jsonb);
begin
  if v_titulo = '' or length(v_titulo) > 120 then
    raise exception 'El nombre del servicio debe tener entre 1 y 120 caracteres.';
  end if;
  if p_fecha is null or p_fecha !~ '^\d{4}-\d{2}-\d{2}$'
     or to_char(to_date(p_fecha, 'YYYY-MM-DD'), 'YYYY-MM-DD') <> p_fecha then
    raise exception 'La fecha del servicio no es válida.';
  end if;
  if p_cupos_coros is null or p_cupos_coros < 1 or p_cupos_coros > 100 then
    raise exception 'Los cupos de coros deben estar entre 1 y 100.';
  end if;
  if p_orden_bloques is null
     or p_orden_bloques not in ('lenta-rapida','rapida-lenta') then
    raise exception 'El orden de bloques no es válido.';
  end if;
  if pg_catalog.jsonb_typeof(v_setlist) is distinct from 'array'
     or pg_catalog.jsonb_array_length(v_setlist) > 100 then
    raise exception 'El setlist debe ser una lista de hasta 100 canciones.';
  end if;
  if exists (
    select 1
    from pg_catalog.jsonb_array_elements(v_setlist) as e(elemento)
    where pg_catalog.jsonb_typeof(e.elemento) <> 'object'
       or nullif(pg_catalog.btrim(e.elemento ->> 'titulo'), '') is null
  ) then
    raise exception 'Cada canción debe contener un título.';
  end if;

  if not public.soundteam_v2_actor_gestiona_sede(
    p_organizacion_id, p_sede_clave, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no puede crear servicios en esta sede.';
  end if;

  insert into public.servicios (
    organizacion_id, sede_id, fecha, titulo, observaciones, setlist,
    voces, instrumentos, cupos_coros, orden_bloques_setlist
  ) values (
    p_organizacion_id, p_sede_clave, p_fecha, v_titulo,
    coalesce(nullif(btrim(p_observaciones), ''), 'Sin observaciones'),
    v_setlist,
    '{"principal":"Sin asignar","coros":"Sin asignar"}'::jsonb,
    '{"piano":"Sin asignar","guitarra":"Sin asignar","bajo":"Sin asignar","bateria":"Sin asignar"}'::jsonb,
    p_cupos_coros, p_orden_bloques
  )
  returning id into v_id;

  return v_id;
end;
$function$;

create or replace function public.soundteam_actualizar_datos_servicio_v2(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_titulo text,
  p_cupos_coros integer
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_rows integer;
  v_titulo text := btrim(coalesce(p_titulo, ''));
begin
  if v_titulo = '' or length(v_titulo) > 120 then
    raise exception 'El nombre del servicio debe tener entre 1 y 120 caracteres.';
  end if;
  if p_cupos_coros is null or p_cupos_coros < 1 or p_cupos_coros > 100 then
    raise exception 'Los cupos de coros deben estar entre 1 y 100.';
  end if;

  select * into v_servicio
  from public.servicios s
  where s.id = p_servicio_id
  for update;
  if not found or v_servicio.organizacion_id is null then
    raise exception 'Servicio no válido.';
  end if;

  if not public.soundteam_v2_actor_gestiona_sede(
    v_servicio.organizacion_id, v_servicio.sede_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no puede modificar este servicio.';
  end if;

  update public.servicios
  set titulo = v_titulo,
      cupos_coros = p_cupos_coros
  where id = p_servicio_id
    and organizacion_id = v_servicio.organizacion_id
    and sede_id = v_servicio.sede_id;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No se pudo actualizar el servicio.';
  end if;
  return true;
end;
$function$;

revoke all on function public.soundteam_crear_servicio_v2(uuid, bigint, text, text, text, text, jsonb, integer, text)
  from public, anon;
revoke all on function public.soundteam_actualizar_datos_servicio_v2(bigint, bigint, text, integer)
  from public, anon;

grant execute on function public.soundteam_crear_servicio_v2(uuid, bigint, text, text, text, text, jsonb, integer, text)
  to authenticated;
grant execute on function public.soundteam_actualizar_datos_servicio_v2(bigint, bigint, text, integer)
  to authenticated;

-- Required tests:
-- * owner/admin can create/update in any active sede of the organization.
-- * leader can create/update only in their own sede; member cannot.
-- * actor from another tenant, inactive org/sede and mismatched actor profile fail.
-- * same date+sede can have multiple distinct service rows.
-- * malformed date, title, setlist, cupos or order fail without partial writes.
-- * title/cupos update cannot modify organization, sede, date, setlist or assignments.
-- * verify BEFORE triggers and legacy temporary-password protection in disposable DB.
-- * replace direct INSERT/UPDATE grants and old RLS only in the reviewed policy cutover.

rollback;
