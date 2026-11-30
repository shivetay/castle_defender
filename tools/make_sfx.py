#!/usr/bin/env python3
"""Próbki dźwięku (#475, #476, ADR 0031): klik przycisku, powiadomienie i pętla gwaru zamku.

Skrypt syntezuje je deterministycznie (szum z własnego generatora ze stałym ziarnem, sama biblioteka standardowa) i zapisuje jako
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


class _Noise:
    """Deterministyczny szum biały [-1, 1] (LCG ze stałym ziarnem, niezależny od wersji Pythona)."""

    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF

    def next(self) -> float:
        self.state = (self.state * 1664525 + 1013904223) & 0xFFFFFFFF
        return self.state / 2147483647.5 - 1.0


AMBIENT_S = 8.0
## Długość przenikania końca pętli w jej początek (bez szwu przy zapętleniu).
AMBIENT_FADE_S = 0.5


def ambient() -> list[float]:
    """Gwar zamku (#476), pętla 8 s: wiatr, daleki pomruk tłumu, głosy i stuk kowala.

    Sygnał powstaje o AMBIENT_FADE_S dłuższy, a nadmiar przenika w początek (równa moc),
    więc ostatnia próbka przechodzi płynnie w pierwszą i pętla gra bez szwu.
    """
    n = int(RATE * AMBIENT_S)
    fade = int(RATE * AMBIENT_FADE_S)
    total = n + fade
    out = [0.0] * total
    noise = _Noise(476)
    # wiatr: szum przez dwa filtry dolnoprzepustowe, z wolnym falowaniem siły
    lp1 = lp2 = 0.0
    # tłum: szum pasmowy 250–900 Hz, modulowany rytmem sylab kilku rozmówców
    hp = hp_in = 0.0
    bp = 0.0
    for i in range(total):
        t = i / RATE
        w = noise.next()
        lp1 += 0.035 * (w - lp1)
        lp2 += 0.035 * (lp1 - lp2)
        gust = 0.65 + 0.35 * math.sin(2.0 * math.pi * t / 4.0) * math.sin(2.0 * math.pi * t / 8.0 + 1.3)
        wind = 2.6 * lp2 * gust
        c = noise.next()
        bp += 0.22 * (c - bp)
        hp = 0.93 * (hp + bp - hp_in)
        hp_in = bp
        syl = 0.0
        for rate, ph in ((3.1, 0.0), (4.3, 1.7), (2.6, 3.9), (5.2, 5.1)):
            syl += max(0.0, math.sin(2.0 * math.pi * rate * t + ph + 0.8 * math.sin(0.9 * t + ph)))
        out[i] = wind + 0.55 * hp * (0.35 + 0.3 * syl)
    # pojedyncze głosy: krótkie samogłoski (ton krtaniowy przez dwa formanty) w stałych chwilach
    voices = [(0.4, 150.0, 0.32), (1.3, 210.0, 0.22), (2.2, 125.0, 0.40), (3.6, 185.0, 0.28),
              (4.5, 240.0, 0.18), (5.4, 140.0, 0.35), (6.6, 200.0, 0.26), (7.5, 165.0, 0.30)]
    for start, f0, dur in voices:
        s0 = int(start * RATE)
        m = int(dur * RATE)
        f1 = 500.0 + 3.0 * f0
        f2 = 1100.0 + 4.0 * f0
        phase = 0.0
        for k in range(m):
            u = k / RATE
            f = f0 * (1.0 + 0.06 * math.sin(math.pi * u / dur))  # intonacja: ton w górę i w dół
            phase += 2.0 * math.pi * f / RATE
            env = math.sin(math.pi * u / dur) ** 2
            s = 0.0
            for h in range(1, 12):
                fh = h * f
                g = 1.0 / (1.0 + ((fh - f1) / 180.0) ** 2) + 0.5 / (1.0 + ((fh - f2) / 250.0) ** 2)
                s += g * math.sin(h * phase) / h
            out[s0 + k] += 0.05 * env * s
    # kowal: pary uderzeń młota w kowadło, cicho, jak z drugiego końca dziedzińca
    strikes = [0.9, 1.25, 3.0, 3.35, 5.1, 5.45, 6.9]
    for start in strikes:
        s0 = int(start * RATE)
        m = int(0.6 * RATE)
        for k in range(m):
            u = k / RATE
            s = 0.0
            for freq, amp, dec in ((1870.0, 1.0, 0.12), (2960.0, 0.6, 0.08), (4130.0, 0.35, 0.05), (870.0, 0.5, 0.03)):
                s += amp * math.sin(2.0 * math.pi * freq * u) * math.exp(-u / dec)
            s += 0.8 * noise.next() * math.exp(-u / 0.004)
            out[s0 + k] += 0.07 * _env(u, 0.0008, 1.0) * s
    # przenikanie: ogon za n wchodzi w początek
    for k in range(fade):
        a = k / fade
        out[k] = out[k] * math.sqrt(a) + out[n + k] * math.sqrt(1.0 - a)
    out = out[:n]
    peak = max(abs(s) for s in out)
    return [0.6 * s / peak for s in out]


def to_wav(samples: list[float]) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(round(max(-1.0, min(1.0, s)) * 32767))) for s in samples))
    return buf.getvalue()


SOUNDS = {"click.wav": click, "notify.wav": notify, "ambient.wav": ambient}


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
