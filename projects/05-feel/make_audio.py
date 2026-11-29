#!/usr/bin/env python3
"""Sounds for the game's feel (game/assets/feel/audio/): footsteps on each kind
of ground, the rifle, impacts and casings, breathing, doors, the street and
the house at night and by day, the title screen, the menus.

    python3 projects/05-feel/make_audio.py

All synthesised here from fixed seeds (numpy only), so the files can be made
again exactly. Nothing is downloaded. Mono, 16-bit, 22,050 Hz (44,100 for the
rifle, whose crack needs the top end).
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "assets" / "feel" / "audio"
RATE = 22050


def write(name: str, data: np.ndarray, rate: int = RATE, peak: float = 0.89):
    data = np.asarray(data, dtype=np.float64)
    m = np.max(np.abs(data)) or 1.0
    pcm = (data / m * peak * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())


def lp(x, cutoff, rate=RATE):
    a = math.exp(-2.0 * math.pi * cutoff / rate)
    n = min(len(x), int(rate * 0.5))
    k = (1 - a) * a ** np.arange(n)
    m = len(x) + n
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(k, m), m)[: len(x)]


def bp(x, lo, hi, rate=RATE):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    spec[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(spec, len(x))


def env(n, attack, decay, rate=RATE):
    t = np.arange(n) / rate
    return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / max(decay, 1e-4))


def reverb(x, seconds, wet, seed, damp=3000, rate=RATE):
    rng = np.random.default_rng(seed)
    n = int(rate * seconds)
    tail = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    tail = lp(tail, damp, rate)
    tail[: int(rate * 0.015)] *= np.linspace(0, 1, int(rate * 0.015))
    m = len(x) + n
    out = np.fft.irfft(np.fft.rfft(x, m + n) * np.fft.rfft(tail, m + n), m + n)[:m]
    out /= np.max(np.abs(out)) or 1
    dry = np.concatenate([x, np.zeros(n)])
    dry /= np.max(np.abs(dry)) or 1
    return dry * (1 - wet) + out * wet


def loopable(data, fade=0.6, rate=RATE):
    n = int(rate * fade)
    out = data[:-n].copy()
    ramp = np.linspace(0.0, 1.0, n)
    out[:n] = data[-n:] * (1.0 - ramp) + out[:n] * ramp
    return out


# --- Footsteps --------------------------------------------------------------------------

def step(rng, kind):
    """One footfall: heel then toe, with the ground's own character."""
    n = int(RATE * 0.32)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for at, amp in ((0.0, 1.0), (rng.uniform(0.045, 0.07), rng.uniform(0.45, 0.7))):
        i = int(at * RATE)
        m = n - i
        tt = np.arange(m) / RATE
        noise = rng.standard_normal(m)
        if kind == "concrete":
            body = bp(noise, 300, 4500) * np.exp(-tt * 70) + np.sin(2 * math.pi * 95 * tt) * np.exp(-tt * 45) * 0.6
            grit = bp(rng.standard_normal(m), 3000, 9000) * np.exp(-tt * 30) * 0.25
            hit = body + grit
        elif kind == "wood":
            hit = (np.sin(2 * math.pi * rng.uniform(140, 180) * tt) * np.exp(-tt * 28) * 0.9
                   + np.sin(2 * math.pi * rng.uniform(330, 420) * tt) * np.exp(-tt * 40) * 0.4
                   + bp(noise, 200, 2500) * np.exp(-tt * 60) * 0.5)
            if rng.random() < 0.35:     # a board gives a little
                creak_t = int(0.06 * RATE)
                ph = np.cumsum(2 * math.pi * (420 + 60 * np.sin(tt * 30)) / RATE)
                hit += np.sign(np.sin(ph)) * 0.05 * np.exp(-np.maximum(tt - 0.06, 0) * 25) * (tt > 0.06)
        elif kind == "grass":
            # dead grass and leaves: a dry crunch, spread out
            crunch = np.zeros(m)
            for _ in range(rng.integers(14, 26)):
                j = int(rng.uniform(0, 0.11) * RATE)
                k = int(0.012 * RATE)
                if j + k < m:
                    crunch[j:j + k] += bp(rng.standard_normal(k), 1500, 8000) * rng.uniform(0.3, 1.0) * np.hanning(k)
            hit = crunch + lp(noise, 300) * np.exp(-tt * 40) * 2.0
        elif kind == "metal":
            hit = (bp(noise, 400, 6000) * np.exp(-tt * 60) * 0.6)
            for f in (310.0, 742.0, 1290.0):
                hit += np.sin(2 * math.pi * f * rng.uniform(0.97, 1.03) * tt) * np.exp(-tt * 18) * 0.25
        else:
            hit = noise * np.exp(-tt * 50)
        out[i:] += hit * amp
    out *= np.minimum(1, t / 0.002)
    return out


