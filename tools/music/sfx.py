"""Divine Guard efekt sesleri: hepsi bu betikle sentezlenir (örnek/sample yok, telif yok).

Kullanım:  python3 tools/music/sfx.py [ses ...]
Çıktı:     audio/sfx/<ses>.wav  (32 kHz mono, 16 bit; kısa sesler web'de sıkıştırmasız daha hızlı)
Gereken:   numpy, scipy.
"""
from __future__ import annotations

import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "audio", "sfx")
rng = np.random.default_rng(5)


def T(sec: float) -> np.ndarray:
    return np.arange(int(sec * SR)) / SR


def noise(sec: float) -> np.ndarray:
    return rng.standard_normal(int(sec * SR))


def _sos(kind, f, order=2):
    if isinstance(f, (list, tuple)):
        f = [min(max(x, 20), SR * 0.45) for x in f]
    else:
        f = min(max(f, 20), SR * 0.45)
    return butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, o=2):
    return sosfilt(_sos("low", f, o), x)


def hp(x, f, o=2):
    return sosfilt(_sos("high", f, o), x)


def bp(x, lo, hi, o=2):
    return sosfilt(_sos("band", [lo, hi], o), x)


def sweep_bp(x: np.ndarray, f0: float, f1: float, q: float = 0.5, blocks: int = 48) -> np.ndarray:
    """Merkez frekansı f0'dan f1'e kayan bant geçiren (savrulma 'vuuş' sesi). Bloklarla, çapraz geçişli."""
    n = len(x)
    out = np.zeros(n)
    edges = np.linspace(0, n, blocks + 1).astype(int)
    win = np.zeros(n)
    for b in range(blocks):
        a, e = edges[b], edges[b + 1]
        pad = (e - a) // 2
        s, t = max(a - pad, 0), min(e + pad, n)
        fc = f0 * (f1 / f0) ** ((a + e) / 2 / n)
        seg = bp(x[s:t], fc * (1 - q / 2), fc * (1 + q / 2))
        w = np.hanning(t - s)
        out[s:t] += seg * w
        win[s:t] += w
    return out / np.maximum(win, 1e-6)


def env_exp(sec: float, decay: float, attack: float = 0.002) -> np.ndarray:
    t = T(sec)
    return np.minimum(t / max(attack, 1e-6), 1.0) * np.exp(-t * decay)


def env_swell(sec: float, peak: float = 0.45) -> np.ndarray:
    """Önce artan sonra azalan (savrulma) zarf."""
    t = T(sec) / sec
    return np.where(t < peak, (t / peak) ** 1.6, ((1 - t) / (1 - peak)) ** 2.2)


def tone_sweep(sec: float, f0: float, f1: float, curve: float = 30.0) -> np.ndarray:
    t = T(sec)
    f = f1 + (f0 - f1) * np.exp(-t * curve)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def mix(*parts) -> np.ndarray:
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x: np.ndarray, sec: float) -> np.ndarray:
    return np.concatenate([np.zeros(int(sec * SR)), x])


def norm(x: np.ndarray, peak: float = 0.9) -> np.ndarray:
    x = x - np.mean(x)
    fade = min(len(x), int(0.006 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def partials(sec, f, ratios, decays, amps):
    t = T(sec)
    y = np.zeros(len(t))
    for r, d, a in zip(ratios, decays, amps):
        y += a * np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6.28)) * np.exp(-t * d)
    return y * np.minimum(t / 0.001, 1)


# ================================================================ sesler

def swing() -> np.ndarray:
    """Kılıç / silah savurma: hızlı yükselip düşen hava sesi."""
    d = 0.2
    w = sweep_bp(noise(d), 700, 2600, q=0.7) * env_swell(d, 0.55)
    return norm(w, 0.7)


def swing_heavy() -> np.ndarray:
    d = 0.34
    w = sweep_bp(noise(d), 260, 1300, q=0.9) * env_swell(d, 0.6)
    body = lp(noise(d), 300) * env_swell(d, 0.6) * 0.6
    return norm(w + body, 0.8)


