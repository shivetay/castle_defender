#!/usr/bin/env python3
"""Testy tools/copy_test_config.py (bez sieci i bez bazy).
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import copy_test_config as ctc  # noqa: E402

PROD = f"postgresql://postgres.{ctc.PROD_REF}:x@aws-0-eu-west-1.pooler.supabase.com:5432/postgres"
TEST = f"postgresql://postgres.{ctc.TEST_REF}:x@aws-0-eu-central-1.pooler.supabase.com:5432/postgres"


class UrlGuardTest(unittest.TestCase):
    def test_prod_to_test_ok(self) -> None:
        ctc.check_urls(PROD, TEST)

    def test_reversed_direction_refused(self) -> None:
        with self.assertRaises(ctc.ConfigError):
            ctc.check_urls(TEST, PROD)

    def test_same_prod_twice_refused(self) -> None:
        with self.assertRaises(ctc.ConfigError):
            ctc.check_urls(PROD, PROD)

    def test_test_url_with_prod_ref_refused(self) -> None:
        with self.assertRaises(ctc.ConfigError):
            ctc.check_urls(PROD, TEST + "?x=" + ctc.PROD_REF)

    def test_missing_refused(self) -> None:
        with self.assertRaises(ctc.ConfigError):
            ctc.check_urls("", TEST)


class TablesTest(unittest.TestCase):
    def test_no_player_tables(self) -> None:
        player = {"public.players", "public.castles", "public.attacks", "public.mail_messages",
                  "public.push_tokens", "public.shop_claims", "public.client_errors",
                  "public.bug_reports", "public.login_reward_claims", "auth.users"}
        self.assertFalse(player & set(ctc.CONFIG_TABLES))

    def test_parent_before_child(self) -> None:
        t = ctc.CONFIG_TABLES
        self.assertLess(t.index("public.shop_groups"), t.index("public.shop_offers"))

    def test_schema_qualified(self) -> None:
        for table in ctc.CONFIG_TABLES:
            self.assertRegex(table, r"^(public|private)\.[a-z_]+$")


class ScriptTest(unittest.TestCase):
    def test_export_is_read_only_and_blanks_admin(self) -> None:
        sql = ctc.export_script(("public.news",), "/w")
        self.assertIn("default_transaction_read_only = on", sql)
        self.assertIn("to_jsonb(t) - 'updated_by'", sql)
        self.assertIn("to '/w/public__news.copy'", sql)

    def test_import_one_transaction_in_order(self) -> None:
        sql = ctc.import_script(("public.shop_groups", "public.shop_offers"), "/w")
        self.assertLess(sql.index("begin;"), sql.index("truncate"))
        self.assertIn("truncate public.shop_groups, public.shop_offers restart identity cascade;", sql)
        self.assertLess(sql.index("from '/w/public__shop_groups.copy'"),
                        sql.index("from '/w/public__shop_offers.copy'"))
        self.assertIn("setval", sql)
        self.assertTrue(sql.rstrip().endswith("commit;"))


class CommandTest(unittest.TestCase):
    def test_url_never_in_argv(self) -> None:
        for local in ("/usr/bin/psql", None):
            cmd = ctc.psql_command("TEST_DATABASE_URL", "/w/import.sql", "/w", local)
            self.assertNotIn(TEST, " ".join(cmd))
            self.assertIn('"$TEST_DATABASE_URL"', cmd[-1])

    def test_docker_fallback_passes_env_by_name(self) -> None:
        cmd = ctc.psql_command("PROD_DATABASE_URL", "/w/e.sql", "/w", None)
        self.assertEqual(cmd[:3], ["docker", "run", "--rm"])
        self.assertIn("PROD_DATABASE_URL", cmd)
        self.assertIn(ctc.DOCKER_IMAGE, cmd)

    def test_dry_run_touches_nothing(self) -> None:
        env = {"PROD_DATABASE_URL": PROD, "TEST_DATABASE_URL": TEST}
        with mock.patch.dict("os.environ", env), mock.patch("subprocess.run") as run, \
                mock.patch("shutil.which", return_value="/usr/bin/psql"):
            self.assertEqual(ctc.main(["--dry-run"]), 0)
            run.assert_not_called()

    def test_bad_urls_exit_2_without_running(self) -> None:
        env = {"PROD_DATABASE_URL": TEST, "TEST_DATABASE_URL": PROD}
        with mock.patch.dict("os.environ", env), mock.patch("subprocess.run") as run:
            self.assertEqual(ctc.main([]), 2)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
