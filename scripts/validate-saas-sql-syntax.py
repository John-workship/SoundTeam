#!/usr/bin/env python3
"""Parse every isolated SQL draft with PostgreSQL's parser (not a runtime test)."""
from pathlib import Path
import sys

try:
    from pglast import parse_sql
except ImportError as exc:
    raise SystemExit("Falta pglast; instala requirements de CI.") from exc

root = Path(__file__).resolve().parents[1]
draft_dir = root / "supabase" / "drafts" / "migrations"
files = sorted(draft_dir.glob("*.sql")) + [
    root / "scripts" / "saas-postgres-tenant-fixture.sql",
    root / "scripts" / "saas-postgres-tenant-pre-integrity.sql",
    root / "scripts" / "saas-postgres-tenant-tests.sql",
]
files = [path for path in files if path.is_file()]
if not files:
    raise SystemExit("ERROR: no hay SQL para validar.")

errors = []
statements = 0
for path in files:
    sql = path.read_text(encoding="utf-8")
    try:
        parsed = parse_sql(sql)
        if not parsed:
            raise ValueError("archivo vacío o sin sentencias")
        statements += len(parsed)
    except Exception as exc:  # parser exception includes source position
        errors.append((path.relative_to(root), str(exc)))

if errors:
    for path, error in errors:
        print(f"ERROR {path}: {error}", file=sys.stderr)
    raise SystemExit(1)

print(f"OK: {len(files)} archivos SQL PostgreSQL parseados; {statements} sentencias.")
print("LÍMITE: parseo sintáctico exterior; no compila PL/pgSQL ni resuelve tablas, columnas, roles o ACL.")
