-- SoundTeam SaaS — selected profile authorization helper
-- DRAFT ONLY. Requires the foundation schema in a disposable database.
-- DO NOT RUN in production. This file intentionally ends with ROLLBACK.
--
-- Internal helper belongs in a non-exposed schema. Public RPC wrappers may call it
-- from a tightly reviewed SECURITY DEFINER function owned by the same trusted role.
-- No API role receives USAGE/EXECUTE on this internal helper.

begin;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.soundteam_exigir_perfil_activo(
  p_organizacion_id uuid,
  p_integrante_id bigint
)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if (select auth.uid()) is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  if p_organizacion_id is null or p_integrante_id is null then
    raise exception 'Debes seleccionar una organización y un perfil.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes i
      on i.id = om.integrante_id
     and i.organizacion_id = om.organizacion_id
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.organizacion_id = p_organizacion_id
      and om.integrante_id = p_integrante_id
      and om.auth_user_id = (select auth.uid())
      and om.estado = 'activo'
      and i.id = p_integrante_id
  ) then
    raise exception 'El perfil seleccionado no está activo o no te pertenece en esta organización.';
  end if;
end;
$function$;

create or replace function private.soundteam_perfil_puede_gestionar_sede(
  p_organizacion_id uuid,
  p_integrante_id bigint,
  p_sede_id text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes i
      on i.id = om.integrante_id
     and i.organizacion_id = om.organizacion_id
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.organizacion_id = p_organizacion_id
      and om.integrante_id = p_integrante_id
      and om.auth_user_id = (select auth.uid())
      and om.estado = 'activo'
      and i.id = p_integrante_id
      and (
        om.rol in ('propietario', 'admin')
        or (om.rol in ('admin_sede','lider') and i.sede_id = p_sede_id)
      )
  );
$function$;

revoke all on function private.soundteam_exigir_perfil_activo(uuid, bigint)
  from public, anon, authenticated;
revoke all on function private.soundteam_perfil_puede_gestionar_sede(uuid, bigint, text)
  from public, anon, authenticated;

-- No GRANT to API roles. Review ownership and call paths in disposable staging.
-- Public wrappers must validate resource tenant/sede before calling these helpers.

rollback;
