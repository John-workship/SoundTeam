#!/usr/bin/env python3
"""Execute selected SoundTeam tenant SQL drafts against disposable PostgreSQL in CI."""
from pathlib import Path
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MIGRATIONS = ROOT / "supabase" / "drafts" / "migrations"
FILES = [
    MIGRATIONS / "20261128150000_saas_tenant_foundation_draft.sql",
    MIGRATIONS / "20261128170000_tenant_authorization_helpers_draft.sql",
]
FIXTURE = ROOT / "scripts" / "saas-postgres-tenant-fixture.sql"
TESTS = ROOT / "scripts" / "saas-postgres-tenant-tests.sql"

def run_sql(label: str, sql: str) -> None:
    command = [
        "psql", "-X", "-v", "ON_ERROR_STOP=1",
        "-h", os.environ.get("PGHOST", "localhost"),
        "-p", os.environ.get("PGPORT", "5432"),
        "-U", os.environ.get("PGUSER", "postgres"),
        "-d", os.environ.get("PGDATABASE", "soundteam_test"),
    ]
    print(f"== {label} ==", flush=True)
    subprocess.run(command, input=sql, text=True, check=True)

def committed_copy(path: Path) -> str:
    sql = path.read_text(encoding="utf-8")
    if sql.rstrip().lower().splitlines()[-1] != "rollback;":
        raise SystemExit(f"Draft not isolated by final ROLLBACK: {path.name}")
    # Safe only because this runner targets a brand-new ephemeral PostgreSQL database.
    return sql.rstrip()[:-len("rollback;")] + "commit;\n"

def main() -> None:
    run_sql("Supabase-shaped disposable fixture", FIXTURE.read_text(encoding="utf-8"))
    for path in FILES:
        run_sql(path.name + " (ephemeral commit)", committed_copy(path))
    run_sql("Tenant authorization assertions", TESTS.read_text(encoding="utf-8"))
    print("OK: tenant foundation + helper drafts executed in disposable PostgreSQL.")

if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        print(f"ERROR: PostgreSQL test command exited {exc.returncode}", file=sys.stderr)
        raise
