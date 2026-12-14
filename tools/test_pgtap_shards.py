#!/usr/bin/env python3
"""Podział testów pgTAP na części (PGTAP_SHARD w .github/scripts/run_pgtap.sh), bez Postgresa.
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import os
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / ".github" / "scripts" / "run_pgtap.sh"
TESTS = ROOT / "supabase" / "tests" / "database"
SHARDS = 4  # tyle, ile w matrix joba pgtap w ci.yml


def listed(shard: str) -> subprocess.CompletedProcess[str]:
    env = {**os.environ, "PGTAP_SHARD": shard, "PGTAP_LIST": "1", "LOG_DIR": str(ROOT / "build" / "logs")}
    return subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True, encoding="utf-8")


def files(shard: str) -> list[str]:
    out = listed(shard)
    if out.returncode != 0:
        raise AssertionError(out.stderr)
    return [line.rsplit("/", 1)[-1] for line in out.stdout.splitlines()[1:] if line.strip()]


@unittest.skipIf(shutil.which("bash") is None, "brak bash")
class PgtapShardsTest(unittest.TestCase):
    def test_shards_cover_every_test_once(self) -> None:
        parts = [files(f"{k}/{SHARDS}") for k in range(1, SHARDS + 1)]
        every = sorted(p.name for p in TESTS.glob("*.sql"))
        joined = sorted(f for part in parts for f in part)
        self.assertEqual(joined, every)
        self.assertTrue(all(parts), "każda część ma testy")

    def test_without_shard_runs_everything(self) -> None:
        self.assertEqual(sorted(files("1/1")), sorted(p.name for p in TESTS.glob("*.sql")))

    def test_bad_shard_rejected(self) -> None:
        for bad in ("0/4", "5/4", "4", "a/b", "1/0"):
            self.assertNotEqual(listed(bad).returncode, 0, bad)

    def test_ci_matrix_matches(self) -> None:
        ci = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
        self.assertIn(f"PGTAP_SHARD: ${{{{ matrix.shard }}}}/{SHARDS}", ci)
        self.assertIn("shard: [" + ", ".join(str(k) for k in range(1, SHARDS + 1)) + "]", ci)


if __name__ == "__main__":
    unittest.main()
