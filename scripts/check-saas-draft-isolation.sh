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
  if grep -Eiq "grant[[:space:]]+execute[[:space:]]+on[[:space:]]+function[[:space:]]+public\\.${helper}" "$ASSIGNMENT_DRAFT" "$SETLIST_DRAFT" 2>/dev/null; then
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
