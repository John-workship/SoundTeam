-- SoundTeam SaaS: tenant-aware RPC and trigger draft
-- DRAFT ONLY. DO NOT EXECUTE in production or staging.
-- This file is a review artifact. The transaction ends with ROLLBACK intentionally.
--
-- Preconditions:
-- 1) Foundation draft and tenant authorization helper draft have been reviewed/applied
--    in a disposable test database.
-- 2) Existing organization_id backfills are complete and verified.
-- 3) Client has an organization/profile selection flow. Until then, this draft refuses
--    ambiguous multiple profiles in the same organization instead of selecting one.
-- 4) The existing JSON assignment format is retained for compatibility. A future
--    normalized assignments table should replace name-based matching.
--
-- No plans, subscriptions, payments, billing, checkout, or payment integrations.

begin;

-- Resolve exactly one active member profile for the signed-in user inside a tenant.
-- The caller cannot use a membership from another organization.
create or replace function public.soundteam_tenant_perfil_usuario(p_organizacion_id uuid)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_count integer;
  v_integrante_id bigint;
begin
  if (select auth.uid()) is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select count(*), min(i.id)
    into v_count, v_integrante_id
  from public.organizacion_miembros om
  join public.integrantes i
    on i.id = om.integrante_id
   and i.organizacion_id = om.organizacion_id
  join public.organizaciones o
    on o.id = om.organizacion_id
  where om.organizacion_id = p_organizacion_id
    and om.auth_user_id = (select auth.uid())
    and om.estado = 'activo'
    and o.estado = 'activa';

  if v_count = 0 then
    raise exception 'No tienes una membresía activa en esta organización.';
  elsif v_count > 1 then
    raise exception 'Tienes varios perfiles en esta organización. Selecciona un perfil antes de continuar.';
  end if;

  return v_integrante_id;
end;
$function$;

create or replace function public.soundteam_tenant_puede_gestionar_sede(
  p_organizacion_id uuid,
  p_sede_id text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select public.soundteam_es_admin_plataforma())
    or exists (
      select 1
      from public.organizacion_miembros om
      join public.integrantes i
        on i.id = om.integrante_id
       and i.organizacion_id = om.organizacion_id
      join public.organizaciones o
        on o.id = om.organizacion_id
      where om.organizacion_id = p_organizacion_id
        and om.auth_user_id = (select auth.uid())
        and om.estado = 'activo'
        and o.estado = 'activa'
        and (
          om.rol in ('propietario', 'admin')
          or (om.rol = 'lider' and i.sede_id = p_sede_id)
        )
    );
$function$;

create or replace function public.soundteam_tenant_es_participante_servicio(p_servicio_id bigint)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_integrante_id bigint;
  v_nombre text;
  v_nombre_count integer;
begin
  select * into v_servicio
  from public.servicios s
  where s.id = p_servicio_id;

  if not found or v_servicio.organizacion_id is null then
    return false;
  end if;

  v_integrante_id := public.soundteam_tenant_perfil_usuario(v_servicio.organizacion_id);

  select i.nombre into v_nombre
  from public.integrantes i
  where i.id = v_integrante_id
    and i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id;

  if v_nombre is null then
    return false;
  end if;

  if v_servicio.voces->>'principal_user_id' = (select auth.uid())::text then
    return true;
  end if;

  select count(*) into v_nombre_count
  from public.integrantes i
  where i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id
    and lower(btrim(i.nombre)) = lower(btrim(v_nombre));

  if v_nombre_count <> 1 then
    return false;
  end if;

  return
    lower(btrim(coalesce(v_servicio.voces->>'principal',''))) = lower(btrim(v_nombre))
    or exists (
      select 1
      from pg_catalog.regexp_split_to_table(coalesce(v_servicio.voces->>'coros',''), ',') c(nombre)
      where lower(btrim(c.nombre)) = lower(btrim(v_nombre))
    )
    or v_servicio.instrumentos->>'piano' = v_nombre
    or v_servicio.instrumentos->>'guitarra' = v_nombre
    or v_servicio.instrumentos->>'bajo' = v_nombre
    or v_servicio.instrumentos->>'bateria' = v_nombre;
end;
$function$;

