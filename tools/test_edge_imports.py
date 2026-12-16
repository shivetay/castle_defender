#!/usr/bin/env python3
"""Importy między plikami Edge Functions: każda importowana nazwa istnieje w pliku źródłowym (LEKCJE, L15).

CI nie ma Deno, więc brak eksportu wychodził dopiero na serwerze: funkcja nie startowała.
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

FUNCTIONS = Path(__file__).resolve().parent.parent / "supabase" / "functions"
IMPORT = re.compile(r'import\s+(?:type\s+)?\{([^}]*)\}\s*from\s*"(\.[^"]+)"', re.S)
EXPORT = re.compile(r"^export\s+(?:async\s+)?(?:function|const|let|class|type|interface|enum)\s+(\w+)", re.M)


def missing_exports(source: str, folder: Path) -> list[str]:
    """Importy z lokalnych plików, których plik źródłowy nie eksportuje (albo go nie ma)."""
    out: list[str] = []
    for names, path in IMPORT.findall(source):
        target = folder / path
        exported = set(EXPORT.findall(target.read_text(encoding="utf-8"))) if target.is_file() else set()
        for name in names.split(","):
            name = re.sub(r"^type\s+", "", name.strip()).split(" as ")[0].strip()
            if name and name not in exported:
                out.append(f"{path}: {name}")
    return out


class EdgeImportsTest(unittest.TestCase):
    def test_every_local_import_exists(self) -> None:
        checked = 0
        for file in sorted(FUNCTIONS.rglob("*.ts")):
            source = file.read_text(encoding="utf-8")
            checked += len(IMPORT.findall(source))
            with self.subTest(file=str(file.relative_to(FUNCTIONS))):
                self.assertEqual(missing_exports(source, file.parent), [])
        self.assertGreater(checked, 10)

    def test_detects_missing_name(self) -> None:
        source = 'import { notifyDue, noSuchThing } from "../_shared/fcm.ts";'
        self.assertEqual(missing_exports(source, FUNCTIONS / "attack_push"), ["../_shared/fcm.ts: noSuchThing"])


if __name__ == "__main__":
    unittest.main()
