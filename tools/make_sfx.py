#!/usr/bin/env python3
"""Próbki dźwięku interfejsu (#475, ADR 0031): klik przycisku i powiadomienie.

Skrypt syntezuje je deterministycznie (bez losowości, sama biblioteka standardowa) i zapisuje jako
16-bitowe WAV mono 22 050 Hz w assets/sfx/. To nasze własne próbki na licencji CC0 (assets/sfx/LICENSE.md).
Właścicielka może je podmienić na własne nagrania pod tymi samymi nazwami plików.

Użycie:
  python3 tools/make_sfx.py           zapisuje próbki
  python3 tools/make_sfx.py --check   sprawdza, czy pliki w repo są takie, jak z generatora
"""
from __future__ import annotations

import argparse
import io
import math
import struct
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sfx"
RATE = 22050


def _env(t: float, attack: float, decay: float) -> float:
    """Obwiednia: szybkie narastanie i wykładnicze wybrzmienie."""
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / decay)


def click() -> list[float]:
    """Krótkie drewniane „tok”: opadający ton 1400→700 Hz i cichsza oktawa wyżej, 45 ms."""
    n = int(RATE * 0.045)
    out: list[float] = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        freq = 700.0 + 700.0 * math.exp(-t / 0.006)
        phase += 2.0 * math.pi * freq / RATE
        s = math.sin(phase) + 0.3 * math.sin(2.0 * phase)
        out.append(0.55 * s * _env(t, 0.0015, 0.009))
    return out


def notify() -> list[float]:
    """Dwa dzwoneczki w górę (E6, potem A6) z alikwotami, 380 ms."""
    n = int(RATE * 0.38)
    notes = [(0.0, 1318.5), (0.11, 1760.0)]
    out: list[float] = []
    for i in range(n):
        t = i / RATE
        s = 0.0
        for start, freq in notes:
            if t < start:
                continue
            u = t - start
            e = _env(u, 0.003, 0.07)
            s += e * (math.sin(2.0 * math.pi * freq * u) + 0.35 * math.sin(2.0 * math.pi * 2.76 * freq * u) * math.exp(-u / 0.03))
        out.append(0.32 * s)
    # łagodne wyciszenie ostatnich 20 ms, żeby nie trzaskało
    fade = int(RATE * 0.02)
    for k in range(fade):
        out[n - fade + k] *= 1.0 - k / fade
    return out


def to_wav(samples: list[float]) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(round(max(-1.0, min(1.0, s)) * 32767))) for s in samples))
    return buf.getvalue()


SOUNDS = {"click.wav": click, "notify.wav": notify}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="tylko sprawdź pliki w repo")
    args = ap.parse_args()
    bad = []
    for name, make in SOUNDS.items():
        data = to_wav(make())
        path = OUT / name
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                bad.append(name)
            continue
        OUT.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        print(f"{path.relative_to(ROOT)}: {len(data)} B")
    if bad:
        print("Inne niż z generatora: " + ", ".join(bad) + " (python3 tools/make_sfx.py)", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
