#!/usr/bin/env python3
"""Testy tools/discord_release.py (bez sieci).
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import io
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import discord_release  # noqa: E402

NOTES = """### Zmienione

- Nowa ikona gry: zamek nocą (#941)
- Tańsze odcinki murów (#936) (#937)
- Szczegóły w [opisie](https://github.com/shivetay/castle_defender/pull/9) i na https://example.com/x
- <https://github.com/shivetay/castle_defender>
- Poprawka z shivetay/castle_defender#12 oraz #13

### Naprawione

- Plac budowy przy palisadzie (#940, #942)
"""


PLAYER_NOTES = "## pl\n\nNowe\n- Zwiady\n\n## en\n\nNew\n- Scouting\n"


class CleanNotesTest(unittest.TestCase):
    def setUp(self) -> None:
        self.out = discord_release.clean_notes(NOTES)

    def test_no_urls_left(self) -> None:
        for needle in ("http", "www.", "github", "](", "<"):
            self.assertNotIn(needle, self.out)

    def test_no_issue_refs_left(self) -> None:
        self.assertNotIn("#9", self.out)
        self.assertNotRegex(self.out, r"#\d")

    def test_keeps_text_and_headings(self) -> None:
        self.assertIn("### Zmienione", self.out)
        self.assertIn("- Nowa ikona gry: zamek nocą", self.out)
        self.assertIn("- Tańsze odcinki murów", self.out)
        self.assertIn("- Szczegóły w opisie i na", self.out)
        self.assertIn("- Plac budowy przy palisadzie", self.out)

    def test_drops_bullet_that_was_only_a_link(self) -> None:
        self.assertNotIn("\n-\n", self.out + "\n")
        self.assertFalse(any(line.strip() == "-" for line in self.out.splitlines()))

    def test_deterministic(self) -> None:
        self.assertEqual(self.out, discord_release.clean_notes(NOTES))


class PayloadTest(unittest.TestCase):
    def test_prerelease_title_and_no_mentions(self) -> None:
        p = discord_release.build_payload("Castle Defender 0.14.0", NOTES, prerelease=True)
        self.assertEqual(p["embeds"][0]["title"], "Castle Defender 0.14.0 (beta)")
        self.assertEqual(p["allowed_mentions"], {"parse": []})
        self.assertNotIn("url", p["embeds"][0])

    def test_long_notes_fit_discord_limit(self) -> None:
        notes = "\n".join(f"- punkt {i} z długim opisem zmiany w grze" for i in range(500))
        desc = discord_release.build_payload("T", notes, prerelease=False)["embeds"][0]["description"]
        self.assertLessEqual(len(desc), discord_release.EMBED_DESCRIPTION_LIMIT)
        self.assertTrue(desc.endswith("…"))


class MainTest(unittest.TestCase):
    def run_main(self, env: dict[str, str], notes: str = PLAYER_NOTES) -> tuple[int, str]:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "notes.md"
            path.write_text(notes, encoding="utf-8")
            buf = io.StringIO()
            with mock.patch.dict(os.environ, env, clear=True), redirect_stdout(buf), \
                    mock.patch.object(discord_release, "post") as post:
                code = discord_release.main(["--title", "Castle Defender 0.14.0", "--notes", str(path)])
            self.post = post
            return code, buf.getvalue()

    def test_missing_secret_skips_without_failing(self) -> None:
        code, out = self.run_main({})
        self.assertEqual(code, 0)
        self.assertIn("pomijam", out)
        self.post.assert_not_called()

    def test_rejects_non_discord_address(self) -> None:
        code, out = self.run_main({"DISCORD_RELEASE_WEBHOOK": "https://evil.example/hook"})
        self.assertEqual(code, 1)
        self.assertNotIn("evil.example", out)
        self.post.assert_not_called()

    def test_posts_to_discord_webhook(self) -> None:
        hook = "https://discord.com/api/webhooks/1/secret"
        code, out = self.run_main({"DISCORD_RELEASE_WEBHOOK": hook})
        self.assertEqual(code, 0)
        self.post.assert_called_once()
        self.assertEqual(self.post.call_args.args[0], hook)
        self.assertNotIn("secret", out)
        description = self.post.call_args.args[1]["embeds"][0]["description"]
        self.assertEqual(description, "New\n- Scouting")

    def test_missing_english_section_stops(self) -> None:
        code, out = self.run_main({"DISCORD_RELEASE_WEBHOOK": "https://discord.com/api/webhooks/1/x"}, "## pl\n\nNowe\n")
        self.assertEqual(code, 1)
        self.assertIn("## en", out)
        self.post.assert_not_called()


if __name__ == "__main__":
    unittest.main()