# --- The rifle --------------------------------------------------------------------------

def gunshot(rng, rate=44100):
    """A carbine: the supersonic crack, the muzzle blast, and its echo off the houses."""
    secs = 3.2
    n = int(rate * secs)
    t = np.arange(n) / rate
    crack = bp(rng.standard_normal(n), 2500, 14000, rate) * np.exp(-t * 350) * 1.2
    blast = lp(rng.standard_normal(n), 900, rate) * np.exp(-t * 28) * 3.0
    thump = np.sin(2 * math.pi * 55 * t) * np.exp(-t * 18) * 0.9
    mech = np.zeros(n)
    i = int(0.055 * rate)
    m = int(0.03 * rate)
    mech[i:i + m] = bp(rng.standard_normal(m), 2000, 7000, rate) * np.hanning(m) * 0.25
    dry = crack + blast + thump + mech
    out = reverb(dry, 2.6, 0.38, 3, 2500, rate)[:n]
    # two slap echoes off the street's houses
    for delay, amp in ((0.19, 0.35), (0.41, 0.2)):
        d = int(delay * rate)
        out[d:] += lp(dry[: n - d], 2000, rate) * amp
    return out


def casing(rng):
    n = int(RATE * 0.9)
    out = np.zeros(n)
    at = 0.0
    amp = 1.0
    for k in range(4):
        i = int(at * RATE)
        m = n - i
        tt = np.arange(m) / RATE
        ring = sum(np.sin(2 * math.pi * f * tt) / (1 + j) for j, f in enumerate((3900.0, 6150.0, 8800.0)))
        out[i:] += ring * np.exp(-tt * 40) * amp
        at += 0.12 * (0.7 ** k) + 0.03
        amp *= 0.55
    return out


def impact(rng, kind):
    n = int(RATE * 0.8)
    t = np.arange(n) / RATE
    noise = rng.standard_normal(n)
    if kind == "metal":
        out = bp(noise, 1500, 9000) * np.exp(-t * 80)
        for f in (1800.0, 2700.0, 4100.0):
            out += np.sin(2 * math.pi * f * t) * np.exp(-t * 14) * 0.2
    elif kind == "wood":
        out = bp(noise, 300, 4000) * np.exp(-t * 60) + np.sin(2 * math.pi * 230 * t) * np.exp(-t * 35) * 0.5
    else:   # concrete, brick, ground: a smack and grit falling
        out = bp(noise, 600, 7000) * np.exp(-t * 90)
        grit = np.zeros(n)
        for _ in range(30):
            j = int(rng.uniform(0.02, 0.4) * RATE)
            k = int(0.004 * RATE)
            grit[j:j + k] += bp(rng.standard_normal(k), 3000, 9000) * rng.uniform(0.05, 0.25)
        out += grit
    return reverb(out, 0.6, 0.2, 5)[:n]


# --- Body ------------------------------------------------------------------------------

def land(rng):
    n = int(RATE * 0.45)
    t = np.arange(n) / RATE
    return lp(rng.standard_normal(n), 400) * np.exp(-t * 25) * 3 + np.sin(2 * math.pi * 60 * t) * np.exp(-t * 20)


