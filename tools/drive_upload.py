#!/usr/bin/env python3
"""Wysłanie debug APK do folderu na Dysku Google właścicielki (job drive-debug-apk w release.yml, ADR 0170).

  python3 tools/drive_upload.py --login client_secret.json --out ~/.secrets/drive-debug-apk.json
  python3 tools/drive_upload.py --apk build/castle_defender-0.20.0-debug.apk
  python3 tools/drive_upload.py --apk ... --dry-run   # sama nazwa pliku, bez sieci i bez klucza

--login robisz raz, na komputerze z przeglądarką: logujesz się, wybierasz folder, a skrypt sprawdza próbnym
plikiem, że może w nim zapisywać, i zapisuje dostęp do --out. Zawartość tego pliku to sekret
DRIVE_OAUTH_JSON środowiska GitHub `google-drive` (w CI) albo --key (lokalnie).
Zakres drive.file: token widzi tylko wybrany folder i pliki, które sam wgrał, a nie cały Dysk.
Plik o tej samej nazwie dostaje nową wersję zamiast kopii, więc jego link się nie zmienia.
Biblioteki Google: pip install -r tools/requirements-play.txt.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import secrets
import sys
import urllib.parse
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Any

SCOPE = "https://www.googleapis.com/auth/drive.file"
AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth"
TOKEN_URL = "https://oauth2.googleapis.com/token"
APK_MIME = "application/vnd.android.package-archive"
KEY_FIELDS = ("client_id", "client_secret", "refresh_token", "folder_id")
RETRIES = 3


def load_key(key_path: str | None) -> dict[str, str] | None:
    """Dostęp z --key albo DRIVE_OAUTH_JSON; None, gdy nie ma żadnego. ValueError przy brakach."""
    raw = Path(key_path).read_text(encoding="utf-8-sig") if key_path else os.environ.get("DRIVE_OAUTH_JSON", "")
    if not raw.strip():
        return None
    key = json.loads(raw)
    if not isinstance(key, dict) or any(not key.get(field) for field in KEY_FIELDS):
        raise ValueError("niepełny klucz")
    return key


def build_service(key: dict[str, str]) -> Any:
    from google.oauth2.credentials import Credentials
    from googleapiclient.discovery import build

    creds = Credentials(None, refresh_token=key["refresh_token"], client_id=key["client_id"],
        client_secret=key["client_secret"], token_uri=TOKEN_URL, scopes=[SCOPE])
    return build("drive", "v3", credentials=creds, cache_discovery=False)


def put_file(service: Any, folder_id: str, name: str, media: Any) -> bool:
    """Wgrywa plik do folderu; True, gdy podmienił istniejący o tej nazwie, False, gdy utworzył nowy."""
    files = service.files()
    escaped = name.replace("\\", "\\\\").replace("'", "\\'")
    query = f"name = '{escaped}' and '{folder_id}' in parents and trashed = false"
    found = files.list(q=query, fields="files(id)", pageSize=1).execute(num_retries=RETRIES).get("files", [])
    if found:
        files.update(fileId=found[0]["id"], media_body=media, fields="id").execute(num_retries=RETRIES)
        return True
    files.create(body={"name": name, "parents": [folder_id]}, media_body=media, fields="id").execute(
        num_retries=RETRIES)
    return False


def describe_error(err: Exception) -> str:
    """Krótki opis błędu bez treści odpowiedzi (logi CI są publiczne)."""
    status = getattr(err, "status_code", None)
    if status:
        return f"HTTP {status}"
    if type(err).__name__ == "RefreshError":
        return "RefreshError (token wygasł albo cofnięty: powtórz --login i podmień sekret)"
    return type(err).__name__


def auth_url(client_id: str, redirect_uri: str, state: str, verifier: str) -> str:
    """Adres logowania z wyborem folderu (Google Picker w OAuth) i PKCE."""
    digest = hashlib.sha256(verifier.encode()).digest()
    return AUTH_URL + "?" + urllib.parse.urlencode({
        "client_id": client_id,
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "scope": SCOPE,
        "access_type": "offline",
        "prompt": "consent",
        "trigger_onepick": "true",
        "allow_folder_selection": "true",
        "mimetypes": "application/vnd.google-apps.folder",
        "state": state,
        "code_challenge": base64.urlsafe_b64encode(digest).rstrip(b"=").decode(),
        "code_challenge_method": "S256",
    })


def parse_callback(params: dict[str, list[str]], state: str) -> tuple[str, str]:
    """Kod autoryzacji i id wybranego folderu z przekierowania. ValueError, gdy czegoś brakuje."""
    if not secrets.compare_digest(params.get("state", [""])[0], state):
        raise ValueError("odpowiedź nie pasuje do tego logowania")
    if "error" in params or not params.get("code"):
        raise ValueError("logowanie przerwane")
    picked = [item for item in params.get("picked_file_ids", [""])[0].split(",") if item]
    if len(picked) != 1:
        raise ValueError("wybierz dokładnie jeden folder")
    return params["code"][0], picked[0]


def wait_for_callback(server: HTTPServer) -> dict[str, list[str]]:
    """Czeka na przekierowanie z przeglądarki; pomija inne zapytania (np. favicon)."""
    while not server.params:  # type: ignore[attr-defined]
        server.handle_request()
    return server.params  # type: ignore[attr-defined]


class CallbackHandler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:  # noqa: N802 - nazwa z http.server
        params = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
        if "code" in params or "error" in params:
            self.server.params = params  # type: ignore[attr-defined]
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.end_headers()
        self.wfile.write("Gotowe, wróć do terminala.".encode())

    def log_message(self, *_args: Any) -> None:
        """Bez logów: adres przekierowania zawiera kod autoryzacji."""


def login(client_path: str, out: str) -> None:
    """Jednorazowe logowanie: zapisuje do `out` klucz z KEY_FIELDS po udanym próbnym zapisie w folderze."""
    from googleapiclient.http import MediaInMemoryUpload

    client = json.loads(Path(client_path).read_text(encoding="utf-8-sig"))["installed"]
    state, verifier = secrets.token_urlsafe(32), secrets.token_urlsafe(64)
    with HTTPServer(("127.0.0.1", 0), CallbackHandler) as server:
        server.params = {}  # type: ignore[attr-defined]
        redirect_uri = f"http://127.0.0.1:{server.server_port}"
        url = auth_url(client["client_id"], redirect_uri, state, verifier)
        print(f"Zaloguj się i wybierz folder w przeglądarce. Gdy się nie otworzy:\n{url}")
        webbrowser.open(url)
        code, folder_id = parse_callback(wait_for_callback(server), state)

    body = urllib.parse.urlencode({"client_id": client["client_id"], "client_secret": client["client_secret"],
        "code": code, "code_verifier": verifier, "grant_type": "authorization_code",
        "redirect_uri": redirect_uri}).encode()
    with urllib.request.urlopen(TOKEN_URL, data=body, timeout=30) as response:
        token = json.load(response)
    key = {"client_id": client["client_id"], "client_secret": client["client_secret"],
        "refresh_token": token["refresh_token"], "folder_id": folder_id}

    files = build_service(key).files()
    probe = files.create(body={"name": "proba-zapisu.txt", "parents": [folder_id]},
        media_body=MediaInMemoryUpload(b"ok", mimetype="text/plain"), fields="id").execute()
    files.delete(fileId=probe["id"]).execute()

    target = Path(out).expanduser()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.touch(mode=0o600)
    target.write_text(json.dumps(key), encoding="utf-8")
    print(f"Zapis w folderze działa. Dostęp zapisany w {target}: wklej zawartość do sekretu DRIVE_OAUTH_JSON.")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--apk", help="plik .apk do wysłania")
    mode.add_argument("--login", metavar="CLIENT_JSON", help="jednorazowe logowanie klientem OAuth „Desktop app”")
    parser.add_argument("--out", default="~/.secrets/drive-debug-apk.json", help="gdzie --login zapisuje dostęp")
    parser.add_argument("--name", help="nazwa na Dysku (domyślnie nazwa pliku)")
    parser.add_argument("--key", help="plik z --login (zamiast DRIVE_OAUTH_JSON)")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv)

    if args.login:
        try:
            login(args.login, args.out)
        except Exception as err:  # noqa: BLE001 - ValueError ma nasz tekst, reszta tylko typ błędu
            print(f"::error::Logowanie nieudane: {err if type(err) is ValueError else describe_error(err)}")
            return 1
        return 0

    if not Path(args.apk).is_file():
        print(f"::error::Brak pliku APK: {args.apk}")
        return 1
    name = args.name or Path(args.apk).name
    if args.dry_run:
        print(name)
        return 0
    try:
        key = load_key(args.key)
    except (OSError, ValueError) as err:
        print(f"::error::Nie da się wczytać DRIVE_OAUTH_JSON: {type(err).__name__}")
        return 1
    if key is None:
        # Błąd, nie ostrzeżenie: ktoś zatwierdził wysyłkę, więc zielony job bez pliku by mylił.
        print("::error::Brak sekretu DRIVE_OAUTH_JSON w środowisku google-drive: APK nie wysłany")
        return 1
    try:
        from googleapiclient.http import MediaFileUpload

        media = MediaFileUpload(args.apk, mimetype=APK_MIME, resumable=True)
        replaced = put_file(build_service(key), key["folder_id"], name, media)
    except Exception as err:  # noqa: BLE001 - każdy błąd API kończy job czytelnym komunikatem
        print(f"::error::Nie udało się wysłać APK na Dysk Google: {describe_error(err)}")
        return 1
    print(f"{'Podmieniono' if replaced else 'Wysłano'} {name} na Dysku Google.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
