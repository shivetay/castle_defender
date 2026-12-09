#!/usr/bin/env python3
"""Wdrożenie Edge Functions z repo na projekt Supabase (workflow deploy-supabase.yml, ADR 0124).

Bez Supabase CLI i bez dodatkowych zależności: Management API (`api.supabase.com`) z tokenem
z sekretu `SUPABASE_ACCESS_TOKEN`. Kolejność:
  1. Wybór funkcji: zmienione w `supabase/functions/<nazwa>/` między --before i --after. Zmiana
     w `_shared/` albo w `supabase/config.toml` (verify_jwt) wdraża wszystkie, bo każda paczka ma
     kopię wspólnego kodu. Brak --before (pierwszy push, zerowy SHA) albo --all też wdraża wszystkie.
  2. Blokada migracji: każda migracja z `supabase/migrations/` musi być już wgrana na projekt.
     Migracje wgrywa wcześniejszy krok workflow (`supabase db push`); funkcja wdrożona przed migracją wołałaby RPC, którego
     jeszcze nie ma, więc wtedy skrypt kończy się błędem i niczego nie wdraża.
  3. Wdrożenie każdej funkcji: `<nazwa>/index.ts` (i inne pliki z jej katalogu) oraz `_shared/*.ts`,
     z verify_jwt z `supabase/config.toml` (domyślnie true, np. attack_push ma false).

Do logów idą tylko nazwy funkcji, wersje migracji i kody HTTP: nigdy token ani treść odpowiedzi.

Użycie:
  python3 tools/deploy_functions.py --ref <project-ref> --before <sha> --after <sha> [--all] [--dry-run]
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import tomllib
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FUNCTIONS = ROOT / "supabase" / "functions"
MIGRATIONS = ROOT / "supabase" / "migrations"
CONFIG = ROOT / "supabase" / "config.toml"
API = "https://api.supabase.com/v1"
SHARED = "_shared"
REF_RE = re.compile(r"^[a-z0-9]{20}$")
SHA_RE = re.compile(r"^[0-9a-f]{7,40}$")
MIGRATION_RE = re.compile(r"^(\d{14})_[a-z0-9_]+\.sql$")


def local_functions(functions_dir: Path = FUNCTIONS) -> list[str]:
    """Nazwy funkcji w repo: katalogi z `index.ts`, bez `_shared`."""
    return sorted(
        p.name for p in functions_dir.iterdir()
        if p.is_dir() and p.name != SHARED and (p / "index.ts").is_file()
    )


def changed_functions(paths: list[str], all_functions: list[str]) -> list[str]:
    """Funkcje do wdrożenia ze zmienionych ścieżek (względem korzenia repo)."""
    known = set(all_functions)
    out: set[str] = set()
    for path in paths:
        if path == "supabase/config.toml":
            return sorted(known)
        parts = path.split("/")
        if len(parts) < 4 or parts[0] != "supabase" or parts[1] != "functions":
            continue
        if parts[2] == SHARED:
            return sorted(known)
        if parts[2] in known:
            out.add(parts[2])
    return sorted(out)


def local_migrations(migrations_dir: Path = MIGRATIONS) -> list[str]:
    """Wersje (znacznik czasu z nazwy pliku) migracji w repo."""
    out: list[str] = []
    for p in migrations_dir.iterdir():
        m = MIGRATION_RE.match(p.name)
        if m:
            out.append(m.group(1))
    return sorted(out)


def remote_versions(data: object) -> set[str]:
    """Wersje z odpowiedzi `GET /projects/{ref}/database/migrations` (lista obiektów z `version`)."""
    rows = data.get("migrations", []) if isinstance(data, dict) else data
    if not isinstance(rows, list):
        raise ValueError("zła odpowiedź listy migracji")
    return {str(r["version"]) for r in rows if isinstance(r, dict) and "version" in r}


def missing_migrations(local: list[str], remote: set[str]) -> list[str]:
    """Migracje z repo, których nie ma na projekcie."""
    return [v for v in local if v not in remote]


def verify_jwt_map(config_path: Path = CONFIG) -> dict[str, bool]:
    """verify_jwt z sekcji `[functions.<nazwa>]` w config.toml; brak wpisu oznacza true."""
    if not config_path.is_file():
        return {}
    with config_path.open("rb") as f:
        cfg = tomllib.load(f)
    out: dict[str, bool] = {}
    for name, section in (cfg.get("functions") or {}).items():
        if isinstance(section, dict) and isinstance(section.get("verify_jwt"), bool):
            out[name] = section["verify_jwt"]
    return out


def bundle(name: str, functions_dir: Path = FUNCTIONS) -> list[tuple[str, bytes]]:
    """Pliki paczki: wszystko z katalogu funkcji i `_shared/*.ts`, ze ścieżkami jak w repo."""
    files: list[tuple[str, bytes]] = []
    for sub in (name, SHARED):
        base = functions_dir / sub
        if not base.is_dir():
            continue
        for p in sorted(base.rglob("*")):
            if p.is_file() and p.suffix in (".ts", ".json"):
                files.append((p.relative_to(functions_dir).as_posix(), p.read_bytes()))
    return files


def multipart(metadata: dict, files: list[tuple[str, bytes]], boundary: str) -> bytes:
    """Treść multipart/form-data: część `metadata` (JSON) i części `file` z nazwami ścieżek."""
    out = bytearray()
    def part(headers: str, body: bytes) -> None:
        out.extend(f"--{boundary}\r\n{headers}\r\n\r\n".encode())
        out.extend(body)
        out.extend(b"\r\n")
    part('Content-Disposition: form-data; name="metadata"\r\nContent-Type: application/json',
         json.dumps(metadata).encode())
    for fname, data in files:
        part(f'Content-Disposition: form-data; name="file"; filename="{fname}"\r\n'
             "Content-Type: application/typescript", data)
    out.extend(f"--{boundary}--\r\n".encode())
    return bytes(out)


def _request(method: str, url: str, token: str, body: bytes | None = None,
             content_type: str | None = None) -> tuple[int, bytes]:
    headers = {"Authorization": f"Bearer {token}", "User-Agent": "castle-defender-ci"}
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=body, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=120) as res:
            return res.status, res.read()
    except urllib.error.HTTPError as e:
        return e.code, b""


def fetch_remote_migrations(ref: str, token: str) -> set[str]:
    status, body = _request("GET", f"{API}/projects/{ref}/database/migrations", token)
    if status != 200:
        raise RuntimeError(f"lista migracji: HTTP {status}")
    return remote_versions(json.loads(body))


def deploy(ref: str, token: str, name: str, verify_jwt: bool) -> int:
    files = bundle(name)
    metadata = {"name": name, "entrypoint_path": f"{name}/index.ts", "verify_jwt": verify_jwt}
    boundary = uuid.uuid4().hex
    body = multipart(metadata, files, boundary)
    status, _ = _request("POST", f"{API}/projects/{ref}/functions/deploy?slug={name}", token, body,
                         f"multipart/form-data; boundary={boundary}")
    return status


def git_changed(before: str, after: str) -> list[str]:
    out = subprocess.run(["git", "diff", "--name-only", before, after, "--", "supabase/"],
                         cwd=ROOT, check=True, capture_output=True, text=True).stdout
    return [line for line in out.splitlines() if line]


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Wdrożenie Edge Functions na projekt Supabase")
    ap.add_argument("--ref", required=True)
    ap.add_argument("--before", default="")
    ap.add_argument("--after", default="HEAD")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args(argv)

    if not REF_RE.match(args.ref):
        print("::error::zły project-ref")
        return 2
    everything = local_functions()
    before = args.before if SHA_RE.match(args.before) and set(args.before) != {"0"} else ""
    if args.all or not before:
        names = everything
    else:
        names = changed_functions(git_changed(before, args.after), everything)
    if not names:
        print("Brak zmian w funkcjach: nic do wdrożenia")
        return 0
    jwt = verify_jwt_map()
    print("Funkcje do wdrożenia: " + ", ".join(names))
    if args.dry_run:
        for n in names:
            print(f"  {n}: verify_jwt={jwt.get(n, True)}, pliki: {', '.join(f for f, _ in bundle(n))}")
        return 0

    token = os.environ.get("SUPABASE_ACCESS_TOKEN", "")
    if not token:
        print("::error::brak sekretu SUPABASE_ACCESS_TOKEN")
        return 2
    missing = missing_migrations(local_migrations(), fetch_remote_migrations(args.ref, token))
    if missing:
        print("::error::Na projekcie brakuje migracji z repo: " + ", ".join(missing)
              + ". Najpierw `supabase db push` (za zgodą właścicielki), potem uruchom ten workflow ponownie.")
        return 1

    failed: list[str] = []
    for n in names:
        status = deploy(args.ref, token, n, jwt.get(n, True))
        ok = 200 <= status < 300
        print(f"{n}: {'wdrożona' if ok else 'BŁĄD'} (HTTP {status})")
        if not ok:
            failed.append(n)
    if failed:
        print("::error::Nie wdrożono: " + ", ".join(failed))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
