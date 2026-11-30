#!/usr/bin/env python3
"""Execute selected SoundTeam tenant SQL drafts against disposable PostgreSQL in CI."""
from pathlib import Path
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MIGRATIONS = ROOT / "supabase" / "drafts" / "migrations"
# Apply the reviewed dependency chain only inside the ephemeral CI database.
# The quarantined implicit-profile legacy artifact is intentionally excluded.
FILES = [
    MIGRATIONS / "20261128150000_saas_tenant_foundation_draft.sql",
    MIGRATIONS / "20261130090000_legacy_principal_site_normalization_draft.sql",
    MIGRATIONS / "20261128170000_tenant_authorization_helpers_draft.sql",
    MIGRATIONS / "20261128213000_selected_profile_authorization_helpers_draft.sql",
    MIGRATIONS / "20261128200000_organization_invitations_draft.sql",
    MIGRATIONS / "20261128220000_tenant_relational_integrity_draft.sql",
    MIGRATIONS / "20261128223000_multiprofile_unique_indexes_draft.sql",
    MIGRATIONS / "20261129100000_membership_discovery_selected_profile_draft.sql",
    MIGRATIONS / "20261128235000_service_assignments_normalized_draft.sql",
    MIGRATIONS / "20261129130000_assignment_rpc_v2_selected_actor_draft.sql",
    MIGRATIONS / "20261129150000_setlist_order_rpc_v2_selected_actor_draft.sql",
    MIGRATIONS / "20261129180000_service_management_rpc_v2_selected_actor_draft.sql",
    MIGRATIONS / "20261129200000_tenant_read_rpcs_selected_actor_draft.sql",
    MIGRATIONS / "20261129210000_tenant_team_read_rpc_selected_actor_draft.sql",
    MIGRATIONS / "20261129220000_service_chat_rpc_selected_actor_draft.sql",
    MIGRATIONS / "20261130010000_repertoire_team_mutation_rpc_selected_actor_draft.sql",
    MIGRATIONS / "20261130020000_site_admin_role_scope_draft.sql",
    MIGRATIONS / "20261130030000_selected_profile_personal_data_draft.sql",
    MIGRATIONS / "20261130040000_password_reset_selected_actor_draft.sql",
    MIGRATIONS / "20261130050000_member_suspension_selected_actor_draft.sql",
    MIGRATIONS / "20261130060000_service_archive_selected_actor_draft.sql",
    MIGRATIONS / "20261130070000_invitation_revoke_by_profile_draft.sql",
    MIGRATIONS / "20261130080000_rls_tenant_cutover_draft.sql",
    MIGRATIONS / "20261130100000_tenant_aware_service_maintenance_draft.sql",
]
FIXTURE = ROOT / "scripts" / "saas-postgres-tenant-fixture.sql"
PRE_INTEGRITY = ROOT / "scripts" / "saas-postgres-tenant-pre-integrity.sql"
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
    for index, path in enumerate(FILES):
        if index == 1:
            run_sql("Tenant backfill assertions", (ROOT / "scripts" / "saas-postgres-backfill-assertions.sql").read_text(encoding="utf-8"))
        if index == 2:
            run_sql("Second-tenant fixture before composite constraints", PRE_INTEGRITY.read_text(encoding="utf-8"))
        run_sql(path.name + " (ephemeral commit)", committed_copy(path))
    run_sql("Tenant authorization assertions", TESTS.read_text(encoding="utf-8"))
    run_sql("Tenant-aware service maintenance assertions", (ROOT / "scripts" / "saas-postgres-cron-tests.sql").read_text(encoding="utf-8"))
    # Seed a fifth historical key only after the main count-sensitive suite.
    run_sql("Legacy principal site regression seed", (ROOT / "scripts" / "saas-postgres-legacy-site-seed.sql").read_text(encoding="utf-8"))
    normalization = MIGRATIONS / "20261130090000_legacy_principal_site_normalization_draft.sql"
    run_sql("Legacy principal site normalization (repeatability)", committed_copy(normalization))
    run_sql("Legacy principal site regression assertions", (ROOT / "scripts" / "saas-postgres-legacy-site-assertions.sql").read_text(encoding="utf-8"))
    print("OK: tenant foundation + helper drafts + legacy site normalization executed in disposable PostgreSQL.")

if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        print(f"ERROR: PostgreSQL test command exited {exc.returncode}", file=sys.stderr)
        raise
