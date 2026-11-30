#!/usr/bin/env bash
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "ERROR: ejecuta este script dentro del repositorio Git."
  exit 1
}
cd "$ROOT"

BRANCH="$(git branch --show-current)"
if [[ "$BRANCH" != "saas-multiiglesia" ]]; then
  echo "ERROR: rama actual: $BRANCH"
  echo "Este control debe ejecutarse en saas-multiiglesia."
  exit 1
fi

if [[ ! -f "supabase/drafts/README.md" ]]; then
  echo "ERROR: falta supabase/drafts/README.md."
  exit 1
fi

DRAFTS_IN_RUNNER="$(find supabase/migrations -maxdepth 1 -type f \( -iname '*draft*.sql' -o -iname '*.draft.sql' \) -print 2>/dev/null || true)"
if [[ -n "$DRAFTS_IN_RUNNER" ]]; then
  echo "ERROR: hay borradores dentro del directorio que ejecuta Supabase CLI:"
  printf '%s\n' "$DRAFTS_IN_RUNNER"
  exit 1
fi

DRAFT_COUNT="$(find supabase/drafts/migrations -maxdepth 1 -type f -name '*.sql' 2>/dev/null | wc -l | tr -d ' ')"
if [[ "$DRAFT_COUNT" -lt 1 ]]; then
  echo "ERROR: no se encontraron borradores en supabase/drafts/migrations."
  exit 1
fi

while IFS= read -r draft_file; do
  last_line="$(tail -n 1 "$draft_file" | tr -d '\r' | xargs)"
  if [[ "$last_line" != "rollback;" ]]; then
    echo "ERROR: el borrador no termina en ROLLBACK: $draft_file"
    exit 1
  fi
done < <(find supabase/drafts/migrations -maxdepth 1 -type f -name '*.sql' | sort)

# Internal selected-profile validator must never be exposed as a client RPC.
IDENTITY_DRAFT="supabase/drafts/migrations/20261129100000_membership_discovery_selected_profile_draft.sql"
if [[ -f "$IDENTITY_DRAFT" ]] && grep -Eiq 'grant[[:space:]]+execute[[:space:]]+on[[:space:]]+function[[:space:]]+public\.soundteam_validar_perfil_seleccionado' "$IDENTITY_DRAFT"; then
  echo "ERROR: el validador interno de perfil seleccionado no debe concederse a roles API."
  exit 1
fi

echo "OK: rama $BRANCH"
echo "OK: $DRAFT_COUNT borradores aislados fuera de supabase/migrations/"
echo "OK: no se ejecutó SQL ni se contactó Supabase."
echo "NOTA: este script no valida sintaxis SQL ni sustituye las pruebas en una base local desechable."

# Internal assignment/setlist authorization helpers must never be exposed.
ASSIGNMENT_DRAFT="supabase/drafts/migrations/20261129130000_assignment_rpc_v2_selected_actor_draft.sql"
SETLIST_DRAFT="supabase/drafts/migrations/20261129150000_setlist_order_rpc_v2_selected_actor_draft.sql"
for helper in soundteam_v2_actor_autorizado_servicio soundteam_v2_puede_editar_contenido_servicio; do
  if grep -Eiq "grant[[:space:]]+execute[[:space:]]+on[[:space:]]+function[[:space:]]+public[.]${helper}" "$ASSIGNMENT_DRAFT" "$SETLIST_DRAFT" 2>/dev/null; then
    echo "ERROR: el helper interno ${helper} no debe concederse a roles API."
    exit 1
  fi
done

if [[ -f "$SETLIST_DRAFT" ]]; then
  grep -q "p_actor_integrante_id bigint" "$SETLIST_DRAFT" || {
    echo "ERROR: las RPC de setlist deben recibir perfil actor explícito."
    exit 1
  }
  grep -q "servicio_asignaciones" "$SETLIST_DRAFT" || {
    echo "ERROR: la edición musical debe comprobar asignación efectiva al servicio."
    exit 1
  }
  grep -q "orden_bloques_setlist = p_orden" "$SETLIST_DRAFT" || {
    echo "ERROR: falta la mutación controlada del orden de bloques."
    exit 1
  }
fi

