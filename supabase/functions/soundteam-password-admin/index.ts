import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const allowedOrigin = (origin: string) =>
  origin === "https://soundteam-eta.vercel.app" ||
  origin === "https://soundteam-sound-team.vercel.app" ||
  origin === "http://localhost:8081" ||
  /^https:\/\/soundteam-[a-z0-9-]+-sound-team\.vercel\.app$/.test(origin);

const corsHeadersFor = (origin: string | null) => ({
  "Access-Control-Allow-Origin": origin && allowedOrigin(origin) ? origin : "https://soundteam-eta.vercel.app",
  "Vary": "Origin",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
});

const json = (status: number, body: Record<string, unknown>, origin: string | null) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeadersFor(origin), "Content-Type": "application/json" },
  });

const makeTemporaryPassword = () => {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@$%&*-";
  const bytes = new Uint8Array(18);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (value) => alphabet[value % alphabet.length]).join("");
};

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin");
  if (origin && !allowedOrigin(origin)) return json(403, { error: "Origen no autorizado." }, origin);
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeadersFor(origin) });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." }, origin);

  const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
  const readKey = (legacyName: string, pluralName: string) => {
    const legacy = Deno.env.get(legacyName);
    if (legacy) return legacy;
    try {
      const keys = JSON.parse(Deno.env.get(pluralName) || "{}");
      return keys.default || "";
    } catch {
      return "";
    }
  };
  const anonKey = readKey("SUPABASE_ANON_KEY", "SUPABASE_PUBLISHABLE_KEYS")
    || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || "";
  const serviceRoleKey = readKey("SUPABASE_SERVICE_ROLE_KEY", "SUPABASE_SECRET_KEYS")
    || Deno.env.get("SUPABASE_SECRET_KEY") || "";
  const authorization = req.headers.get("Authorization") || "";

  if (!supabaseUrl || !anonKey || !serviceRoleKey || !authorization.startsWith("Bearer ")) {
    return json(401, { error: "Sesión no válida." }, origin);
  }

  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const accessToken = authorization.replace(/^Bearer\s+/i, "").trim();
  const { data: authData, error: authError } = await callerClient.auth.getUser(accessToken);
  if (authError || !authData.user) return json(401, { error: "Debes iniciar sesión nuevamente." }, origin);

  const caller = authData.user;
  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "Solicitud no válida." }, origin);
  }

  if (body.action === "reset") {
    const { data: accessEnabled, error: accessError } = await callerClient.rpc("soundteam_acceso_habilitado");
    if (accessError || accessEnabled !== true) {
      return json(403, { error: "Debes completar el cambio de contraseña antes de administrar otras cuentas." }, origin);
    }
    const memberId = Number(body.memberId);
    const actorProfileId = Number(body.actorProfileId);
    const organizationId = String(body.organizationId || "");
    if (!Number.isSafeInteger(memberId) || memberId <= 0 ||
        !Number.isSafeInteger(actorProfileId) || actorProfileId <= 0 ||
        !/^[0-9a-f-]{36}$/i.test(organizationId)) {
      return json(400, { error: "Organización, perfil administrador o integrante no válido." }, origin);
    }

    const { data: authorizedRows, error: authorizationError } = await adminClient.rpc(
      "soundteam_autorizar_reinicio_clave_v2",
      {
        p_caller_auth_user_id: caller.id,
        p_organizacion_id: organizationId,
        p_actor_integrante_id: actorProfileId,
        p_objetivo_integrante_id: memberId,
      },
    );
    const authorized = Array.isArray(authorizedRows) ? authorizedRows[0] : authorizedRows;
    if (authorizationError || !authorized?.target_user_id || !authorized?.target_email) {
      return json(403, { error: authorizationError?.message || "No tienes permiso para restablecer esta cuenta." }, origin);
    }
    const target = {
      user_id: authorized.target_user_id,
      email: authorized.target_email,
      nombre: authorized.target_name || "Integrante",
    };

    const { data: targetAuth, error: targetAuthError } =
      await adminClient.auth.admin.getUserById(target.user_id);
    if (targetAuthError || !targetAuth.user) {
      return json(404, { error: "No se encontró la cuenta de autenticación." }, origin);
    }

    if (String(targetAuth.user.email || "").trim().toLowerCase() !== String(target.email).trim().toLowerCase()) {
      return json(409, { error: "El correo del perfil no coincide con la cuenta vinculada. Solicita revisión al administrador." }, origin);
    }

    const temporaryPassword = makeTemporaryPassword();
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    const { error: logError } = await adminClient
      .from("soundteam_claves_temporales")
      .upsert(
        { user_id: target.user_id, expires_at: expiresAt, created_by: caller.id },
        { onConflict: "user_id" },
      );

    if (logError) return json(500, { error: "No se pudo registrar la vigencia de la clave temporal." }, origin);

    const appMetadata = {
      ...(targetAuth.user.app_metadata || {}),
      soundteam_must_change_password: true,
      soundteam_temp_password_expires_at: expiresAt,
    };

    const { error: updateError } = await adminClient.auth.admin.updateUserById(
      target.user_id,
      { password: temporaryPassword, app_metadata: appMetadata },
    );

    if (updateError) {
      await adminClient.from("soundteam_claves_temporales").delete().eq("user_id", target.user_id);
      return json(500, { error: "No se pudo actualizar la contraseña de la cuenta." }, origin);
    }

    return json(200, {
      ok: true,
      memberName: target.nombre,
      temporaryPassword,
      expiresAt,
    }, origin);
  }

  if (body.action === "complete") {
    const newPassword = String(body.newPassword || "");
    if (newPassword.length < 12 || newPassword.length > 128 ||
        !/[a-z]/.test(newPassword) || !/[A-Z]/.test(newPassword) ||
        !/[0-9]/.test(newPassword) || !/[^A-Za-z0-9]/.test(newPassword)) {
      return json(400, { error: "Usa una contraseña de 12 a 128 caracteres con mayúsculas, minúsculas, números y símbolos." }, origin);
    }

    const { data: currentAuth, error: currentAuthError } =
      await adminClient.auth.admin.getUserById(caller.id);
    if (currentAuthError || !currentAuth.user) return json(401, { error: "No se pudo validar la cuenta." }, origin);

    const metadata = currentAuth.user.app_metadata || {};
    if (metadata.soundteam_must_change_password !== true) {
      return json(409, { error: "Esta cuenta no tiene una contraseña temporal pendiente." }, origin);
    }

    const expiresAt = Date.parse(String(metadata.soundteam_temp_password_expires_at || ""));
    if (!Number.isFinite(expiresAt) || expiresAt <= Date.now()) {
      return json(410, { error: "La contraseña temporal venció. Solicita al administrador una nueva clave." }, origin);
    }

    // GoTrue puede fusionar app_metadata en lugar de reemplazarlo. Borrar las
    // propiedades del objeto no garantiza que desaparezcan del usuario.
    // Dejarlas explícitamente en false/null hace que el control de acceso
    // del cliente deje de detectar una contraseña temporal pendiente.
    const nextMetadata = {
      ...metadata,
      soundteam_must_change_password: false,
      soundteam_temp_password_expires_at: null,
    };

    const { data: updatedUser, error: updateError } = await adminClient.auth.admin.updateUserById(
      caller.id,
      { password: newPassword, app_metadata: nextMetadata },
    );
    if (updateError || !updatedUser.user) {
      return json(500, { error: "No se pudo guardar la nueva contraseña y cerrar el cambio temporal." }, origin);
    }

    const { error: cleanupError } = await adminClient
      .from("soundteam_claves_temporales")
      .delete()
      .eq("user_id", caller.id);
    if (cleanupError) {
      return json(500, { error: "La contraseña se actualizó, pero no se pudo cerrar el registro temporal. Contacta al administrador." }, origin);
    }

    return json(200, {
      ok: true,
      temporaryPasswordCleared: updatedUser.user.app_metadata?.soundteam_must_change_password !== true,
    }, origin);
  }

  return json(400, { error: "Acción no reconocida." }, origin);
});
