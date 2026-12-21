#!/usr/bin/env python3
"""Procedural sound & music generator for San Mirado (all original, synthesized with numpy).
Outputs Ogg Vorbis files:
  game/assets/audio/*.ogg   - sound effects & ambience (mono 32 kHz)
  game/assets/music/*.ogg   - radio station tracks + menu theme (stereo 32 kHz)
"""
import os, sys, subprocess, tempfile, wave
import numpy as np
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "game", "assets", "audio")
MUS = os.path.join(ROOT, "game", "assets", "music")
os.makedirs(SFX, exist_ok=True); os.makedirs(MUS, exist_ok=True)
SR = 32000
RNG = np.random.default_rng(1234)
ONLY = set(sys.argv[1:])

# ------------------------------------------------------------------ helpers
def T(d): return np.arange(int(d * SR)) / SR
def noise(n, rng=RNG): return rng.uniform(-1, 1, n)
def lp(x, fc, o=2):
    b, a = signal.butter(o, min(fc, SR * 0.45) / (SR / 2), "low"); return signal.lfilter(b, a, x, axis=0)
def hp(x, fc, o=2):
    b, a = signal.butter(o, fc / (SR / 2), "high"); return signal.lfilter(b, a, x, axis=0)
def bp(x, lo, hi, o=2):
    b, a = signal.butter(o, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], "band"); return signal.lfilter(b, a, x, axis=0)
def pink(n, rng=RNG):
    w = rng.standard_normal(n); f = np.fft.rfft(w); k = np.arange(len(f)); k[0] = 1
    return np.fft.irfft(f / np.sqrt(k), n)
def brown(n, rng=RNG):
    x = np.cumsum(rng.standard_normal(n)); x = hp(x, 20); return x / (np.max(np.abs(x)) + 1e-9)
def expdec(n, tau): return np.exp(-np.arange(n) / (tau * SR))
def norm(x, p=0.9):
    m = np.max(np.abs(x)); return x * (p / m) if m > 0 else x
def fade(x, a=0.005, r=0.02):
    x = x.copy(); na = max(1, int(a * SR)); nr = max(1, int(r * SR))
    x[:na] *= np.linspace(0, 1, na)[:, None] if x.ndim == 2 else np.linspace(0, 1, na)
    x[-nr:] *= np.linspace(1, 0, nr)[:, None] if x.ndim == 2 else np.linspace(1, 0, nr)
    return x
def loopify(x, xf):
    """Make a seamless loop of len(x)-xf samples by crossfading the tail into the head."""
    n = len(x) - xf; out = x[:n].copy(); w = np.linspace(0, 1, xf)
    if x.ndim == 2: w = w[:, None]
    out[:xf] = x[:xf] * w + x[n:n + xf] * (1 - w)
    return out
def write(path, x, q=3):
    x = np.clip(x, -1, 1)
    ch = 1 if x.ndim == 1 else x.shape[1]
    with tempfile.TemporaryDirectory() as td:
        wp = os.path.join(td, "a.wav")
        w = wave.open(wp, "wb"); w.setnchannels(ch); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes()); w.close()
        subprocess.run(["oggenc", "-Q", "-q", str(q), "-o", path, wp], check=True)
def sfx(name, x, q=3):
    if ONLY and name not in ONLY and "sfx" not in ONLY: return
    write(os.path.join(SFX, name + ".ogg"), x, q)
def damped(f, tau, d, phase=0.0): t = T(d); return np.sin(2 * np.pi * f * t + phase) * np.exp(-t / tau)

# ------------------------------------------------------------------ engines
def engine(period, n_cycles, res, lpf, sub=0.0, rasp=0.0, knock=0.0, hiss=0.15, seed=1, uneven=0.0):
    rng = np.random.default_rng(seed)
    n = period * n_cycles; x = np.zeros(n + period * 2)
    amps = 0.75 + 0.25 * rng.random(n_cycles)
    pl = min(period * 2, int(0.05 * SR)); tp = np.arange(pl) / SR
    pulse = np.zeros(pl)
    for f, a, tau in res:
        pulse += a * np.sin(2 * np.pi * f * tp) * np.exp(-tp / tau)
    pulse += 0.3 * noise(pl, rng) * np.exp(-tp / 0.004)
    for i in range(n_cycles):
        off = i * period + int(uneven * period * (0.5 if i % 2 else 0))
        x[off:off + pl] += pulse * amps[i]
        if sub > 0 and i % 2 == 0:
            x[off:off + pl] += sub * pulse * amps[i]
    x = x[:n] + np.concatenate([x[n:n + period * 2], np.zeros(n - period * 2)])  # wrap tail for perfect loop
    if knock > 0:
        k = np.zeros(n)
        for i in range(n_cycles):
            o = i * period + period // 3; kl = min(int(0.006 * SR), n - o)
            k[o:o + kl] += noise(kl, rng) * np.exp(-np.arange(kl) / (0.0015 * SR))
        x += knock * hp(k, 2000)
    h = noise(n, rng); h = bp(h, 200, 2500) * hiss
    x = x + h
    if rasp > 0:
        x = np.tanh(x * (1 + rasp * 3)) * (1 + rasp)
    # circular filtering for seamless loop: filter 3 copies, keep middle
    y = lp(np.concatenate([x, x, x]), lpf)[n:2 * n]
    y = hp(np.concatenate([y, y, y]), 30)[n:2 * n]
    return norm(y, 0.8)

