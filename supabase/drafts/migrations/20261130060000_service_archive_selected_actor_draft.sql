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

rollback;
