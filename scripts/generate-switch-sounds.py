#!/usr/bin/env python3
"""Generate deterministic notification WAV cues for Better-ViKey."""

import math
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 44100
TARGET_PEAK_DBFS = -4.5
TARGET_PEAK = 32767.0 * (10.0 ** (TARGET_PEAK_DBFS / 20.0))


def envelope(t: float, duration: float, attack: float = 0.004, release: float = 0.015, decay_tau: float = 0.03) -> float:
    if t <= 0.0 or t >= duration:
        return 0.0
    env = math.exp(-t / decay_tau)
    if t < attack:
        env *= 0.5 * (1.0 - math.cos(math.pi * t / attack))
    if t > duration - release:
        rem = (duration - t) / release
        env *= 0.5 * (1.0 - math.cos(math.pi * rem))
    return env


def synth_note(t: float, freq: float, harmonics: list[tuple[float, float]]) -> float:
    val = 0.0
    for mult, amp in harmonics:
        val += amp * math.sin(2.0 * math.pi * (freq * mult) * t)
    return val


def normalize_and_write(path: Path, samples: list[float]) -> None:
    if not samples:
        raise ValueError("empty sample buffer")
    mean = sum(samples) / len(samples)
    centered = [s - mean for s in samples]
    # Keep first and last sample strictly zero after DC removal
    centered[0] = 0.0
    centered[-1] = 0.0
    peak = max(abs(s) for s in centered)
    if peak == 0.0:
        raise ValueError("silent sample buffer")
    scale = TARGET_PEAK / peak
    pcm = [max(-32767, min(32767, int(round(s * scale)))) for s in centered]

    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))


def make_shared() -> list[float]:
    duration = 0.085
    n = int(round(duration * SAMPLE_RATE))
    harmonics = [(1.0, 1.0), (2.0, 0.22), (3.0, 0.06)]
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = envelope(t, duration, attack=0.004, release=0.016, decay_tau=0.025)
        out.append(env * synth_note(t, 880.0, harmonics))
    return out


def make_vietnamese() -> list[float]:
    duration = 0.130
    n = int(round(duration * SAMPLE_RATE))
    harmonics = [(1.0, 1.0), (2.0, 0.28), (3.0, 0.08)]
    n1_start, n1_dur = 0.0, 0.062
    n2_start, n2_dur = 0.052, 0.078
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if n1_start <= t < n1_start + n1_dur:
            lt = t - n1_start
            s += 0.85 * envelope(lt, n1_dur, attack=0.004, release=0.014, decay_tau=0.028) * synth_note(lt, 784.0, harmonics)
        if n2_start <= t < n2_start + n2_dur:
            lt = t - n2_start
            s += 1.00 * envelope(lt, n2_dur, attack=0.004, release=0.018, decay_tau=0.034) * synth_note(lt, 1046.0, harmonics)
        # Global 4ms fade-in and 12ms fade-out to zero
        if t < 0.004:
            s *= 0.5 * (1.0 - math.cos(math.pi * t / 0.004))
        if t > duration - 0.012:
            s *= 0.5 * (1.0 - math.cos(math.pi * (duration - t) / 0.012))
        out.append(s)
    return out


def make_english() -> list[float]:
    duration = 0.110
    n = int(round(duration * SAMPLE_RATE))
    harmonics = [(1.0, 1.0), (2.0, 0.34), (3.0, 0.16), (4.0, 0.07)]
    n1_start, n1_dur = 0.0, 0.052
    n2_start, n2_dur = 0.044, 0.066
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if n1_start <= t < n1_start + n1_dur:
            lt = t - n1_start
            s += 0.90 * envelope(lt, n1_dur, attack=0.004, release=0.012, decay_tau=0.022) * synth_note(lt, 1319.0, harmonics)
        if n2_start <= t < n2_start + n2_dur:
            lt = t - n2_start
            s += 1.00 * envelope(lt, n2_dur, attack=0.004, release=0.016, decay_tau=0.028) * synth_note(lt, 988.0, harmonics)
        if t < 0.004:
            s *= 0.5 * (1.0 - math.cos(math.pi * t / 0.004))
        if t > duration - 0.012:
            s *= 0.5 * (1.0 - math.cos(math.pi * (duration - t) / 0.012))
        out.append(s)
    return out


def main() -> None:
    out_dir = Path(__file__).resolve().parent.parent / "macos" / "Sources" / "EVKeyKit" / "Resources" / "Sounds"
    normalize_and_write(out_dir / "switch-shared.wav", make_shared())
    normalize_and_write(out_dir / "switch-vi.wav", make_vietnamese())
    normalize_and_write(out_dir / "switch-en.wav", make_english())


if __name__ == "__main__":
    main()