def breath(rng, hard=True):
    """Out of breath after a run: in, out, in, out, slowing."""
    secs = 6.0
    n = int(RATE * secs)
    out = np.zeros(n)
    at = 0.0
    k = 0
    while at < secs - 0.5:
        dur = (0.32 if k % 2 == 0 else 0.42) * (1.0 + at / secs * (0.8 if hard else 0.4))
        i, m = int(at * RATE), int(dur * RATE)
        if i + m >= n:
            break
        air = bp(rng.standard_normal(m), 500 if k % 2 == 0 else 350, 3200 if k % 2 == 0 else 2400)
        shape = np.sin(np.linspace(0, math.pi, m)) ** (1.6 if k % 2 == 0 else 1.2)
        out[i:i + m] += air * shape * (0.8 if k % 2 == 0 else 1.0) * (1.0 - 0.5 * at / secs)
        at += dur + (0.08 if k % 2 == 0 else 0.18) * (1.0 + at / secs)
        k += 1
    return out


def click(rng, pitch=1.0):
    n = int(RATE * 0.12)
    t = np.arange(n) / RATE
    return (bp(rng.standard_normal(n), 2000 * pitch, 8000) * np.exp(-t * 300)
            + np.sin(2 * math.pi * 1800 * pitch * t) * np.exp(-t * 120) * 0.4)


def house_door(rng, opening=True):
    secs = 1.6 if opening else 0.9
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    if opening:
        f = 220 + 80 * np.sin(2 * math.pi * 0.9 * t) + 30 * np.sin(2 * math.pi * 3.3 * t)
        ph = np.cumsum(2 * math.pi * f / RATE)
        squeal = bp(2 * ((ph / (2 * math.pi)) % 1.0) - 1, 400, 3000) * np.minimum(1, t / 0.1) * np.minimum(1, (secs - t) / 0.3) * 0.35
        latch = np.zeros(n)
        m = int(0.05 * RATE)
        latch[:m] = bp(rng.standard_normal(m), 1500, 6000) * np.hanning(m)
        return reverb(squeal + latch, 0.8, 0.25, 9)[:n]
    thud = lp(rng.standard_normal(n), 600) * np.exp(-t * 30) * 2 + np.sin(2 * math.pi * 90 * t) * np.exp(-t * 25)
    latch = np.zeros(n)
    i = int(0.03 * RATE)
    m = int(0.04 * RATE)
    latch[i:i + m] = bp(rng.standard_normal(m), 2000, 7000) * np.hanning(m) * 0.6
    return reverb(thud + latch, 0.7, 0.25, 10)[:n]


# --- Places ----------------------------------------------------------------------------

def night_street(rng):
    """Late October, after rain, no wind: drips from the gutters, the town's
    hum far off, a dog two streets away, once an owl."""
    secs = 40.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    hum = lp(rng.standard_normal(n), 120) * 3.0 + np.sin(2 * math.pi * 60 * t) * 0.01
    air = bp(rng.standard_normal(n), 200, 1200) * 0.04 * (0.7 + 0.3 * np.sin(2 * math.pi * t / secs * 3))
    out = hum + air
    for _ in range(70):            # drips
        i = int(rng.uniform(0, secs - 0.3) * RATE)
        m = int(0.15 * RATE)
        tt = np.arange(m) / RATE
        f = rng.uniform(900, 2200) * np.exp(-tt * 12)
        out[i:i + m] += np.sin(np.cumsum(2 * math.pi * f / RATE)) * np.exp(-tt * 45) * rng.uniform(0.05, 0.18)
    for at in (7.5, 9.0, 26.0):    # a dog, far off
        i = int(at * RATE)
        for b in range(2):
            m = int(0.22 * RATE)
            tt = np.arange(m) / RATE
            bark = np.sin(np.cumsum(2 * math.pi * (480 - 220 * tt / 0.22) / RATE)) * np.sin(np.linspace(0, math.pi, m))
            bark = lp(bp(bark + 0.3 * rng.standard_normal(m), 300, 2000), 1200)
            j = i + int(b * 0.36 * RATE)
            out[j:j + m] += bark * 0.06
    i = int(18.0 * RATE)            # an owl
    for k, (dur, f) in enumerate(((0.35, 390.0), (0.18, 380.0), (0.6, 370.0))):
        m = int(dur * RATE)
        tt = np.arange(m) / RATE
        hoot = np.sin(2 * math.pi * f * tt) * np.sin(np.linspace(0, math.pi, m)) ** 1.5
        out[i:i + m] += hoot * 0.05
        i += m + int(0.15 * RATE)
    return loopable(reverb(out, 2.5, 0.3, 11)[:n], 1.5)


