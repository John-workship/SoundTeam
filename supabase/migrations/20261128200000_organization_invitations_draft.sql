-- SoundTeam SaaS: secure organization invitations (DRAFT ONLY)
-- DO NOT EXECUTE in production or staging. Review in a disposable database first.
--
-- Preconditions:
-- 1. Foundation draft has been validated and applied in a disposable database.
-- 2. pgcrypto is installed in schema extensions (Supabase default in many projects).
-- 3. The global UNIQUE constraint/index on integrantes.user_id has been reviewed and
--    replaced with a compatible profile-linking rule. Without that change, one Auth
--    user cannot own multiple integrante profiles.
-- 4. Confirm integrantes.id is bigint and integrante email/role columns match.
--
-- This draft does not send email. It returns the raw token ONCE to the authorized
-- organization admin so a later trusted delivery endpoint can send the invitation.
-- Never call these functions with service_role from the client.

begin;

create table if not exists public.organizacion_invitaciones (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null references public.organizaciones(id) on delete restrict,
  integrante_id bigint not null references public.integrantes(id) on delete restrict,
  email_normalizado text not null,
  token_hash text not null unique,
  estado text not null default 'pendiente'
    check (estado in ('pendiente','aceptada','revocada','vencida')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  redeemed_by uuid references auth.users(id) on delete restrict,
  redeemed_at timestamptz,
  revoked_by uuid references auth.users(id) on delete restrict,
  revoked_at timestamptz,
  constraint organizacion_invitaciones_expiry_check check (expires_at > created_at),
  constraint organizacion_invitaciones_redeemed_check
    check ((estado = 'aceptada') = (redeemed_at is not null and redeemed_by is not null)),
  constraint organizacion_invitaciones_revoked_check
    check ((estado = 'revocada') = (revoked_at is not null and revoked_by is not null))
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);

create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);

create unique index if not exists organizacion_invitaciones_pendiente_perfil_email_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id, email_normalizado)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
-- Intentionally no direct table policies. Access only through reviewed SECURITY DEFINER RPCs.

-- Create an invitation for an unclaimed profile. Raw token is returned only once.
create or replace function public.soundteam_crear_invitacion(
  p_organizacion_id uuid,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
  v_perfil public.integrantes%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    where om.organizacion_id = p_organizacion_id
      and om.auth_user_id = (select auth.uid())
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) and not (select public.soundteam_es_admin_plataforma()) then
    raise exception 'No tienes permiso para invitar usuarios en esta organización.';
  end if;

  select * into v_perfil
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
  for update;

  if not found then raise exception 'El perfil no pertenece a esta organización.'; end if;
  if v_perfil.user_id is not null then
    raise exception 'Este perfil ya está vinculado a una cuenta.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = (select auth.uid()),
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', (select auth.uid()), v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Accept an invitation atomically. Email must match the authenticated account.
create or replace function public.soundteam_aceptar_invitacion(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid;
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_perfil public.integrantes%rowtype;
  v_rol text;
  v_membership_id uuid;
begin
  v_user := (select auth.uid());
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  -- No confiar únicamente en el claim email del JWT: confirmar en Auth
  -- que la dirección de esta cuenta tiene email_confirmed_at.
  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;

  if nullif(p_token, '') is null or length(p_token) > 256 then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found then raise exception 'La invitación no existe o ya fue utilizada.'; end if;
  if v_inv.estado <> 'pendiente' then raise exception 'La invitación ya no está disponible.'; end if;

  if v_inv.expires_at <= now() then
    -- La excepción aborta la transacción; cualquier UPDATE previo se revertiría.
    -- Se informa del vencimiento y la limpieza del estado se realiza por un
    -- proceso separado, sin abortar esta RPC.
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;

  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;

  select * into v_perfil
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
  for update;

  if not found then raise exception 'El perfil asociado ya no está disponible.'; end if;
  if v_perfil.user_id is not null and v_perfil.user_id <> v_user then
    raise exception 'Este perfil ya está vinculado a otra cuenta.';
  end if;

  -- A single Auth user may own multiple profiles only after the global unique
  -- constraint on integrantes.user_id is safely replaced in a prior migration.
  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and (user_id is null or user_id = v_user);

  v_rol := case
    when lower(coalesce(v_perfil.rol_acceso,'')) in ('admin','administrador') then 'admin'
    when lower(coalesce(v_perfil.rol_acceso,'')) in ('lider','líder') then 'lider'
    else 'miembro'
  end;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, v_rol, 'activo'
  )
  on conflict (organizacion_id, integrante_id) do update
    set auth_user_id = excluded.auth_user_id,
        rol = excluded.rol,
        estado = 'activo'
    where public.organizacion_miembros.auth_user_id = excluded.auth_user_id
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';

  if not found then raise exception 'La invitación ya fue procesada.'; end if;

  return v_membership_id;
end;
$function$;

-- Revoke a pending invitation. Only an organization owner/admin or platform admin.
create or replace function public.soundteam_revocar_invitacion(p_invitacion_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_inv public.organizacion_invitaciones%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;

  if not found then raise exception 'Invitación no encontrada.'; end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = (select auth.uid())
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) and not (select public.soundteam_es_admin_plataforma()) then
    raise exception 'No tienes permiso para revocar esta invitación.';
  end if;

  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = (select auth.uid()),
      revoked_at = now()
  where id = p_invitacion_id;
end;
$function$;

-- Expiry maintenance is a separate operation so invitation acceptance can
-- reject an expired token without trying to persist a change in an aborted txn.
create or replace function public.soundteam_expirar_invitaciones()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rows integer;
begin
  update public.organizacion_invitaciones
  set estado = 'vencida'
  where estado = 'pendiente'
    and expires_at <= now();

  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_expirar_invitaciones() from public, anon, authenticated;
grant execute on function public.soundteam_expirar_invitaciones() to service_role;

revoke all on function public.soundteam_crear_invitacion(uuid, bigint, text) from public, anon;
revoke all on function public.soundteam_aceptar_invitacion(text) from public, anon;
revoke all on function public.soundteam_revocar_invitacion(uuid) from public, anon;

grant execute on function public.soundteam_crear_invitacion(uuid, bigint, text) to authenticated;
grant execute on function public.soundteam_aceptar_invitacion(text) to authenticated;
grant execute on function public.soundteam_revocar_invitacion(uuid) to authenticated;

-- REVIEW BLOCKERS before any execution:
-- * Verify pgcrypto schema/functions and Auth users visibility for the function owner.
-- * Verify role values and current trigger behavior for integrantes.user_id updates.
-- * Resolve global UNIQUE(user_id) before testing multiple profiles per account.
-- * Acceptance explicitly requires auth.users.email_confirmed_at to be non-null.
-- * Add an audited trusted email-delivery mechanism; do not log or persist raw token.
-- * Add explicit authorization for organization status and invitation listing UI.
-- * Test concurrent acceptances, expiry, revocation, wrong email, profile already claimed,
--   and cross-tenant attempts in a disposable Supabase project.
-- * Expired invitations are rejected by acceptance; a separate cleanup task may
--   update their display state without aborting the acceptance transaction.
-- * Verify ON CONFLICT behavior and all constraints against the exact staging schema.

rollback;
