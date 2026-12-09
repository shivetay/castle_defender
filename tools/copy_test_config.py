#!/usr/bin/env python3
"""Kopia konfiguracji z produkcji do bazy testowej, bez danych graczy (ADR 0124).

Schemat bazy testowej pochodzi z migracji w repo. Ten skrypt przenosi tylko tabele z listy
dozwolonych (CONFIG_TABLES): ustawienia, wersje, flagi, boty, sezony, sklep, Dar władcy i wieści.
Lista jest dozwolona, nie zakazana: nowa tabela z danymi graczy nie trafi na test przez przypadek.
Kolumny `updated_by` (id konta admina w auth.users) idą jako NULL.

Przebieg:
  1. Produkcja, sesja tylko do odczytu: `COPY (SELECT ...) TO STDOUT` każdej tabeli do pliku
     w katalogu tymczasowym (prawa 0700, kasowany na końcu).
  2. Test, jedna transakcja: TRUNCATE ... RESTART IDENTITY CASCADE tabel z listy (czyści też
     zależne dane testowych graczy: ataki na boty, odbiory sklepu, wyniki sezonów), wczytanie
     plików, ustawienie sekwencji na max(id).

Adresy baz tylko ze zmiennych środowiskowych PROD_DATABASE_URL i TEST_DATABASE_URL (nie z argumentów,
nie z repo). Do logów idą nazwy tabel i liczby wierszy, nigdy adresy ani dane.
Bez lokalnego `psql` skrypt użyje obrazu Dockera postgres:17-alpine.

Użycie:
  PROD_DATABASE_URL=... TEST_DATABASE_URL=... python3 tools/copy_test_config.py [--dry-run]
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PROD_REF = "wabeqpqrllwolhsceycd"  # castle_defender (produkcja)
TEST_REF = "zghohibhwpkqmfdiqizq"  # projekt testowy
DOCKER_IMAGE = "postgres:17-alpine"

# Kolejność ma znaczenie: tabela nadrzędna przed podrzędną (shop_groups przed shop_offers).
CONFIG_TABLES: tuple[str, ...] = (
    "private.settings",
    "private.sim_versions",
    "public.client_versions",
    "public.feature_flags",
    "public.bot_castles",
    "public.seasons",
    "public.shop_groups",
    "public.shop_offers",
    "public.login_reward_settings",
    "public.news",
)
# Kolumny wskazujące konto (admina) w auth.users: na test idą jako NULL.
BLANK_COLUMNS: tuple[str, ...] = ("updated_by",)


class ConfigError(Exception):
    pass


def check_urls(prod_url: str, test_url: str) -> None:
    """Zabezpieczenie przed odwróceniem kierunku: kopiujemy tylko prod → test."""
    if not prod_url or not test_url:
        raise ConfigError("ustaw PROD_DATABASE_URL i TEST_DATABASE_URL")
    if PROD_REF not in prod_url:
        raise ConfigError(f"PROD_DATABASE_URL nie wskazuje projektu produkcyjnego ({PROD_REF})")
    if TEST_REF not in test_url:
        raise ConfigError(f"TEST_DATABASE_URL nie wskazuje projektu testowego ({TEST_REF})")
    if PROD_REF in test_url:
        raise ConfigError("TEST_DATABASE_URL wskazuje produkcję: odmawiam zapisu")


def export_query(table: str) -> str:
    """SELECT tabeli z wyzerowanymi kolumnami BLANK_COLUMNS, w kolejności kolumn tabeli."""
    strip = "".join(f" - '{c}'" for c in BLANK_COLUMNS)
    return (
        f"select (jsonb_populate_record(null::{table}, to_jsonb(t){strip})).* "
        f"from {table} t"
    )


def file_name(table: str) -> str:
    return table.replace(".", "__") + ".copy"


def export_script(tables: tuple[str, ...], workdir: str) -> str:
    lines = ["\\set ON_ERROR_STOP on", "set default_transaction_read_only = on;"]
    for table in tables:
        lines.append(f"\\copy ({export_query(table)}) to '{workdir}/{file_name(table)}'")
    return "\n".join(lines) + "\n"


def import_script(tables: tuple[str, ...], workdir: str) -> str:
    quoted = ", ".join(tables)
    array = ", ".join(f"'{t}'" for t in tables)
    lines = [
        "\\set ON_ERROR_STOP on",
        "begin;",
        # Bez wyzwalaczy i sprawdzania FK przy wczytywaniu (spójność daje kolejność i źródło).
        "set local session_replication_role = replica;",
        f"truncate {quoted} restart identity cascade;",
    ]
    for table in tables:
        lines.append(f"\\copy {table} from '{workdir}/{file_name(table)}'")
    lines.append(
        "do $$ declare r record; s text; begin "
        "for r in select table_schema, table_name, column_name from information_schema.columns "
        f"where table_schema || '.' || table_name = any (array[{array}]) loop "
        "s := pg_get_serial_sequence(format('%I.%I', r.table_schema, r.table_name), r.column_name); "
        "if s is not null then execute format("
        "'select setval(%L, coalesce((select max(%I) from %I.%I), 0) + 1, false)', "
        "s, r.column_name, r.table_schema, r.table_name); end if; end loop; end $$;"
    )
    for table in tables:
        lines.append(f"select '{table}' as tabela, count(*) as wiersze from {table};")
    lines.append("commit;")
    return "\n".join(lines) + "\n"


def psql_command(url_var: str, script: str, workdir: str, local_psql: str | None) -> list[str]:
    """Polecenie psql z adresem ze zmiennej środowiskowej (wartość nie trafia do argumentów hosta)."""
    inner = f'psql -X -q -At -f "{script}" "${url_var}"'
    if local_psql:
        return ["sh", "-c", inner]
    return [
        "docker", "run", "--rm", "-e", url_var,
        "-v", f"{workdir}:{workdir}", DOCKER_IMAGE, "sh", "-c", inner,
    ]


def run(dry_run: bool) -> int:
    prod_url = os.environ.get("PROD_DATABASE_URL", "")
    test_url = os.environ.get("TEST_DATABASE_URL", "")
    check_urls(prod_url, test_url)
    local_psql = shutil.which("psql")
    if not local_psql and not shutil.which("docker"):
        raise ConfigError("brak psql i dockera")
    print("Tabele:", ", ".join(CONFIG_TABLES))
    if dry_run:
        print("--dry-run: nic nie kopiuję")
        return 0
    with tempfile.TemporaryDirectory(prefix="cd_test_config_") as workdir:
        os.chmod(workdir, 0o700)
        export_file = Path(workdir) / "export.sql"
        import_file = Path(workdir) / "import.sql"
        export_file.write_text(export_script(CONFIG_TABLES, workdir))
        import_file.write_text(import_script(CONFIG_TABLES, workdir))
        print("1/2 Odczyt z produkcji (tylko odczyt)…")
        subprocess.run(
            psql_command("PROD_DATABASE_URL", str(export_file), workdir, local_psql), check=True
        )
        print("2/2 Zapis do bazy testowej…")
        subprocess.run(
            psql_command("TEST_DATABASE_URL", str(import_file), workdir, local_psql), check=True
        )
    print("Gotowe.")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="tylko sprawdź adresy i pokaż tabele")
    args = parser.parse_args(argv)
    try:
        return run(args.dry_run)
    except ConfigError as e:
        print(f"copy_test_config: {e}", file=sys.stderr)
        return 2
    except subprocess.CalledProcessError as e:
        print(f"copy_test_config: psql zakończył się kodem {e.returncode}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
