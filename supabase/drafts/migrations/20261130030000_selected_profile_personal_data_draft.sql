-- SoundTeam SaaS: selected-profile personal display name and avatar metadata.
-- DRAFT ONLY. Depends on the tenant foundation and selected-profile validator.
-- Avatar object keys remain under the Auth user's first folder for existing
-- private Storage policies, but are separated by organization and profile.
begin;

create or replace function public.soundteam_obtener_avatar_perfil_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_avatar text;
begin
  if not public.soundteam_validar_perfil_seleccionado(
    p_organizacion_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.avatar_url into v_avatar
  from public.integrantes i
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id
    and i.user_id = (select auth.uid());

  if not found then
    raise exception 'No se encontró el perfil personal seleccionado.';
  end if;

  return v_avatar;
end;
$function$;

create or replace function public.soundteam_actualizar_perfil_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_nombre text,
  p_avatar_url text default null
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_nombre text := pg_catalog.btrim(coalesce(p_nombre, ''));
  v_avatar text := nullif(pg_catalog.btrim(coalesce(p_avatar_url, '')), '');
  v_prefix text := (select auth.uid())::text || '/'
    || p_organizacion_id::text || '/' || p_actor_integrante_id::text || '/';
  v_rows integer;
begin
  if v_nombre = '' or pg_catalog.char_length(v_nombre) < 2
     or pg_catalog.char_length(v_nombre) > 80 then
    raise exception 'El nombre debe tener entre 2 y 80 caracteres.';
  end if;

  if not public.soundteam_validar_perfil_seleccionado(
    p_organizacion_id, p_actor_integrante_id
  ) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  -- Existing legacy avatar keys may be preserved, but new keys must be
  -- isolated by Auth user + organization + selected profile.
  if v_avatar is not null
     and pg_catalog.left(v_avatar, pg_catalog.length(v_prefix)) <> v_prefix
     and not exists (
       select 1 from public.integrantes i
       where i.organizacion_id = p_organizacion_id
         and i.id = p_actor_integrante_id
         and i.user_id = (select auth.uid())
         and i.avatar_url = v_avatar
     ) then
    raise exception 'La foto debe estar dentro de la carpeta privada de este perfil.';
  end if;

  update public.integrantes i
  set nombre_perfil = v_nombre,
      avatar_url = v_avatar
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id
    and i.user_id = (select auth.uid());

  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No se pudo actualizar el perfil personal seleccionado.';
  end if;

  return true;
end;
$function$;

revoke all on function public.soundteam_obtener_avatar_perfil_v2(uuid,bigint)
  from public, anon;
revoke all on function public.soundteam_actualizar_perfil_v2(uuid,bigint,text,text)
  from public, anon;
grant execute on function public.soundteam_obtener_avatar_perfil_v2(uuid,bigint)
  to authenticated;
grant execute on function public.soundteam_actualizar_perfil_v2(uuid,bigint,text,text)
  to authenticated;

rollback;
