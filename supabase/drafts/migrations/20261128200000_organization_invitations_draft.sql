-- SoundTeam SaaS: invitation lifecycle v2 with explicit actor profile.
-- DRAFT ONLY. Depends on the tenant foundation and selected-profile contract.
-- Never apply to production or staging before disposable PostgreSQL tests.
--
-- Security decisions:
-- * Only an active owner/admin membership may create or revoke invitations.
-- * Platform support is NOT an implicit bypass for organization operations.
-- * The creator's exact integrante profile is stored for audit.
-- * Invitees always enter as "miembro"; role elevation is a separate owner action.
-- * Profile linking, membership creation and invitation consumption are atomic.
-- * The raw token is returned once to the authorized inviter. A trusted delivery
--   endpoint must replace this return contract before production release.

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
  created_by_integrante_id bigint not null references public.integrantes(id) on delete restrict,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  redeemed_by uuid references auth.users(id) on delete restrict,
  redeemed_at timestamptz,
  revoked_by uuid references auth.users(id) on delete restrict,
  revoked_by_integrante_id bigint references public.integrantes(id) on delete restrict,
  revoked_at timestamptz,
  constraint organizacion_invitaciones_expiry_check check (expires_at > created_at),
  constraint organizacion_invitaciones_acceptance_audit_check check (
    (estado = 'aceptada' and redeemed_by is not null and redeemed_at is not null)
    or
    (estado <> 'aceptada' and redeemed_by is null and redeemed_at is null)
  ),
  constraint organizacion_invitaciones_revocation_audit_check check (
    (estado = 'revocada' and revoked_by is not null
      and revoked_by_integrante_id is not null and revoked_at is not null)
    or
    (estado <> 'revocada' and revoked_by is null
      and revoked_by_integrante_id is null and revoked_at is null)
  ),
  constraint organizacion_invitaciones_email_check
    check (email_normalizado = lower(btrim(email_normalizado))),
  constraint organizacion_invitaciones_token_hash_check
    check (token_hash ~ '^[0-9a-f]{64}' and length(token_hash) = 64)
);
create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
)
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
)
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
)
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
)
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
)
);

create index if not exists organizacion_invitaciones_org_estado_idx
  on public.organizacion_invitaciones (organizacion_id, estado, expires_at);
create index if not exists organizacion_invitaciones_integrante_idx
  on public.organizacion_invitaciones (organizacion_id, integrante_id);
create unique index if not exists organizacion_invitaciones_pendiente_perfil_uidx
  on public.organizacion_invitaciones (organizacion_id, integrante_id)
  where estado = 'pendiente';

alter table public.organizacion_invitaciones enable row level security;
alter table public.organizacion_invitaciones force row level security;
revoke all on table public.organizacion_invitaciones from public, anon, authenticated;

