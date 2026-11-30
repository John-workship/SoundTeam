#!/usr/bin/env bash
set -euo pipefail

EXPECTED_BRANCH="saas-multiiglesia"
CURRENT_BRANCH="$(git branch --show-current 2>/dev/null || true)"

echo "SoundTeam SaaS — preflight local sin costo"
echo "========================================"

if [[ "$CURRENT_BRANCH" != "$EXPECTED_BRANCH" ]]; then
  echo "ERROR: rama actual: ${CURRENT_BRANCH:-desconocida}; se requiere $EXPECTED_BRANCH."
  exit 2
fi
echo "OK: rama $CURRENT_BRANCH"

if command -v docker >/dev/null 2>&1; then
  echo "Docker: $(docker --version)"
  if docker info >/dev/null 2>&1; then
    echo "OK: daemon Docker disponible."
  else
    echo "PENDIENTE: Docker está instalado, pero el daemon no está iniciado o no es accesible."
  fi
else
  echo "PENDIENTE: Docker no está instalado."
fi

if command -v supabase >/dev/null 2>&1; then
  echo "Supabase CLI: $(supabase --version)"
else
  echo "PENDIENTE: Supabase CLI no está instalado."
fi

if [[ -f "supabase/config.toml" ]]; then
  echo "Configuración local: existe supabase/config.toml (requiere revisión antes de iniciar)."
else
  echo "Configuración local: todavía no existe supabase/config.toml."
fi

if [[ -d "supabase/migrations" ]]; then
  count="$(find supabase/migrations -maxdepth 1 -type f -name '*.sql' | wc -l | tr -d ' ')"
  echo "Migraciones versionadas: $count"
fi

if [[ -d "supabase/drafts/migrations" ]]; then
  drafts="$(find supabase/drafts/migrations -maxdepth 1 -type f -name '*.sql' | wc -l | tr -d ' ')"
  echo "Borradores SaaS aislados: $drafts (NO ejecutar)"
fi

echo
echo "Este preflight no instala paquetes, no inicia Supabase, no enlaza proyectos,"
echo "no lee ni imprime variables de entorno y no se conecta a ninguna base de datos."
echo "No copies credenciales de producción al entorno local."