def hit() -> np.ndarray:
    """Etli vuruş: tok darbe + kısa kırılma."""
    d = 0.22
    thump = tone_sweep(d, 180, 55, 25) * env_exp(d, 22)
    crunch = bp(noise(d), 500, 2600) * env_exp(d, 45) * 0.8
    click = hp(noise(0.01), 3000) * 0.4
    return norm(mix(thump, crunch, click), 0.85)


def hit_crit() -> np.ndarray:
    """Kritik: daha ağır darbe + parlak metal çınlaması."""
    d = 0.5
    base = hit() * 1.0
    ring = partials(d, 1250, [1, 1.47, 2.09, 2.76], [9, 12, 16, 20], [0.5, 0.35, 0.25, 0.18])
    return norm(mix(base, ring * 0.45), 0.9)


def hit_bone() -> np.ndarray:
    """Kemik/iskelet: kuru takırtılar."""
    parts = []
    for k in range(4):
        c = bp(noise(0.05), 1200 + 500 * k, 3600 + 600 * k) * env_exp(0.05, 90)
        parts.append(at(c, 0.012 * k + rng.uniform(0, 0.006)))
    thump = tone_sweep(0.15, 220, 90, 30) * env_exp(0.15, 30) * 0.7
    return norm(mix(thump, *parts), 0.8)


def hit_spirit() -> np.ndarray:
    """Ruh: vuruş + soğuk, havalı çınlama."""
    d = 0.45
    air = sweep_bp(noise(d), 3200, 900, q=0.5) * env_exp(d, 7) * 0.6
    tone = partials(d, 880, [1, 1.5, 2.01], [8, 10, 14], [0.4, 0.25, 0.15])
    return norm(mix(hit() * 0.6, air, tone * 0.5), 0.75)


def shield() -> np.ndarray:
    """Kalkana çarpma: metal çanlaması."""
    d = 0.6
    ring = partials(d, 620, [1, 1.58, 2.24, 2.92, 3.71], [7, 9, 12, 15, 19], [0.6, 0.45, 0.35, 0.25, 0.2])
    clank = bp(noise(0.04), 1500, 6000) * env_exp(0.04, 70)
    return norm(mix(ring, clank), 0.75)


def enemy_die() -> np.ndarray:
    """Ölüm: yere yığılma + dağılan kemik takırtıları."""
    d = 0.7
    thud = tone_sweep(0.4, 120, 45, 15) * env_exp(0.4, 9)
    dust = lp(noise(d), 900) * env_exp(d, 6) * 0.35
    rattles = []
    for k in range(9):
        c = bp(noise(0.04), rng.uniform(1300, 2400), rng.uniform(3200, 5000)) * env_exp(0.04, 100)
        rattles.append(at(c * rng.uniform(0.3, 0.7), 0.05 + k * 0.035 + rng.uniform(0, 0.02)))
    return norm(mix(thud, dust, *rattles), 0.8)


def spirit_die() -> np.ndarray:
    """Ruh dağılır: alçalan iniltili ton + rüzgâr."""
    d = 1.0
    t = T(d)
    f = 660 * np.exp(-t * 1.4) + 180
    vib = 1 + 0.02 * np.sin(2 * np.pi * 7 * t)
    tone = np.sin(2 * np.pi * np.cumsum(f * vib) / SR) * env_exp(d, 3.5, 0.03)
    air = sweep_bp(noise(d), 2400, 500, q=0.6) * env_exp(d, 3, 0.05)
    return norm(mix(tone * 0.5, air), 0.65)


def hurt() -> np.ndarray:
    """Oyuncu yara alır: boğuk darbe + kısa 'ıh' (formant)."""
    d = 0.3
    t = T(d)
    f = 210 * np.exp(-t * 3) + 90
    saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
    voice = (bp(saw, 450, 900) * 1.2 + bp(saw, 1000, 1400) * 0.5) * env_exp(d, 12, 0.01)
    thump = tone_sweep(0.2, 150, 60, 25) * env_exp(0.2, 20)
    return norm(mix(thump, voice * 0.8), 0.85)


