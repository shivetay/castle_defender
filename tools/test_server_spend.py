#!/usr/bin/env python3
"""Strażnik: każdy wydatek surowców w grze ma odpowiednik w bilansie serwera (docs/LEKCJE.md, L5).

Serwer odrzuca zapis zamku, w którym zapas spadł bez znanego mu wydatku (`economy_hidden`), a telefon przywraca
wtedy zamek z serwera. Test czyta kod gry i migracje, bez Godota i bazy.
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MIGRATIONS = ROOT / "supabase" / "migrations"
DB_TESTS = ROOT / "supabase" / "tests" / "database"

# "plik:funkcja" w grze -> (funkcja serwera, która zna ten wydatek, test pgTAP zapisu zamku z tym wydatkiem).
# Nowy wydatek: najpierw migracja i test pgTAP, potem wpis tutaj. Wpis bez nich tylko ukrywa błąd.
COUNTED = {
    "scripts/ui/defense_panel.gd:tap_trap": ("other_spend", "economy_growth_test.sql"),
    "scripts/world/build_queue.gd:buy_slot": ("build_flow", "queue_slots_test.sql"),
    "scripts/world/build_queue.gd:buy_building_slot": ("build_flow", "building_limits_test.sql"),
    "scripts/world/build_queue.gd:order_build": ("build_flow", "economy_growth_test.sql"),
    "scripts/world/build_queue.gd:_order_segment": ("build_flow", "wall_segments_test.sql"),
    "scripts/world/build_queue.gd:order_upgrade": ("build_flow", "economy_growth_test.sql"),
    "scripts/world/castle_doctrine.gd:choose": ("check_castle_doctrine", "castle_doctrine_test.sql"),
    "scripts/world/generals.gd:recruit": ("generals_change", "generals_reserve_test.sql"),
    "scripts/world/generals.gd:restore": ("generals_change", "generals_reserve_test.sql"),
    "scripts/world/generals.gd:promote": ("generals_change", "generals_reserve_test.sql"),
    "scripts/world/goods.gd:_run": ("consumption_max", "economy_growth_test.sql"),
    "scripts/world/recruitment.gd:merge": ("merge_food_max", "squad_merge_test.sql"),
    "scripts/world/recruitment.gd:start": ("other_spend", "economy_growth_test.sql"),
    "scripts/world/research.gd:buy_slot": ("research_spend", "research_queue_test.sql"),
    "scripts/world/research.gd:start": ("research_spend", "economy_growth_test.sql"),
    "scripts/world/scouting.gd:send": ("other_spend", "economy_growth_test.sql"),
}

# Serwer ich nie liczy: mieszczą się tylko w zapasie na niewidoczne wydatki (HIDE_SLACK, 20 złota odnawiane w godzinę).
# Nie dopisuj tu nowych: kilka takich wydatków pod rząd przekracza zapas.
ONLY_TOLERATED = {
    "scripts/main.gd:_on_skip_pressed",  # szybka bitwa, 5 złota
    "scripts/world/target_refresh.gd:pay",  # odświeżenie celów, 5, 5, 7, 9... złota
}

FUNC = re.compile(r"(?:static )?func (\w+)")
SPEND = re.compile(r"\.spend\(|economy\.amounts\[[^\]]+\]\s*-=")


def spend_sites(text: str, name: str) -> set[str]:
    """Miejsca "plik:funkcja", w których kod zdejmuje surowce."""
    out: set[str] = set()
    func = ""
    for line in text.splitlines():
        code = line.split("#", 1)[0]
        if m := FUNC.match(code):
            func = m[1]
        if SPEND.search(code):
            out.add(f"{name}:{func}")
    return out


def migrations_text() -> str:
    return "\n".join(p.read_text(encoding="utf-8") for p in sorted(MIGRATIONS.glob("*.sql")))


class ServerSpendTest(unittest.TestCase):
    def test_finds_spend(self) -> None:
        text = "func a() -> void:\n\teconomy.spend(c)\n\nstatic func b() -> void:\n\t# economy.spend(c)\n\tpass\n" \
               "func c() -> void:\n\teconomy.amounts[0] -= 5\n"
        self.assertEqual(spend_sites(text, "x.gd"), {"x.gd:a", "x.gd:c"})

    def test_every_spend_known_to_server(self) -> None:
        found: set[str] = set()
        for path in (ROOT / "scripts").rglob("*.gd"):
            found |= spend_sites(path.read_text(encoding="utf-8"), path.relative_to(ROOT).as_posix())
        known = set(COUNTED) | ONLY_TOLERATED
        self.assertEqual(found - known, set(),
                         "Nowy wydatek w grze: serwer cofnie zamek (economy_hidden), póki bilans go nie zna. "
                         "Proces: docs/LEKCJE.md, L5")
        self.assertEqual(known - found, set(), "Wpis bez wydatku w grze: usuń go")

    def test_server_side_exists(self) -> None:
        sql = migrations_text()
        for site, (function, db_test) in COUNTED.items():
            with self.subTest(site):
                self.assertRegex(sql, rf"create (or replace )?function private\.{function}\(")
                # test ma wołać funkcję serwera albo sprawdzać odrzucenie zapisu przez bilans
                self.assertRegex((DB_TESTS / db_test).read_text(encoding="utf-8"),
                                 rf"{function}\(|economy_hidden|economy_too_fast")

    def test_merge_food_same_on_server(self) -> None:
        config = (ROOT / "scripts/world/recruitment_config.gd").read_text(encoding="utf-8")
        food = re.search(r"^const MERGE_FOOD := (\d+)", config, re.M)
        server = re.findall(r"MERGE_FOOD = (\d+).*\n\s*v_out := v_out \+ (\d+) \*", migrations_text())
        self.assertIsNotNone(food)
        self.assertTrue(server)
        self.assertEqual(server[-1], (food[1], food[1]))


if __name__ == "__main__":
    unittest.main()
