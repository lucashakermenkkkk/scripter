#!/usr/bin/env python3
"""Chiptune audio for Pixel Mines: 19 sound effects + 9 zone music loops.

Everything is synthesised from scratch (NES-style pulse waves with 12.5 /
25 / 50 % duty, triangle bass, LFSR noise drums) and encoded to OGG Vorbis
with ffmpeg, so the game ships 100 % original audio:

  assets/audio/sfx_<name>.ogg
  assets/audio/music_<zone>.ogg   seamless loops (rendered into a circular
                                  buffer so echoes and releases wrap around)

Music is composed procedurally per zone from a style sheet (scale, tempo,
chord progression, instruments, drum groove) with a seeded motif generator:
deterministic, so re-running produces the same tracks.
"""
from __future__ import annotations

import random
import shutil
import subprocess
import wave
import zlib
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
SR = 44100


# ── oscillators ──────────────────────────────────────────────────────────


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * SR)) / SR


def phase_of(freq: np.ndarray | float, n: int) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.cumsum(f) / SR


def pulse(freq, seconds: float, duty: float = 0.5) -> np.ndarray:
    n = int(seconds * SR)
    ph = phase_of(freq, n) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def triangle(freq, seconds: float) -> np.ndarray:
    n = int(seconds * SR)
    ph = phase_of(freq, n) % 1.0
    tri = 4 * np.abs(ph - 0.5) - 1
    return np.round(tri * 7) / 7  # 4-bit steps like the NES triangle


def noise(seconds: float, rate: float = 1.0, seed: int = 1) -> np.ndarray:
    """LFSR-flavoured noise; lower `rate` = darker (sample-and-hold)."""
    n = int(seconds * SR)
    rng = np.random.default_rng(seed)
    hold = max(1, int(1 / max(rate, 1e-3)))
    raw = rng.choice([-1.0, 1.0], size=n // hold + 1)
    return np.repeat(raw, hold)[:n]


def envelope(n: int, attack: float = 0.005, decay: float = 0.05, sustain: float = 0.7, release: float = 0.05) -> np.ndarray:
    env = np.full(n, sustain, dtype=float)
    a = min(n, int(attack * SR))
    d = min(n - a, int(decay * SR))
    r = min(n, int(release * SR))
    if a:
        env[:a] = np.linspace(0, 1, a)
    if d:
        env[a : a + d] = np.linspace(1, sustain, d)
    if r:
        env[-r:] *= np.linspace(1, 0, r)
    return env


def midi(note: float) -> float:
    return 440.0 * 2 ** ((note - 69) / 12)


def sweep(f0: float, f1: float, seconds: float) -> np.ndarray:
    n = int(seconds * SR)
    return np.geomspace(max(f0, 1), max(f1, 1), n)


def voice(kind: str, freq, seconds: float, duty: float = 0.5) -> np.ndarray:
    if kind == "tri":
        return triangle(freq, seconds)
    return pulse(freq, seconds, duty)


def tone(kind: str, note_or_freq, seconds: float, vol: float = 0.5, duty: float = 0.5, env=None, vibrato: float = 0.0) -> np.ndarray:
    n = int(seconds * SR)
    if np.isscalar(note_or_freq) and note_or_freq < 200 and kind != "raw":
        freq = midi(note_or_freq)
    else:
        freq = note_or_freq
    if vibrato:
        t = np.arange(n) / SR
        freq = np.asarray(freq, dtype=float) * (1 + vibrato * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4, 0, 1))
    sig = voice(kind, freq, seconds, duty)
    e = env if env is not None else envelope(n)
    return sig * e[: len(sig)] * vol


def concat(*parts: np.ndarray) -> np.ndarray:
    return np.concatenate([p for p in parts if len(p)])


def mixdown(parts: list[tuple[float, np.ndarray]], seconds: float | None = None) -> np.ndarray:
    length = int((seconds or max(start + len(sig) / SR for start, sig in parts)) * SR) + 1
    out = np.zeros(length)
    for start, sig in parts:
        i = int(start * SR)
        j = min(length, i + len(sig))
        out[i:j] += sig[: j - i]
    return out