# Invitation lifecycle must require an explicit actor profile and preserve audit.
INVITATION_DRAFT="supabase/drafts/migrations/20261128200000_organization_invitations_draft.sql"
if [[ -f "$INVITATION_DRAFT" ]]; then
  for required in \
    "soundteam_crear_invitacion_v2" \
    "p_actor_integrante_id bigint" \
    "created_by_integrante_id" \
    "revoked_by_integrante_id" \
    "get diagnostics v_rows = row_count" \
    "'miembro', 'activo'" \
    "grant execute on function public.soundteam_aceptar_invitacion_v2(text)" \
    "rollback;"; do
    if ! grep -Fqi "$required" "$INVITATION_DRAFT"; then
      echo "ERROR: falta control de invitaciones: $required"
      exit 1
    fi
  done
  if grep -Eiq "soundteam_es_admin_plataforma" "$INVITATION_DRAFT"; then
    echo "ERROR: administración de plataforma no debe saltarse el permiso ordinario de invitaciones."
    exit 1
  fi
  if grep -Eiq "grant[[:space:]]+.*organizacion_invitaciones.*(anon|authenticated)" "$INVITATION_DRAFT"; then
    echo "ERROR: la tabla interna de invitaciones no debe exponerse directamente."
    exit 1
  fi

  for required in \
    "lower(btrim(coalesce(i.email, ''))) = v_email" \
    "'admin', 'administrador', 'lider', 'líder'" \
    "organizacion_invitaciones_token_hash_check"; do
    if ! grep -Fqi "$required" "$INVITATION_DRAFT"; then
      echo "ERROR: falta vínculo de correo/rol o validación del token: $required"
      exit 1
    fi
  done
fi

# Service management RPCs must bind the exact actor profile and avoid direct-table writes.
SERVICE_DRAFT="supabase/drafts/migrations/20261129180000_service_management_rpc_v2_selected_actor_draft.sql"
if [[ -f "$SERVICE_DRAFT" ]]; then
  for required in \
    "soundteam_crear_servicio_v2" \
    "soundteam_actualizar_datos_servicio_v2" \
    "p_actor_integrante_id bigint" \
    "soundteam_v2_actor_gestiona_sede" \
    "organizacion_id, sede_id, fecha, titulo" \
    "rollback;"; do
    if ! grep -Fqi "$required" "$SERVICE_DRAFT"; then
      echo "ERROR: falta control de gestión de servicios: $required"
      exit 1
    fi
  done
  if grep -Eiq "grant[[:space:]]+execute[[:space:]]+on[[:space:]]+function[[:space:]]+public[.]soundteam_v2_actor_gestiona_sede" "$SERVICE_DRAFT"; then
    echo "ERROR: el helper interno de gestión de sede no debe exponerse a roles API."
    exit 1
  fi
fi

# Superseded legacy RPC draft must fail closed and cannot grant implicit-profile endpoints.
LEGACY_RPC_DRAFT="supabase/drafts/migrations/20261128190000_tenant_rpc_trigger_replacements_draft.sql"
if [[ -f "$LEGACY_RPC_DRAFT" ]]; then
  grep -Fq "SUPERSEDED / QUARANTINED LEGACY DRAFT" "$LEGACY_RPC_DRAFT" || {
    echo "ERROR: el borrador legacy debe estar marcado como superseded."
    exit 1
  }
  grep -Fq "Esta operación legacy está deshabilitada" "$LEGACY_RPC_DRAFT" || {
    echo "ERROR: el resolver legacy debe fallar cerrado y exigir perfil explícito."
    exit 1
  }
  if grep -Eiq "grant[[:space:]]+execute[[:space:]]+on[[:space:]]+function[[:space:]]+public[.](postularse_servicio|retirar_postulacion_servicio|soundteam_actualizar_orden_bloques|soundteam_actualizar_servicio_asignado)" "$LEGACY_RPC_DRAFT"; then
    echo "ERROR: las RPC legacy sin perfil actor no deben exponerse."
    exit 1
  fi
  if grep -Fq "soundteam_es_admin_plataforma())" "$LEGACY_RPC_DRAFT"; then
    echo "ERROR: el administrador de plataforma no debe tener bypass de tenant."
    exit 1
  fi
fi

# Tenant policy helpers must not treat platform support as ordinary organization admin.
TENANT_HELPERS="supabase/drafts/migrations/20261128170000_tenant_authorization_helpers_draft.sql"
if [[ -f "$TENANT_HELPERS" ]]; then
  if grep -Fq "soundteam_es_admin_plataforma())" "$TENANT_HELPERS"; then
    echo "ERROR: los helpers de tenant no deben incluir bypass de plataforma."
    exit 1
  fi
fi

# Disposable PostgreSQL runtime harness must remain present and use isolated test data.
for required_file in \
  "scripts/saas-postgres-tenant-fixture.sql" \
  "scripts/saas-postgres-tenant-pre-integrity.sql" \
  "scripts/saas-postgres-tenant-tests.sql" \
  "scripts/test-saas-tenant-authorization.py"; do
  if [[ ! -s "$required_file" ]]; then
    echo "ERROR: falta el harness PostgreSQL desechable: $required_file"
    exit 1
  fi
done
grep -Fq "postgres:17" ".github/workflows/saas-branch-validation.yml" || {
  echo "ERROR: CI debe ejecutar las pruebas en PostgreSQL 17 desechable."
  exit 1
}