def player_death() -> np.ndarray:
    d = 1.4
    thump = tone_sweep(0.5, 110, 40, 10) * env_exp(0.5, 6)
    t = T(d)
    drone = (np.sin(2 * np.pi * np.cumsum(220 * np.exp(-t * 0.9) + 50) / SR)) * env_exp(d, 2.2, 0.05)
    air = lp(noise(d), 600) * env_exp(d, 3, 0.1) * 0.3
    return norm(mix(thump, drone * 0.6, air), 0.8)


def dash() -> np.ndarray:
    d = 0.26
    w = sweep_bp(noise(d), 2600, 500, q=0.8) * env_swell(d, 0.25)
    return norm(w, 0.6)


def jump() -> np.ndarray:
    d = 0.12
    w = sweep_bp(noise(d), 500, 1600, q=0.8) * env_swell(d, 0.4)
    return norm(w, 0.4)


def land() -> np.ndarray:
    d = 0.18
    thud = tone_sweep(d, 140, 60, 30) * env_exp(d, 25)
    grit = lp(noise(d), 1500) * env_exp(d, 40) * 0.5
    return norm(mix(thud, grit), 0.6)


def bow() -> np.ndarray:
    """Yay: kiriş tıngırtısı + okun havada vızıltısı."""
    d = 0.4
    t = T(d)
    f = 150
    string = np.zeros(len(t))
    for k in range(1, 9):
        string += (1 / k) * np.sin(2 * np.pi * f * k * t) * np.exp(-t * (14 + 6 * k))
    slap = bp(noise(0.03), 600, 3000) * env_exp(0.03, 80)
    whiz = sweep_bp(noise(0.22), 3000, 1500, q=0.4) * env_swell(0.22, 0.2) * 0.5
    return norm(mix(string, slap, at(whiz, 0.02)), 0.75)


def cast() -> np.ndarray:
    """Büyü / ışık küresi fırlatma: yükselen parıltı."""
    d = 0.42
    t = T(d)
    f = 300 + 900 * (1 - np.exp(-t * 9))
    mod = np.sin(2 * np.pi * f * 2.01 * t) * 2.5
    fm = np.sin(2 * np.pi * np.cumsum(f) / SR + mod) * env_exp(d, 7, 0.02)
    sparkle = hp(noise(d), 4500) * env_exp(d, 9, 0.01) * 0.4
    whoosh = sweep_bp(noise(d), 600, 2800, q=0.6) * env_swell(d, 0.3) * 0.6
    return norm(mix(fm * 0.45, sparkle, whoosh), 0.7)


def blast() -> np.ndarray:
    """Patlama (ateş topu, alan büyüsü)."""
    d = 0.9
    boom = tone_sweep(d, 140, 38, 8) * env_exp(d, 4.5)
    rumble = lp(noise(d), 500) * env_exp(d, 4) * 0.9
    crack = bp(noise(0.08), 800, 6000) * env_exp(0.08, 40) * 0.8
    return norm(mix(boom, rumble, crack), 0.9)


def zap() -> np.ndarray:
    """Şimşek / zincir yıldırım: çıtırtılı elektrik."""
    d = 0.3
    t = T(d)
    gate = (rng.random(len(t)) < 0.08).astype(float)
    gate = lp(gate, 2500) * 6
    buzz = np.sign(np.sin(2 * np.pi * 120 * t)) * 0.3
    crackle = hp(noise(d), 2000) * np.clip(gate, 0, 1)
    return norm((crackle + buzz * np.clip(gate, 0, 1)) * env_exp(d, 9, 0.003), 0.6)


def holy() -> np.ndarray:
    """Yetenek / kutsal ışık: parlak akor çınlaması."""
    d = 1.1
    out = np.zeros(int(d * SR))
    for k, m in enumerate([72, 76, 79, 84]):
        f = 440 * 2 ** ((m - 69) / 12)
        p = partials(d, f, [1, 2, 3.01], [3.2, 5, 7], [0.5, 0.15, 0.06])
        out += np.concatenate([np.zeros(int(0.03 * k * SR)), p])[: len(out)]
    shimmer = hp(noise(d), 6000) * env_exp(d, 4, 0.05) * 0.15
    swell = sweep_bp(noise(d), 1500, 5000, q=0.5) * env_swell(d, 0.15) * 0.3
    return norm(out + shimmer + swell, 0.6)