def gen_engines():
    sfx("engine_car", engine(580, 64, [(170, 1.0, 0.012), (410, 0.5, 0.006), (90, 0.6, 0.02)], 1500, hiss=0.12, seed=2))
    sfx("engine_sport", engine(457, 80, [(260, 1.0, 0.008), (780, 0.6, 0.004), (1500, 0.25, 0.002)], 3800, sub=0.4, rasp=0.5, hiss=0.15, seed=3))
    sfx("engine_super", engine(380, 96, [(320, 1.0, 0.006), (950, 0.7, 0.003), (2100, 0.35, 0.0015)], 6000, sub=0.2, rasp=0.8, hiss=0.12, seed=9))
    sfx("engine_truck", engine(914, 40, [(95, 1.0, 0.025), (240, 0.6, 0.01)], 900, sub=0.3, knock=0.5, hiss=0.2, seed=4))
    sfx("engine_moto", engine(400, 90, [(240, 1.0, 0.006), (700, 0.8, 0.003)], 3200, rasp=0.7, hiss=0.1, seed=5, uneven=0.35))
    sfx("engine_boat", engine(710, 50, [(120, 1.0, 0.02), (330, 0.5, 0.008)], 1100, sub=0.3, hiss=0.35, seed=6))
    # bicycle: freewheel ticks
    n = int(1.2 * SR); x = np.zeros(n); rng = np.random.default_rng(7)
    for i in range(0, n - 400, int(0.06 * SR)):
        x[i:i + 300] += damped(3200 + rng.random() * 400, 0.0015, 300 / SR) * (0.5 + 0.5 * rng.random())
    x += 0.05 * bp(noise(n), 300, 1200)
    sfx("bicycle", norm(x, 0.6))
    # helicopter rotor: blade slaps + turbine
    n = 1778 * 36; t = np.arange(n) / SR; x = np.zeros(n)
    for i in range(36):
        o = i * 1778; l = 1400
        x[o:o + l] += lp(noise(l, np.random.default_rng(i)), 500) * np.exp(-np.arange(l) / (0.025 * SR)) * 3
    x = lp(np.concatenate([x, x, x]), 600)[n:2 * n]
    x += 0.08 * np.sin(2 * np.pi * 1780 * t) + 0.05 * np.sin(2 * np.pi * 2660 * t) + 0.1 * bp(noise(n), 800, 4000)
    sfx("engine_heli", norm(x, 0.85))
    # plane prop drone
    n = int(2.0 * SR); t = np.arange(n) / SR
    f0 = 90.0
    x = signal.sawtooth(2 * np.pi * f0 * t) * 0.6 + np.sin(2 * np.pi * f0 * 2 * t) * 0.3
    x = lp(x, 900) + 0.25 * bp(noise(n), 600, 3000) + 0.05 * np.sin(2 * np.pi * 3100 * t)
    sfx("engine_plane", norm(loopify(np.concatenate([x, x[:3200]]), 3200), 0.8))

# ------------------------------------------------------------------ vehicle misc
def gen_vehicle_misc():
    n = int(1.6 * SR); t = np.arange(n) / SR; x = np.zeros(n)
    for f in (950, 1180, 1420):
        fm = f * (1 + 0.03 * np.sin(2 * np.pi * (3 + f / 500) * t))
        x += np.sin(2 * np.pi * np.cumsum(fm) / SR) * (0.6 + 0.4 * np.sin(2 * np.pi * 1.3 * t + f))
    x += 0.4 * bp(noise(n), 700, 2500)
    sfx("skid", norm(loopify(np.concatenate([x, x[:2000]]), 2000), 0.7))
    def horn(fs, d):
        t = T(d); x = sum(signal.square(2 * np.pi * f * t, 0.4) for f in fs)
        return norm(fade(lp(x, 2500), 0.01, 0.05), 0.8)
    sfx("horn", horn((415, 520), 0.55)); sfx("horn_truck", horn((200, 252, 300), 1.0))
    sfx("horn_loop", loopify(horn((415, 520), 1.05), 1600))
    # sirens (exact loops)
    t = np.arange(4 * SR) / SR; f = 980 + 420 * np.sin(2 * np.pi * t / 4.0)
    ph = 2 * np.pi * np.cumsum(f) / SR; x = 0.6 * np.sin(ph) + 0.3 * signal.square(ph, 0.5)
    sfx("siren_wail", norm(lp(np.tile(x, 3), 3500)[4 * SR:8 * SR], 0.75))
    t = np.arange(int(0.32 * SR) * 10) / SR; f = 900 + 600 * (np.abs(((t / 0.32) % 1.0) * 2 - 1))
    ph = 2 * np.pi * np.cumsum(f) / SR; x = 0.6 * np.sin(ph) + 0.3 * signal.square(ph, 0.5)
    sfx("siren_yelp", norm(lp(x, 3500), 0.75))
    # crashes
    def crash(d, modes, tau, nz=1.0, seed=0):
        rng = np.random.default_rng(seed); t = T(d); x = nz * lp(noise(len(t), rng), 4000) * np.exp(-t / (tau * 0.4))
        for f in modes:
            x += 0.4 * np.sin(2 * np.pi * f * (1 + 0.01 * rng.random()) * t) * np.exp(-t / (tau * (0.3 + rng.random())))
        x += 0.8 * np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.08)
        return norm(fade(x, 0.001, 0.05), 0.9)
    sfx("crash_light", crash(0.6, [430, 760, 1310, 2200], 0.15, seed=1))
    sfx("crash_heavy", crash(1.4, [180, 310, 560, 870, 1500, 2600], 0.4, nz=1.4, seed=2))
    rng = np.random.default_rng(3); n = int(1.0 * SR); x = 0.6 * hp(noise(n), 2500) * expdec(n, 0.05)
    for i in range(40):
        o = int(rng.random() * 0.7 * SR); l = int(0.04 * SR)
        x[o:o + l] += damped(3000 + rng.random() * 5000, 0.008, l / SR) * (0.3 + 0.5 * rng.random())
    sfx("glass_break", norm(fade(x), 0.8))
    t = T(3.0); x = lp(noise(len(t)), 250) * np.exp(-t / 0.7) * 3 + np.sin(2 * np.pi * (55 - 25 * t / 3) * t) * np.exp(-t / 0.5)
    x[:int(0.05 * SR)] += hp(noise(int(0.05 * SR)), 1000) * np.linspace(1, 0, int(0.05 * SR))
    sfx("explosion", norm(np.tanh(fade(x, 0.001, 0.3) * 2), 0.95))
    # turbo: blow-off valve hiss with a flutter, exhaust pops, and the spool whistle (loop)
    n = int(0.55 * SR); t = np.arange(n) / SR
    env = np.minimum(t / 0.015, 1) * np.exp(-t / 0.16)
    flutter = 0.65 + 0.35 * np.sign(np.sin(2 * np.pi * (38 - 20 * t) * t))
    x = bp(noise(n), 1800, 9000) * env * flutter + 0.3 * bp(noise(n), 500, 1500) * env
    sfx("turbo_bov", norm(fade(x, 0.002, 0.05), 0.75))
    rng = np.random.default_rng(9); n = int(0.6 * SR); x = np.zeros(n)
    for k in range(4):
        o = int((0.02 + k * 0.11 + rng.random() * 0.04) * SR); l = int(0.09 * SR)
        x[o:o + l] += (lp(noise(l, rng), 1400) * expdec(l, 0.012) * 2 + damped(85 + 30 * rng.random(), 0.025, l / SR)) * (1 - 0.18 * k)
    sfx("turbo_pop", norm(np.tanh(fade(x, 0.001, 0.05) * 2.5), 0.9))
    n = int(2.0 * SR); t = np.arange(n + 3200) / SR
    x = 0.5 * np.sin(2 * np.pi * 3400 * t) + 0.25 * np.sin(2 * np.pi * 5100 * t) + 0.35 * bp(noise(len(t)), 2500, 7000)
    sfx("turbo_whine", norm(loopify(x, 3200), 0.5))
    sfx("car_door", norm(fade(lp(noise(int(0.25 * SR)), 600) * expdec(int(0.25 * SR), 0.03) + damped(120, 0.04, 0.25)
                              + 0.3 * np.concatenate([np.zeros(int(0.12 * SR)), damped(2400, 0.004, 0.13)])), 0.8))