def echo(sig: np.ndarray, delay: float, feedback: float, taps: int = 3) -> np.ndarray:
    d = int(delay * SR)
    out = np.concatenate([sig, np.zeros(d * taps)])
    for k in range(1, taps + 1):
        out[d * k : d * k + len(sig)] += sig * feedback**k
    return out


# ── sound effects ────────────────────────────────────────────────────────


def arpeggio(notes: list[float], step: float, kind: str = "pulse", duty: float = 0.25, vol: float = 0.45, hold: float = 1.0) -> np.ndarray:
    parts = []
    for i, n in enumerate(notes):
        length = step * (hold if i == len(notes) - 1 else 1.0)
        parts.append((i * step, tone(kind, n, length, vol, duty, envelope(int(length * SR), 0.002, 0.03, 0.6, min(0.05, length / 2)))))
    return mixdown(parts)


def sfx_click():
    return tone("pulse", 84, 0.035, 0.35, 0.25, envelope(int(0.035 * SR), 0.001, 0.01, 0.4, 0.015))


def sfx_mine():
    n = noise(0.06, 0.5, 3) * envelope(int(0.06 * SR), 0.001, 0.02, 0.2, 0.03) * 0.35
    tick = tone("pulse", sweep(900, 500, 0.05), 0.05, 0.25, 0.125, envelope(int(0.05 * SR), 0.001, 0.02, 0.3, 0.02))
    return mixdown([(0, n), (0, tick)])


def sfx_break():
    n = noise(0.3, 0.25, 5) * envelope(int(0.3 * SR), 0.001, 0.1, 0.3, 0.15) * 0.5
    drop = tone("pulse", sweep(320, 60, 0.25), 0.25, 0.35, 0.5, envelope(int(0.25 * SR), 0.001, 0.05, 0.6, 0.1))
    return mixdown([(0, n), (0, drop)])


def sfx_crit():
    return mixdown([(0, arpeggio([72, 79, 84, 91], 0.035, duty=0.125, vol=0.4)), (0, sfx_break() * 0.6)])


def sfx_error():
    return concat(tone("pulse", 50, 0.09, 0.4, 0.5), tone("pulse", 45, 0.16, 0.4, 0.5))


def sfx_success():
    return arpeggio([79, 86], 0.07, duty=0.25, hold=2.5)


def sfx_rare():
    return echo(arpeggio([72, 76, 79, 83, 84, 88, 91], 0.045, duty=0.125, hold=4), 0.09, 0.35)


def sfx_sell():
    return arpeggio([83, 88], 0.06, duty=0.5, vol=0.4, hold=4)  # the classic coin "bling"


def sfx_jackpot():
    parts = []
    for k in range(6):
        parts.append((k * 0.09, arpeggio([83 + k, 88 + k], 0.05, duty=0.5, vol=0.35, hold=2)))
    parts.append((0.6, arpeggio([72, 76, 79, 84], 0.07, kind="pulse", duty=0.25, vol=0.4, hold=5)))
    return echo(mixdown(parts), 0.12, 0.3)


def sfx_purchase():
    click = noise(0.03, 1.0, 9) * envelope(int(0.03 * SR), 0.001, 0.01, 0.3, 0.01) * 0.4
    return mixdown([(0, click), (0.04, sfx_sell())])


def sfx_upgrade():
    up = tone("pulse", sweep(220, 1760, 0.35), 0.35, 0.35, 0.25, envelope(int(0.35 * SR), 0.005, 0.1, 0.7, 0.08))
    return mixdown([(0, up), (0.3, arpeggio([84, 88, 91], 0.05, duty=0.125, hold=3))])


def sfx_gift():
    return echo(arpeggio([76, 79, 84, 88], 0.08, duty=0.25, hold=3), 0.1, 0.3)


def sfx_fuse():
    whoosh = noise(0.5, 0.5, 11) * np.linspace(0, 1, int(0.5 * SR)) ** 2 * 0.25
    return mixdown([(0, whoosh), (0.45, arpeggio([60, 64, 67, 72, 76], 0.05, duty=0.5, hold=5))])


