#!/usr/bin/env python3
"""Generate the procedural sound assets for Treasure Tides (stdlib only).

Writes mono 44.1 kHz 16-bit WAVs under assets/audio/. Deterministic: every
sound uses a fixed seed. Run from anywhere: python3 tools/make_audio.py
"""
import array
import math
import os
import random
import struct
import time
import wave
from typing import Callable, List

SR = 44100
TAU = 2.0 * math.pi
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


# ---------- helpers ----------

def noise(rng: random.Random, n: int) -> List[float]:
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def lowpass(x: List[float], fc: float, passes: int = 1, circular: bool = False) -> List[float]:
    """One-pole lowpass. With circular=True the loop is run extra times so the
    end state matches the start state (seamless periodic output)."""
    a = 1.0 - math.exp(-TAU * fc / SR)
    out = x
    for _ in range(passes):
        y = out[-1] if circular else 0.0
        res: List[float] = []
        reps = 4 if circular else 1
        for r in range(reps):
            res = []
            for s in out:
                y += a * (s - y)
                res.append(y)
        out = res
    return out


def normalise(x: List[float], peak: float) -> List[float]:
    m = max(abs(s) for s in x) or 1.0
    k = peak / m
    return [s * k for s in x]


def fade(x: List[float], fin: float = 0.004, fout: float = 0.03) -> List[float]:
    n = len(x)
    a = max(1, int(fin * SR))
    b = max(1, int(fout * SR))
    for i in range(min(a, n)):
        x[i] *= i / a
    for i in range(min(b, n)):
        x[n - 1 - i] *= i / b
    return x


