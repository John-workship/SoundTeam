-- SoundTeam SaaS: authorize password resets through the selected organization profile.
-- DRAFT ONLY. The Auth UUID is returned only to the trusted Edge Function caller,
-- never to App.js. All authorization is checked against active memberships.
begin;

create or replace function public.soundteam_autorizar_reinicio_clave_v2(
  p_caller_auth_user_id uuid,
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint
)
returns table (
  target_user_id uuid,
  target_email text,
  target_name text
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_sede text;
  v_actor_rol text;
  v_target_sede text;
  v_target_rol text;
  v_target_user uuid;
  v_target_email text;
  v_target_name text;
begin
  if p_caller_auth_user_id is null then
    raise exception 'No se pudo validar la identidad de quien solicita el restablecimiento.';
  end if;

  select i.sede_id, om.rol
    into v_actor_sede, v_actor_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.auth_user_id = p_caller_auth_user_id
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id
    and i.user_id = p_caller_auth_user_id;

  select i.sede_id, om.rol, i.user_id, i.email, i.nombre
    into v_target_sede, v_target_rol, v_target_user, v_target_email, v_target_name
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_objetivo_integrante_id;

  if not found or v_target_user is null or nullif(pg_catalog.btrim(v_target_email), '') is null then
    raise exception 'El integrante no tiene una cuenta activa vinculada.';
  end if;

  if v_target_rol = 'propietario' then
    raise exception 'No se puede restablecer la clave del propietario desde este flujo.';
  end if;

  -- Auth credentials are shared across every organization membership for this user.
  -- A reset initiated in one tenant must not affect access in another tenant.
  if exists (
    select 1 from public.organizacion_miembros other_membership
    where other_membership.auth_user_id = v_target_user
      and other_membership.estado = 'activo'
      and other_membership.organizacion_id <> p_organizacion_id
  ) then
    raise exception 'Esta cuenta pertenece a más de una organización. El cambio de clave debe hacerlo el propio usuario.';
  end if;

  if v_actor_rol = 'propietario' then
    null;
  elsif v_actor_rol = 'admin' then
    if v_target_rol = 'admin' then
      raise exception 'Un administrador no puede restablecer la clave de otro administrador.';
    end if;
  elsif v_actor_rol in ('admin_sede','lider') then
    if v_actor_sede is distinct from v_target_sede or v_target_rol <> 'miembro' then
      raise exception 'Solo puedes restablecer claves de integrantes miembros de tu misma sede.';
    end if;
  else
    raise exception 'No tienes permiso para restablecer claves.';
  end if;

  return query select v_target_user, v_target_email, v_target_name;
end;
$function$;

revoke all on function public.soundteam_autorizar_reinicio_clave_v2(uuid,uuid,bigint,bigint)
  from public, anon, authenticated;
grant execute on function public.soundteam_autorizar_reinicio_clave_v2(uuid,uuid,bigint,bigint)
  to service_role;

rollback;
