"""Synthesizes every sound in assets/sfx. Own work, so there is no licence to track.

  python3 app/tool/make_sfx.py

Three takes of each sound with slightly different pitch: the app never plays the same take
twice in a row.
"""

import math
import pathlib
import random
import struct
import wave

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sfx"


def save(name, samples, gain=0.8):
    peak = max(1e-6, max(abs(s) for s in samples))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(32767 * gain * s / peak)) for s in samples))


def noise(n, cut, rng):
    """White noise through a one-pole low-pass; cut 0..1, lower is darker."""
    out, y = [], 0.0
    for _ in range(n):
        y += cut * (rng.uniform(-1, 1) - y)
        out.append(y)
    return out


def at(buf, start, part, gain=1.0):
    i0 = int(start * RATE)
    for i, s in enumerate(part):
        if i0 + i < len(buf):
            buf[i0 + i] += s * gain


def env(samples, decay, attack=0.002):
    return [s * min(1, i / (attack * RATE)) * math.exp(-i / RATE / decay) for i, s in enumerate(samples)]


def tone(freq, dur, decay, drop=0.0, harm=(1,)):
    out, ph = [], 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        ph += 2 * math.pi * freq * (1 - drop * min(1, t / dur)) / RATE
        out.append(sum(a * math.sin(ph * (k + 1)) for k, a in enumerate(harm)) * math.exp(-t / decay))
    return out


def stamp(p, rng):
    b = [0.0] * int(0.42 * RATE)
    at(b, 0, tone(92 * p, 0.3, 0.06, drop=0.5), 1.0)
    at(b, 0, env(noise(int(0.1 * RATE), 0.35, rng), 0.018), 1.1)
    at(b, 0.012, env(noise(int(0.2 * RATE), 0.06, rng), 0.05), 1.6)
    at(b, 0.13, env(noise(int(0.12 * RATE), 0.2, rng), 0.03), 0.18)
    return b


def paper(p, rng):
    n = int(0.3 * RATE)
    raw = noise(n, min(0.95, 0.5 * p), rng)
    slow = noise(n, 0.004, rng)
    top = max(abs(s) for s in slow)
    return [r * (0.35 + abs(s) / top) * math.sin(math.pi * (i / n) ** 0.7) for i, (r, s) in enumerate(zip(raw, slow))]


def tick(p, rng):
    b = [0.0] * int(0.05 * RATE)
    at(b, 0, tone(1500 * p, 0.03, 0.004), 0.6)
    at(b, 0, env(noise(int(0.03 * RATE), 0.6, rng), 0.004), 0.7)
    return b


def key(p, rng):
    b = [0.0] * int(0.12 * RATE)
    at(b, 0, env(noise(int(0.05 * RATE), 0.4, rng), 0.006), 1)
    at(b, 0, tone(240 * p, 0.06, 0.015), 0.6)
    at(b, 0.055, env(noise(int(0.04 * RATE), 0.5, rng), 0.005), 0.35)
    return b


def wipe(p, rng):
    n = int(0.34 * RATE)
    return [s * math.sin(math.pi * i / n) * (0.6 + 0.4 * math.sin(i / RATE * 2 * math.pi * 23 * p)) for i, s in enumerate(noise(n, 0.75, rng))]


def printer(p, rng):
    b = [0.0] * int(0.62 * RATE)
    for line in range(3):
        for k in range(11):
            at(b, line * 0.2 + k * 0.014, env(noise(int(0.012 * RATE), 0.7, rng), 0.004), 1)
            at(b, line * 0.2 + k * 0.014, tone(780 * p, 0.012, 0.005), 0.35)
    return b


def good(p, rng):
    b = [0.0] * int(1.0 * RATE)
    for i, f in enumerate((261.6, 329.6, 392.0)):
        at(b, i * 0.035, tone(f * p, 0.95, 0.32, harm=(1, 0.3, 0.12)), 0.5)
    return b


def bad(p, rng):
    b = [0.0] * int(0.45 * RATE)
    at(b, 0, tone(130 * p, 0.4, 0.09, drop=0.25, harm=(1, 0.25)), 1)
    at(b, 0, env(noise(int(0.12 * RATE), 0.08, rng), 0.03), 0.8)
    return b


def moat(p, rng):
    b = [0.0] * int(2.0 * RATE)
    at(b, 0, stamp(p, rng), 0.9)
    for i, f in enumerate((130.8, 261.6, 329.6, 392.0, 523.3)):
        at(b, 0.16 + i * 0.07, tone(f * p, 1.6, 0.55, harm=(1, 0.35, 0.15)), 0.42)
    return b


def coin(p, rng):
    b = [0.0] * int(0.5 * RATE)
    for d, f in ((0, 2100), (0.06, 2650), (0.13, 2350)):
        at(b, d, tone(f * p, 0.3, 0.06, harm=(1, 0.0, 0.4)), 0.5)
    return b


def drop(p, rng):
    b = [0.0] * int(0.4 * RATE)
    at(b, 0, tone(150 * p, 0.2, 0.05, drop=0.4), 1)
    at(b, 0, env(noise(int(0.1 * RATE), 0.2, rng), 0.02), 0.8)
    at(b, 0.16, tone(170 * p, 0.12, 0.03, drop=0.4), 0.3)
    return b


def room():
    """Loop: low hum, faint rain and a wall clock. Cross-faded so it has no seam."""
    rng, n, f = random.Random(5), 8 * RATE, RATE
    rain = noise(n + f, 0.12, rng)
    rain = [rain[i] * (i / f) + rain[n + i] * (1 - i / f) if i < f else rain[i] for i in range(n)]
    b = [0.5 * r + 0.05 * math.sin(2 * math.pi * 50 * i / RATE) + 0.02 * math.sin(2 * math.pi * 100 * i / RATE) for i, r in enumerate(rain)]
    for s in range(8):
        at(b, s + 0.02, tone(900 if s % 2 else 760, 0.03, 0.005), 0.12)
    return b


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for fn in (stamp, paper, tick, key, wipe, printer, good, bad, moat, coin, drop):
        for i, pitch in enumerate((1.0, 0.94, 1.07)):
            save(f"{fn.__name__}{i}", fn(pitch, random.Random(i * 7 + 1)))
    save("room", room(), gain=0.35)
