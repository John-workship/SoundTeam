-- SoundTeam SaaS: explicit site administrator membership role.
-- DRAFT ONLY. Requires tenant foundation and selected-profile RPC chain.
-- A site administrator is not an organization administrator.
-- Intentionally ends in ROLLBACK.

begin;

alter table public.organizacion_miembros
  drop constraint if exists organizacion_miembros_rol_check;
alter table public.organizacion_miembros
  add constraint organizacion_miembros_rol_check
  check (rol in ('propietario','admin','admin_sede','lider','miembro'));

create or replace function public.soundteam_asignar_rol_membresia_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint,
  p_nuevo_rol text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rol_actor text;
  v_rol_objetivo text;
  v_sede_objetivo text;
  v_estado_objetivo text;
  v_rows integer;
begin
  if p_nuevo_rol not in ('miembro','lider','admin_sede','admin') then
    raise exception 'El rol solicitado no está permitido.';
  end if;
  if p_objetivo_integrante_id=p_actor_integrante_id then
    raise exception 'No puedes cambiar el rol del perfil con el que estás administrando.';
  end if;
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil administrador seleccionado no está autorizado.';
  end if;

  select om.rol into v_rol_actor
  from public.organizacion_miembros om
  where om.organizacion_id=p_organizacion_id
    and om.integrante_id=p_actor_integrante_id
    and om.auth_user_id=(select auth.uid())
    and om.estado='activo';

  if v_rol_actor not in ('propietario','admin') then
    raise exception 'Solo el propietario o administrador de la organización puede asignar roles.';
  end if;
  if p_nuevo_rol='admin' and v_rol_actor<>'propietario' then
    raise exception 'Solo el propietario puede nombrar a otro administrador de organización.';
  end if;

  select om.rol,om.estado,i.sede_id
    into v_rol_objetivo,v_estado_objetivo,v_sede_objetivo
  from public.organizacion_miembros om
  join public.integrantes i
    on i.id=om.integrante_id and i.organizacion_id=om.organizacion_id
  where om.organizacion_id=p_organizacion_id
    and om.integrante_id=p_objetivo_integrante_id
  for update of om,i;

  if not found or v_estado_objetivo<>'activo' then
    raise exception 'El perfil objetivo no tiene una membresía activa en esta organización.';
  end if;
  if v_rol_objetivo='propietario' then
    raise exception 'El rol de propietario requiere un proceso de transferencia separado.';
  end if;
  if v_rol_objetivo='admin' and v_rol_actor<>'propietario' then
    raise exception 'Solo el propietario puede modificar a otro administrador de organización.';
  end if;
  if p_nuevo_rol in ('admin_sede','lider') and not exists (
    select 1 from public.sedes sd
    where sd.organizacion_id=p_organizacion_id
      and sd.clave=v_sede_objetivo and sd.activa=true
  ) then
    raise exception 'La sede del perfil no está activa.';
  end if;

  update public.organizacion_miembros
  set rol=p_nuevo_rol
  where organizacion_id=p_organizacion_id
    and integrante_id=p_objetivo_integrante_id
    and estado='activo';
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'No se pudo actualizar el rol de membresía.'; end if;
  return true;
end;
$function$;

revoke all on function public.soundteam_asignar_rol_membresia_v2(uuid,bigint,bigint,text)
  from public,anon;
grant execute on function public.soundteam_asignar_rol_membresia_v2(uuid,bigint,bigint,text)
  to authenticated;

-- Acceptance tests:
-- * admin_sede manages only its own site through service/team/chat helpers.
-- * admin_sede cannot view/manage another site or grant membership roles.
-- * owner/admin can assign admin_sede; only owner can assign org admin.
-- * leader/member cannot grant roles; no actor can modify owner membership.
-- * admin_sede may invite/revoke only unlinked profiles in the same site.
rollback;
