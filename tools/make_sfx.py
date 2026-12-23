"""Synthesizes the short sounds of the board (mp3/sfx/Sfx*.wav), listed in BD.SFX.

Triangle wave and filtered noise, like tools/make_simple_sfx.py of RPG-retrogadgets. Stdlib only.
    python -I tools/make_sfx.py
    tools\\rgsync.cmd audio mp3\\sfx\\*.wav --folder Audio/Sfx
11025 Hz on purpose: each sample takes 4 bytes inside the gadget.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 11025
OUT = Path(__file__).resolve().parent.parent / "mp3" / "sfx"


def tone(f, d, vol=1.0, end=None, decay=4.0):
    """Triangle note of d seconds, sliding to `end` Hz if given."""
    out, phase, n = [], 0.0, int(d * RATE)
    for i in range(n):
        u = i / n
        phase = (phase + (f if end is None else f * (end / f) ** u) / RATE) % 1.0
        out.append(vol * (4 * abs(phase - 0.5) - 1) * min(1.0, i / (0.004 * RATE)) * math.exp(-decay * u))
    return out


def noise(d, vol=1.0, cutoff=0.3, decay=6.0):
    """Noise with a one-pole low-pass (lower cutoff = duller)."""
    out, y, n = [], 0.0, int(d * RATE)
    for i in range(n):
        y += cutoff * (random.uniform(-1, 1) - y)
        out.append(vol * y * 2.5 * min(1.0, i / (0.002 * RATE)) * math.exp(-decay * i / n))
    return out


def seq(*parts, gap=0.0):
    out = []
    for p in parts:
        out += p + [0.0] * int(gap * RATE)
    return out


def mix(*parts):
    return [sum(p[i] for p in parts if i < len(p)) for i in range(max(map(len, parts)))]


def build():
    return {
        "SfxMove": tone(880, 0.03),
        "SfxOk": seq(tone(659, 0.05), tone(880, 0.08)),
        "SfxDenied": seq(tone(196, 0.07), tone(165, 0.10), gap=0.02),
        "SfxPowerOn": tone(220, 0.18, end=660, decay=2.0),
        "SfxPowerOff": tone(520, 0.20, end=130, decay=2.0),
        "SfxReady": tone(1318, 0.05),
        "SfxShot": mix(noise(0.06, 0.7, 0.5), tone(520, 0.09, end=140)),
        "SfxNeutron": mix(tone(180, 0.35, end=720, decay=2.0), tone(187, 0.35, 0.6, 740, 2.0)),
        "SfxLaser": tone(1900, 0.16, end=260, decay=3.0),
        "SfxRocket": mix(noise(0.60, 0.9, 0.12, 2.5), tone(90, 0.50, 0.5, 190, 1.5)),
        "SfxDebris": seq(noise(0.05, 0.9, 0.35), noise(0.05, 0.8, 0.25), noise(0.07, 0.8, 0.2), gap=0.03),
        "SfxShock": mix(noise(0.22, 0.7, 0.7, 3.0), tone(1100, 0.05), seq([0.0] * 700, tone(1500, 0.05), tone(900, 0.06))),
        "SfxSeeker": mix(tone(230, 0.40, 0.8, 310, 1.5), tone(243, 0.40, 0.8, 290, 1.5)),
        "SfxSiphon": mix(tone(700, 0.30, 0.8, 170, 2.0), tone(350, 0.30, 0.6, 90, 2.0)),
        "SfxMagma": mix(noise(0.35, 1.0, 0.08, 3.0), tone(140, 0.30, 0.9, 50, 3.0)),
        "SfxRail": mix(tone(2400, 0.10, 0.8, 1700), noise(0.30, 0.7, 0.45, 7.0), tone(120, 0.25, 0.8, 60)),
        "SfxIon": mix(tone(1250, 0.32, 0.8, 480, 1.5), tone(1262, 0.32, 0.7, 500, 1.5), noise(0.10, 0.4, 0.7)),
        "SfxCluster": seq(mix(noise(0.08, 0.9, 0.2), tone(160, 0.12, 0.8, 80)), noise(0.05, 0.7, 0.4), noise(0.05, 0.7, 0.35),
                          noise(0.06, 0.7, 0.3), gap=0.05),
        "SfxAcid": mix(noise(0.35, 0.8, 0.5, 2.0), tone(310, 0.30, 0.4, 210, 2.0)),
        "SfxPlasma": mix(tone(420, 0.26, 0.9, 1100, 2.5), tone(210, 0.26, 0.7, 560, 2.5)),
        "SfxSun": mix(tone(1600, 0.80, 0.7, 200, 1.5), tone(100, 0.80, 0.9, 45, 1.5), noise(0.80, 0.8, 0.3, 2.5)),
        "SfxCharge": mix(tone(110, 1.10, 0.8, 880, 0.2), tone(113, 1.10, 0.7, 900, 0.2)),
        "SfxJam": seq(tone(930, 0.04), noise(0.04, 0.7, 0.8), tone(610, 0.04), noise(0.05, 0.7, 0.8), tone(400, 0.06)),
        "SfxCloak": tone(880, 0.35, 0.8, 220, 1.0),
        "SfxBurn": noise(0.20, 0.8, 0.22, 3.0),
        "SfxFlak": seq(noise(0.04, 0.9, 0.6), noise(0.04, 0.8, 0.5), tone(1200, 0.06, 0.6, 700)),
        "SfxShield": mix(tone(990, 0.22, 0.7, 1320), tone(1485, 0.22, 0.5, 1980)),
        "SfxMiss": noise(0.14, 0.6, 0.10, 3.0),
        "SfxBroken": mix(noise(0.25, 0.9, 0.3, 4.0), seq(tone(330, 0.10), tone(233, 0.10), tone(165, 0.16))),
        "SfxRepaired": seq(tone(523, 0.06), tone(659, 0.06), tone(784, 0.10)),
        "SfxAlarm": seq(tone(740, 0.12, decay=1.0), tone(554, 0.14, decay=1.0)),
        "SfxCoin": seq(tone(988, 0.05), tone(1318, 0.14)),
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, data in build().items():
        data = data + [0.0] * int(0.01 * RATE)
        peak = max(abs(v) for v in data) or 1.0
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(v / peak * 0.9 * 32767)) for v in data))
        print(f"{name}.wav  {len(data) / RATE:.2f} s  {len(data) * 4 / 1024:.0f} KB in the gadget")


random.seed(3)
main()
