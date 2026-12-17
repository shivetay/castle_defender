#!/usr/bin/env python3
"""Testy server/verifier/deploy.sh (ADR 0176): prawdziwy bash, a docker, git, curl i flock to atrapy.
Uruchomienie: python3 -m unittest discover -s tools -p "test_*.py"
"""
from __future__ import annotations

import hashlib
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "server" / "verifier" / "deploy.sh"
PACK = b"nowy pack"
SHA = hashlib.sha256(PACK).hexdigest()
ENV = "VERIFIER_DATABASE_URL=postgresql://verifier:tajne@host/db\nSIM_VERSION=2300\nVERIFIER_COMMAND=worker\n"

# Każda atrapa dopisuje wywołanie do $CALLS. Zachowanie sterują zmienne FAKE_*.
STUBS = {
    "docker": """
case "$*" in
    *verify-pack*) exit "${FAKE_VERIFY:-0}" ;;
    *"ps -q"*) echo abc ;;
    inspect*) echo "${FAKE_STATE:-true 0}" ;;
    logs*) echo "${FAKE_LOG:-worker start id=vps-1 packs=/app/packs}" ;;
esac
""",
    "git": """
case "$*" in
    *symbolic-ref*) echo "${FAKE_BRANCH:-main}" ;;
    *log*) echo "abc1234 commit" ;;
esac
""",
    "curl": """
while [ $# -gt 1 ]; do [ "$1" = -o ] && out="$2"; shift; done
[ "${FAKE_RELEASE:-1}" = 1 ] || exit 22
case "$1" in
    *.sha256) echo "${FAKE_SHA}  verify.pck" > "$out" ;;
    *) printf 'nowy pack' > "$out" ;;
esac
""",
    "flock": 'exit "${FAKE_LOCK:-0}"\n',
}


def _bash() -> str:
    # Windows: „bash” z PATH bywa WSL-em, więc bierzemy Git Bash, jeśli jest.
    git_bash = Path(r"C:\Program Files\Git\bin\bash.exe")
    return str(git_bash) if os.name == "nt" and git_bash.exists() else (shutil.which("bash") or "bash")


class DeployTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.calls = self.root / "calls"
        self.calls.touch()
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        for name, body in STUBS.items():
            self._script(bin_dir / name, f'echo "{name} $*" >> "$CALLS"\n{body}')
        for env in ("prod", "test"):
            packs = self._vdir(env) / "packs"
            packs.mkdir(parents=True)
            (packs / "verify_2300.pck").write_bytes(b"stary")
            (self._vdir(env) / ".env").write_text(ENV, newline="\n")
        self._script(self._vdir("prod") / "test-env.sh", 'echo "test-env $*" >> "$CALLS"\n')

    def _vdir(self, env: str) -> Path:
        return self.root / env / "server" / "verifier"

    @staticmethod
    def _script(path: Path, body: str) -> None:
        path.write_text("#!/usr/bin/env bash\n" + body, newline="\n", encoding="utf-8")
        path.chmod(0o755)

    def run_deploy(self, target: str, request: str, stdin: bytes = b"", **fake: str) -> subprocess.CompletedProcess:
        root = self.root.as_posix()
        env = {**os.environ, "CALLS": f"{root}/calls", "PROD_DIR": f"{root}/prod", "TEST_DIR": f"{root}/test",
               "LOCK_DIR": root, "START_WAIT_S": "0", "SSH_ORIGINAL_COMMAND": request, "FAKE_SHA": SHA,
               "STUBS": f"{root}/bin", **fake}
        # PATH ustawia sam bash: na Windows ścieżki trzeba przeliczyć na uniksowe.
        line = 'cd "$STUBS" && PATH="$PWD:$PATH" && cd - >/dev/null && exec bash "$0" "$1"'
        return subprocess.run([_bash(), "-c", line, SCRIPT.as_posix(), target],
                              input=stdin, env=env, capture_output=True, timeout=60)

    def assert_unchanged(self, env: str) -> None:
        vdir = self._vdir(env)
        self.assertEqual((vdir / ".env").read_text(), ENV)
        self.assertEqual([p.name for p in (vdir / "packs").iterdir()], ["verify_2300.pck"])
        self.assertNotIn("up ", self.calls.read_text())

    def test_production_installs_pack_and_restarts(self) -> None:
        res = self.run_deploy("production", "0.24.0")
        self.assertEqual(res.returncode, 0, res.stderr)
        vdir = self._vdir("prod")
        self.assertEqual((vdir / "packs" / "verify_2400.pck").read_bytes(), PACK)
        self.assertEqual((vdir / "packs" / "verify_2300.pck").read_bytes(), b"stary")
        self.assertEqual((vdir / ".env").read_text(), ENV.replace("2300", "2400"))
        calls = self.calls.read_text()
        self.assertIn("/v0.24.0/verify_2400.pck", calls)
        self.assertLess(calls.index("verify-pack"), calls.index("up -d --force-recreate"))
        self.assertNotIn("tajne", (res.stdout + res.stderr).decode())
        self.assertEqual((self._vdir("test") / ".env").read_text(), ENV)

    def test_failed_checks_leave_worker_alone(self) -> None:
        for fake in ({"FAKE_VERIFY": "1"}, {"FAKE_SHA": "0" * 64}, {"FAKE_RELEASE": "0"},
                     {"FAKE_BRANCH": "feat/x"}, {"FAKE_LOCK": "1"}):
            with self.subTest(fake):
                self.assertNotEqual(self.run_deploy("production", "0.24.0", **fake).returncode, 0)
                self.assert_unchanged("prod")

    def test_bad_requests_run_nothing(self) -> None:
        marker = self.root / "pwned"
        for request in ("", "bash", "0.24", "00.24.0", "0.024.0", "0.24.0; touch pwned", "0.24.0 $(id)",
                        f"0.24.0\ntouch {marker.as_posix()}", "../../x", "0.24.0 " + "A" * 64):
            with self.subTest(request):
                self.assertNotEqual(self.run_deploy("production", request).returncode, 0)
        self.assertNotEqual(self.run_deploy("inny", "0.24.0").returncode, 0)
        self.assertEqual([c for c in self.calls.read_text().splitlines() if not c.startswith("flock")], [])
        self.assertFalse(marker.exists())

    def test_unstable_worker_fails_deploy(self) -> None:
        for fake in ({"FAKE_STATE": "true 3"}, {"FAKE_STATE": "false 0"}, {"FAKE_LOG": "db connect failed"}):
            with self.subTest(fake):
                res = self.run_deploy("production", "0.24.0", **fake)
                self.assertNotEqual(res.returncode, 0)
                self.assertNotIn(b"db connect failed", res.stdout + res.stderr)

    def test_test_target_takes_pack_from_stdin(self) -> None:
        res = self.run_deploy("test", f"0.24.0 {SHA}", PACK)
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertEqual((self._vdir("test") / "packs" / "verify_2400.pck").read_bytes(), PACK)
        calls = self.calls.read_text()
        self.assertIn("test-env up 2h", calls)
        self.assertNotIn("curl", calls)
        self.assert_prod_untouched()

    def assert_prod_untouched(self) -> None:
        self.assertEqual((self._vdir("prod") / ".env").read_text(), ENV)
        self.assertFalse((self._vdir("prod") / "packs" / "verify_2400.pck").exists())

    def test_test_target_rejects_truncated_or_missing_sum(self) -> None:
        for request in ("0.24.0", f"0.24.0 {SHA}"):
            with self.subTest(request):
                self.assertNotEqual(self.run_deploy("test", request, PACK[:-1]).returncode, 0)
                self.assert_unchanged("test")


if __name__ == "__main__":
    unittest.main()
