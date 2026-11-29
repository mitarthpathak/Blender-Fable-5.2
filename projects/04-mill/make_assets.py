#!/usr/bin/env python3
"""Textures and sounds for the inside of the Halden mill (game/assets/mill/).

    python3 projects/04-mill/make_assets.py

Everything is generated here from fixed random seeds, so the files can be made
again byte for byte: painted writing on the walls, blood and drag marks, a torn
sheet of cloth, the foreman's calendar, and the mill's sounds (room tone, the
looms, bangs, creaks, whispers, a heartbeat, stingers). Nothing is downloaded.
Needs numpy and Pillow.
"""
from __future__ import annotations

import math
import random
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "assets" / "mill"
TEX = OUT / "textures"
AUD = OUT / "audio"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_COND = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
RATE = 22050


# --- Textures ----------------------------------------------------------------------------------

def _font(size: int, condensed=True) -> ImageFont.FreeTypeFont:
    path = FONT_COND if condensed and Path(FONT_COND).exists() else FONT
    return ImageFont.truetype(path, size)


def scrawl(text: str, name: str, colour=(70, 8, 6), size=(2048, 512), font_px=300, seed=1, drips=True):
    """Painted by hand with a wide brush: letters jostle and lean, the paint
    thins at the edges and runs down in drips."""
    rng = random.Random(seed)
    w, h = size
    mask = Image.new("L", size, 0)
    font = _font(font_px)
    draw = ImageDraw.Draw(mask)
    # measure the line, then place letter by letter
    widths = [draw.textlength(c, font=font) for c in text]
    total = sum(widths) * 0.96
    scale = min(1.0, (w * 0.92) / max(total, 1))
    if scale < 1.0:
        font = _font(int(font_px * scale))
        widths = [draw.textlength(c, font=font) for c in text]
        total = sum(widths) * 0.96
    x = (w - total) / 2
    base = h * 0.5 - font.size * 0.55
    for c, cw in zip(text, widths):
        if c != " ":
            glyph = Image.new("L", (int(font.size * 1.6), int(font.size * 1.6)), 0)
            ImageDraw.Draw(glyph).text((font.size * 0.2, font.size * 0.1), c, font=font, fill=255)
            glyph = glyph.rotate(rng.uniform(-9, 9), resample=Image.BICUBIC, expand=False)
            gx = int(x + rng.uniform(-6, 6) - font.size * 0.2)
            gy = int(base + rng.uniform(-font.size * 0.08, font.size * 0.08) - font.size * 0.1)
            mask.paste(255, (gx, gy), glyph)
        x += cw * 0.96
    # brush texture: rough edges and streaks along the stroke
    arr = np.asarray(mask, dtype=np.float32) / 255.0
    nrng = np.random.default_rng(seed)
    noise = nrng.random((h, w)).astype(np.float32)
    streak = np.asarray(Image.fromarray((noise * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(2)).resize((w, h)),
                        dtype=np.float32) / 255.0
    arr = np.clip(arr * (0.72 + 0.5 * streak), 0, 1)
    blurred = np.asarray(Image.fromarray((arr * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.2)), dtype=np.float32) / 255.0
    arr = np.clip((blurred - 0.18) * 1.9, 0, 1) * (0.75 + 0.25 * noise)
    if drips:
        out = Image.fromarray((arr * 255).astype(np.uint8))
        d = ImageDraw.Draw(out)
        cols = np.where(arr.max(axis=0) > 0.5)[0]
        for _ in range(int(len(cols) / 40) + 6):
            cx = int(rng.choice(cols)) if len(cols) else w // 2
            ys = np.where(arr[:, cx] > 0.5)[0]
            if len(ys) == 0:
                continue
            y0 = int(ys.max())
            length = rng.uniform(20, h - y0 - 4) if h - y0 > 30 else 10
            width = rng.uniform(3, 9)
            for k in range(int(length)):
                t = k / max(length, 1)
                r = width * (1.0 - 0.6 * t)
                a = int(230 * (1.0 - 0.5 * t))
                d.ellipse((cx - r / 2, y0 + k - r / 2, cx + r / 2, y0 + k + r / 2), fill=a)
            d.ellipse((cx - width * 0.6, y0 + length - width * 0.6, cx + width * 0.6, y0 + length + width * 0.6), fill=200)
        arr = np.asarray(out, dtype=np.float32) / 255.0
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    shade = 0.75 + 0.35 * streak
    for i in range(3):
        rgba[..., i] = np.clip(colour[i] * shade, 0, 255).astype(np.uint8)
    rgba[..., 3] = (arr * 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(TEX / f"{name}.png", optimize=True)


def tally(name: str, seed=7, size=(1024, 512)):
    """Days counted on the wall in groups of five, scratched in pencil and soot."""
    rng = random.Random(seed)
    img = Image.new("L", size, 0)
    d = ImageDraw.Draw(img)
    x, y = 40, 40
    for group in range(38):
        for k in range(4):
            px = x + k * 18 + rng.uniform(-3, 3)
            d.line((px, y + rng.uniform(-4, 4), px + rng.uniform(-6, 6), y + 90 + rng.uniform(-6, 6)), fill=210, width=6)
        d.line((x - 8, y + 70 + rng.uniform(-8, 8), x + 70, y + 18 + rng.uniform(-8, 8)), fill=210, width=6)
        x += 112
        if x > size[0] - 110:
            x = 40 + rng.uniform(0, 20)
            y += 120
            if y > size[1] - 120:
                break
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    rgba = Image.merge("RGBA", (Image.new("L", size, 28), Image.new("L", size, 24), Image.new("L", size, 22), img))
    rgba.save(TEX / f"{name}.png", optimize=True)


def blood(name: str, kind: str, seed=3, size=(1024, 1024)):
    """Old blood, nearly brown: a drag smear, a pool, or hand prints."""
    rng = random.Random(seed)
    nrng = np.random.default_rng(seed)
    w, h = size
    img = Image.new("L", size, 0)
    d = ImageDraw.Draw(img)
    if kind == "drag":
        # a smear the width of a body, pulled from bottom to top, with finger streaks
        for k in range(160):
            t = k / 160
            cx = w / 2 + math.sin(t * 5.0) * 40 + rng.uniform(-6, 6)
            cy = h * (1.0 - t)
            r = 150 * (1.0 - 0.55 * t) * rng.uniform(0.8, 1.1)
            d.ellipse((cx - r, cy - r * 0.35, cx + r, cy + r * 0.35), fill=int(200 * (1.0 - 0.6 * t)))
        for f in range(4):
            fx = w / 2 - 90 + f * 60 + rng.uniform(-10, 10)
            d.line((fx, h * 0.95, fx + rng.uniform(-30, 30), h * 0.35), fill=230, width=14)
    elif kind == "pool":
        for k in range(30):
            cx = w / 2 + rng.gauss(0, 120)
            cy = h / 2 + rng.gauss(0, 90)
            r = rng.uniform(60, 220)
            d.ellipse((cx - r, cy - r * 0.8, cx + r, cy + r * 0.8), fill=235)
        for k in range(40):
            a = rng.uniform(0, math.tau)
            dist = rng.uniform(260, 470)
            r = rng.uniform(4, 22)
            cx, cy = w / 2 + math.cos(a) * dist, h / 2 + math.sin(a) * dist * 0.8
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=210)
    else:  # hands
        for k in range(7):
            cx, cy = rng.uniform(150, w - 150), rng.uniform(150, h - 150)
            ang = rng.uniform(-0.6, 0.6)
            pts = []
            d.ellipse((cx - 70, cy - 60, cx + 70, cy + 90), fill=220)
            for f in range(5):
                fa = ang - 1.0 + f * 0.42 + (0.5 if f == 0 else 0)
                L = 130 if f in (2, 3) else (110 if f != 0 else 90)
                fx, fy = cx + math.sin(fa) * L, cy - math.cos(fa) * L
                d.line((cx + math.sin(fa) * 40, cy - math.cos(fa) * 40, fx, fy), fill=230, width=30)
            # it slid down
            d.rectangle((cx - 50, cy + 60, cx + 50, cy + 60 + rng.uniform(40, 200)), fill=140)
    arr = np.asarray(img.filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) / 255.0
    noise = nrng.random((h, w)).astype(np.float32)
    noise = np.asarray(Image.fromarray((noise * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4)), dtype=np.float32) / 255.0
    arr = np.clip(arr * (0.6 + 0.8 * noise), 0, 1)
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., 0] = (52 + 30 * noise).astype(np.uint8)
    rgba[..., 1] = (10 + 8 * noise).astype(np.uint8)
    rgba[..., 2] = (8 + 6 * noise).astype(np.uint8)
    rgba[..., 3] = (np.clip(arr * 1.15, 0, 1) * 235).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(TEX / f"{name}.png", optimize=True)


