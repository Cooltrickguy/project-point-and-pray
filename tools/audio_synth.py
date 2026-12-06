"""In-house sound design for Point & Pray (all sounds synthesized here; owned by the
studio, commercial use OK). Run:  python3 tools/audio_synth.py assets/audio
Needs numpy + scipy + ffmpeg (libvorbis). Each sound's "recipe" is its prompt log.
"""
import os, subprocess, sys, wave
import numpy as np
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(7)


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def env(dur, attack=0.002, decay=0.1, start=0.0, total=None):
    total = total or dur
    t = t_axis(total)
    e = np.where(t < start, 0.0, 1.0)
    tt = np.clip(t - start, 0, None)
    a = np.clip(tt / max(attack, 1e-4), 0, 1)
    return e * a * np.exp(-tt / decay)


def filt(x, kind, f, order=2):
    nyq = SR / 2
    if kind == "band":
        b, a = butter(order, [f[0] / nyq, f[1] / nyq], btype="band")
    else:
        b, a = butter(order, f / nyq, btype=kind)
    return lfilter(b, a, x)


def sweep_sine(f0, f1, dur, curve=3.0):
    t = t_axis(dur)
    f = f1 + (f0 - f1) * np.exp(-t * curve / dur * 3)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def saw(freq, dur, detune=0.0):
    t = t_axis(dur)
    ph = (t * freq * (1 + detune)) % 1.0
    return 2 * ph - 1


def dist(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def reverb(x, wet=0.3, size=1.0, tail=1.2):
    """Small Schroeder reverb: 4 combs + 2 allpasses ("stone church")."""
    x = np.concatenate([x, np.zeros(int(SR * tail))])
    out = np.zeros_like(x)
    for d, g in [(1557, 0.84), (1617, 0.83), (1491, 0.85), (1422, 0.86)]:
        d = int(d * size)
        y = np.zeros_like(x)
        for i in range(0, len(x), d):  # block feedback comb
            seg = x[i:i + d].copy()
            if i >= d:
                seg += g * y[i - d:i - d + len(seg)]
            y[i:i + len(seg)] = seg
        out += y
    out /= 4
    for d, g in [(225, 0.5), (556, 0.5)]:
        y = np.zeros_like(out)
        buf = np.zeros(d)
        for i in range(len(out)):
            bo = buf[i % d]
            v = out[i] + g * bo
            y[i] = bo - g * v
            buf[i % d] = v
        out = y
    out = filt(out, "low", 5000)
    return (1 - wet) * x + wet * out


def mix(total, *parts):
    out = np.zeros(int(SR * total))
    for start, x in parts:
        i = int(SR * start)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n]
    return out


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def fade_out(x, dur=0.03):
    n = int(SR * dur)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write(path, x, stereo=False):
    x = np.clip(x, -1, 1)
    wav = path[:-4] + ".wav"
    data = (x * 32767).astype(np.int16)
    ch = 1
    if stereo:
        data = np.stack([data, data], axis=1).reshape(-1) if data.ndim == 1 else data.reshape(-1)
        ch = 2
    with wave.open(wav, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    os.remove(wav)


# ---------------------------------------------------------------- SFX recipes

def pistol_fire():
    d = 0.7
    crack = filt(noise(d), "high", 1800) * env(d, 0.0005, 0.018)
    body = filt(noise(d), "low", 900) * env(d, 0.001, 0.09)
    thump = sweep_sine(140, 42, d) * env(d, 0.001, 0.14)
    x = dist(crack * 0.9 + body * 1.1 + thump * 1.3, 2.6)
    return fade_out(norm(reverb(x, 0.18, 0.8, 0.5)[: int(SR * 1.0)]))


def metal_click(d=0.12, f=(2600, 3900, 5200), decay=0.035):
    t = t_axis(d)
    ring = sum(np.sin(2 * np.pi * fi * t) / (k + 1) for k, fi in enumerate(f))
    return (ring * 0.5 + filt(noise(d), "high", 3000)) * env(d, 0.0003, decay)


def pistol_reload():
    total = 1.15
    slide = filt(noise(0.18), "band", (1500, 3500)) * env(0.18, 0.02, 0.07) * 0.4
    mag_in_thunk = sweep_sine(220, 120, 0.15) * env(0.15, 0.001, 0.04)
    rack = filt(noise(0.2), "band", (900, 4000)) * np.linspace(0.2, 1, int(SR * 0.2)) * env(0.2, 0.01, 0.12) * 0.6
    x = mix(total,
            (0.12, metal_click(f=(3100, 4700, 6100))),          # mag release
            (0.18, slide),                                     # mag out
            (0.58, metal_click(f=(1900, 2900, 4400), decay=0.05)),  # mag in
            (0.58, mag_in_thunk * 0.8),
            (0.80, rack),                                      # slide back
            (0.96, metal_click(f=(2300, 3500, 5600), decay=0.06)))  # slide home
    return norm(reverb(x, 0.1, 0.6, 0.3)[: int(SR * total)])


def bell(freq, d=0.9, decay=0.35):
    t = t_axis(d)
    parts = [(1.0, 1.0), (2.76, 0.5), (5.40, 0.25), (8.93, 0.12)]
    return sum(a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / (decay / r ** 0.5)) for r, a in parts)