create or replace function public.soundteam_tenant_puede_acceder_chat_servicio(p_servicio_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.servicios s
    where s.id = p_servicio_id
      and s.organizacion_id is not null
      and (
        (select public.soundteam_es_admin_plataforma())
        or (select public.soundteam_tenant_puede_gestionar_sede(s.organizacion_id, s.sede_id))
        or (select public.soundteam_tenant_es_participante_servicio(s.id))
      )
  );
$function$;

-- Replaces the current name/sede-only postulation check with a tenant-scoped check.
create or replace function public.postularse_servicio(p_servicio_id bigint, p_rol text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_integrante_id bigint;
  v_usuario text;
  v_voces jsonb;
  v_instrumentos jsonb;
  v_coros text[];
  v_ocupante text;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_servicio
  from public.servicios
  where id = p_servicio_id
  for update;

  if not found or v_servicio.organizacion_id is null then
    raise exception 'El servicio no existe o no tiene organización asignada.';
  end if;

  v_integrante_id := public.soundteam_tenant_perfil_usuario(v_servicio.organizacion_id);

  select i.nombre into v_usuario
  from public.integrantes i
  where i.id = v_integrante_id
    and i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id;

  if v_usuario is null then
    raise exception 'Tu perfil no pertenece a la sede de este servicio.';
  end if;

  v_voces := coalesce(v_servicio.voces, '{}'::jsonb);
  v_instrumentos := coalesce(v_servicio.instrumentos, '{}'::jsonb);

  if p_rol = 'vozPrincipal' then
    v_ocupante := coalesce(v_voces->>'principal', 'Sin asignar');
    if v_ocupante <> 'Sin asignar' then raise exception 'Voz Principal ocupada.'; end if;
    v_voces := pg_catalog.jsonb_set(v_voces, '{principal}', pg_catalog.to_jsonb(v_usuario), true);
    v_voces := pg_catalog.jsonb_set(v_voces, '{principal_user_id}', pg_catalog.to_jsonb((select auth.uid())::text), true);
  elsif p_rol = 'coros' then
    v_ocupante := coalesce(v_voces->>'coros', 'Sin asignar');
    v_coros := case when v_ocupante = 'Sin asignar' then array[]::text[]
                    else pg_catalog.string_to_array(v_ocupante, ', ') end;
    if coalesce(pg_catalog.array_length(v_coros, 1), 0) >= v_servicio.cupos_coros then
      raise exception 'No hay más espacio en los coros.';
    end if;
    if v_usuario = any(v_coros) then raise exception 'Ya estás registrado en este rol.'; end if;
    v_coros := pg_catalog.array_append(v_coros, v_usuario);
    v_voces := pg_catalog.jsonb_set(v_voces, '{coros}', pg_catalog.to_jsonb(pg_catalog.array_to_string(v_coros, ', ')), true);
  elsif p_rol in ('piano','guitarra','bajo','bateria') then
    v_ocupante := coalesce(v_instrumentos->>p_rol, 'Sin asignar');
    if v_ocupante <> 'Sin asignar' then raise exception 'Este instrumento ya está ocupado.'; end if;
    v_instrumentos := pg_catalog.jsonb_set(v_instrumentos, array[p_rol], pg_catalog.to_jsonb(v_usuario), true);
  else
    raise exception 'Rol musical no válido.';
  end if;

  update public.servicios
  set voces = v_voces, instrumentos = v_instrumentos
  where id = p_servicio_id
    and organizacion_id = v_servicio.organizacion_id;
end;
$function$;

-- Existing API still receives a display name. It is accepted only when unique
-- inside the service's own organization and sede. Replace with assignment IDs later.
create or replace function public.retirar_postulacion_servicio(
  p_servicio_id bigint,
  p_rol text,
  p_integrante text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_voces jsonb;
  v_instrumentos jsonb;
  v_coros text[];
  v_coros_original text;
  v_count integer;
  v_ocupante text;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;
  if nullif(btrim(p_integrante), '') is null then raise exception 'Integrante no válido.'; end if;

  select * into v_servicio
  from public.servicios
  where id = p_servicio_id
  for update;

  if not found or v_servicio.organizacion_id is null then raise exception 'Servicio no válido.'; end if;
  if not public.soundteam_tenant_puede_gestionar_sede(v_servicio.organizacion_id, v_servicio.sede_id) then
    raise exception 'No tienes permiso para administrar este servicio.';
  end if;

  select count(*) into v_count
  from public.integrantes i
  where i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id
    and lower(btrim(i.nombre)) = lower(btrim(p_integrante));

  if v_count <> 1 then raise exception 'El nombre no identifica de forma única a un integrante de esta sede.'; end if;

  v_voces := coalesce(v_servicio.voces, '{}'::jsonb);
  v_instrumentos := coalesce(v_servicio.instrumentos, '{}'::jsonb);

  if p_rol = 'vozPrincipal' then
    v_ocupante := coalesce(v_voces->>'principal', 'Sin asignar');
    if v_ocupante <> p_integrante then raise exception 'La persona no ocupa ese puesto.'; end if;
    v_voces := pg_catalog.jsonb_set(v_voces, '{principal}', pg_catalog.to_jsonb('Sin asignar'::text), true) - 'principal_user_id';
  elsif p_rol = 'coros' then
    v_coros_original := coalesce(v_voces->>'coros', 'Sin asignar');
    if v_coros_original = 'Sin asignar' then raise exception 'No hay integrantes asignados a coros.'; end if;
    v_coros := pg_catalog.regexp_split_to_array(v_coros_original, '\\s*,\\s*');
    if not (p_integrante = any(v_coros)) then raise exception 'La persona no está asignada a coros.'; end if;
    v_coros := pg_catalog.array_remove(v_coros, p_integrante);
    v_voces := pg_catalog.jsonb_set(v_voces, '{coros}', pg_catalog.to_jsonb(
      case when coalesce(pg_catalog.array_length(v_coros,1),0)=0 then 'Sin asignar'
           else pg_catalog.array_to_string(v_coros, ', ') end
    ), true);
  elsif p_rol in ('piano','guitarra','bajo','bateria') then
    v_ocupante := coalesce(v_instrumentos->>p_rol, 'Sin asignar');
    if v_ocupante <> p_integrante then raise exception 'La persona no ocupa ese instrumento.'; end if;
    v_instrumentos := pg_catalog.jsonb_set(v_instrumentos, array[p_rol], pg_catalog.to_jsonb('Sin asignar'::text), true);
  else
    raise exception 'Puesto musical no válido.';
  end if;

  update public.servicios
  set voces = v_voces, instrumentos = v_instrumentos
  where id = p_servicio_id
    and organizacion_id = v_servicio.organizacion_id;
end;
$function$;

create or replace function public.soundteam_actualizar_orden_bloques(p_servicio_id bigint, p_orden text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_integrante_id bigint;
  v_roles jsonb;
  v_usuario_id text;
  v_es_instrumentista boolean;
begin
  v_usuario_id := (select auth.uid())::text;
  if v_usuario_id is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;
  if p_orden not in ('lenta-rapida','rapida-lenta') then raise exception 'Orden de bloques no válido.'; end if;

  select * into v_servicio from public.servicios where id = p_servicio_id for update;
  if not found or v_servicio.organizacion_id is null then raise exception 'Servicio no válido.'; end if;

  if not public.soundteam_tenant_puede_gestionar_sede(v_servicio.organizacion_id, v_servicio.sede_id) then
    v_integrante_id := public.soundteam_tenant_perfil_usuario(v_servicio.organizacion_id);
    select i.roles_musicales into v_roles
    from public.integrantes i
    where i.id = v_integrante_id
      and i.organizacion_id = v_servicio.organizacion_id
      and i.sede_id = v_servicio.sede_id;

    v_es_instrumentista := coalesce(v_roles, '[]'::jsonb) ?| array['piano','guitarra','bajo','bateria'];
    if coalesce(v_servicio.voces->>'principal_user_id','') <> v_usuario_id
       and not coalesce(v_es_instrumentista,false) then
      raise exception 'No tienes permiso para ordenar los bloques de este servicio.';
    end if;
  end if;

  update public.servicios set orden_bloques_setlist = p_orden
  where id = p_servicio_id and organizacion_id = v_servicio.organizacion_id;
end;
$function$;

create or replace function public.soundteam_actualizar_servicio_asignado(
  p_servicio_id bigint,
  p_observaciones text,
  p_setlist jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_servicio public.servicios%rowtype;
  v_integrante_id bigint;
  v_roles jsonb;
  v_es_instrumentista boolean;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_servicio from public.servicios where id = p_servicio_id for update;
  if not found or v_servicio.organizacion_id is null then raise exception 'Servicio no válido.'; end if;

  v_integrante_id := public.soundteam_tenant_perfil_usuario(v_servicio.organizacion_id);
  select i.roles_musicales into v_roles
  from public.integrantes i
  where i.id = v_integrante_id
    and i.organizacion_id = v_servicio.organizacion_id
    and i.sede_id = v_servicio.sede_id;

  v_es_instrumentista := coalesce(v_roles, '[]'::jsonb) ?| array['piano','guitarra','bajo','bateria'];
  if v_servicio.voces->>'principal_user_id' is distinct from (select auth.uid())::text
     and not coalesce(v_es_instrumentista,false) then
    raise exception 'No tienes permiso para organizar el setlist de este servicio.';
  end if;

  if pg_catalog.jsonb_typeof(coalesce(p_setlist, '[]'::jsonb)) is distinct from 'array' then
    raise exception 'El setlist debe ser una lista de canciones.';
  end if;

  update public.servicios
  set observaciones = coalesce(nullif(btrim(p_observaciones), ''), 'Sin observaciones'),
      setlist = coalesce(p_setlist, '[]'::jsonb)
  where id = p_servicio_id and organizacion_id = v_servicio.organizacion_id;
end;
$function$;

-- Tenant-aware participant/manager checks for chat callers and RLS policies.
-- Do not replace the existing chat policies until UPDATE/DELETE author rules are ported.
-- This wrapper intentionally does not grant a user access merely for membership in
-- a different organization with a same-named sede.
--
-- Trigger replacement: keep the existing temporary-password trigger unchanged.
-- The integrantes trigger needs a dedicated reviewed rollout after the client starts
-- writing organizacion_id and sede catalog IDs are verified. The intended checks:
--   INSERT: organization active, sede exists under that organization, caller is an
--           active owner/admin or leader for that organization+sede; force role=miembro
--           and user_id/PIN null for leader-created profiles.
--   UPDATE: OLD and NEW organization must match; leader must manage OLD organization+sede;
--           leader cannot change role, user_id, organization_id, sede_id, or PIN.
--   DELETE: define explicit role policy before adding DELETE to the trigger.
--
-- claim_soundteam_profile() is deliberately NOT replaced here. It requires a separate
-- invitation-token table and single-use invitation workflow; matching by email alone
-- is not safe for multiple organizations.
--
-- Cron function soundteam_mantener_servicios_meses() is deliberately NOT replaced here.
-- Its current global DELETE and fixed four-sede loop require a separate retention and
-- schedule decision. Do not enable tenant expansion until that function is redesigned.

revoke all on function public.soundteam_tenant_perfil_usuario(uuid) from public, anon;
revoke all on function public.soundteam_tenant_puede_gestionar_sede(uuid, text) from public, anon;
revoke all on function public.soundteam_tenant_es_participante_servicio(bigint) from public, anon;
revoke all on function public.soundteam_tenant_puede_acceder_chat_servicio(bigint) from public, anon;

grant execute on function public.soundteam_tenant_perfil_usuario(uuid) to authenticated;
grant execute on function public.soundteam_tenant_puede_gestionar_sede(uuid, text) to authenticated;
grant execute on function public.soundteam_tenant_es_participante_servicio(bigint) to authenticated;
grant execute on function public.soundteam_tenant_puede_acceder_chat_servicio(bigint) to authenticated;

-- REVIEW BEFORE ANY FUTURE EXECUTION:
-- * Confirm all referenced columns and exact PostgreSQL function behavior in disposable staging.
-- * Reconcile admin/leader semantics with current UI and role values.
-- * Add explicit selected-profile argument or server-side active-profile state if multiple
--   profiles per organization are a supported product requirement.
-- * Normalize musical assignments to integrante IDs before removing name-based compatibility.
-- * Add max JSON payload / setlist item validation.
-- * Add tests for RLS, RPC, triggers, chat author rules, and two tenants with sede='general'.
-- * Keep old functions/policies until replacement behavior passes and rollback is proven.

rollback;