# ------------------------------------------------------------------ weapons & combat
def gen_combat():
    def shot(d, body_f, crack_tau, tail_tau, hpf, seed):
        rng = np.random.default_rng(seed); t = T(d); n = len(t)
        x = hp(noise(n, rng), hpf) * np.exp(-t / crack_tau) * 1.5
        x += np.sin(2 * np.pi * body_f * t) * np.exp(-t / 0.03)
        x += 0.5 * lp(noise(n, rng), 1500) * np.exp(-t / tail_tau)
        return norm(np.tanh(fade(x, 0.0005, 0.05) * 1.4), 0.85)
    sfx("gun_pistol", shot(0.6, 160, 0.015, 0.15, 800, 1))
    sfx("gun_smg", shot(0.35, 190, 0.01, 0.08, 1200, 2))
    sfx("gun_shotgun", shot(1.0, 95, 0.03, 0.3, 400, 3))
    sfx("gun_rifle", shot(0.7, 130, 0.012, 0.2, 900, 4))
    def click(f, d=0.05): return damped(f, 0.003, d) + 0.3 * hp(noise(int(d * SR)), 3000) * expdec(int(d * SR), 0.004)
    x = np.zeros(int(0.7 * SR)); a = click(2600); b = click(1800); x[:len(a)] += a; x[int(0.45 * SR):int(0.45 * SR) + len(b)] += b
    sfx("reload", norm(x, 0.7)); sfx("empty_click", norm(click(3000), 0.6))
    t = T(0.25); sfx("punch", norm(fade(lp(noise(len(t)), 900) * np.exp(-t / 0.02) + np.sin(2 * np.pi * 85 * t) * np.exp(-t / 0.05), 0.001), 0.9))
    sfx("hit_body", norm(fade(bp(noise(len(t)), 300, 2000) * np.exp(-t / 0.015) + 0.5 * np.sin(2 * np.pi * 120 * t) * np.exp(-t / 0.03), 0.001), 0.8))
    t = T(0.4); f = 3500 - 2500 * t / 0.4
    sfx("bullet_impact", norm(fade(hp(noise(len(t)), 2000) * np.exp(-t / 0.01) + 0.25 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12), 0.0005), 0.7))

# ------------------------------------------------------------------ trains & heavy weapons
def gen_rail_and_explosives():
    rng = np.random.default_rng(77)
    # train: low motor hum + rolling rumble + the clack of the rail joints (two axles per bogie), looped
    d = 6.0; t = T(d); n = len(t)
    hum = 0.35 * np.sin(2 * np.pi * 52 * t) + 0.18 * np.sin(2 * np.pi * 104 * t + 0.3) + 0.08 * np.sin(2 * np.pi * 156 * t)
    roll = 0.9 * lp(brown(n, rng), 240) + 0.25 * bp(noise(n, rng), 300, 1400)
    clack = np.zeros(n)
    hit = bp(noise(int(0.05 * SR), rng), 500, 3500) * expdec(int(0.05 * SR), 0.009)
    for k in range(12):
        t0 = 0.5 * k
        for dt in (0.0, 0.11, 0.33, 0.44):
            i = int((t0 + dt) * SR)
            if i + len(hit) < n: clack[i:i + len(hit)] += hit * (0.8 if dt in (0.0, 0.33) else 0.55)
    x = hum + roll + 1.2 * clack
    sfx("train_loop", norm(loopify(x, int(0.3 * SR)), 0.75))
    # two-tone air horn
    d = 1.6; t = T(d)
    tone = sum(saw(f, t) * a for f, a in ((311, 0.5), (370, 0.45), (622, 0.12)))
    env = np.minimum(1.0, t / 0.06) * np.minimum(1.0, (d - t) / 0.25)
    sfx("train_horn", norm(fade(lp(tone, 2500) * env, 0.01, 0.2), 0.8))
    # rocket launch: thump + long hissing roar
    d = 1.4; t = T(d); n = len(t)
    thump = np.sin(2 * np.pi * (70 + 60 * np.exp(-t / 0.05)) * t) * np.exp(-t / 0.08)
    roar = bp(noise(n, rng), 400, 6000) * (np.minimum(1.0, t / 0.03) * np.exp(-t / 0.7))
    sfx("rocket_launch", norm(np.tanh(fade(1.2 * thump + roar, 0.001, 0.2) * 1.5), 0.85))
    # grenade launcher: hollow "thoonk"
    d = 0.6; t = T(d); n = len(t)
    x = np.sin(2 * np.pi * (140 * np.exp(-t / 0.08) + 60) * t) * np.exp(-t / 0.09) + 0.4 * lp(noise(n, rng), 1200) * np.exp(-t / 0.03)
    sfx("grenade_launch", norm(fade(x, 0.0005, 0.08), 0.8))
    # grenade / mine bounce and the remote detonator click-beep
    d = 0.18; t = T(d)
    sfx("grenade_bounce", norm(fade(damped(900, 0.01, d) + 0.6 * damped(1500, 0.006, d) + 0.3 * hp(noise(len(t), rng), 2000) * np.exp(-t / 0.004), 0.0005), 0.6))
    d = 0.35; t = T(d)
    beep = np.sin(2 * np.pi * 2200 * t) * (t < 0.08) + np.sin(2 * np.pi * 2900 * t) * ((t > 0.14) & (t < 0.22))
    sfx("detonator", norm(fade(beep * 0.8 + 0.3 * damped(3000, 0.003, d), 0.002, 0.02), 0.6))
    # minigun: buzzing rapid-fire loop
    d = 2.0; t = T(d); n = len(t)
    x = np.zeros(n)
    shot = hp(noise(int(0.03 * SR), rng), 600) * expdec(int(0.03 * SR), 0.006)
    for k in range(int(d / 0.025)):
        i = int(k * 0.025 * SR)
        if i + len(shot) < n: x[i:i + len(shot)] += shot * (0.8 + 0.2 * rng.random())
    x += 0.3 * np.sin(2 * np.pi * 40 * t) + 0.2 * lp(noise(n, rng), 400)
    sfx("gun_minigun", norm(np.tanh(loopify(x, int(0.05 * SR)) * 1.3), 0.8))