def coin_pickup():
    x = mix(1.0, (0.0, bell(1480, 0.9, 0.25)), (0.07, bell(1976, 0.9, 0.3) * 0.8))
    return fade_out(norm(reverb(x, 0.35, 1.0, 0.6)[: int(SR * 1.2)]))


def health_pickup():
    d = 0.9
    t = t_axis(d)
    beat = lambda: sweep_sine(70, 45, 0.25) * env(0.25, 0.002, 0.06)
    pad = (np.sin(2 * np.pi * 220 * t) + 0.6 * np.sin(2 * np.pi * 330 * t) + 0.3 * np.sin(2 * np.pi * 440 * t))
    pad *= np.clip(t / 0.15, 0, 1) * np.exp(-t / 0.35) * (0.8 + 0.2 * np.sin(2 * np.pi * 7 * t))
    x = mix(d, (0.0, beat()), (0.2, beat() * 0.8), (0.05, pad * 0.35))
    return fade_out(norm(reverb(x, 0.25)[: int(SR * d)]))


def butterfly_pickup():
    notes = [1318.5, 1568.0, 1760.0, 2093.0, 2637.0]  # E6 G6 A6 C7 E7
    parts = []
    for i, f in enumerate(notes):
        t = t_axis(0.5)
        tone = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.01 * t)) * env(0.5, 0.004, 0.18)
        parts.append((i * 0.055, tone * 0.6))
    shimmer = filt(noise(0.7), "high", 6000) * env(0.7, 0.2, 0.25) * 0.15
    x = mix(1.0, *parts, (0.0, shimmer))
    return fade_out(norm(reverb(x, 0.45, 1.1, 0.8)[: int(SR * 1.4)]))


def cigarette_pickup():
    flick = filt(noise(0.03), "high", 4000) * env(0.03, 0.0005, 0.006)
    wheel = filt(noise(0.08), "band", (2500, 7000)) * env(0.08, 0.002, 0.03) * 0.6
    flame = filt(noise(0.5), "band", (500, 1800)) * env(0.5, 0.04, 0.18) * 0.5
    crackle = np.zeros(int(SR * 0.6))
    for _ in range(18):
        i = rng.integers(0, len(crackle) - 200)
        crackle[i:i + 120] += rng.uniform(-1, 1, 120) * np.exp(-np.arange(120) / 20)
    exhale = filt(noise(0.7), "band", (300, 1200)) * env(0.7, 0.15, 0.25) * 0.4
    x = mix(1.6, (0.0, flick), (0.01, wheel), (0.03, flame), (0.35, filt(crackle, "high", 2000) * 0.3), (0.8, exhale))
    return fade_out(norm(x))


def growl(d, f0, f1, drive=3.0):
    t = t_axis(d)
    f = np.linspace(f0, f1, len(t)) * (1 + 0.04 * np.sin(2 * np.pi * 6 * t))
    src = 2 * ((np.cumsum(f) / SR) % 1.0) - 1 + 0.3 * noise(d)
    v = filt(src, "band", (350, 700)) + 0.7 * filt(src, "band", (1000, 1500))
    return dist(v * 2, drive)


