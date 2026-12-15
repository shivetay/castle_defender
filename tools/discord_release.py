#!/usr/bin/env python3
"""Ogłoszenie wydania na kanale #patch-notes serwera Dunholm (webhook Discorda).

Wysyła tytuł wydania i angielski opis dla graczy (sekcja `## en` z docs/opisy-play/X.Y.Z.md)
bez żadnych adresów: znika każdy URL, linki Markdowna
zostają samym tekstem, a numery PR-ów i issue „(#123)” są usuwane, żeby nic nie prowadziło do repo.

  python3 tools/discord_release.py --title "Castle Defender 0.19.0" --notes docs/opisy-play/0.19.0.md
  python3 tools/discord_release.py ... --dry-run   # wypisuje JSON, nic nie wysyła

Adres webhooka tylko ze zmiennej DISCORD_RELEASE_WEBHOOK (sekret repozytorium), nigdy w logach.
Bez zmiennej skrypt kończy się ostrzeżeniem i kodem 0, żeby brak webhooka nie blokował wydania.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request

EMBED_DESCRIPTION_LIMIT = 4096
EMBED_TITLE_LIMIT = 256
NOTES_SECTIONS = {"pl", "en"}  # sekcje pliku z opisem dla graczy
EMBED_COLOR = 0xC9A227  # złoto roli Lord z konfiguracji serwera
WEBHOOK_PREFIXES = ("https://discord.com/api/webhooks/", "https://discordapp.com/api/webhooks/")

_MD_LINK = re.compile(r"!?\[([^\]]*)\]\([^)]*\)")
_AUTOLINK = re.compile(r"<(?:https?|ftp)://[^>]*>")
_URL = re.compile(r"(?:https?|ftp)://\S+|\bwww\.\S+")
_REF_GROUP = re.compile(r"\s*\((?:\s*[\w.-]+/[\w.-]+)?#\d+(?:\s*,\s*(?:[\w.-]+/[\w.-]+)?#\d+)*\s*\)")
_REF_BARE = re.compile(r"(?<![\w#])(?:[\w.-]+/[\w.-]+)?#\d+\b")
_SPACES = re.compile(r"[ \t]{2,}")


def parse_player_notes(text: str) -> dict[str, str]:
    """Sekcje `## pl` i `## en` z pliku docs/opisy-play/X.Y.Z.md; ValueError, gdy którejś brakuje albo jest pusta."""
    parts = re.split(r"^## (.+)$", text, flags=re.MULTILINE)
    sections = {name.strip(): body.strip() for name, body in zip(parts[1::2], parts[2::2])}
    if set(sections) != NOTES_SECTIONS or not all(sections.values()):
        raise ValueError("opis dla graczy musi mieć niepuste sekcje ## pl i ## en")
    return sections


def clean_notes(text: str) -> str:
    """Opis wydania bez adresów i odnośników do repozytorium."""
    text = _MD_LINK.sub(r"\1", text)
    text = _AUTOLINK.sub("", text)
    text = _URL.sub("", text)
    text = _REF_GROUP.sub("", text)
    text = _REF_BARE.sub("", text)
    lines = [_SPACES.sub(" ", line).rstrip() for line in text.splitlines()]
    out: list[str] = []
    for line in lines:
        if line.strip() in ("-", "*"):
            continue  # punkt listy, w którym był sam link
        if not line and out and not out[-1]:
            continue
        out.append(line)
    return "\n".join(out).strip()


def truncate(text: str, limit: int) -> str:
    if len(text) <= limit:
        return text
    cut = text[: limit - 1]
    newline = cut.rfind("\n")
    if newline > limit // 2:
        cut = cut[:newline]
    return cut.rstrip() + "\n…"


def build_payload(title: str, notes: str, prerelease: bool) -> dict:
    description = clean_notes(notes) or "A new version of the game is out."
    clean_title = clean_notes(title) or "Castle Defender"
    if prerelease:
        clean_title += " (beta)"
    return {
        "username": "Dunholm",
        "allowed_mentions": {"parse": []},
        "embeds": [
            {
                "title": truncate(clean_title, EMBED_TITLE_LIMIT),
                "description": truncate(description, EMBED_DESCRIPTION_LIMIT),
                "color": EMBED_COLOR,
            }
        ],
    }


def post(webhook: str, payload: dict) -> None:
    request = urllib.request.Request(
        webhook,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "User-Agent": "castle-defender-release"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        if response.status not in (200, 204):
            raise RuntimeError(f"Discord odpowiedział kodem {response.status}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--title", required=True)
    parser.add_argument("--notes", required=True, help="plik z opisem dla graczy: sekcje ## pl i ## en, wysyłana jest en")
    parser.add_argument("--prerelease", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv)

    with open(args.notes, encoding="utf-8") as f:
        text = f.read()
    try:
        notes = parse_player_notes(text)["en"]
    except ValueError as err:
        print(f"::error::{args.notes}: {err}")
        return 1
    payload = build_payload(args.title, notes, args.prerelease)
    if args.dry_run:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return 0

    webhook = os.environ.get("DISCORD_RELEASE_WEBHOOK", "").strip()
    if not webhook:
        print("::warning::Brak sekretu DISCORD_RELEASE_WEBHOOK: pomijam ogłoszenie na Discordzie")
        return 0
    if not webhook.startswith(WEBHOOK_PREFIXES):
        print("::error::DISCORD_RELEASE_WEBHOOK nie jest adresem webhooka Discorda")
        return 1
    try:
        post(webhook, payload)
    except (urllib.error.URLError, RuntimeError) as err:
        # Bez adresu webhooka w logu: komunikat HTTPError go nie zawiera, URLError podaje tylko powód.
        reason = getattr(err, "code", None) or getattr(err, "reason", None) or err
        print(f"::error::Nie udało się wysłać ogłoszenia na Discorda: {reason}")
        return 1
    print("Ogłoszenie wydania wysłane na Discorda.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