# ------------------------------------------------------------------ foley
def gen_foley():
    for i in range(4):
        rng = np.random.default_rng(10 + i); t = T(0.16); n = len(t)
        x = bp(noise(n, rng), 600 + 200 * i, 4000) * np.exp(-t / 0.018)
        o = int((0.03 + 0.01 * i) * SR); x[o:] += 0.6 * bp(noise(n - o, rng), 900, 5000) * np.exp(-np.arange(n - o) / (0.012 * SR))
        sfx(f"step_{i}", norm(fade(x, 0.001), 0.6))
    for i in range(2):
        rng = np.random.default_rng(20 + i); t = T(0.22); n = len(t); x = np.zeros(n)
        for k in range(25):
            o = int(rng.random() * 0.12 * SR); l = int(0.01 * SR); x[o:o + l] += hp(noise(l, rng), 1500) * rng.random()
        x += 0.5 * lp(noise(n, rng), 800) * np.exp(-t / 0.04)
        sfx(f"step_grass_{i}", norm(fade(x), 0.5))
    t = T(0.8); n = len(t); x = lp(noise(n), 1800) * np.exp(-t / 0.15)
    rng = np.random.default_rng(30)
    for k in range(15):
        o = int(rng.random() * 0.5 * SR); l = int(0.05 * SR); f = 400 + rng.random() * 900
        x[o:o + l] += 0.3 * np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, l)) / SR) * np.exp(-np.arange(l) / (0.015 * SR))
    sfx("splash", norm(fade(x), 0.8))
    t = T(0.5); sfx("swim_stroke", norm(fade(lp(noise(len(t)), 1200) * np.sin(np.pi * t / 0.5) ** 2), 0.5))
    t = T(0.3); sfx("jump_land", norm(fade(lp(noise(len(t)), 500) * np.exp(-t / 0.03) + np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.05), 0.001), 0.7))
    t = T(0.6); f = 300 + 80 * np.sin(2 * np.pi * 7 * t)
    x = 0.3 * signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.3)
    x = lp(x, 2000); x[int(0.45 * SR):int(0.45 * SR) + int(0.05 * SR)] += damped(1800, 0.005, 0.05)
    sfx("door_open", norm(fade(x), 0.6))

# ------------------------------------------------------------------ UI / jingles
def tone(f, d, kind="sine", tau=None):
    t = T(d)
    w = {"sine": np.sin(2 * np.pi * f * t), "square": signal.square(2 * np.pi * f * t),
         "saw": signal.sawtooth(2 * np.pi * f * t), "tri": signal.sawtooth(2 * np.pi * f * t, 0.5)}[kind]
    if tau: w = w * np.exp(-t / tau)
    return w
def bell(f, d, tau=0.4):
    return tone(f, d, tau=tau) + 0.4 * tone(f * 2.76, d, tau=tau * 0.5) + 0.2 * tone(f * 5.4, d, tau=tau * 0.25)
def seq(parts, total):
    out = np.zeros(int(total * SR))
    for at, x in parts:
        o = int(at * SR); l = min(len(x), len(out) - o); out[o:o + l] += x[:l]
    return out
def gen_ui():
    sfx("ui_click", norm(fade(tone(1300, 0.04, tau=0.01)), 0.5))
    sfx("ui_hover", norm(fade(tone(900, 0.03, tau=0.008)), 0.3))
    sfx("ui_error", norm(fade(lp(seq([(0, tone(400, 0.12, "square")), (0.13, tone(300, 0.18, "square"))], 0.35), 2500)), 0.5))
    x = seq([(0, bell(2093, 0.8, 0.25)), (0.08, bell(2637, 0.9, 0.3))], 1.0)
    x += 0.3 * hp(noise(len(x)), 4000) * expdec(len(x), 0.05)
    sfx("cash", norm(fade(x), 0.7))
    sfx("pickup", norm(fade(seq([(i * 0.06, bell(f, 0.5, 0.15)) for i, f in enumerate([523, 659, 784, 1047])], 0.8)), 0.7))
    sfx("checkpoint", norm(fade(seq([(0, bell(1568, 0.6, 0.2)), (0.07, bell(2093, 0.6, 0.2))], 0.7)), 0.7))
    sfx("beep_low", norm(fade(tone(660, 0.25, "square", 0.2)), 0.5)); sfx("beep_high", norm(fade(tone(1320, 0.5, "square", 0.3)), 0.5))
    sfx("notify", norm(fade(seq([(0, bell(880, 0.5, 0.2)), (0.1, bell(1320, 0.6, 0.25))], 0.7)), 0.5))
    sfx("phone_beep", norm(fade(tone(1000, 0.12, tau=0.06)), 0.5))
    t = np.arange(int(2.0 * SR)) / SR; f = np.where((t * 20).astype(int) % 2 == 0, 1400, 1750)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * ((t % 2.0) < 1.0); sfx("phone_ring", norm(lp(x, 3000), 0.5))
    sfx("wanted_up", norm(fade(lp(seq([(0, tone(880, 0.12, "square")), (0.14, tone(1175, 0.2, "square"))], 0.4), 3000)), 0.5))
    def chord(fs, d, tau=1.2):
        t = T(d); return sum(signal.sawtooth(2 * np.pi * f * t * (1 + 0.003 * k)) for k, f in enumerate(fs)) * np.exp(-t / tau)
    x = seq([(0, chord([262, 330, 392], 0.4, 0.3)), (0.35, chord([294, 370, 440], 0.4, 0.3)), (0.7, chord([392, 494, 587, 784], 2.2, 1.0))], 3.0)
    x = lp(x, 4000); x += seq([(0, lp(noise(8000), 300) * expdec(8000, 0.03)), (0.7, lp(noise(16000), 300) * expdec(16000, 0.06))], 3.0)
    sfx("mission_pass", norm(fade(x, 0.002, 0.5), 0.85))
    x = seq([(0, chord([392, 466, 587], 0.5, 0.4)), (0.45, chord([349, 415, 523], 0.5, 0.4)), (0.9, chord([262, 311, 392], 1.5, 0.8))], 2.5)
    sfx("mission_fail", norm(fade(lp(x, 2500), 0.002, 0.4), 0.8))

