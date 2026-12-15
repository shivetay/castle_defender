#!/usr/bin/env python3
"""Wgranie podpisanego AAB na ścieżkę testową w Google Play (domyślnie test wewnętrzny, ADR 0138).

Otwiera edycję, wgrywa pakiet, ustawia wydanie na ścieżce z opisem dla graczy z docs/opisy-play/X.Y.Z.md
(pl-PL, en-US i en-GB, do 500 znaków każdy) i zatwierdza edycję. Bez tego pliku opisem jest changelog,
tylko pl-PL. Przy błędzie edycja jest usuwana, więc w Play Console nic nie zostaje w połowie.
Ścieżki produkcyjnej skrypt nie obsługuje.

  python3 tools/play_upload.py --aab build/dunhold-0.18.2.aab --notes build/notes.md \\
    --player-notes docs/opisy-play/0.18.2.md
  python3 tools/play_upload.py ... --dry-run   # wypisuje wydanie, bez sieci i bez klucza

Klucz konta usługi: zawartość JSON w zmiennej PLAY_SERVICE_ACCOUNT_JSON (sekret środowiska
`google-play`) albo ścieżka w --key (lokalnie, np. ~/.secrets/play-service-account.json).
Bez klucza skrypt kończy się ostrzeżeniem i kodem 0, jak ogłoszenie na Discordzie.
Biblioteki Google: pip install -r tools/requirements-play.txt.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent))
from discord_release import clean_notes, truncate  # noqa: E402

PACKAGE = "com.shivetay.dunhold"
TRACKS = ("internal", "alpha", "beta")  # bez production: tę promujesz ręcznie w Play Console
STATUSES = ("completed", "draft")
# sekcja pliku z opisem dla graczy → języki w sklepie
NOTES_LANGUAGES = {"pl": ("pl-PL",), "en": ("en-US", "en-GB")}
NOTES_LIMIT = 500  # limit Google na „Co nowego” w jednym języku
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]


def play_notes(notes: str) -> str:
    """Opis z changelogu jako zwykły tekst dla Play: bez adresów, numerów PR-ów i znaczników nagłówków."""
    lines = [line.lstrip("#").strip() if line.startswith("#") else line for line in clean_notes(notes).splitlines()]
    return truncate("\n".join(lines).strip(), NOTES_LIMIT)


def parse_player_notes(text: str) -> dict[str, str]:
    """Sekcje `## pl` i `## en` z pliku docs/opisy-play/X.Y.Z.md; ValueError, gdy którejś brakuje albo jest pusta."""
    parts = re.split(r"^## (.+)$", text, flags=re.MULTILINE)
    sections = {name.strip(): body.strip() for name, body in zip(parts[1::2], parts[2::2])}
    if set(sections) != set(NOTES_LANGUAGES) or not all(sections.values()):
        raise ValueError("opis dla graczy musi mieć niepuste sekcje ## pl i ## en")
    return sections


def release_body(track: str, version_code: int, notes: dict[str, str], status: str, name: str | None) -> dict[str, Any]:
    """Treść tracks.update: jedno wydanie z jednym pakietem i opisem w każdym języku z `notes` (pl, en)."""
    release: dict[str, Any] = {"versionCodes": [str(version_code)], "status": status}
    if name:
        release["name"] = name
    release_notes = [{"language": language, "text": text} for section, raw in notes.items()
        if (text := play_notes(raw)) for language in NOTES_LANGUAGES[section]]
    if release_notes:
        release["releaseNotes"] = release_notes
    return {"track": track, "releases": [release]}


def load_key(key_path: str | None) -> dict[str, Any] | None:
    """Dane konta usługi z --key albo PLAY_SERVICE_ACCOUNT_JSON; None, gdy nie ma żadnego."""
    if key_path:
        with open(key_path, encoding="utf-8") as f:
            return json.load(f)
    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    return json.loads(raw) if raw else None


def build_service(info: dict[str, Any]) -> Any:
    from google.oauth2 import service_account
    from googleapiclient.discovery import build

    creds = service_account.Credentials.from_service_account_info(info, scopes=SCOPES)
    return build("androidpublisher", "v3", credentials=creds, cache_discovery=False)


def upload(service: Any, package: str, aab: str, track: str, notes: dict[str, str], status: str,
        name: str | None) -> int:
    """Wgrywa AAB i ustawia wydanie; zwraca versionCode. Przy błędzie usuwa edycję i rzuca wyjątek dalej."""
    from googleapiclient.http import MediaFileUpload

    edits = service.edits()
    edit_id = edits.insert(packageName=package, body={}).execute()["id"]
    try:
        media = MediaFileUpload(aab, mimetype="application/octet-stream", resumable=True)
        bundle = edits.bundles().upload(packageName=package, editId=edit_id, media_body=media).execute()
        version_code = int(bundle["versionCode"])
        body = release_body(track, version_code, notes, status, name)
        edits.tracks().update(packageName=package, editId=edit_id, track=track, body=body).execute()
        edits.commit(packageName=package, editId=edit_id).execute()
    except Exception:
        try:
            edits.delete(packageName=package, editId=edit_id).execute()
        except Exception:  # noqa: BLE001 - edycja i tak wygaśnie, ważniejszy jest pierwszy błąd
            pass
        raise
    return version_code


def describe_error(err: Exception) -> str:
    """Krótki opis błędu bez treści odpowiedzi (może zawierać dane konta)."""
    status = getattr(err, "status_code", None)
    reason = getattr(err, "reason", None)
    if status:
        return f"HTTP {status} {reason or ''}".strip()
    return type(err).__name__


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--aab", required=True, help="podpisany pakiet .aab")
    parser.add_argument("--notes", help="plik z opisem wydania (Markdown z changelogu), gdy nie ma --player-notes")
    parser.add_argument("--player-notes", help="plik z opisem dla graczy: sekcje ## pl i ## en")
    parser.add_argument("--track", choices=TRACKS, default="internal")
    parser.add_argument("--status", choices=STATUSES, default="completed")
    parser.add_argument("--name", help="nazwa wydania w Play Console (domyślnie nadaje ją Google)")
    parser.add_argument("--package", default=PACKAGE)
    parser.add_argument("--key", help="plik JSON konta usługi (zamiast PLAY_SERVICE_ACCOUNT_JSON)")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv)

    if not Path(args.aab).is_file():
        print(f"::error::Brak pliku AAB: {args.aab}")
        return 1
    notes: dict[str, str] = {}
    if args.player_notes and Path(args.player_notes).is_file():
        try:
            notes = parse_player_notes(Path(args.player_notes).read_text(encoding="utf-8-sig"))
        except ValueError as err:
            print(f"::error::{args.player_notes}: {err}")
            return 1
    else:
        if args.player_notes:
            print(f"::warning::Brak {args.player_notes}: opis w Google Play tylko po polsku, z changelogu",
                file=sys.stderr)
        if args.notes:
            notes = {"pl": Path(args.notes).read_text(encoding="utf-8-sig")}

    if args.dry_run:
        body = release_body(args.track, 0, notes, args.status, args.name)
        print(json.dumps(body, ensure_ascii=False, indent=2))
        return 0

    try:
        info = load_key(args.key)
    except (OSError, json.JSONDecodeError) as err:
        print(f"::error::Nie da się wczytać klucza konta usługi: {type(err).__name__}")
        return 1
    if info is None:
        print("::warning::Brak sekretu PLAY_SERVICE_ACCOUNT_JSON: pomijam wgranie do Google Play")
        return 0

    try:
        service = build_service(info)
        version_code = upload(service, args.package, args.aab, args.track, notes, args.status, args.name)
    except Exception as err:  # noqa: BLE001 - każdy błąd API kończy job czytelnym komunikatem
        print(f"::error::Nie udało się wgrać AAB do Google Play: {describe_error(err)}")
        return 1
    print(f"Wgrano versionCode {version_code} na ścieżkę {args.track} ({args.status}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
