-- Owner-only creation of independent SoundTeam organizations.
-- The platform owner is validated server-side; clients cannot choose the owner identity.

create or replace function public.soundteam_crear_organizacion_v1(
  p_nombre text,
  p_nombre_propietario text
)
returns table (
  organizacion_id uuid,
  organizacion_nombre text,
  organizacion_slug text,
  integrante_id bigint
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text := lower(btrim(coalesce((select auth.jwt() ->> 'email'), '')));
  v_nombre text := btrim(coalesce(p_nombre, ''));
  v_nombre_propietario text := btrim(coalesce(p_nombre_propietario, ''));
  v_slug_base text;
  v_slug text;
  v_org uuid := gen_random_uuid();
  v_integrante_id bigint;
begin
  if v_user is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  -- Only the verified platform owner can provision another organization.
  if not (select public.soundteam_es_admin_global()) then
    raise exception 'Solo el propietario de SoundTeam puede crear organizaciones.';
  end if;

  if length(v_nombre) < 2 or length(v_nombre) > 120 then
    raise exception 'El nombre de la organización debe tener entre 2 y 120 caracteres.';
  end if;

  if v_email = '' then
    raise exception 'No se pudo verificar el correo de la cuenta propietaria.';
  end if;

  if v_nombre_propietario = '' then
    v_nombre_propietario := v_email;
  end if;

  v_slug_base := trim(both '-' from regexp_replace(lower(v_nombre), '[^a-z0-9]+', '-', 'g'));
  if v_slug_base = '' then
    v_slug_base := 'organizacion';
  end if;
  v_slug := left(v_slug_base, 48) || '-' || substr(replace(v_org::text, '-', ''), 1, 8);

  insert into public.organizaciones (id, nombre, slug, estado)
  values (v_org, v_nombre, v_slug, 'activa');

  insert into public.sedes (organizacion_id, clave, nombre, activa)
  values (v_org, 'general', 'General', true);

  insert into public.integrantes (
    id,
    nombre,
    sede_id,
    rol_acceso,
    roles_musicales,
    email,
    user_id,
    nombre_perfil,
    organizacion_id
  )
  values (
    nextval(pg_get_serial_sequence('public.integrantes', 'id')::regclass),
    v_nombre_propietario,
    'general',
    'admin',
    '[]'::jsonb,
    v_email,
    v_user,
    v_nombre_propietario,
    v_org
  )
  returning id into v_integrante_id;

  insert into public.organizacion_miembros (
    organizacion_id,
    auth_user_id,
    integrante_id,
    rol,
    estado
  )
  values (
    v_org,
    v_user,
    v_integrante_id,
    'propietario',
    'activo'
  );

  return query
  select v_org, v_nombre, v_slug, v_integrante_id;
end;
$function$;

revoke all on function public.soundteam_crear_organizacion_v1(text, text) from public;
revoke all on function public.soundteam_crear_organizacion_v1(text, text) from anon;
grant execute on function public.soundteam_crear_organizacion_v1(text, text) to authenticated;