# ------------------------------------------------------------------ ambience
def gen_ambience():
    L = 24; n = L * SR; xf = SR
    def mk(fn): x = fn(n + xf); return loopify(x, xf)
    def city_day(m):
        rng = np.random.default_rng(40); t = np.arange(m) / SR
        x = 0.7 * lp(brown(m, rng), 250) + 0.08 * bp(noise(m, rng), 400, 2000)
        for k in range(9):  # passing cars
            c = rng.random() * m / SR; w = np.exp(-((t - c) / 1.2) ** 2)
            x += 0.25 * bp(noise(m, rng), 300 + rng.random() * 300, 1500) * w
        for k in range(3):  # distant horns
            o = int(rng.random() * (m - SR)); h = lp(tone(380 + rng.random() * 120, 0.4, "square"), 1200) * 0.05
            x[o:o + len(h)] += fade(h)
        for k in range(25):  # birds
            o = int(rng.random() * (m - SR)); l = int(0.12 * SR); f0 = 3000 + rng.random() * 2500
            ch = np.sin(2 * np.pi * np.cumsum(np.linspace(f0, f0 * (1.2 + 0.3 * rng.random()), l)) / SR) * np.sin(np.pi * np.arange(l) / l)
            x[o:o + l] += 0.04 * ch
        return x
    def city_night(m):
        rng = np.random.default_rng(41); t = np.arange(m) / SR
        x = 0.5 * lp(brown(m, rng), 200)
        cr = np.sin(2 * np.pi * 4600 * t) * (np.sin(2 * np.pi * 28 * t) > 0.3) * (np.sin(2 * np.pi * 0.7 * t + 1) > -0.2)
        x += 0.03 * cr
        cr2 = np.sin(2 * np.pi * 5200 * t) * (np.sin(2 * np.pi * 31 * t) > 0.4) * (np.sin(2 * np.pi * 0.55 * t) > 0.0)
        x += 0.02 * cr2
        for k in range(5):
            c = rng.random() * m / SR; w = np.exp(-((t - c) / 1.5) ** 2); x += 0.15 * bp(noise(m, rng), 250, 1200) * w
        o = int(rng.random() * (m - 5 * SR)); tt = np.arange(5 * SR) / SR; f = 900 + 350 * np.sin(2 * np.pi * tt / 4)
        x[o:o + 5 * SR] += 0.03 * lp(np.sin(2 * np.pi * np.cumsum(f) / SR), 1500) * np.sin(np.pi * tt / 5)
        return x
    def rain(m, heavy):
        rng = np.random.default_rng(42 + heavy); x = bp(pink(m, rng), 500, 9000) * (1.0 if heavy else 0.6)
        if heavy: x += 0.6 * lp(brown(m, rng), 400)
        drops = np.zeros(m); idx = rng.integers(0, m - 200, 3000 if heavy else 1200)
        for i in idx: drops[i:i + 120] += damped(1500 + rng.random() * 4000, 0.002, 120 / SR) * rng.random()
        return x + 0.3 * drops
    def ocean(m):
        rng = np.random.default_rng(44); t = np.arange(m) / SR
        env = np.zeros(m); c = 0.0
        while c < m / SR:
            per = 6 + rng.random() * 4; env += np.exp(-((t - c - per * 0.4) / (per * 0.25)) ** 2) * (0.6 + 0.4 * rng.random()); c += per
        x = lp(brown(m, rng), 500) * (0.3 + env) + 0.4 * bp(noise(m, rng), 1500, 7000) * env ** 2
        return x
    def wind(m):
        rng = np.random.default_rng(45); t = np.arange(m) / SR
        x = bp(noise(m, rng), 150, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 7.3) * np.sin(2 * np.pi * t / 3.1 + 1))
        return x
    def forest(m):
        x = 0.5 * wind(m); rng = np.random.default_rng(46)
        for k in range(40):
            o = int(rng.random() * (m - SR)); l = int((0.08 + 0.1 * rng.random()) * SR); f0 = 2500 + rng.random() * 3000
            x[o:o + l] += 0.08 * np.sin(2 * np.pi * np.cumsum(f0 + 600 * np.sin(np.linspace(0, 12, l))) / SR) * np.sin(np.pi * np.arange(l) / l)
        return x
    def interior(m):
        rng = np.random.default_rng(47); t = np.arange(m) / SR
        return 0.3 * lp(brown(m, rng), 120) + 0.04 * np.sin(2 * np.pi * 120 * t) + 0.05 * bp(noise(m, rng), 200, 800)
    sfx("amb_city_day", norm(mk(city_day), 0.6), 2)
    sfx("amb_city_night", norm(mk(city_night), 0.6), 2)
    sfx("amb_rain", norm(mk(lambda m: rain(m, 0)), 0.6), 2)
    sfx("amb_rain_heavy", norm(mk(lambda m: rain(m, 1)), 0.7), 2)
    sfx("amb_ocean", norm(mk(ocean), 0.7), 2)
    sfx("amb_wind", norm(mk(wind), 0.6), 2)
    sfx("amb_forest", norm(mk(forest), 0.6), 2)
    sfx("amb_interior", norm(mk(interior), 0.4), 2)
    for i in range(2):
        rng = np.random.default_rng(50 + i); t = T(6.0); m = len(t)
        env = np.zeros(m)
        for k in range(6):
            c = 0.2 + rng.random() * 3.5; env += np.exp(-np.maximum(t - c, 0) / (0.8 + rng.random())) * (t > c) * rng.random()
        x = lp(brown(m, rng), 180) * env * 2 + 0.4 * hp(noise(m, rng), 1500) * np.exp(-t / 0.15) * (i == 0)
        sfx(f"thunder_{i}", norm(fade(np.tanh(x * 1.5), 0.002, 1.0), 0.95))


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m1 = ph < dt; x = ph[m1] / dt[m1] if np.ndim(dt) else ph[m1] / dt
    y[m1] = x + x - x * x - 1
    m2 = ph > 1 - dt; x = (ph[m2] - 1) / (dt[m2] if np.ndim(dt) else dt)
    y[m2] = x * x + x + x + 1
    return y
