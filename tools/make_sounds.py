#!/usr/bin/env python3
"""Makes LowLight's synthesized sound effects (17 Dec 2026, the polish pass).

No recording was at hand for these, so they are built from shaped noise here and are CC0 like the rest of
audio/sfx (see SOURCES.md). Run from the repo root (needs numpy and ffmpeg with libvorbis):

    python3 tools/make_sounds.py

It writes:
- audio/sfx/vehicles/tyre_screech.ogg  a 3 s seamless loop: rubber squeal (narrow noise bands that wander like
  a tyre's stick-slip whine) over a hiss. sfx.gd fades and pitches it with the drift angle.
- audio/sfx/ambience/thunder_near_000..001.ogg  a crack, then a rolling rumble (about 7 s).
- audio/sfx/ambience/thunder_far_000..002.ogg   rumble only, darker and softer (about 6 to 8 s).
- audio/sfx/ambience/room_hum.ogg  an 8 s seamless loop of a room at night: air handling, a faint mains hum and a
  fridge-like drone that swells a little. sfx.gd plays it indoors under the rain on the glass.

Fixed seeds: running it again makes the same sounds (the ogg bytes differ, so only commit a file you meant to change).
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100


def shaped(n, rng, gain):
    """Noise of n samples whose spectrum is gain(freqs_hz); circular, so it loops without a seam."""
    spec = np.fft.rfft(rng.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    out = np.fft.irfft(spec * gain(freqs), n)
    return out / (np.max(np.abs(out)) + 1e-9)


def band(f, centre, width):
    return np.exp(-0.5 * ((f - centre) / width) ** 2)


def slow(n, rng, hz):
    """A smooth circular wobble of n samples, 0..1, with detail up to about hz."""
    return 0.5 + 0.5 * shaped(n, rng, lambda f: (f > 0) * (f < hz) * 1.0)


def screech(rng):
    n = RATE * 3
    # The squeal: a few narrow bands, each a tone whose pitch and level wander by themselves.
    tone = shaped(n, rng, lambda f: band(f, 1180.0, 22.0) + 0.55 * band(f, 1460.0, 30.0)
                  + 0.45 * band(f, 2360.0, 45.0) + 0.2 * band(f, 3540.0, 70.0))
    # Rubber hiss under it, 1.5 to 7 kHz.
    hiss = shaped(n, rng, lambda f: band(f, 3600.0, 1600.0))
    # The squeal chatters and swells (grip catching and letting go); the hiss holds steadier.
    chatter = 0.55 + 0.45 * slow(n, rng, 14.0)
    swell = 0.7 + 0.3 * slow(n, rng, 1.5)
    out = tone * chatter * swell + 0.32 * hiss * (0.8 + 0.2 * slow(n, rng, 4.0))
    return out / np.max(np.abs(out)) * 0.85


def thunder(rng, near, length):
    n = int(RATE * length)
    t = np.arange(n) / RATE
    # The rumble: brown-ish noise, low-passed (darker when far).
    cut = 420.0 if near else 190.0
    rumble = shaped(n, rng, lambda f: (f > 18.0) / np.maximum(f, 25.0) * np.exp(-(f / cut) ** 2))
    # It rolls: a run of swells, each one later and weaker, under one long decay.
    env = np.zeros(n)
    at = 0.05 if near else 0.25 + rng.uniform(0.0, 0.4)
    level = 1.0
    while at < length * 0.75:
        width = rng.uniform(0.25, 0.9)
        rise = np.clip((t - at) / (0.12 + 0.2 * width), 0.0, 1.0)
        env += level * rise * np.exp(-np.maximum(t - at, 0.0) / width)
        at += rng.uniform(0.35, 1.3)
        level *= rng.uniform(0.55, 0.9)
    env *= np.exp(-t / (length * 0.38))
    env = env / env.max()
    out = rumble * env
    if near:
        # The crack: a few sharp bursts of bright noise in the first half second.
        crack = shaped(n, rng, lambda f: (f > 300.0) * np.exp(-(f / 6000.0) ** 2))
        cenv = np.zeros(n)
        for k in range(int(rng.integers(3, 7))):
            start = rng.uniform(0.0, 0.35)
            cenv += rng.uniform(0.4, 1.0) * (t >= start) * np.exp(-np.maximum(t - start, 0.0) * rng.uniform(18.0, 40.0))
        out = out + 0.6 * crack * cenv
    # Ends in silence.
    out *= np.clip((length - t) / 0.6, 0.0, 1.0)
    return out / np.max(np.abs(out)) * 0.9


def room(rng):
    n = RATE * 8
    t = np.arange(n) / RATE
    air = shaped(n, rng, lambda f: (f > 30.0) / np.maximum(f, 60.0) ** 0.7 * np.exp(-(f / 900.0) ** 2))
    # Whole cycles in 8 s, so the hum loops without a seam.
    hum = 0.5 * np.sin(2 * np.pi * 60.0 * t) + 0.3 * np.sin(2 * np.pi * 120.0 * t) + 0.12 * np.sin(2 * np.pi * 180.0 * t)
    drone = shaped(n, rng, lambda f: band(f, 112.0, 6.0) + 0.5 * band(f, 224.0, 9.0))
    out = air * (0.85 + 0.15 * slow(n, rng, 0.5)) + 0.18 * hum + 0.35 * drone * (0.6 + 0.4 * slow(n, rng, 0.4))
    return out / np.max(np.abs(out)) * 0.8


def write(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pcm = (np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "out.wav")
        with wave.open(wav, "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", path], check=True)
    print("wrote", path)


def main():
    write("audio/sfx/vehicles/tyre_screech.ogg", screech(np.random.default_rng(1217)))
    for i in range(2):
        write("audio/sfx/ambience/thunder_near_%03d.ogg" % i, thunder(np.random.default_rng(300 + i), True, 7.0))
    for i in range(3):
        write("audio/sfx/ambience/thunder_far_%03d.ogg" % i, thunder(np.random.default_rng(400 + i), False, 6.0 + i))
    write("audio/sfx/ambience/room_hum.ogg", room(np.random.default_rng(812)))


if __name__ == "__main__":
    main()
