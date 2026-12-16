#!/usr/bin/env python3
"""Nowe migracje w PR-ze mają numery wyższe niż wszystkie na `main` (docs/LEKCJE.md, L3 i L18).

`supabase db push` nie wstawia migracji z numerem niższym niż ostatnia wgrana, więc taka migracja
zatrzymuje „Wdrożenie Supabase” po merge'u. CI porównuje pliki z aktualnym `main`, nie z bazą gałęzi.

Użycie (najpierw `git fetch origin main`):
  python3 tools/check_migration_order.py origin/main
"""
from __future__ import annotations

import subprocess
import sys

from deploy_functions import MIGRATION_RE, MIGRATIONS, ROOT


def out_of_order(local: list[str], main: list[str]) -> list[str]:
    """Pliki migracji spoza `main`, których numer nie jest wyższy od najwyższego na `main`."""
    main_versions = [m.group(1) for name in main if (m := MIGRATION_RE.match(name))]
    newest = max(main_versions, default="")
    return sorted(
        name for name in set(local) - set(main)
        if (m := MIGRATION_RE.match(name)) and m.group(1) <= newest
    )


def files_at(ref: str) -> list[str]:
    """Nazwy plików w `supabase/migrations/` na podanym refie."""
    out = subprocess.run(
        ["git", "ls-tree", "--name-only", f"{ref}:supabase/migrations"],
        cwd=ROOT, check=True, capture_output=True, text=True, encoding="utf-8",
    ).stdout
    return out.splitlines()


def main(argv: list[str]) -> int:
    if len(argv) != 1 or argv[0].startswith("-"):
        print("Użycie: check_migration_order.py <ref main>", file=sys.stderr)
        return 2
    bad = out_of_order([p.name for p in MIGRATIONS.iterdir()], files_at(argv[0]))
    if bad:
        print(f"::error::Migracje z numerem nie wyższym niż na main: {', '.join(bad)}. Zmień numer na wyższy.")
        return 1
    print("OK: nowe migracje mają numery wyższe niż na main")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
