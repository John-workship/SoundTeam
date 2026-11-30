-- SoundTeam SaaS: setlist and block-order RPC v2 with explicit actor profile
-- DRAFT ONLY. Depends on tenant foundation and normalized service assignments.
-- The selected actor must be the exact profile linked to auth.uid().
-- Assigned musicians may edit only service observations/setlist/order; they cannot
-- change event title, chorus capacity, assignments, tenant, or service metadata.
-- Intentionally ends in ROLLBACK. Never apply to production as-is.

begin;

create or replace function public.soundteam_v2_puede_editar_contenido_servicio(
  p_servicio_id bigint,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_actor_integrante_id, true
  ) then
    return true;
  end if;

  if not public.soundteam_v2_actor_autorizado_servicio(
    p_servicio_id, p_actor_integrante_id, false
  ) then
    return false;
  end if;

  -- Musical permissions come from an effective assignment on THIS service,
  -- never from roles_musicales/catalog membership alone. Choirs are excluded.
  return exists (
    select 1
    from public.servicio_asignaciones sa
    where sa.servicio_id = p_servicio_id
      and sa.integrante_id = p_actor_integrante_id
      and sa.rol in ('vozPrincipal', 'piano', 'guitarra', 'bajo', 'bateria')
  );
end;
$function$;

revoke all on function public.soundteam_v2_puede_editar_contenido_servicio(bigint, bigint)
  from public, anon, authenticated;

-- Update only the two fields that a musician is allowed to change.
-- Administrators/leaders use the same safe path; title/cupos remain a separate
-- manager-only operation and are intentionally not accepted by this signature.
create or replace function public.soundteam_actualizar_setlist_servicio_v2(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_observaciones text,
  p_setlist jsonb
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actualizado integer;
begin
  if p_setlist is null or pg_catalog.jsonb_typeof(p_setlist) <> 'array' then
    raise exception 'El setlist debe ser una lista JSON válida.';
  end if;

  if pg_catalog.jsonb_array_length(p_setlist) > 100 then
    raise exception 'El setlist supera el máximo permitido de 100 canciones.';
  end if;

  if exists (
    select 1
    from pg_catalog.jsonb_array_elements(p_setlist) as e(elemento)
    where pg_catalog.jsonb_typeof(e.elemento) <> 'object'
      or nullif(pg_catalog.btrim(e.elemento ->> 'titulo'), '') is null
  ) then
    raise exception 'Cada canción del setlist debe ser un objeto con título.';
  end if;

  -- Lock the resource before authorization and mutation.
  perform 1
  from public.servicios s
  where s.id = p_servicio_id
  for update;

  if not found then
    raise exception 'El servicio no existe.';
  end if;

  if not public.soundteam_v2_puede_editar_contenido_servicio(
    p_servicio_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no tiene asignación ni permiso para editar este setlist.';
  end if;

  update public.servicios
  set observaciones = p_observaciones,
      setlist = p_setlist
  where id = p_servicio_id;

  get diagnostics v_actualizado = row_count;
  if v_actualizado <> 1 then
    raise exception 'No se pudo actualizar el setlist del servicio.';
  end if;

  return true;
end;
$function$;

-- Block order is a closed enum, not arbitrary client-provided text or JSON.
create or replace function public.soundteam_actualizar_orden_bloques_servicio_v2(
  p_servicio_id bigint,
  p_actor_integrante_id bigint,
  p_orden text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actualizado integer;
begin
  if p_orden is null or p_orden not in ('lenta-rapida', 'rapida-lenta') then
    raise exception 'El orden de bloques no es válido.';
  end if;

  perform 1
  from public.servicios s
  where s.id = p_servicio_id
  for update;

  if not found then
    raise exception 'El servicio no existe.';
  end if;

  if not public.soundteam_v2_puede_editar_contenido_servicio(
    p_servicio_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no tiene asignación ni permiso para cambiar el orden.';
  end if;

  update public.servicios
  set orden_bloques_setlist = p_orden
  where id = p_servicio_id;

  get diagnostics v_actualizado = row_count;
  if v_actualizado <> 1 then
    raise exception 'No se pudo actualizar el orden de bloques.';
  end if;

  return true;
end;
$function$;

revoke all on function public.soundteam_actualizar_setlist_servicio_v2(bigint, bigint, text, jsonb)
  from public, anon;
revoke all on function public.soundteam_actualizar_orden_bloques_servicio_v2(bigint, bigint, text)
  from public, anon;

grant execute on function public.soundteam_actualizar_setlist_servicio_v2(bigint, bigint, text, jsonb)
  to authenticated;
grant execute on function public.soundteam_actualizar_orden_bloques_servicio_v2(bigint, bigint, text)
  to authenticated;

-- Regression assertions for the static draft review:
-- * no client-supplied organization/sede/role is accepted;
-- * no direct grants to service tables are introduced;
-- * internal helpers are not executable by API roles;
-- * the service assignment, not the member's musical catalog, authorizes edits.

rollback;