def write_wav(path: str, x: List[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = array.array("h", [max(-32767, min(32767, int(s * 32767))) for s in x])
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("  wrote", os.path.relpath(path, os.path.join(ROOT, "..", "..")), f"({len(x) / SR:.2f}s)", flush=True)


def mix(*parts: List[float]) -> List[float]:
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, s in enumerate(p):
            out[i] += s
    return out


# ---------- loops ----------

def make_waves(path: str) -> None:
    dur = 12.0
    n = int(dur * SR)
    rng = random.Random(1001)
    w = noise(rng, n)
    hi = lowpass(w, 2200, 1, True)
    mid = lowpass(w, 600, 2, True)
    low = lowpass(w, 90, 2, True)
    out = []
    for i in range(n):
        t = i / n  # 0..1 over the loop; integer cycles keep it periodic
        swell = 0.5 + 0.5 * math.sin(TAU * 3 * t)          # 4 s wave period
        swell2 = 0.5 + 0.5 * math.sin(TAU * 5 * t + 1.3)
        env = 0.25 + 0.55 * swell * swell + 0.2 * swell2
        crash = max(0.0, math.sin(TAU * 3 * t + 0.8)) ** 3  # hissy foam on the crest
        out.append(hi[i] * (0.15 + 0.5 * crash) * env + mid[i] * 0.9 * env + low[i] * 2.5 * (0.5 + 0.5 * swell))
    write_wav(path, normalise(out, 0.5))


def make_wind(path: str) -> None:
    dur = 10.0
    n = int(dur * SR)
    rng = random.Random(1002)
    w = noise(rng, n)
    body = lowpass(w, 700, 2, True)
    air = lowpass(w, 2500, 1, True)
    out = []
    for i in range(n):
        t = i / n
        gust = 0.5 + 0.5 * math.sin(TAU * 2 * t) * math.sin(TAU * 3 * t + 0.6)
        gust = 0.3 + 0.7 * gust * gust
        # howl: integer cycles of the carrier and modulator keep the phase periodic
        ph = TAU * (400.0 * dur * t) + 6.0 * math.sin(TAU * 4 * t) + 4.0 * math.sin(TAU * 7 * t)
        howl = math.sin(ph) * 0.05 * gust * gust
        out.append(body[i] * 1.2 * gust + air[i] * 0.2 * gust + howl)
    write_wav(path, normalise(out, 0.5))


# ---------- one-shots ----------

def make_cannon(path: str, seed: int, pitch: float, dur: float) -> None:
    rng = random.Random(seed)
    n = int(dur * SR)
    boom = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = pitch * 32.0 + pitch * 98.0 * math.exp(-t / 0.07)
        ph += TAU * f / SR
        boom.append(math.sin(ph) * math.exp(-t / 0.28))
    w = noise(rng, n)
    crack = lowpass(w, 600, 1)
    crack = [c * math.exp(-i / SR / 0.045) for i, c in enumerate(crack)]
    rum = lowpass(noise(rng, n), 180, 2)
    rum = [r * math.exp(-i / SR / 0.45) * 3.0 for i, r in enumerate(rum)]
    x = mix([b * 1.0 for b in boom], [c * 2.2 for c in crack], rum)
    write_wav(path, fade(normalise(x, 0.9), 0.002, 0.08))


def make_splash(path: str, seed: int, dur: float, big: bool) -> None:
    rng = random.Random(seed)
    n = int(dur * SR)
    ph = 0.0
    plop = []
    for i in range(n):
        t = i / SR
        f = (110.0 if big else 140.0) + 260.0 * (1 - math.exp(-t / 0.05))
        ph += TAU * f / SR
        plop.append(math.sin(ph) * math.exp(-t / (0.12 if big else 0.07)))
    w = noise(rng, n)
    body = lowpass(w, 600 if big else 900, 2)
    body = [b * math.exp(-i / SR / (0.18 if big else 0.1)) * 3.0 for i, b in enumerate(body)]
    a, b = lowpass(w, 3200, 1), lowpass(w, 450, 1)
    spray = [(a[i] - b[i]) * (1 - math.exp(-i / SR / 0.01)) * math.exp(-i / SR / (0.3 if big else 0.16)) for i in range(n)]
    x = mix([p * 0.6 for p in plop], body, [s * 1.4 for s in spray])
    write_wav(path, fade(normalise(x, 0.85), 0.003, 0.08))


def make_fish(path: str, seed: int, base: float) -> None:
    rng = random.Random(seed)
    dur = 0.28
    n = int(dur * SR)
    x = [0.0] * n
    for k in range(rng.randint(2, 3)):
        start = int(rng.uniform(0.0, 0.12) * SR) if k else 0
        f0 = base * rng.uniform(0.8, 1.3)
        ph = 0.0
        for i in range(start, n):
            t = (i - start) / SR
            f = f0 * (1.0 + 2.2 * (1 - math.exp(-t / 0.025)))
            ph += TAU * f / SR
            x[i] += math.sin(ph) * math.exp(-t / 0.035) * (0.8 if k else 1.0)
    write_wav(path, fade(normalise(x, 0.7), 0.001, 0.05))


def make_gull(path: str, seed: int) -> None:
    rng = random.Random(seed)
    dur = rng.uniform(1.0, 1.7)
    n = int(dur * SR)
    syl = rng.randint(3, 5)
    base = rng.uniform(2000.0, 2500.0)
    x = [0.0] * n
    ph = 0.0
    vph = 0.0
    for i in range(n):
        t = i / n
        s = (t * syl) % 1.0               # position within the syllable
        env = math.sin(math.pi * s) ** 0.6 * (1.0 - 0.5 * t)
        sweep = 1.0 + 0.55 * math.sin(math.pi * min(1.0, s * 1.2)) - 0.25 * s
        vph += TAU * 32.0 / SR
        f = base * sweep * (1.0 + 0.04 * math.sin(vph))
        ph += TAU * f / SR
        v = math.sin(ph) + 0.55 * math.sin(2 * ph) + 0.3 * math.sin(3 * ph + 0.5) + 0.12 * math.sin(5 * ph)
        x[i] = v * env
    write_wav(path, fade(normalise(x, 0.7), 0.02, 0.1))


def make_creak(path: str, seed: int) -> None:
    rng = random.Random(seed)
    dur = rng.uniform(0.6, 1.2)
    n = int(dur * SR)
    base = rng.uniform(88.0, 125.0)
    nz = lowpass(noise(rng, n), 800, 2)
    x = []
    ph = 0.0
    jit = 0.0
    slip = 0.0
    for i in range(n):
        t = i / n
        if i % 220 == 0:                  # stick-slip: random jolts every ~5 ms
            slip = rng.uniform(0.2, 1.0)
        jit += 0.02 * (rng.uniform(-1, 1) - jit)
        f = base * (1.0 + 0.35 * math.sin(math.pi * t) + 0.08 * jit)
        ph += TAU * f / SR
        stack = sum(math.sin(h * ph) / h ** 0.7 for h in range(1, 9))
        env = math.sin(math.pi * t) ** 1.5
        x.append((stack * (0.4 + 0.6 * slip) * 0.5 + nz[i] * 1.5) * env)
    write_wav(path, fade(normalise(x, 0.6), 0.03, 0.1))


# ---------- main ----------

def main() -> None:
    t0 = time.time()
    amb = os.path.join(ROOT, "ambience")
    sfx = os.path.join(ROOT, "sfx")
    print("ambience loops")
    make_waves(os.path.join(amb, "waves.wav"))
    make_wind(os.path.join(amb, "wind.wav"))
    print("cannon")
    for i, (pitch, dur) in enumerate([(0.68, 1.6), (0.6, 1.7), (0.75, 1.5), (0.68, 1.8)]):
        make_cannon(os.path.join(sfx, "cannon", f"cannon_{i:03d}.wav"), 2000 + i, pitch, dur)
    print("splash")
    for i, dur in enumerate([0.5, 0.6, 0.55]):
        make_splash(os.path.join(sfx, "splash", f"splash_{i:03d}.wav"), 3000 + i, dur, False)
    for i, dur in enumerate([1.0, 1.1]):
        make_splash(os.path.join(sfx, "drench", f"splash_big_{i:03d}.wav"), 3100 + i, dur, True)
    print("fish")
    for i, base in enumerate([320.0, 400.0, 480.0]):
        make_fish(os.path.join(sfx, "fish", f"fish_{i:03d}.wav"), 4000 + i, base)
    print("gulls")
    for i in range(4):
        make_gull(os.path.join(amb, "gull", f"gull_{i:03d}.wav"), 5000 + i)
    print("creaks")
    for i in range(4):
        make_creak(os.path.join(amb, "creak", f"creak_{i:03d}.wav"), 6000 + i)
    print(f"done in {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main()
