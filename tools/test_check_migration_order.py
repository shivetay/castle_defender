#!/usr/bin/env python3
"""Testy sprawdzianu kolejności migracji (check_migration_order.py)."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_migration_order import out_of_order  # noqa: E402

WAVES = "20270225110000_wave_rewards_status.sql"
OLDER = "20270225100000_cheaper_castle_save.sql"
NEWER = "20270225120000_cheaper_castle_save.sql"


class OrderTest(unittest.TestCase):
    def test_older_than_main_is_reported(self) -> None:
        self.assertEqual(out_of_order([OLDER, WAVES], [WAVES]), [OLDER])
        # gałąź bez najnowszego main też: porównanie idzie z main, nie z bazą gałęzi
        self.assertEqual(out_of_order([OLDER], [WAVES]), [OLDER])

    def test_same_number_is_reported(self) -> None:
        self.assertEqual(out_of_order(["20270225110000_other.sql"], [WAVES]), ["20270225110000_other.sql"])

    def test_newer_and_renamed_pass(self) -> None:
        self.assertEqual(out_of_order([WAVES, NEWER], [WAVES]), [])
        self.assertEqual(out_of_order([WAVES, NEWER], [OLDER, WAVES]), [])

    def test_no_new_migrations_and_readme(self) -> None:
        self.assertEqual(out_of_order([OLDER, WAVES, "README.md"], [OLDER, WAVES]), [])


if __name__ == "__main__":
    unittest.main()