def saw(f, t):
    """Band-limited (PolyBLEP) sawtooth; f scalar or per-sample array."""
    if np.ndim(f): ph = np.cumsum(f / SR) % 1.0; dt = np.maximum(f / SR, 1e-6)
    else: ph = (f * t) % 1.0; dt = max(f / SR, 1e-6)
    return 2 * ph - 1 - _blep(ph, dt)
def sq(f, t, duty=0.5):
    if np.ndim(f): ph = np.cumsum(f / SR) % 1.0; dt = np.maximum(f / SR, 1e-6)
    else: ph = (f * t) % 1.0; dt = max(f / SR, 1e-6)
    ph2 = (ph + 1 - duty) % 1.0
    return (2 * ph - 1 - _blep(ph, dt)) - (2 * ph2 - 1 - _blep(ph2, dt))

# ------------------------------------------------------------------ music engine
A4 = 440.0
def mtof(m): return A4 * 2 ** ((m - 69) / 12)
SCALES = {"minor": [0, 2, 3, 5, 7, 8, 10], "major": [0, 2, 4, 5, 7, 9, 11], "dorian": [0, 2, 3, 5, 7, 9, 10],
          "phryg": [0, 1, 3, 5, 7, 8, 10], "minpent": [0, 3, 5, 7, 10]}

class Mix:
    def __init__(self, dur): self.n = int(dur * SR); self.buf = np.zeros((self.n, 2)); self.rev = np.zeros((self.n, 2)); self.side = np.ones(self.n)
    def add(self, at, x, pan=0.0, gain=1.0, rev=0.0):
        o = int(at * SR)
        if o >= self.n: return
        l = min(len(x), self.n - o); x = x[:l] * gain
        lg = np.cos((pan + 1) * np.pi / 4); rg = np.sin((pan + 1) * np.pi / 4)
        self.buf[o:o + l, 0] += x * lg; self.buf[o:o + l, 1] += x * rg
        if rev > 0: self.rev[o:o + l, 0] += x * lg * rev; self.rev[o:o + l, 1] += x * rg * rev
    def render(self, rev_time=1.8, duck=None):
        rng = np.random.default_rng(99); ln = int(rev_time * SR); tt = np.arange(ln) / SR
        out = self.buf.copy()
        for c in range(2):
            ir = noise(ln, rng) * np.exp(-tt / (rev_time / 5)); ir = lp(ir, 5000); ir /= np.sqrt(np.sum(ir ** 2))
            out[:, c] += signal.fftconvolve(self.rev[:, c], ir)[:self.n] * 0.5
        out = hp(out, 30)
        out = np.tanh(out / (np.max(np.abs(out)) + 1e-9) * 1.15) / np.tanh(1.15)
        out = lp(out, 11000)
        return fade(norm(out, 0.78), 0.01, 2.5)

def env_adsr(n, a, d, s, r, gate):
    e = np.zeros(n); ia, idd, ig = int(a * SR), int(d * SR), min(int(gate * SR), n); ir = int(r * SR)
    t = np.arange(n)
    e = np.where(t < ia, t / max(ia, 1), np.where(t < ia + idd, 1 - (1 - s) * (t - ia) / max(idd, 1), s))
    rel = t >= ig
    if ig < n: e[rel] = e[ig - 1 if ig > 0 else 0] * np.exp(-(t[rel] - ig) / max(ir, 1) * 4)
    return e
def inst(name, f, dur, vel=1.0, rng=RNG):
    tail = {"pad": 1.5, "pluck": 0.4, "bass": 0.15, "sub": 0.2, "lead": 0.3, "keys": 1.2, "marimba": 0.6, "guitar": 0.3, "brass": 0.3, "bell": 1.5}[name]
    n = int((dur + tail) * SR); t = np.arange(n) / SR
    if name == "pad":
        x = sum(saw(f * (1 + d), t) for d in (-0.006, 0, 0.007)) / 3
        x = lp(x, 1800) * env_adsr(n, 0.4, 0.5, 0.8, 1.2, dur)
    elif name == "pluck":
        x = saw(f, t) * 0.7 + sq(f * 1.003, t) * 0.3
        x = lp(x, 1200 + 3000 * vel) * np.exp(-t / 0.18)
    elif name == "bass":
        x = saw(f, t) * 0.6 + np.sin(2 * np.pi * f * t) * 0.6
        x = lp(x, 700) * env_adsr(n, 0.005, 0.1, 0.7, 0.08, dur)
    elif name == "sub":
        ff = f * (1 + 0.5 * np.exp(-t / 0.03)); x = np.tanh(2.2 * np.sin(2 * np.pi * np.cumsum(ff) / SR)) * env_adsr(n, 0.003, 0.3, 0.8, 0.15, dur)
    elif name == "lead":
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.3, 0, 1)
        x = sq(f * vib, t, 0.3) * 0.5 + saw(f * vib, t) * 0.5
        x = lp(x, 3000) * env_adsr(n, 0.01, 0.2, 0.7, 0.2, dur)
    elif name == "keys":
        x = sum(np.sin(2 * np.pi * f * k * (1 + 0.0004 * k * k) * t) * np.exp(-t * (1.5 + k * 0.9)) / k for k in range(1, 7))
        x *= env_adsr(n, 0.003, 0.1, 1.0, 0.3, dur)
    elif name == "marimba":
        x = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.35) + 0.3 * np.sin(2 * np.pi * f * 3.9 * t) * np.exp(-t / 0.06)
    elif name == "guitar":
        x = sum(saw(f * m * (1 + 0.002 * i), t) for i, m in enumerate((1, 1.5, 2)))
        x = lp(np.tanh(lp(x, 2500) * 3) * 0.5, 2800) * env_adsr(n, 0.005, 0.2, 0.8, 0.1, dur)
    elif name == "brass":
        x = saw(f, t); cut = 600 + 2500 * np.clip(t / 0.08, 0, 1) * np.exp(-t / 0.6)
        x = lp(x, 2400) * env_adsr(n, 0.04, 0.2, 0.7, 0.2, dur)
    else:  # bell
        x = bell(f, n / SR, 0.6)
    return x * vel
