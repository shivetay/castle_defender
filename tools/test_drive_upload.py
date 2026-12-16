#!/usr/bin/env python3
"""Testy tools/drive_upload.py (bez sieci i bez bibliotek Google).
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
import urllib.parse
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import drive_upload  # noqa: E402

KEY = {"client_id": "id", "client_secret": "SEKRET", "refresh_token": "TOKEN", "folder_id": "FOLDER"}


def fake_service(found: list[dict]) -> mock.Mock:
    service = mock.Mock()
    service.files.return_value.list.return_value.execute.return_value = {"files": found}
    return service


class PutFileTest(unittest.TestCase):
    def test_new_file_goes_to_folder(self) -> None:
        service = fake_service([])
        self.assertFalse(drive_upload.put_file(service, "FOLDER", "a.apk", "media"))
        files = service.files.return_value
        self.assertEqual(files.create.call_args.kwargs["body"], {"name": "a.apk", "parents": ["FOLDER"]})
        files.update.assert_not_called()

    def test_same_name_replaces_file(self) -> None:
        service = fake_service([{"id": "f1"}])
        self.assertTrue(drive_upload.put_file(service, "FOLDER", "a.apk", "media"))
        files = service.files.return_value
        self.assertEqual(files.update.call_args.kwargs["fileId"], "f1")
        files.create.assert_not_called()

    def test_query_escapes_name(self) -> None:
        service = fake_service([])
        drive_upload.put_file(service, "FOLDER", "a'b.apk", "media")
        self.assertIn("name = 'a\\'b.apk'", service.files.return_value.list.call_args.kwargs["q"])


class LoginTest(unittest.TestCase):
    def test_auth_url_asks_only_for_drive_file(self) -> None:
        url = drive_upload.auth_url("id", "http://127.0.0.1:1", "s", "v")
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)
        self.assertEqual(query["scope"], ["https://www.googleapis.com/auth/drive.file"])
        self.assertEqual(query["trigger_onepick"], ["true"])
        self.assertEqual(query["code_challenge_method"], ["S256"])

    def test_callback(self) -> None:
        good = {"state": ["s"], "code": ["c"], "picked_file_ids": ["F"]}
        self.assertEqual(drive_upload.parse_callback(good, "s"), ("c", "F"))
        for bad in ({"state": ["x"]}, {"picked_file_ids": ["F,G"]}, {"picked_file_ids": [""]},
                {"error": ["access_denied"]}):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                drive_upload.parse_callback({**good, **bad}, "s")


class MainTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.apk = Path(tmp.name) / "castle_defender-1.2.3-debug.apk"
        self.apk.write_bytes(b"apk")

    def run_main(self, *argv: str, secret: str = "") -> tuple[int, str]:
        out = io.StringIO()
        http = types.SimpleNamespace(MediaFileUpload=mock.Mock())
        modules = {"googleapiclient": types.ModuleType("googleapiclient"), "googleapiclient.http": http}
        with mock.patch.dict(os.environ, {"DRIVE_OAUTH_JSON": secret}), mock.patch.dict(sys.modules, modules), \
                redirect_stdout(out):
            code = drive_upload.main(list(argv))
        return code, out.getvalue()

    def test_missing_apk_secret_or_field_is_error(self) -> None:
        self.assertEqual(self.run_main("--apk", "brak.apk")[0], 1)
        self.assertEqual(self.run_main("--apk", str(self.apk))[0], 1)
        for secret in ("{", "[]", json.dumps({**KEY, "folder_id": ""})):
            with self.subTest(secret=secret):
                self.assertEqual(self.run_main("--apk", str(self.apk), secret=secret)[0], 1)

    def test_dry_run_needs_no_secret(self) -> None:
        self.assertEqual(self.run_main("--apk", str(self.apk), "--dry-run"), (0, self.apk.name + "\n"))

    def test_upload_uses_name(self) -> None:
        service = fake_service([])
        with mock.patch.object(drive_upload, "build_service", return_value=service):
            code, _ = self.run_main("--apk", str(self.apk), "--name", "x.apk", secret=json.dumps(KEY))
        self.assertEqual(code, 0)
        self.assertEqual(service.files.return_value.create.call_args.kwargs["body"]["name"], "x.apk")

    def test_error_hides_details(self) -> None:
        with mock.patch.object(drive_upload, "build_service", side_effect=RuntimeError("SEKRET FOLDER")):
            code, out = self.run_main("--apk", str(self.apk), secret=json.dumps(KEY))
        self.assertEqual(code, 1)
        self.assertNotIn("SEKRET", out)
        self.assertNotIn("FOLDER", out)


if __name__ == "__main__":
    unittest.main()