def potion() -> np.ndarray:
    """İksir: yudum kabarcıkları + iyileşme çınlaması."""
    parts = []
    for k in range(6):
        d = 0.06
        t = T(d)
        f0 = rng.uniform(350, 600) * (1 + k * 0.12)
        b = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 2.5 * t / d)) / SR) * np.sin(np.pi * t / d)
        parts.append(at(b * 0.6, k * 0.055))
    heal = partials(0.6, 1046, [1, 1.5, 2], [5, 7, 9], [0.3, 0.2, 0.1])
    return norm(mix(*parts, at(heal, 0.3)), 0.6)


def level_up() -> np.ndarray:
    d = 1.4
    out = np.zeros(int(d * SR))
    for k, m in enumerate([67, 71, 74, 79, 83]):
        f = 440 * 2 ** ((m - 69) / 12)
        p = partials(1.0, f, [1, 2, 3], [3, 5, 8], [0.5, 0.18, 0.07])
        s = int(0.09 * k * SR)
        out[s:s + len(p)] += p[: len(out) - s]
    swell = sweep_bp(noise(d), 800, 5000, q=0.5) * env_swell(d, 0.3) * 0.25
    return norm(out + swell, 0.6)


def pickup() -> np.ndarray:
    """Kül özü toplama: iki kısa yüksek tını."""
    a = partials(0.18, 1568, [1, 2.4, 3.9], [18, 26, 34], [0.6, 0.25, 0.12])
    b = partials(0.25, 2093, [1, 2.4, 3.9], [14, 22, 30], [0.6, 0.25, 0.12])
    return norm(mix(a, at(b, 0.06)), 0.45)


def enemy_swing() -> np.ndarray:
    d = 0.28
    w = sweep_bp(noise(d), 400, 1500, q=0.8) * env_swell(d, 0.6)
    return norm(w, 0.6)


def enemy_bow() -> np.ndarray:
    t = T(0.3)
    string = np.zeros(len(t))
    for k in range(1, 7):
        string += (1 / k) * np.sin(2 * np.pi * 110 * k * t) * np.exp(-t * (16 + 7 * k))
    slap = bp(noise(0.03), 500, 2500) * env_exp(0.03, 80)
    return norm(mix(string, slap), 0.6)


def enemy_orb() -> np.ndarray:
    """Solgun rahip küresi: alçak, uğursuz vızıltı."""
    d = 0.5
    t = T(d)
    f = 220 - 60 * t / d
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR + 3 * np.sin(2 * np.pi * 37 * t)) * env_exp(d, 5, 0.04)
    air = bp(noise(d), 300, 1200) * env_swell(d, 0.3) * 0.4
    return norm(mix(tone * 0.6, air), 0.6)


def slam() -> np.ndarray:
    """İri düşman / boss yere vurur."""
    d = 1.0
    boom = tone_sweep(d, 90, 30, 6) * env_exp(d, 4)
    rocks = []
    for k in range(10):
        c = bp(noise(0.05), rng.uniform(300, 900), rng.uniform(1500, 3000)) * env_exp(0.05, 60)
        rocks.append(at(c * rng.uniform(0.2, 0.5), 0.04 + rng.uniform(0, 0.35)))
    rumble = lp(noise(d), 250) * env_exp(d, 3) * 0.9
    return norm(mix(boom, rumble, *rocks), 0.95)


SOUNDS = {f.__name__: f for f in [
    swing, swing_heavy, hit, hit_crit, hit_bone, hit_spirit, shield, enemy_die, spirit_die,
    hurt, player_death, dash, jump, land, bow, cast, blast, zap, holy, potion, level_up, pickup,
    enemy_swing, enemy_bow, enemy_orb, slam,
]}


def write_wav(name: str, x: np.ndarray) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".wav")
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return path


def main(argv):
    total = 0
    for name in argv or list(SOUNDS):
        x = SOUNDS[name]()
        p = write_wav(name, x)
        total += os.path.getsize(p)
        print(f"{name}: {len(x) / SR:.2f} sn")
    print(f"toplam {total / 1024:.0f} KB")


if __name__ == "__main__":
    main(sys.argv[1:])