-- Create an invitation for an unclaimed profile. The inviter must explicitly
-- select the exact profile whose owner/admin membership authorizes the action.
create or replace function public.soundteam_crear_invitacion_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_integrante_id bigint,
  p_email text
)
returns table (invitacion_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_token text;
  v_inv_id uuid;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  v_email := lower(btrim(coalesce(p_email, '')));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Correo electrónico no válido.';
  end if;

  if not exists (
    select 1
    from public.organizaciones o
    join public.organizacion_miembros om
      on om.organizacion_id = o.id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where o.id = p_organizacion_id
      and o.estado = 'activa'
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
  ) then
    raise exception 'El perfil seleccionado no puede invitar usuarios en esta organización.';
  end if;

  -- The invitation address must already be attached to the intended profile.
  -- Do not allow an admin to redirect a profile invitation to an unrelated email.
  perform 1
  from public.integrantes i
  where i.id = p_integrante_id
    and i.organizacion_id = p_organizacion_id
    and i.user_id is null
    and lower(btrim(coalesce(i.email, ''))) = v_email
    -- Legacy privileged profiles must never enter through the member invitation flow.
    and lower(btrim(coalesce(i.rol_acceso, ''))) not in
      ('admin', 'administrador', 'lider', 'líder')
  for update;

  if not found then
    raise exception 'El perfil no existe, el correo no coincide, ya está vinculado o tiene un rol privilegiado.';
  end if;

  -- A new invitation supersedes only a still-pending invitation for this profile.
  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where organizacion_id = p_organizacion_id
    and integrante_id = p_integrante_id
    and estado = 'pendiente';

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires := now() + interval '72 hours';

  insert into public.organizacion_invitaciones (
    organizacion_id, integrante_id, email_normalizado, token_hash,
    estado, created_by, created_by_integrante_id, expires_at
  ) values (
    p_organizacion_id, p_integrante_id, v_email,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    'pendiente', v_user, p_actor_integrante_id, v_expires
  ) returning id into v_inv_id;

  return query select v_inv_id, v_token, v_expires;
end;
$function$;

-- Acceptance binds the Auth user only after a confirmed email match. The role
-- assigned by invitation is always member; no profile metadata can self-elevate.
create or replace function public.soundteam_aceptar_invitacion_v2(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_email text;
  v_hash text;
  v_inv public.organizacion_invitaciones%rowtype;
  v_membership_id uuid;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión para aceptar la invitación.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select lower(btrim(u.email)) into v_email
  from auth.users u
  where u.id = v_user
    and u.email_confirmed_at is not null;

  if v_email is null or v_email = '' then
    raise exception 'Debes confirmar el correo de tu cuenta antes de aceptar la invitación.';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'Invitación no válida.';
  end if;

  v_hash := encode(extensions.digest(p_token, 'sha256'), 'hex');

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.token_hash = v_hash
  for update;

  if not found or v_inv.estado <> 'pendiente' then
    raise exception 'La invitación no existe o ya no está disponible.';
  end if;
  if v_inv.expires_at <= now() then
    raise exception 'La invitación ha vencido. Solicita una nueva.';
  end if;
  if v_inv.email_normalizado <> v_email then
    raise exception 'Debes aceptar la invitación con el correo al que fue enviada.';
  end if;
  if not exists (
    select 1 from public.organizaciones o
    where o.id = v_inv.organizacion_id and o.estado = 'activa'
  ) then
    raise exception 'La organización no está disponible para aceptar invitaciones.';
  end if;

  perform 1
  from public.integrantes i
  where i.id = v_inv.integrante_id
    and i.organizacion_id = v_inv.organizacion_id
    and i.user_id is null
  for update;

  if not found then
    raise exception 'El perfil ya está vinculado o dejó de estar disponible.';
  end if;

  update public.integrantes
  set user_id = v_user
  where id = v_inv.integrante_id
    and organizacion_id = v_inv.organizacion_id
    and user_id is null;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'No fue posible vincular el perfil a esta cuenta.';
  end if;

  insert into public.organizacion_miembros (
    organizacion_id, auth_user_id, integrante_id, rol, estado
  ) values (
    v_inv.organizacion_id, v_user, v_inv.integrante_id, 'miembro', 'activo'
  )
  on conflict (organizacion_id, integrante_id) do nothing
  returning id into v_membership_id;

  if v_membership_id is null then
    raise exception 'Ya existe una membresía para este perfil; solicita revisión al administrador.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'aceptada',
      redeemed_by = v_user,
      redeemed_at = now()
  where id = v_inv.id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'La invitación fue procesada concurrentemente; vuelve a intentarlo.';
  end if;

  return v_membership_id;
end;
$function$;

-- Revocation requires the exact selected owner/admin profile and records it.
create or replace function public.soundteam_revocar_invitacion_v2(
  p_invitacion_id uuid,
  p_actor_integrante_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_inv public.organizacion_invitaciones%rowtype;
  v_rows integer;
begin
  if v_user is null then raise exception 'Debes iniciar sesión.'; end if;
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  select * into v_inv
  from public.organizacion_invitaciones oi
  where oi.id = p_invitacion_id
  for update;
  if not found then raise exception 'Invitación no encontrada.'; end if;
  if v_inv.estado <> 'pendiente' then
    raise exception 'Solo se pueden revocar invitaciones pendientes.';
  end if;

  if not exists (
    select 1
    from public.organizacion_miembros om
    join public.organizaciones o on o.id = om.organizacion_id
    join public.integrantes actor
      on actor.id = om.integrante_id
     and actor.organizacion_id = om.organizacion_id
     and actor.user_id = v_user
    where om.organizacion_id = v_inv.organizacion_id
      and om.auth_user_id = v_user
      and om.integrante_id = p_actor_integrante_id
      and om.estado = 'activo'
      and om.rol in ('propietario','admin')
      and o.estado = 'activa'
  ) then
    raise exception 'El perfil seleccionado no puede revocar esta invitación.';
  end if;

  update public.organizacion_invitaciones
  set estado = 'revocada',
      revoked_by = v_user,
      revoked_by_integrante_id = p_actor_integrante_id,
      revoked_at = now()
  where id = p_invitacion_id and estado = 'pendiente';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'La invitación cambió concurrentemente.'; end if;
  return true;
end;
$function$;

-- Service-role-only expiry maintenance; not callable from browser clients.
create or replace function public.soundteam_expirar_invitaciones_v2()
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
  where estado = 'pendiente' and expires_at <= now();
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$function$;

revoke all on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  from public, anon;
revoke all on function public.soundteam_aceptar_invitacion_v2(text)
  from public, anon;
revoke all on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  from public, anon;
revoke all on function public.soundteam_expirar_invitaciones_v2()
  from public, anon, authenticated;

grant execute on function public.soundteam_crear_invitacion_v2(uuid, bigint, bigint, text)
  to authenticated;
grant execute on function public.soundteam_aceptar_invitacion_v2(text)
  to authenticated;
grant execute on function public.soundteam_revocar_invitacion_v2(uuid, bigint)
  to authenticated;
grant execute on function public.soundteam_expirar_invitaciones_v2()
  to service_role;

-- Required tests before removing ROLLBACK:
-- * owner/admin profile can create; leader/member cannot; another profile of the
--   same Auth user cannot borrow the owner/admin permission.
-- * profile from another organization, claimed profile and inactive organization fail.
-- * invite always creates member role; it cannot self-elevate from integrante.rol_acceso.
-- * wrong/unconfirmed email, malformed token, expired/revoked/accepted token fail.
-- * concurrent acceptance results in exactly one committed membership and one use.
-- * profile link, membership and invitation status roll back together on any failure.
-- * create/revoke audit records the exact selected actor profile.
-- * direct table privileges are absent for anon/authenticated; RLS is enabled and forced.
-- * token is never logged or persisted in plaintext. Replace the returned-token API
--   with a trusted delivery endpoint before production; this draft is not release-ready.
-- * verify Auth email visibility, pgcrypto schema, trigger compatibility and unique
--   constraints against a faithful disposable Supabase baseline.

rollback;