def day_street(rng):
    """A still, overcast day: far traffic that never comes, sparrows, a crow."""
    secs = 40.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = lp(rng.standard_normal(n), 250) * 2.0 + bp(rng.standard_normal(n), 300, 2500) * 0.05
    for _ in range(40):            # sparrows chirping in bursts
        i = int(rng.uniform(0, secs - 0.5) * RATE)
        for c in range(rng.integers(2, 6)):
            m = int(0.06 * RATE)
            tt = np.arange(m) / RATE
            f = rng.uniform(3500, 5200) + 1500 * np.sin(tt * 90)
            j = i + int(c * 0.09 * RATE)
            out[j:j + m] += np.sin(np.cumsum(2 * math.pi * f / RATE)) * np.hanning(m) * 0.05
    for at in (5.0, 21.0, 33.0):   # a crow
        for c in range(3):
            m = int(0.3 * RATE)
            tt = np.arange(m) / RATE
            caw = bp(np.sign(np.sin(2 * math.pi * 520 * tt)) + 0.5 * rng.standard_normal(m), 400, 2800) * np.sin(np.linspace(0, math.pi, m))
            j = int((at + c * 0.45) * RATE)
            out[j:j + m] += caw * 0.06
    return loopable(reverb(out, 2.0, 0.3, 12)[:n], 1.5)


def house_tone(rng):
    """Inside the house: the fridge's hum, the clock in the living room."""
    secs = 24.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    fridge = (np.sin(2 * math.pi * 60 * t) * 0.03 + np.sin(2 * math.pi * 120 * t) * 0.015) * (0.8 + 0.2 * np.sin(2 * math.pi * 0.05 * t))
    out = fridge + lp(rng.standard_normal(n), 150) * 0.8
    for k in range(int(secs)):   # tick, tock
        i = int(k * RATE)
        m = int(0.03 * RATE)
        tt = np.arange(m) / RATE
        out[i:i + m] += np.sin(2 * math.pi * (2400 if k % 2 else 2000) * tt) * np.exp(-tt * 200) * 0.08
    return loopable(reverb(out, 1.2, 0.3, 13)[:n], 1.0)


def title_drone(rng):
    """For the title screen: a low, slow, minor pad with a far bell now and then."""
    secs = 32.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for f, a in ((55.0, 0.5), (65.4, 0.32), (82.4, 0.26), (110.0, 0.18), (130.8, 0.1), (164.8, 0.06)):
        lfo = 0.6 + 0.4 * np.sin(2 * math.pi * t / secs * rng.integers(1, 4) + rng.uniform(0, 6))
        out += np.sin(2 * math.pi * f * t + 0.3 * np.sin(2 * math.pi * 0.11 * t)) * a * lfo
    out += lp(rng.standard_normal(n), 400) * 0.5
    for at, f in ((3.0, 659.3), (15.0, 587.3), (24.0, 523.3)):
        i = int(at * RATE)
        m = int(6.0 * RATE)
        tt = np.arange(m) / RATE
        bell = sum(np.sin(2 * math.pi * f * r * tt) / (1 + k) for k, r in enumerate((1.0, 2.76, 5.4)))
        out[i:i + m] += bell * np.exp(-tt * 0.9) * 0.08
    return loopable(reverb(out, 4.0, 0.5, 14)[:n], 3.0)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(1998)
    for kind in ("concrete", "wood", "grass", "metal"):
        for i in range(4):
            write(f"step_{kind}_{i}", step(rng, kind))
    write("gunshot", gunshot(rng), 44100)
    write("casing", casing(rng))
    for kind in ("concrete", "wood", "metal"):
        write(f"impact_{kind}", impact(rng, kind))
    write("land", land(rng))
    write("breath_hard", breath(rng, True))
    write("click", click(rng))
    write("ui_move", click(rng, 0.7), peak=0.4)
    write("ui_select", click(rng, 1.3), peak=0.6)
    write("door_open", house_door(rng, True))
    write("door_close", house_door(rng, False))
    write("ambience_night", night_street(rng))
    write("ambience_day", day_street(rng))
    write("house_tone", house_tone(rng))
    write("title", title_drone(rng))
    for p in sorted(OUT.glob("*.wav")):
        print(f"{p.relative_to(ROOT)}  {p.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