def cultist_death():
    d = 0.9
    g = growl(d, 110, 55) * env(d, 0.02, 0.35)
    splat = filt(noise(0.3), "low", 1200) * env(0.3, 0.001, 0.06)
    x = mix(1.0, (0.0, g * 0.8), (0.0, splat * 0.9))
    return fade_out(norm(reverb(x, 0.25)[: int(SR * 1.3)]))


def cultist_hurt():
    d = 0.22
    return fade_out(norm(growl(d, 150, 120, 2.0) * env(d, 0.005, 0.07)))


def whoosh(d=0.35, f0=400, f1=2500):
    x = noise(d)
    out = np.zeros_like(x)
    n = 8
    for i in range(n):  # stepwise band sweep
        a, b = int(len(x) * i / n), int(len(x) * (i + 1) / n)
        fc = f0 + (f1 - f0) * i / n
        out[a:b] = filt(x, "band", (fc * 0.7, fc * 1.3))[a:b]
    return out * np.sin(np.pi * np.linspace(0, 1, len(x)))


def candle_throw():
    return fade_out(norm(whoosh(0.4, 300, 1500) * 0.8))


def candle_burn_hit():
    d = 0.6
    x = filt(noise(d), "band", (300, 2500)) * env(d, 0.005, 0.15) + sweep_sine(160, 60, d) * env(d, 0.001, 0.08)
    return fade_out(norm(dist(x, 1.8)))


def door_grind():
    d = 1.7
    t = t_axis(d)
    grind = filt(noise(d), "band", (90, 420)) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 9 * t + rng.uniform(0, 6))))
    rumble = np.sin(2 * np.pi * 38 * t) * 0.5
    x = (grind + rumble) * np.clip(t / 0.15, 0, 1) * np.clip((d - t) / 0.3, 0, 1)
    return norm(reverb(x, 0.3, 1.2, 0.8)[: int(SR * 2.2)])


def amen():
    d = 1.6
    t = t_axis(d)
    chord = [146.83, 174.61, 220.0, 293.66]  # D3 F3 A3 D4, minor
    voice = np.zeros_like(t)
    for f in chord:
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t + f)
        ph = np.cumsum(f * vib) / SR
        voice += sum(np.sin(2 * np.pi * h * ph) / h for h in (1, 2, 3, 4))
    voice = filt(voice, "band", (250, 2200)) * np.clip(t / 0.08, 0, 1) * np.exp(-t / 0.7)
    x = mix(d, (0.0, voice * 0.5), (0.0, bell(587, d, 0.6) * 0.5))
    return fade_out(norm(reverb(x, 0.45, 1.2, 1.0)[: int(SR * 2.2)]))


def dash():
    return fade_out(norm(whoosh(0.28, 600, 3000)))


def player_hurt():
    d = 0.35
    thud = sweep_sine(110, 50, d) * env(d, 0.001, 0.07)
    grunt = growl(d, 130, 95, 1.6) * env(d, 0.01, 0.08) * 0.6
    return fade_out(norm(thud + grunt))


def dry_fire():
    return norm(metal_click(0.1, (1800, 2700), 0.02))


# ---------------------------------------------------------------- music

def kick(d=0.4):
    click = filt(noise(d), "high", 2000) * env(d, 0.0002, 0.003) * 0.3
    return sweep_sine(160, 45, d, 4) * env(d, 0.001, 0.12) + click


def snare(d=0.3):
    t = t_axis(d)
    return filt(noise(d), "band", (1200, 6000)) * env(d, 0.001, 0.07) + np.sin(2 * np.pi * 190 * t) * env(d, 0.001, 0.05) * 0.6


def hat(d=0.06):
    return filt(noise(d), "high", 7000) * env(d, 0.0005, 0.015)


def crash(d=1.6):
    return filt(noise(d), "high", 4000) * env(d, 0.002, 0.5) * 0.5


def power_chord(root, d, mute=False):
    tone = np.zeros(int(SR * d))
    for mult, amp in [(1.0, 1.0), (1.5, 0.8), (2.0, 0.6)]:
        for det in (-0.004, 0.0, 0.005):
            tone += saw(root * mult, d, det) * amp
    e = env(d, 0.003, 0.09 if mute else 0.9)
    return tone * e