def drum(name, rng=RNG):
    if name == "kick":
        t = T(0.45); f = 45 + 110 * np.exp(-t / 0.035); return np.tanh(2 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.18))
    if name == "kick808":
        t = T(0.9); f = 42 + 80 * np.exp(-t / 0.03); return np.tanh(1.8 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.45))
    if name == "snare":
        t = T(0.3); return bp(noise(len(t), rng), 900, 8000) * np.exp(-t / 0.07) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05)
    if name == "clap":
        t = T(0.3); e = sum(np.exp(-np.maximum(t - d, 0) / 0.01) * (t >= d) for d in (0, 0.01, 0.022)) + 0.6 * np.exp(-t / 0.08)
        return bp(noise(len(t), rng), 900, 5000) * e * 0.7
    if name == "hat":
        t = T(0.08); return hp(noise(len(t), rng), 7000) * np.exp(-t / 0.015) * 0.6
    if name == "ohat":
        t = T(0.35); return hp(noise(len(t), rng), 6500) * np.exp(-t / 0.12) * 0.5
    if name == "rim":
        t = T(0.1); return (damped(1700, 0.01, 0.1) + 0.4 * hp(noise(len(t), rng), 3000) * np.exp(-t / 0.005)) * 0.6
    if name == "shaker":
        t = T(0.1); return hp(noise(len(t), rng), 5000) * np.sin(np.pi * t / 0.1) ** 2 * 0.35
    if name == "crash":
        t = T(2.0); return hp(noise(len(t), rng), 4000) * np.exp(-t / 0.7) * 0.4
    if name == "tom":
        t = T(0.4); f = 110 + 60 * np.exp(-t / 0.05); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.15)
    return np.zeros(10)

STYLES = {
    "synthwave": dict(bpm=(96, 112), scale="minor", prog=[[0, 5, 3, 4], [0, 3, 5, 4], [5, 3, 0, 4]], key=(45, 52),
                      drums={"kick": "x...x...x...x...", "snare": "....x.......x...", "hat": "..x...x...x...x.", "ohat": "......x.......x."},
                      kick="kick", lead="lead", chords="pad", bassline="octave8", arp=True, rev=0.35, duck=True),
    "hiphop": dict(bpm=(84, 94), scale="minor", prog=[[0, 5, 2, 4], [0, 3, 0, 4], [0, 6, 5, 4]], key=(41, 48),
                   drums={"kick808": "x.....x...x.....", "snare": "....x.......x...", "hat": "x.x.x.x.x.xxx.x.", "clap": "....x.......x..."},
                   kick="kick808", lead="keys", chords="keys", bassline="sub", arp=False, rev=0.2, duck=False),
    "latin": dict(bpm=(92, 100), scale="minor", prog=[[0, 5, 2, 6], [0, 3, 4, 4], [5, 6, 0, 0]], key=(48, 55),
                  drums={"kick": "x...x...x...x...", "rim": "...x..x....x..x.", "shaker": "x.xxx.xxx.xxx.xx", "snare": "...x..x....x..x."},
                  kick="kick", lead="marimba", chords="pluck", bassline="tumbao", arp=True, rev=0.25, duck=False),
    "lofi": dict(bpm=(70, 82), scale="dorian", prog=[[1, 4, 0, 5], [0, 3, 1, 4], [3, 2, 1, 4]], key=(50, 57),
                 drums={"kick": "x......x..x.....", "snare": "....x.......x...", "hat": "x.x.x.x.x.x.x.x.", "shaker": "..x...x...x...x."},
                 kick="kick", lead="bell", chords="keys", bassline="roots", arp=False, rev=0.45, duck=False, crackle=True),
    "rock": dict(bpm=(118, 132), scale="minpent", prog=[[0, 3, 4, 3], [0, 4, 3, 0], [0, 2, 3, 4]], key=(40, 45),
                 drums={"kick": "x.x...x.x.x.....", "snare": "....x.......x...", "hat": "x.x.x.x.x.x.x.x.", "crash": "x..............."},
                 kick="kick", lead="lead", chords="guitar", bassline="roots8", arp=False, rev=0.2, duck=False),
}

