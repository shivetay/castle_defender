#!/usr/bin/env python3
"""Testy tools/play_upload.py (bez sieci i bez bibliotek Google).
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import io
import json
import os
import sys
import tempfile
import types
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import play_upload  # noqa: E402

NOTES = """### Dodane

- Obracanie budynków 3×2 (#368) (#1010)
- Szczegóły na https://github.com/shivetay/castle_defender/pull/1010
"""

PLAYER_NOTES = "## pl\n\nNaprawione\n- Zamek\n\n## en\n\nFixed\n- Castle\n"

FAKE_KEY = {"type": "service_account", "client_email": "x@y.iam.gserviceaccount.com", "private_key": "SEKRET"}


class FakeEdits:
    """Atrapa service.edits(): zapisuje wywołania, opcjonalnie rzuca błąd w wybranym kroku."""

    def __init__(self, fail_on: str | None = None) -> None:
        self.calls: list[tuple[str, dict]] = []
        self.fail_on = fail_on

    def _call(self, name: str, result: dict | None = None):
        def method(**kwargs):
            self.calls.append((name, kwargs))
            request = mock.Mock()
            if name == self.fail_on:
                request.execute.side_effect = RuntimeError("api")
            else:
                request.execute.return_value = result or {}
            return request
        return method

    def insert(self, **kw):
        return self._call("insert", {"id": "e1"})(**kw)

    def commit(self, **kw):
        return self._call("commit")(**kw)

    def delete(self, **kw):
        return self._call("delete")(**kw)

    def bundles(self):
        return types.SimpleNamespace(upload=self._call("upload", {"versionCode": 1404}))

    def tracks(self):
        return types.SimpleNamespace(update=self._call("update"))

    def names(self) -> list[str]:
        return [name for name, _ in self.calls]


def fake_service(edits: FakeEdits):
    return types.SimpleNamespace(edits=lambda: edits)


# MediaFileUpload z googleapiclient.http: w testach wystarczy atrapa modułu.
FAKE_HTTP = types.SimpleNamespace(MediaFileUpload=lambda path, **kw: ("media", path))


class ReleaseBodyTest(unittest.TestCase):
    def test_single_release_with_polish_notes(self) -> None:
        body = play_upload.release_body("internal", 1404, {"pl": NOTES}, "completed", None)
        self.assertEqual(body["track"], "internal")
        release = body["releases"][0]
        self.assertEqual(release["versionCodes"], ["1404"])
        self.assertEqual(release["status"], "completed")
        self.assertNotIn("name", release)
        note = release["releaseNotes"][0]
        self.assertEqual(note["language"], "pl-PL")
        self.assertIn("Obracanie budynków 3×2", note["text"])
        self.assertTrue(note["text"].startswith("Dodane\n"))
        self.assertNotIn("#", note["text"])
        self.assertNotIn("http", note["text"])
        self.assertNotRegex(note["text"], r"#\d")

    def test_notes_fit_google_limit(self) -> None:
        notes = "\n".join(f"- punkt {i} z długim opisem zmiany w grze" for i in range(100))
        text = play_upload.release_body("internal", 1, {"pl": notes}, "completed", None)["releases"][0]["releaseNotes"][0]["text"]
        self.assertLessEqual(len(text), play_upload.NOTES_LIMIT)
        self.assertTrue(text.endswith("…"))

    def test_empty_notes_and_name(self) -> None:
        release = play_upload.release_body("beta", 7, {"pl": ""}, "draft", "0.14.4")["releases"][0]
        self.assertNotIn("releaseNotes", release)
        self.assertEqual(release["name"], "0.14.4")
        self.assertEqual(release["status"], "draft")

    def test_english_goes_to_both_store_languages(self) -> None:
        notes = play_upload.parse_player_notes(PLAYER_NOTES)
        release = play_upload.release_body("internal", 1, notes, "completed", None)["releases"][0]
        self.assertEqual({n["language"]: n["text"] for n in release["releaseNotes"]},
            {"pl-PL": "Naprawione\n- Zamek", "en-US": "Fixed\n- Castle", "en-GB": "Fixed\n- Castle"})

    def test_player_notes_need_both_languages(self) -> None:
        for text in ("", "## pl\n\nOpis\n", "## pl\n\nOpis\n\n## en\n", PLAYER_NOTES + "\n## de\n\nText\n"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                play_upload.parse_player_notes(text)

    def test_player_notes_in_repo_are_valid(self) -> None:
        for path in (Path(__file__).resolve().parents[1] / "docs" / "opisy-play").glob("[0-9]*.md"):
            with self.subTest(path=path.name):
                for text in play_upload.parse_player_notes(path.read_text(encoding="utf-8")).values():
                    self.assertLessEqual(len(text), play_upload.NOTES_LIMIT)
                    self.assertEqual(play_upload.play_notes(text), text)

    def test_production_track_not_allowed(self) -> None:
        self.assertNotIn("production", play_upload.TRACKS)


class UploadTest(unittest.TestCase):
    def run_upload(self, edits: FakeEdits) -> int:
        with mock.patch.dict(sys.modules, {"googleapiclient.http": FAKE_HTTP}):
            return play_upload.upload(fake_service(edits), "com.example", "a.aab", "internal", {"pl": NOTES}, "completed", None)

    def test_happy_path_commits_edit(self) -> None:
        edits = FakeEdits()
        self.assertEqual(self.run_upload(edits), 1404)
        self.assertEqual(edits.names(), ["insert", "upload", "update", "commit"])
        update = dict(edits.calls)["update"]
        self.assertEqual(update["track"], "internal")
        self.assertEqual(update["body"]["releases"][0]["versionCodes"], ["1404"])

    def test_failure_deletes_edit_without_commit(self) -> None:
        edits = FakeEdits(fail_on="update")
        with self.assertRaises(RuntimeError):
            self.run_upload(edits)
        self.assertEqual(edits.names(), ["insert", "upload", "update", "delete"])


class MainTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.aab = Path(self.tmp.name) / "dunhold.aab"
        self.aab.write_bytes(b"aab")
        self.notes = Path(self.tmp.name) / "notes.md"
        self.notes.write_text(NOTES, encoding="utf-8")

    def run_main(self, env: dict[str, str], *extra: str, upload_error: Exception | None = None) -> tuple[int, str]:
        buf = io.StringIO()
        with mock.patch.dict(os.environ, env, clear=True), redirect_stdout(buf), \
                mock.patch.object(play_upload, "build_service") as build, \
                mock.patch.object(play_upload, "upload", return_value=1404) as up:
            if upload_error:
                up.side_effect = upload_error
            code = play_upload.main(["--aab", str(self.aab), "--notes", str(self.notes), *extra])
        self.build, self.up = build, up
        return code, buf.getvalue()

    def test_missing_secret_skips_without_failing(self) -> None:
        code, out = self.run_main({})
        self.assertEqual(code, 0)
        self.assertIn("pomijam", out)
        self.up.assert_not_called()

    def test_uploads_with_key_from_env(self) -> None:
        code, out = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)})
        self.assertEqual(code, 0)
        self.build.assert_called_once_with(FAKE_KEY)
        self.assertEqual(self.up.call_args.args[3], "internal")
        self.assertEqual(self.up.call_args.args[5], "completed")
        self.assertIn("1404", out)
        self.assertNotIn("SEKRET", out)

    def test_player_notes_replace_changelog(self) -> None:
        path = Path(self.tmp.name) / "0.18.2.md"
        path.write_text(PLAYER_NOTES, encoding="utf-8")
        code, _ = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)}, "--player-notes", str(path))
        self.assertEqual(code, 0)
        self.assertEqual(self.up.call_args.args[4], {"pl": "Naprawione\n- Zamek", "en": "Fixed\n- Castle"})

    def test_missing_player_notes_warn_and_use_changelog(self) -> None:
        with mock.patch("sys.stderr", io.StringIO()) as err:
            code, _ = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)}, "--player-notes", "brak.md")
        self.assertEqual(code, 0)
        self.assertIn("::warning::", err.getvalue())
        self.assertEqual(self.up.call_args.args[4], {"pl": NOTES})

    def test_broken_player_notes_stop_upload(self) -> None:
        path = Path(self.tmp.name) / "0.18.2.md"
        path.write_text("## pl\n\nOpis\n", encoding="utf-8")
        code, out = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)}, "--player-notes", str(path))
        self.assertEqual(code, 1)
        self.assertIn("::error::", out)
        self.up.assert_not_called()

    def test_key_file_option(self) -> None:
        key = Path(self.tmp.name) / "key.json"
        key.write_text(json.dumps(FAKE_KEY), encoding="utf-8")
        code, _ = self.run_main({}, "--key", str(key))
        self.assertEqual(code, 0)
        self.build.assert_called_once_with(FAKE_KEY)

    def test_broken_key_fails_without_leaking(self) -> None:
        code, out = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": "{SEKRET"})
        self.assertEqual(code, 1)
        self.assertNotIn("SEKRET", out)
        self.up.assert_not_called()

    def test_api_error_fails_with_short_message(self) -> None:
        err = RuntimeError("odpowiedź z SEKRET w treści")
        code, out = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)}, upload_error=err)
        self.assertEqual(code, 1)
        self.assertIn("RuntimeError", out)
        self.assertNotIn("SEKRET", out)

    def test_missing_aab_fails(self) -> None:
        self.aab.unlink()
        code, out = self.run_main({"PLAY_SERVICE_ACCOUNT_JSON": json.dumps(FAKE_KEY)})
        self.assertEqual(code, 1)
        self.assertIn("Brak pliku AAB", out)

    def test_production_track_rejected_by_cli(self) -> None:
        with redirect_stdout(io.StringIO()), mock.patch("sys.stderr", io.StringIO()), \
                self.assertRaises(SystemExit):
            play_upload.main(["--aab", str(self.aab), "--track", "production"])

    def test_dry_run_needs_no_key(self) -> None:
        code, out = self.run_main({}, "--dry-run")
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["track"], "internal")
        self.build.assert_not_called()


if __name__ == "__main__":
    unittest.main()