def guitar_fx(x):
    x = filt(x, "high", 90)
    x = dist(x * 0.6, 6.0)
    x = filt(x, "low", 4200, 4)
    x = filt(x, "band", (100, 5500))
    return x


def music_loop():
    bpm = 140
    beat = 60 / bpm
    bars = 16
    total = bars * 4 * beat
    D2, F2, G2, Ab2, Bb1, C2, A1 = 73.42, 87.31, 98.0, 103.83, 58.27, 65.41, 55.0
    gtr = np.zeros(int(SR * (total + 2)))
    drums = np.zeros_like(gtr)
    bass = np.zeros_like(gtr)

    def put(buf, start, x, gain=1.0):
        i = int(SR * start)
        n = min(len(x), len(buf) - i)
        buf[i:i + n] += x[:n] * gain

    riff = [D2, D2, D2, F2, D2, D2, G2, Ab2]  # eighth notes, chugs + climb
    heavy = [D2, Bb1 * 2, C2 * 2, A1 * 2]     # half-time sustained chords
    for bar in range(bars):
        b0 = bar * 4 * beat
        section = bar // 4
        if section == 2:  # bars 9-12: half-time, ringing chords
            put(gtr, b0, power_chord(heavy[bar % 4], 4 * beat), 0.9)
            put(bass, b0, saw(heavy[bar % 4] / 2, 4 * beat) * env(4 * beat, 0.01, 2.0), 0.5)
            put(drums, b0, kick())
            put(drums, b0 + 2 * beat, snare(), 0.9)
            for k in range(4):
                put(drums, b0 + k * beat, hat(), 0.5)
        else:
            for k in range(8):
                f = riff[k]
                accent = k in (3, 6, 7)
                put(gtr, b0 + k * beat / 2, power_chord(f, beat / 2, mute=not accent), 0.9 if accent else 0.7)
                put(bass, b0 + k * beat / 2, saw(f / 2, beat / 2) * env(beat / 2, 0.003, 0.2), 0.45)
                put(drums, b0 + k * beat / 2, hat(), 0.4)
            for k in (0, 1.5, 2.5) if section != 3 or bar % 4 != 3 else (0, 1.5):
                put(drums, b0 + k * beat, kick())
            for k in (1, 3):
                put(drums, b0 + k * beat, snare(), 0.9)
            if section == 3 and bar % 4 == 3:  # fill into the loop point
                for k in range(8):
                    put(drums, b0 + 2 * beat + k * beat / 4, snare(0.15), 0.5 + k * 0.06)
        if bar % 4 == 0:
            put(drums, b0, crash(), 0.6)
    g = guitar_fx(gtr)
    b = filt(dist(bass, 2.0), "low", 300)
    out = g * 0.55 + b * 0.5 + drums * 0.6
    n = int(SR * total)
    out[: len(out) - n] += out[n:]  # wrap ring-out into the start for a seamless loop
    out = out[:n]
    st = np.stack([out, out], axis=1)
    return norm(st, 0.85)


SFX = {
    "sfx_pistol_fire": pistol_fire,
    "sfx_pistol_reload": pistol_reload,
    "sfx_pistol_dry": dry_fire,
    "sfx_coin_pickup": coin_pickup,
    "sfx_health_pickup": health_pickup,
    "sfx_butterfly_pickup": butterfly_pickup,
    "sfx_cigarette_pickup": cigarette_pickup,
    "sfx_cultist_death": cultist_death,
    "sfx_cultist_hurt": cultist_hurt,
    "sfx_candle_throw": candle_throw,
    "sfx_candle_hit": candle_burn_hit,
    "sfx_door_open": door_grind,
    "sfx_amen": amen,
    "sfx_dash": dash,
    "sfx_player_hurt": player_hurt,
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    os.makedirs(out, exist_ok=True)
    only = sys.argv[2:]
    for name, fn in SFX.items():
        if only and name not in only:
            continue
        write(os.path.join(out, name + ".ogg"), fn())
        print("wrote", name)
    if not only or "mus_narthex_loop" in only:
        m = music_loop()
        path = os.path.join(out, "mus_narthex_loop.ogg")
        wav = path[:-4] + ".wav"
        with wave.open(wav, "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(m, -1, 1) * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
        os.remove(wav)
        print("wrote mus_narthex_loop")