def make_track(style, seed, bars=32):
    S = STYLES[style]; rng = np.random.default_rng(seed)
    bpm = rng.integers(*S["bpm"]); beat = 60.0 / bpm; step = beat / 4; bar = beat * 4
    key = int(rng.integers(*S["key"])); scale = SCALES[S["scale"]]
    prog = S["prog"][rng.integers(len(S["prog"]))]
    dur = bars * bar + 3.0; mx = Mix(dur)
    def deg(d, octv=0):
        o, i = divmod(d, len(scale)); return key + scale[i] + 12 * (o + octv)
    drum_cache = {k: drum(k, np.random.default_rng(seed + hash(k) % 100)) for k in list(S["drums"].keys()) + ["crash", "tom"]}
    kick_times = []
    section = lambda b: "intro" if b < 4 else ("outro" if b >= bars - 4 else ("B" if (b // 8) % 2 == 1 else "A"))
    melody_pattern = [rng.random() < 0.55 for _ in range(16)]; melody_pattern[0] = True
    mel_notes = [int(rng.integers(0, len(scale) + 3)) for _ in range(16)]
    for b in range(bars):
        sec = section(b); root = prog[b % len(prog)]; t0 = b * bar
        # chords
        chord = [deg(root, 0), deg(root + 2, 0), deg(root + 4, 0)]
        if S["chords"] in ("pad",):
            for m in chord: mx.add(t0, inst("pad", mtof(m), bar * 0.98, 0.35, rng), pan=rng.uniform(-0.5, 0.5), rev=S["rev"])
        elif S["chords"] == "keys":
            hits = [0, 2.5] if style == "hiphop" else [0, 1.5, 3]
            for h in hits:
                for m in chord + [deg(root + 6, 0)]:
                    mx.add(t0 + h * beat, inst("keys", mtof(m), beat * 1.4, 0.3, rng), pan=0.1, rev=S["rev"])
        elif S["chords"] == "pluck":
            for s in (0, 3, 6, 10, 12, 14):
                for m in chord: mx.add(t0 + s * step, inst("pluck", mtof(m + 12), step * 1.5, 0.25, rng), pan=-0.2, rev=S["rev"])
        elif S["chords"] == "guitar" and sec != "intro":
            for s in range(0, 16, 2):
                mx.add(t0 + s * step, inst("guitar", mtof(deg(root, 0)), step * 1.8, 0.35, rng), pan=-0.4 if s % 4 else 0.4)
        # arpeggio
        if S["arp"] and sec in ("A", "B"):
            for s in range(16):
                m = chord[s % 3] + 12 * (1 + (s // 3) % 2)
                mx.add(t0 + s * step, inst("pluck", mtof(m), step * 0.9, 0.18, rng), pan=0.5 * np.sin(s), rev=S["rev"] * 0.8)
        # bass
        bl = S["bassline"]; bn = deg(root, -1)
        if bl == "octave8":
            for s in range(0, 16, 2): mx.add(t0 + s * step, inst("bass", mtof(bn + (12 if s % 4 else 0)), step * 1.6, 0.6, rng))
        elif bl == "sub":
            for s in (0, 6, 10): mx.add(t0 + s * step, inst("sub", mtof(bn - 12 + 12), step * 3.5, 0.7, rng))
        elif bl == "tumbao":
            for s, o in ((0, 0), (3, 7), (6, 12), (10, 7), (12, 0)): mx.add(t0 + s * step, inst("bass", mtof(bn + o), step * 1.5, 0.55, rng))
        elif bl == "roots":
            for s in (0, 8): mx.add(t0 + s * step, inst("bass", mtof(bn), step * 6, 0.5, rng))
        elif bl == "roots8":
            for s in range(0, 16, 2): mx.add(t0 + s * step, inst("bass", mtof(bn), step * 1.8, 0.55, rng))
        # melody
        if sec == "A" or (sec == "B" and b % 2 == 0):
            for s in range(16):
                if melody_pattern[s] and (rng.random() < 0.85):
                    d = root + mel_notes[(s + b * 3) % 16] if sec == "B" else mel_notes[s]
                    ln = step * (2 if s % 4 == 0 else 1.2)
                    mx.add(t0 + s * step, inst(S["lead"], mtof(deg(d, 1)), ln, 0.22 if S["lead"] != "bell" else 0.12, rng),
                           pan=0.15, rev=S["rev"] * 1.2)
        # drums
        if sec != "intro" or b >= 2:
            for k, pat in S["drums"].items():
                if sec == "intro" and k not in ("hat", "shaker", "rim"): continue
                if sec == "outro" and b >= bars - 2 and k != "hat": continue
                for s, c in enumerate(pat):
                    if c == "x":
                        if k == "crash" and b % 8 != 4: continue
                        g = {"hat": 0.2, "ohat": 0.18, "shaker": 0.25, "rim": 0.4, "crash": 0.3}.get(k, 0.8)
                        g *= 0.8 + 0.2 * rng.random()
                        mx.add(t0 + s * step, drum_cache[k], pan={"hat": 0.3, "ohat": 0.3, "shaker": -0.3, "rim": -0.2}.get(k, 0.0), gain=g,
                               rev=0.08 if k in ("snare", "clap") else 0.0)
                        if k.startswith("kick"): kick_times.append(t0 + s * step)
            if b % 8 == 7:
                for s in (12, 13, 14, 15): mx.add(t0 + s * step, drum_cache["tom"], gain=0.5, pan=(s - 13.5) / 3)
    if S.get("duck"):
        env = np.ones(mx.n)
        for kt in kick_times:
            o = int(kt * SR); l = min(int(beat * SR * 0.9), mx.n - o)
            if l > 0: env[o:o + l] = np.minimum(env[o:o + l], 0.45 + 0.55 * (np.arange(l) / l) ** 0.6)
        # duck everything except drums (approximate: duck all, kicks are short)
        mx.buf *= env[:, None] * 0.85 + 0.15
    out = mx.render(rev_time=2.2 if style in ("synthwave", "lofi") else 1.4)
    if S.get("crackle"):
        cr = np.zeros(mx.n); idx = rng.integers(0, mx.n - 50, 900)
        for i in idx: cr[i:i + 30] += hp(noise(30, rng), 2000) * rng.random() * 0.15
        out += (lp(noise(mx.n, rng), 3000) * 0.01 + cr)[:, None]
        out = lp(out, 7000)
    return out

def gen_music():
    tracks = [("neon", "synthwave", 3), ("beat", "hiphop", 3), ("latino", "latin", 2), ("chill", "lofi", 3), ("rock", "rock", 2)]
    for st, style, cnt in tracks:
        for i in range(cnt):
            name = f"radio_{st}_{i}"
            if ONLY and name not in ONLY and "music" not in ONLY: continue
            x = make_track(style, seed=hash((st, i)) % 100000 + i * 17, bars=32 + 8 * (i % 2))
            write(os.path.join(MUS, name + ".ogg"), x, q=2)
            print("  ", name, round(len(x) / SR, 1), "s", flush=True)
    if not ONLY or "music" in ONLY or "menu_theme" in ONLY:
        x = make_track("synthwave", seed=777, bars=40)
        write(os.path.join(MUS, "menu_theme.ogg"), x, q=2)

if __name__ == "__main__":
    for fn in (gen_engines, gen_vehicle_misc, gen_combat, gen_rail_and_explosives, gen_foley, gen_ui, gen_ambience, gen_music):
        print(fn.__name__, flush=True); fn()
    print("done")