def sheet(name: str, seed=11, size=(512, 1024)):
    """A long sheet of mill cloth, yellowed and stained, its foot torn into strips."""
    rng = np.random.default_rng(seed)
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    weave = 0.93 + 0.04 * np.sin(xx * 1.7) * np.sin(yy * 1.9)
    stain = np.asarray(Image.fromarray((rng.random((h // 16, w // 16)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC),
                       dtype=np.float32) / 255.0
    grime = np.clip(yy / h, 0, 1) ** 1.8
    base = np.stack([0.78 * weave, 0.73 * weave, 0.62 * weave], axis=-1)
    base *= (1.0 - 0.35 * stain[..., None]) * (1.0 - 0.45 * grime[..., None])
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(base * 255, 0, 255).astype(np.uint8)
    alpha = np.ones((h, w), dtype=np.float32)
    # torn foot: strips of different lengths, and a few holes
    strip_w = 24
    for sx in range(0, w, strip_w):
        cut = h - rng.integers(10, int(h * 0.38))
        alpha[cut:, sx:sx + strip_w] = 0
        alpha[:, sx:sx + 2] *= 0.0 if rng.random() < 0.3 else 1.0
    for _ in range(9):
        cx, cy, r = rng.integers(0, w), rng.integers(0, h), rng.integers(8, 40)
        alpha[(xx - cx) ** 2 + (yy - cy) ** 2 < r * r] = 0
    alpha = np.asarray(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0)), dtype=np.float32)
    rgba[..., 3] = alpha.astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(TEX / f"{name}.png", optimize=True)


def calendar(name: str, size=(512, 640)):
    """The foreman's calendar, still on October 1995, the days crossed out to the 27th."""
    img = Image.new("RGB", size, (206, 196, 172))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, size[0], 150), fill=(96, 70, 52))
    d.text((24, 22), "HALDEN MILLS", font=_font(46, False), fill=(222, 210, 186))
    d.text((24, 84), "OCTOBER 1995", font=_font(40, False), fill=(222, 210, 186))
    f = _font(26, False)
    for i, day in enumerate("SMTWTFS"):
        d.text((26 + i * 68, 168), day, font=f, fill=(70, 60, 50))
    day = 1
    for row in range(5):
        for col in range(7):
            if row == 0 and col == 0:
                continue
            if day > 31:
                break
            x, y = 22 + col * 68, 212 + row * 80
            d.rectangle((x - 4, y - 4, x + 60, y + 70), outline=(150, 140, 120), width=2)
            d.text((x, y), str(day), font=f, fill=(60, 50, 44))
            if day <= 27:
                d.line((x - 2, y + 66, x + 58, y - 2), fill=(120, 20, 16), width=5)
                d.line((x - 2, y - 2, x + 58, y + 66), fill=(120, 20, 16), width=5)
            day += 1
    d.text((300, 590), "LAST SHIFT", font=_font(24, False), fill=(120, 20, 16))
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    arr = np.asarray(img, dtype=np.float32)
    rng = np.random.default_rng(5)
    stain = np.asarray(Image.fromarray((rng.random((20, 16)) * 255).astype(np.uint8)).resize(size, Image.BICUBIC), dtype=np.float32) / 255.0
    arr *= (0.75 + 0.25 * stain)[..., None]
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(TEX / f"{name}.png", optimize=True)


