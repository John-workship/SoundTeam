-- SoundTeam SaaS: revoke a pending invitation by its unlinked member profile.
-- DRAFT ONLY. Delegates authorization and audit to the existing invitation RPC.
begin;

create or replace function public.soundteam_revocar_invitacion_perfil_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_invitacion_id uuid;
begin
  if not public.soundteam_validar_perfil_seleccionado(
    p_organizacion_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select oi.id into v_invitacion_id
  from public.organizacion_invitaciones oi
  join public.integrantes i
    on i.id = oi.integrante_id
   and i.organizacion_id = oi.organizacion_id
  where oi.organizacion_id = p_organizacion_id
    and oi.integrante_id = p_integrante_id
    and oi.estado = 'pendiente'
  order by oi.created_at desc
  limit 1
  for update of oi;

  if not found then
    return false;
  end if;

  return public.soundteam_revocar_invitacion_v2(
    v_invitacion_id, p_actor_integrante_id
  );
end;
$function$;

revoke all on function public.soundteam_revocar_invitacion_perfil_v2(uuid,bigint,bigint)
  from public, anon;
grant execute on function public.soundteam_revocar_invitacion_perfil_v2(uuid,bigint,bigint)
  to authenticated;

rollback;