def sfx_hatch():
    crack = noise(0.08, 0.6, 13) * envelope(int(0.08 * SR), 0.001, 0.02, 0.3, 0.04) * 0.5
    pop = tone("pulse", sweep(300, 900, 0.12), 0.12, 0.35, 0.5)
    return mixdown([(0, crack), (0.05, pop), (0.15, arpeggio([79, 84], 0.06, hold=3))])


def sfx_hatch_rare():
    return mixdown([(0, sfx_hatch()), (0.25, echo(arpeggio([72, 76, 79, 84, 88, 91, 96], 0.06, duty=0.125, hold=6), 0.11, 0.4))])


def sfx_rebirth():
    rise = tone("pulse", sweep(110, 1760, 0.9), 0.9, 0.3, 0.25, envelope(int(0.9 * SR), 0.01, 0.2, 0.8, 0.1))
    chord = mixdown([(0, tone("pulse", n, 1.0, 0.18, 0.5, envelope(int(SR), 0.01, 0.3, 0.6, 0.4))) for n in (60, 64, 67, 72)])
    return mixdown([(0, rise), (0.85, echo(chord, 0.15, 0.3))])


def sfx_secret():
    return echo(arpeggio([69, 72, 76, 81, 80, 76, 72, 68], 0.11, kind="tri", vol=0.55, hold=4), 0.17, 0.45, 4)


def sfx_rune():
    bell = mixdown([(0, tone("tri", n, 1.2, 0.35, env=envelope(int(1.2 * SR), 0.002, 0.4, 0.2, 0.6))) for n in (76, 83, 88)])
    return echo(bell, 0.23, 0.4, 4)


def sfx_teleport():
    return tone("pulse", sweep(200, 2400, 0.5), 0.5, 0.3, 0.125, envelope(int(0.5 * SR), 0.01, 0.1, 0.7, 0.2), vibrato=0.08)


SFX = {name[4:]: fn for name, fn in globals().items() if name.startswith("sfx_") and callable(fn)}


# ── music ────────────────────────────────────────────────────────────────

SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "harmonic": [0, 2, 3, 5, 7, 8, 11],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
}


@dataclass
class Style:
    root: int  # MIDI note of the tonic (bass octave)
    scale: str
    bpm: int
    progression: list[int]  # scale degrees (0-based), one chord per bar
    lead_duty: float = 0.25
    lead_kind: str = "pulse"
    arp: bool = True
    arp_duty: float = 0.125
    drums: str = "pop"  # pop | drive | sparse | march | glitch
    swing: float = 0.0
    vibrato: float = 0.0
    bars: int = 16
    density: float = 0.7  # chance a melody slot plays
    extra: dict = field(default_factory=dict)


STYLES = {
    "music_hub": Style(48, "major", 112, [0, 4, 5, 3], 0.25, drums="pop"),
    "music_meadow": Style(43, "major", 120, [0, 3, 4, 0, 5, 3, 0, 4], 0.5, drums="pop", density=0.75),
    "music_canyon": Style(50, "mixolydian", 100, [0, 6, 3, 0], 0.125, drums="march", swing=0.18, arp=False),
    "music_frost": Style(40, "minor", 84, [0, 5, 2, 6], 0.5, lead_kind="tri", drums="sparse", vibrato=0.012, density=0.55),
    "music_magma": Style(45, "harmonic", 144, [0, 3, 4, 0], 0.25, drums="drive", density=0.8),
    "music_cosmic": Style(50, "dorian", 108, [0, 3, 0, 3], 0.5, lead_kind="tri", drums="sparse", vibrato=0.01, arp_duty=0.25),
    "music_crystal": Style(41, "lydian", 116, [0, 1, 0, 1, 4, 1, 0, 4], 0.125, drums="pop", arp_duty=0.125, density=0.65),
    "music_olympus": Style(46, "major", 92, [0, 3, 4, 0, 5, 1, 4, 0], 0.5, drums="march", arp=False, density=0.7),
    "music_apeiron": Style(47, "phrygian", 128, [0, 1, 0, 6], 0.25, drums="glitch", density=0.8),
}