def textures():
    TEX.mkdir(parents=True, exist_ok=True)
    scrawl("THEY NEVER CLOCKED OUT", "scrawl_clocked_out", seed=1)
    scrawl("KEEP THE LOOMS RUNNING", "scrawl_looms", seed=2, colour=(24, 20, 18))
    scrawl("ELIAN  ELIAN  ELIAN", "scrawl_elian", seed=3, font_px=260)
    scrawl("DON'T LOOK AT IT", "scrawl_dont_look", seed=4, colour=(20, 18, 16), size=(1024, 384), font_px=200)
    scrawl("IT WEARS US", "scrawl_wears_us", seed=5, size=(1024, 384), font_px=220)
    scrawl("GO HOME", "scrawl_go_home", seed=6, size=(1024, 384), font_px=240, colour=(230, 226, 214))
    tally("scrawl_tally")
    blood("blood_drag", "drag", seed=3)
    blood("blood_pool", "pool", seed=4)
    blood("blood_hands", "hands", seed=5)
    sheet("cloth_sheet")
    calendar("calendar_1995")


# --- Sounds --------------------------------------------------------------------------------------

def _write(name: str, data: np.ndarray):
    data = np.asarray(data, dtype=np.float64)
    peak = np.max(np.abs(data)) or 1.0
    data = data / peak * 0.89
    pcm = (data * 32767).astype("<i2")
    with wave.open(str(AUD / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def _loopable(data: np.ndarray, fade=0.6) -> np.ndarray:
    """The last `fade` seconds faded into the first, the tail cut: a seamless loop."""
    n = int(RATE * fade)
    out = data[:-n].copy()
    ramp = np.linspace(0.0, 1.0, n)
    out[:n] = data[-n:] * (1.0 - ramp) + out[:n] * ramp
    return out


def _noise(n, rng):
    return rng.standard_normal(n)


def _lp_fast(x, cutoff):
    """A one-pole low-pass, as an FFT convolution with its exponential kernel (no scipy)."""
    a = math.exp(-2.0 * math.pi * cutoff / RATE)
    n = min(len(x), int(RATE * 0.5))
    k = (1 - a) * a ** np.arange(n)
    return np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(k, len(x) + n))[: len(x)]


def _bandpass(x, lo, hi):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    spec[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(spec, len(x))


def _reverb(x, seconds=2.5, wet=0.45, seed=0, damp=3000):
    """A big brick room: an exponentially decaying noise tail, darker as it fades."""
    rng = np.random.default_rng(seed)
    n = int(RATE * seconds)
    tail = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    tail = _lp_fast(tail, damp)
    tail[: int(RATE * 0.02)] *= np.linspace(0, 1, int(RATE * 0.02))
    m = len(x) + n
    out = np.fft.irfft(np.fft.rfft(x, m + n) * np.fft.rfft(tail, m + n), m + n)[:m]
    out /= np.max(np.abs(out)) or 1
    dry = np.concatenate([x, np.zeros(n)])
    dry /= np.max(np.abs(dry)) or 1
    return dry * (1 - wet) + out * wet


def _env(n, attack, decay):
    t = np.arange(n) / RATE
    return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / max(decay, 1e-4))


def drone(rng):
    """The mill's room tone: a deep rumble, a slow 50 Hz hum and far metal singing."""
    secs = 16.6
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    rumble = _lp_fast(_noise(n, rng), 90) * 6.0
    hum = 0.25 * np.sin(2 * math.pi * 50 * t) * (0.6 + 0.4 * np.sin(2 * math.pi * t / secs * 2))
    hum += 0.12 * np.sin(2 * math.pi * 100 * t + 0.3)
    sing = np.zeros(n)
    for f, a in ((233.0, 0.03), (311.5, 0.02), (466.0, 0.012), (587.0, 0.008)):
        sing += a * np.sin(2 * math.pi * f * t + rng.uniform(0, 6)) * (0.5 + 0.5 * np.sin(2 * math.pi * t / secs * rng.integers(1, 4) + rng.uniform(0, 6)))
    air = _bandpass(_noise(n, rng), 300, 1800) * 0.05
    return _loopable(rumble + hum + sing + air)


def loom_clack(rng):
    """A loom working somewhere: the shuttle's crack, the beat-up, a rattle; 4 cycles."""
    secs = 2.6
    n = int(RATE * secs)
    out = np.zeros(n)
    beat = secs / 4
    for k in range(4):
        i = int(k * beat * RATE)
        m = int(0.12 * RATE)
        crack = _bandpass(_noise(m, rng), 1200, 6000) * _env(m, 0.001, 0.015)
        knock = np.sin(2 * math.pi * 140 * np.arange(m) / RATE) * _env(m, 0.002, 0.04)
        out[i:i + m] += crack * 0.9 + knock * 0.6
        j = i + int(beat * 0.5 * RATE)
        rattle = _bandpass(_noise(m, rng), 600, 3000) * _env(m, 0.005, 0.05) * 0.5
        out[j:j + m] += rattle[: len(out[j:j + m])]
    return _loopable(_reverb(out, 1.8, 0.35, 1)[:n + int(RATE * 0.4)], 0.4)


def metal_bang(rng, seed=0, big=True):
    """A heavy steel door or a girder struck: inharmonic partials ringing out."""
    secs = 4.5 if big else 2.5
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    base = rng.uniform(70, 110) if big else rng.uniform(180, 260)
    for k, ratio in enumerate((1.0, 2.31, 3.17, 4.53, 5.92, 7.41)):
        out += np.sin(2 * math.pi * base * ratio * t + rng.uniform(0, 6)) * np.exp(-t * (1.2 + k * 0.9)) / (1 + k * 0.6)
    hit = _lp_fast(_noise(n, rng), 1500) * np.exp(-t * 30) * 3
    return _reverb(out + hit, 3.0 if big else 1.8, 0.5, seed + 2)


def door_creak(rng, secs=2.2, pitch=1.0):
    """An old hinge: a stick-slip squeal that wanders in pitch."""
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    f = (170 + 90 * np.sin(2 * math.pi * 0.6 * t) + 40 * rng.standard_normal(n).cumsum() / np.sqrt(n) * 3) * pitch
    phase = np.cumsum(2 * math.pi * f / RATE)
    saw = 2 * ((phase / (2 * math.pi)) % 1.0) - 1
    grit = (rng.random(n) < 0.02 + 0.03 * (np.sin(t * 7) > 0.6)) * 1.0
    body = _bandpass(saw * (0.6 + 0.4 * _lp_fast(grit, 40) * 10), 300, 3500)
    env = np.minimum(1, t / 0.15) * np.minimum(1, (secs - t) / 0.4)
    return _reverb(body * env, 1.5, 0.3, 3)


def roller_rattle(rng):
    """The roller shutter shaking in its guides, then settling with a clang."""
    secs = 2.4
    n = int(RATE * secs)
    out = np.zeros(n)
    k = 0.0
    while k < 1.6:
        i = int(k * RATE)
        m = int(0.05 * RATE)
        click = _bandpass(_noise(m, rng), 900, 5000) * _env(m, 0.001, 0.01)
        out[i:i + m] += click * rng.uniform(0.3, 1.0)
        k += rng.uniform(0.02, 0.07)
    clang = metal_bang(rng, 4, big=False)[: n - int(1.6 * RATE)] * 0.6
    out[int(1.6 * RATE):int(1.6 * RATE) + len(clang)] += clang
    return _reverb(out, 1.5, 0.3, 5)


def breaker_thunk(rng):
    """The power going: a deep thump, then the buzz of lamps dying away."""
    n = int(RATE * 2.5)
    t = np.arange(n) / RATE
    thump = np.sin(2 * math.pi * 48 * t) * np.exp(-t * 9) * 1.2 + _lp_fast(_noise(n, rng), 300) * np.exp(-t * 20) * 4
    buzz = np.sign(np.sin(2 * math.pi * 120 * t)) * 0.08 * np.exp(-t * 2.5) * (t > 0.05)
    return _reverb(thump + _bandpass(buzz, 100, 2500), 2.5, 0.45, 6)


def bulb_pop(rng):
    n = int(RATE * 1.2)
    t = np.arange(n) / RATE
    pop = _bandpass(_noise(n, rng), 1500, 8000) * np.exp(-t * 60) * 2 + np.sin(2 * math.pi * 900 * t) * np.exp(-t * 40) * 0.4
    tinkle = np.zeros(n)
    for k in range(6):
        i = int(rng.uniform(0.05, 0.6) * RATE)
        m = int(0.08 * RATE)
        tinkle[i:i + m] += np.sin(2 * math.pi * rng.uniform(3000, 6000) * np.arange(m) / RATE) * _env(m, 0.001, 0.02) * 0.3
    return _reverb(pop + tinkle, 1.6, 0.4, 7)


def stinger(rng):
    """A rising cluster of bowed metal and a scrape, for when something is there."""
    secs = 3.6
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for f in (311.0, 329.6, 349.2, 466.2, 493.9, 987.8, 1046.5):
        vib = 1 + 0.004 * np.sin(2 * math.pi * rng.uniform(4, 7) * t)
        out += np.sin(np.cumsum(2 * math.pi * f * vib / RATE)) * rng.uniform(0.3, 1.0)
    swell = np.minimum(1, t / 0.08) * np.exp(-np.maximum(0, t - 0.4) * 1.2)
    scrape = _bandpass(_noise(n, rng), 2500, 7000) * np.exp(-t * 3) * 0.8
    hit = _lp_fast(_noise(n, rng), 200) * np.exp(-t * 12) * 6
    return _reverb(out * swell * 0.25 + scrape + hit, 3.0, 0.5, 8)


def whisper(rng, seed=0):
    """Breath shaped like speech, too far off to make out."""
    secs = 3.2
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    k = 0.15
    while k < secs - 0.4:
        dur = rng.uniform(0.12, 0.35)
        i, m = int(k * RATE), int(dur * RATE)
        f1 = rng.uniform(500, 900)
        f2 = rng.uniform(1300, 2600)
        syl = _bandpass(_noise(m, rng), f1 * 0.8, f1 * 1.2) + 0.7 * _bandpass(_noise(m, rng), f2 * 0.85, f2 * 1.15)
        syl += 0.5 * _bandpass(_noise(m, rng), 4000, 8000) * (rng.random() < 0.4)
        out[i:i + m] += syl * np.sin(np.linspace(0, math.pi, m)) ** 2
        k += dur + rng.uniform(0.02, 0.25)
    return _reverb(out, 2.2, 0.55, 9 + seed)


def heartbeat(rng):
    """Lub-dub at 64 beats a minute, felt more than heard."""
    secs = 60 / 64 * 4
    n = int(RATE * secs)
    out = np.zeros(n)
    for b in range(4):
        for off, amp in ((0.0, 1.0), (0.24, 0.7)):
            i = int((b * 60 / 64 + off) * RATE)
            m = int(0.18 * RATE)
            tt = np.arange(m) / RATE
            out[i:i + m] += np.sin(2 * math.pi * (52 - 40 * tt) * tt) * np.exp(-tt * 22) * amp
    return _lp_fast(out, 160)


def drip(rng, seed=0):
    n = int(RATE * 1.4)
    t = np.arange(n) / RATE
    f = 1400 * np.exp(-t * 18) + 600
    plip = np.sin(np.cumsum(2 * math.pi * f / RATE)) * np.exp(-t * 35)
    return _reverb(plip, 1.4, 0.5, 10 + seed)


def radio_static(rng):
    """A transistor radio left on: hiss, crackle, and a tune too faint to place."""
    secs = 9.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    hiss = _bandpass(_noise(n, rng), 800, 6000) * 0.25 * (0.7 + 0.3 * np.sin(2 * math.pi * 0.3 * t))
    crack = (rng.random(n) < 0.002) * rng.standard_normal(n) * 3
    notes = [392.0, 349.2, 329.6, 293.7, 329.6, 349.2, 261.6, 293.7]
    tune = np.zeros(n)
    for k, f in enumerate(notes):
        i, m = int(k * 1.1 * RATE), int(1.0 * RATE)
        tt = np.arange(m) / RATE
        tune[i:i + m] += np.sin(2 * math.pi * f * tt) * np.exp(-tt * 1.5) * 0.12
    tune = _bandpass(tune * (0.5 + 0.5 * np.sin(2 * math.pi * 0.17 * t)), 300, 2500)
    return _loopable(hiss + crack + tune)


def chain_rattle(rng):
    n = int(RATE * 1.8)
    out = np.zeros(n)
    for k in range(26):
        i = int(rng.uniform(0, 1.3) * RATE)
        m = int(0.06 * RATE)
        tt = np.arange(m) / RATE
        out[i:i + m] += np.sin(2 * math.pi * rng.uniform(2200, 4200) * tt) * np.exp(-tt * 70) * rng.uniform(0.3, 1)
    return _reverb(out, 1.2, 0.35, 11)


def banging(rng):
    """Something on the other side of a chained steel door, three times, harder."""
    n = int(RATE * 5.0)
    out = np.zeros(n)
    for k, (at, amp) in enumerate(((0.0, 0.7), (0.9, 0.85), (1.6, 1.0))):
        hit = metal_bang(rng, 20 + k, big=True)
        i = int(at * RATE)
        m = min(len(hit), n - i)
        out[i:i + m] += hit[:m] * amp
        chain = chain_rattle(rng)
        m = min(len(chain), n - i)
        out[i:i + m] += chain[:m] * 0.4 * amp
    return out


def far_steps(rng):
    """Footsteps on the floor above: slow, then stopping."""
    n = int(RATE * 4.5)
    out = np.zeros(n)
    at = 0.2
    for k in range(6):
        i = int(at * RATE)
        m = int(0.25 * RATE)
        tt = np.arange(m) / RATE
        out[i:i + m] += (np.sin(2 * math.pi * 70 * tt) * np.exp(-tt * 25) + _lp_fast(_noise(m, rng), 500) * np.exp(-tt * 30) * 2)
        at += 0.62 + 0.05 * k
    return _reverb(_lp_fast(out, 700), 2.0, 0.5, 12)


def tube_buzz(rng):
    """A fluorescent tube's ballast: 120 Hz buzz with a grit of harmonics."""
    secs = 4.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    b = np.sign(np.sin(2 * math.pi * 120 * t)) * 0.3 + np.sin(2 * math.pi * 240 * t) * 0.2
    b = _bandpass(b, 100, 3000) * (0.85 + 0.15 * np.sin(2 * math.pi * 0.7 * t))
    return _loopable(b + _bandpass(_noise(n, rng), 2000, 6000) * 0.02, 0.3)


def horn(rng):
    """The shift horn, far off and out of breath: a first tone, a pause, the second."""
    secs = 7.0
    n = int(RATE * secs)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for start, dur, f in ((0.0, 1.6, 98.0), (2.4, 2.4, 73.4)):
        m = int(dur * RATE)
        i = int(start * RATE)
        tt = np.arange(m) / RATE
        wob = 1 + 0.006 * np.sin(2 * math.pi * 5.5 * tt) - 0.03 * np.exp(-tt * 6)
        ph = np.cumsum(2 * math.pi * f * wob / RATE)
        tone = sum(np.sin(ph * k) / k ** 0.8 for k in range(1, 9))
        env = np.minimum(1, tt / 0.25) * np.minimum(1, (dur - tt) / 0.5)
        out[i:i + m] += tone * env
    out = _bandpass(out, 60, 1600)
    return _reverb(out, 3.5, 0.55, 13)


def sounds():
    AUD.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(1995)
    _write("drone", drone(rng))
    _write("loom", loom_clack(rng))
    _write("bang_a", metal_bang(rng, 0))
    _write("bang_b", metal_bang(rng, 1))
    _write("creak", door_creak(rng))
    _write("creak_long", door_creak(rng, 3.4, 0.8))
    _write("rattle", roller_rattle(rng))
    _write("breaker", breaker_thunk(rng))
    _write("pop", bulb_pop(rng))
    _write("stinger", stinger(rng))
    _write("whisper_a", whisper(rng, 0))
    _write("whisper_b", whisper(rng, 1))
    _write("heartbeat", heartbeat(rng))
    _write("drip_a", drip(rng, 0))
    _write("drip_b", drip(rng, 1))
    _write("radio", radio_static(rng))
    _write("chain", chain_rattle(rng))
    _write("banging", banging(rng))
    _write("steps_above", far_steps(rng))
    _write("buzz", tube_buzz(rng))
    _write("horn", horn(rng))


def godot_imports():
    """VRAM compression and mipmaps for the decal textures, once Godot has
    imported them (a headless import leaves new textures uncompressed):

        godot --headless --path game --import
        python3 projects/04-mill/make_assets.py --imports
        godot --headless --path game --import
    """
    import re
    changed = 0
    for path in sorted(TEX.glob("*.png.import")):
        text = path.read_text(encoding="utf-8")
        new = re.sub(r"^compress/mode=0$", "compress/mode=2", text, flags=re.M)
        new = re.sub(r"^mipmaps/generate=false$", "mipmaps/generate=true", new, flags=re.M)
        if new != text:
            path.write_text(new, encoding="utf-8", newline="\n")
            changed += 1
    print(f"{changed} mill texture import files set to VRAM compression with mipmaps")


if __name__ == "__main__":
    import sys
    if "--imports" in sys.argv:
        godot_imports()
        sys.exit(0)
    textures()
    sounds()
    for p in sorted(OUT.rglob("*")):
        if p.is_file():
            print(f"{p.relative_to(ROOT)}  {p.stat().st_size // 1024} KB")
