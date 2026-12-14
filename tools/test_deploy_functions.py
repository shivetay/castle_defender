#!/usr/bin/env python3
"""Testy tools/deploy_functions.py (bez sieci).
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import deploy_functions as df  # noqa: E402

ALL = ["attack_push", "find_targets", "scout"]


class ChangedTest(unittest.TestCase):
    def test_only_touched_functions(self) -> None:
        paths = ["supabase/functions/scout/index.ts", "supabase/functions/scout/index.ts",
                 "supabase/migrations/20261202130000_round_tower.sql", "scripts/main.gd"]
        self.assertEqual(df.changed_functions(paths, ALL), ["scout"])

    def test_shared_or_config_deploys_all(self) -> None:
        self.assertEqual(df.changed_functions(["supabase/functions/_shared/fcm.ts"], ALL), ALL)
        self.assertEqual(df.changed_functions(["supabase/config.toml"], ALL), ALL)

    def test_readme_and_removed_function_skipped(self) -> None:
        paths = ["supabase/functions/README.md", "supabase/functions/old_fn/index.ts"]
        self.assertEqual(df.changed_functions(paths, ALL), [])


class MigrationsTest(unittest.TestCase):
    def test_missing(self) -> None:
        self.assertEqual(df.missing_migrations(["1", "2", "3"], {"1", "3"}), ["2"])
        self.assertEqual(df.missing_migrations(["1"], {"1", "9"}), [])

    def test_remote_versions_shapes(self) -> None:
        rows = [{"version": "20261118050444", "name": "init"}, {"name": "bez wersji"}]
        self.assertEqual(df.remote_versions(rows), {"20261118050444"})
        self.assertEqual(df.remote_versions({"migrations": rows}), {"20261118050444"})
        with self.assertRaises(ValueError):
            df.remote_versions("zle")

    def test_repo_migrations_parse(self) -> None:
        local = df.local_migrations()
        self.assertTrue(local)
        self.assertTrue(all(len(v) == 14 and v.isdigit() for v in local))
        self.assertEqual(local, sorted(local))

    def test_repo_migration_versions_unique(self) -> None:
        # historia migracji przyjmuje każdą wersję raz: druga migracja z tym samym numerem nigdy się nie wgra (L3)
        local = df.local_migrations()
        dupes = sorted({v for v in local if local.count(v) > 1})
        self.assertEqual(dupes, [], "zdublowane wersje migracji")


class RepoTest(unittest.TestCase):
    def test_functions_and_jwt(self) -> None:
        names = df.local_functions()
        self.assertIn("find_targets", names)
        self.assertNotIn("_shared", names)
        jwt = df.verify_jwt_map()
        self.assertIs(jwt.get("attack_push"), False)
        self.assertTrue(jwt.get("find_targets", True))

    def test_bundle_has_entrypoint_and_shared(self) -> None:
        names = [n for n, _ in df.bundle("finish_attack")]
        self.assertIn("finish_attack/index.ts", names)
        self.assertIn("_shared/client_version.ts", names)
        self.assertIn("_shared/fcm.ts", names)
        self.assertFalse(any(n.endswith(".md") for n in names))


class MultipartTest(unittest.TestCase):
    def test_body(self) -> None:
        body = df.multipart({"name": "x"}, [("x/index.ts", "żółć".encode())], "B")
        self.assertTrue(body.startswith(b"--B\r\n"))
        self.assertTrue(body.endswith(b"--B--\r\n"))
        self.assertIn(b'name="metadata"', body)
        self.assertIn(b'filename="x/index.ts"', body)
        self.assertIn("żółć".encode(), body)


class MainTest(unittest.TestCase):
    def test_bad_ref(self) -> None:
        self.assertEqual(df.main(["--ref", "zly", "--all", "--dry-run"]), 2)

    def test_missing_migration_blocks_deploy(self) -> None:
        with mock.patch.dict("os.environ", {"SUPABASE_ACCESS_TOKEN": "t"}), \
                mock.patch.object(df, "fetch_remote_migrations", return_value=set()), \
                mock.patch.object(df, "deploy") as dep:
            self.assertEqual(df.main(["--ref", "a" * 20, "--all"]), 1)
            dep.assert_not_called()

    def test_deploys_all_when_migrations_present(self) -> None:
        with mock.patch.dict("os.environ", {"SUPABASE_ACCESS_TOKEN": "t"}), \
                mock.patch.object(df, "fetch_remote_migrations", return_value=set(df.local_migrations())), \
                mock.patch.object(df, "deploy", return_value=201) as dep:
            self.assertEqual(df.main(["--ref", "a" * 20, "--before", "0" * 40]), 0)
            self.assertEqual(dep.call_count, len(df.local_functions()))
            jwt = {c.args[2]: c.args[3] for c in dep.call_args_list}
            self.assertIs(jwt["attack_push"], False)

    def test_failed_deploy_is_error(self) -> None:
        with mock.patch.dict("os.environ", {"SUPABASE_ACCESS_TOKEN": "t"}), \
                mock.patch.object(df, "fetch_remote_migrations", return_value=set(df.local_migrations())), \
                mock.patch.object(df, "deploy", return_value=500):
            self.assertEqual(df.main(["--ref", "a" * 20, "--all"]), 1)

    def test_no_token(self) -> None:
        with mock.patch.dict("os.environ", {}, clear=True):
            self.assertEqual(df.main(["--ref", "a" * 20, "--all"]), 2)


if __name__ == "__main__":
    unittest.main()