GROOVES = {  # 16 steps per bar: K kick, S snare, h hat, . rest
    "pop": "K.h.S.h.K.hKS.h.",
    "drive": "KhKhShKhKhKhShKh",
    "sparse": "K.......S.......",
    "march": "K.hhS.h.K.hhS.hh",
    "glitch": "K.hKS.hhK.KhS.hS",
}


class Loop:
    """Circular buffer: anything written past the end wraps to the start."""

    def __init__(self, seconds: float) -> None:
        self.buf = np.zeros(int(round(seconds * SR)))

    def add(self, start: float, sig: np.ndarray) -> None:
        n = len(self.buf)
        i = int(round(start * SR)) % n
        idx = (np.arange(len(sig)) + i) % n
        np.add.at(self.buf, idx, sig)


def chord_tones(style: Style, degree: int, octave: int = 0) -> list[int]:
    scale = SCALES[style.scale]
    notes = []
    for k in (0, 2, 4):
        d = degree + k
        notes.append(style.root + 12 * (octave + d // 7) + scale[d % 7])
    return notes


def scale_note(style: Style, index: int, octave: int) -> int:
    scale = SCALES[style.scale]
    return style.root + 12 * (octave + index // 7) + scale[index % 7]


def kick() -> np.ndarray:
    return tone("tri", sweep(160, 45, 0.14), 0.14, 0.9, env=envelope(int(0.14 * SR), 0.001, 0.05, 0.5, 0.06))


def snare(seed: int) -> np.ndarray:
    n = noise(0.12, 0.7, seed) * envelope(int(0.12 * SR), 0.001, 0.04, 0.3, 0.06) * 0.45
    body = tone("tri", sweep(240, 160, 0.06), 0.06, 0.3)
    return mixdown([(0, n), (0, body)])


def hat(seed: int) -> np.ndarray:
    return noise(0.035, 1.0, seed) * envelope(int(0.035 * SR), 0.001, 0.01, 0.2, 0.02) * 0.18


def compose(name: str, style: Style) -> np.ndarray:
    rng = random.Random(zlib.crc32(name.encode()))
    beat = 60 / style.bpm
    step = beat / 4
    bar = beat * 4
    total = bar * style.bars
    loop = Loop(total)
    prog = [style.progression[i % len(style.progression)] for i in range(style.bars)]

    def at(bar_index: int, step_index: int) -> float:
        swing = style.swing * step if step_index % 2 == 1 else 0.0
        return bar_index * bar + step_index * step + swing

    # Melody motifs: one per 4-bar phrase, varied on repeats (A A' B A'').
    rhythms = [
        [1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 1, 0, 0],
        [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0],
        [1, 1, 1, 0, 1, 0, 1, 1, 1, 0, 0, 0, 1, 0, 1, 0],
        [1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 1, 1, 0],
    ]

    def make_phrase() -> list[list[tuple[int, int, int]]]:
        phrase = []
        position = 7 + rng.randrange(5)  # scale index around the 2nd octave
        for b in range(4):
            rhythm = rng.choice(rhythms)
            notes = []
            hits = [i for i, v in enumerate(rhythm) if v]
            for k, s in enumerate(hits):
                if s % 4 != 0 and rng.random() > style.density:
                    continue
                position += rng.choice([-2, -1, -1, 0, 1, 1, 2, 3, -3])
                position = max(5, min(16, position))
                nxt = hits[k + 1] if k + 1 < len(hits) else 16
                notes.append((s, position, max(1, min(4, nxt - s))))
            phrase.append(notes)
        return phrase

    a = make_phrase()
    b = make_phrase()
    sections = [a, a, b, a] if style.bars >= 16 else [a, b]

    for bar_index in range(style.bars):
        degree = prog[bar_index]
        triad = chord_tones(style, degree)
        # bass
        if style.drums == "drive":
            for s in range(0, 16, 2):
                note = triad[0] if s % 8 < 6 else triad[0] + 12
                loop.add(at(bar_index, s), tone("tri", note, step * 1.8, 0.55))
        else:
            for s, note in ((0, triad[0]), (6, triad[0]), (8, triad[2] - 12 if triad[2] - 12 > style.root - 6 else triad[0]), (12, triad[0] + 12)):
                loop.add(at(bar_index, s), tone("tri", note, step * 3.5, 0.55))
        # arpeggio
        if style.arp:
            up = chord_tones(style, degree, 2)
            pattern = [up[0], up[1], up[2], up[1] + 12 if False else up[0] + 12]
            for s in range(16):
                loop.add(at(bar_index, s), tone("pulse", pattern[s % 4], step * 0.9, 0.07, style.arp_duty,
                                                envelope(int(step * 0.9 * SR), 0.002, 0.02, 0.5, 0.02)))
        # pad chord (soft, long) on the first beat
        for note in chord_tones(style, degree, 1):
            loop.add(at(bar_index, 0), tone("pulse", note, bar * 0.95, 0.035, 0.5, envelope(int(bar * 0.95 * SR), 0.05, 0.3, 0.6, 0.3)))
        # melody
        phrase = sections[(bar_index // 4) % len(sections)]
        notes = phrase[bar_index % 4]
        for s, position, length in notes:
            note = scale_note(style, position, 1)
            # land on a chord tone on strong beats
            if s % 8 == 0:
                candidates = [n for n in chord_tones(style, degree, 2)] + [n - 12 for n in chord_tones(style, degree, 2)]
                note = min(candidates, key=lambda n: abs(n - note))
            seconds = step * length * 0.92
            sig = tone(style.lead_kind, note, seconds, 0.22, style.lead_duty,
                       envelope(int(seconds * SR), 0.004, 0.06, 0.65, min(0.06, seconds / 3)), vibrato=style.vibrato)
            loop.add(at(bar_index, s), sig)
            loop.add(at(bar_index, s) + beat * 0.75, sig * 0.28)  # echo (wraps around)
        # drums
        groove = GROOVES[style.drums]
        for s, hit in enumerate(groove):
            seed = bar_index * 16 + s
            if hit == "K":
                loop.add(at(bar_index, s), kick() * 0.7)
            elif hit == "S":
                loop.add(at(bar_index, s), snare(seed))
            elif hit == "h":
                loop.add(at(bar_index, s), hat(seed))
        # fill on the last bar of every 8
        if bar_index % 8 == 7:
            for s in (12, 13, 14, 15):
                loop.add(at(bar_index, s), snare(1000 + s) * 0.8)
        if style.drums == "glitch" and rng.random() < 0.5:  # stutter
            s = rng.randrange(8, 16)
            for k in range(3):
                loop.add(at(bar_index, s) + k * step / 3, hat(2000 + k) * 1.5)

    return loop.buf


# ── output ───────────────────────────────────────────────────────────────


def lowpass(sig: np.ndarray, cutoff: float = 11000.0, taps: int = 63) -> np.ndarray:
    """Windowed-sinc FIR. Ideal square waves ring (Gibbs) once a lossy codec
    band-limits them; doing it ourselves first keeps the peak predictable."""
    k = np.arange(taps) - (taps - 1) / 2
    h = np.sinc(2 * cutoff / SR * k) * np.blackman(taps)
    return np.convolve(sig, h / h.sum(), mode="same")


def finalize(sig: np.ndarray, peak: float = 0.8) -> np.ndarray:
    sig = np.tanh(sig * 1.2) / np.tanh(1.2)  # gentle saturation, tames stacked voices
    sig = lowpass(sig)
    m = np.max(np.abs(sig)) or 1.0
    return sig / m * peak  # headroom for the codec


def write_ogg(path: Path, sig: np.ndarray, quality: int = 4, peak: float = 0.8) -> None:
    pcm = (finalize(sig, peak) * 32767).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    wav = path.with_suffix(".wav")
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", str(path)],
        check=True,
    )
    wav.unlink()


def main() -> None:
    if not shutil.which("ffmpeg"):
        raise SystemExit("ffmpeg is required (with libvorbis)")
    for name, fn in SFX.items():
        write_ogg(OUT / f"sfx_{name}.ogg", fn())
    for name, style in STYLES.items():
        write_ogg(OUT / f"{name}.ogg", compose(name, style), quality=3, peak=0.7)
    print(f"wrote {len(SFX)} sound effects and {len(STYLES)} music loops to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
