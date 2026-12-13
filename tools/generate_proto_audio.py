"""Generate the placeholder audio used by the networking/horror prototype.

Every sound here is synthesised from noise and sine waves, so it is original
work with no third-party licence. These are PROTOTYPE placeholders: they will
be replaced by recorded/designed audio during the vertical slice.

Usage:  python -I tools/generate_proto_audio.py game/assets/audio
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 22050
rng = np.random.default_rng(1987)


def write(path: Path, data: np.ndarray) -> None:
    data = np.clip(data, -1.0, 1.0)
    pcm = (data * 32000).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"wrote {path} ({len(data) / SR:.1f}s)")


def lowpass(x: np.ndarray, alpha: float) -> np.ndarray:
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def bandpass_fft(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    spec[(freqs < lo) | (freqs > hi)] = 0
    return np.fft.irfft(spec, len(x))


def normalise(x: np.ndarray, peak: float = 0.9) -> np.ndarray:
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def make_loopable(x: np.ndarray, fade: int) -> np.ndarray:
    """Crossfade the tail into the head so the file loops without a click."""
    head, body, tail = x[:fade], x[fade:-fade], x[-fade:]
    ramp = np.linspace(0, 1, fade)
    blended = tail * (1 - ramp) + head * ramp
    return np.concatenate([blended, body])


def t(seconds: float) -> np.ndarray:
    return np.arange(int(SR * seconds)) / SR


def wind_loop() -> np.ndarray:
    n = rng.standard_normal(SR * 14)
    base = bandpass_fft(n, 60, 700)
    tt = t(14)
    swell = 0.55 + 0.45 * np.sin(2 * np.pi * tt / 7.0) * np.sin(2 * np.pi * tt / 3.1 + 1)
    gust = bandpass_fft(rng.standard_normal(len(tt)), 900, 2400) * 0.15 * np.clip(np.sin(2 * np.pi * tt / 14 * 3), 0, 1)
    return normalise(make_loopable(base * swell + gust, SR), 0.5)


def static_loop() -> np.ndarray:
    tt = t(6)
    hiss = bandpass_fft(rng.standard_normal(len(tt)), 400, 6000) * 0.5
    crackle = np.zeros_like(tt)
    for pos in rng.integers(0, len(tt) - 200, 90):
        crackle[pos:pos + 60] += rng.standard_normal(60) * rng.uniform(0.5, 1.5)
    warble = 0.7 + 0.3 * np.sin(2 * np.pi * tt * 0.8)
    carrier = 0.08 * np.sin(2 * np.pi * 1180 * tt) * (np.sin(2 * np.pi * tt * 0.25) > 0.6)
    return normalise(make_loopable((hiss * warble + crackle * 0.4 + carrier), SR // 2), 0.6)


def buzz_loop() -> np.ndarray:
    tt = t(4)
    hum = sum(np.sin(2 * np.pi * 100 * k * tt) / k for k in range(1, 9))
    hum += bandpass_fft(rng.standard_normal(len(tt)), 2000, 7000) * 0.8
    return normalise(make_loopable(hum, SR // 4), 0.35)


def door_slam() -> np.ndarray:
    tt = t(1.6)
    env = np.exp(-tt * 6)
    body = bandpass_fft(rng.standard_normal(len(tt)), 40, 400) * env
    thump = np.sin(2 * np.pi * 55 * tt) * np.exp(-tt * 9)
    rattle = bandpass_fft(rng.standard_normal(len(tt)), 1500, 4000) * np.exp(-tt * 14) * 0.4
    return normalise(body + thump * 1.5 + rattle, 0.95)


def distant_knock() -> np.ndarray:
    out = np.zeros(int(SR * 2.4))
    for start in (0.0, 0.42, 0.84):
        tt = t(0.3)
        k = np.sin(2 * np.pi * 140 * tt) * np.exp(-tt * 30) + bandpass_fft(rng.standard_normal(len(tt)), 200, 900) * np.exp(-tt * 40)
        i = int(start * SR)
        out[i:i + len(k)] += k
    return normalise(lowpass(out, 0.25), 0.7)


def whisper() -> np.ndarray:
    tt = t(2.6)
    breath = bandpass_fft(rng.standard_normal(len(tt)), 1800, 6500)
    env = np.zeros_like(tt)
    for start, dur in ((0.15, 0.28), (0.5, 0.18), (0.75, 0.35), (1.3, 0.22), (1.6, 0.5)):
        a, b = int(start * SR), int((start + dur) * SR)
        env[a:b] = np.sin(np.linspace(0, np.pi, b - a)) ** 2
    formant = 0.5 + 0.5 * np.sin(2 * np.pi * tt * 5.5)
    return normalise(breath * env * formant, 0.6)


def relay_click() -> np.ndarray:
    tt = t(0.25)
    c = bandpass_fft(rng.standard_normal(len(tt)), 800, 5000) * np.exp(-tt * 80)
    c += np.sin(2 * np.pi * 900 * tt) * np.exp(-tt * 60) * 0.5
    return normalise(c, 0.8)


def footstep() -> np.ndarray:
    tt = t(0.35)
    f = bandpass_fft(rng.standard_normal(len(tt)), 80, 1800) * np.exp(-tt * 22)
    f += np.sin(2 * np.pi * 70 * tt) * np.exp(-tt * 30)
    return normalise(f, 0.7)


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "game/assets/audio")
    write(out / "ambience" / "amb_wind_loop.wav", wind_loop())
    write(out / "sfx" / "sfx_radio_static_loop.wav", static_loop())
    write(out / "sfx" / "sfx_light_buzz_loop.wav", buzz_loop())
    write(out / "sfx" / "sfx_door_slam.wav", door_slam())
    write(out / "sfx" / "sfx_distant_knock.wav", distant_knock())
    write(out / "sfx" / "sfx_relay_click.wav", relay_click())
    write(out / "sfx" / "sfx_footstep.wav", footstep())
    write(out / "voice" / "vo_whisper_placeholder.wav", whisper())


if __name__ == "__main__":
    main()
