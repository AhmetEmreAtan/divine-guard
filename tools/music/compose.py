"""Divine Guard müzikleri: tamamen bu betikle sentezlenir (örnek/sample yok, telif yok).

Kullanım:  python3 tools/music/compose.py  [parça ...]
Çıktı:     audio/music/<parça>.ogg  (ffmpeg + libvorbis gerekir)

Her parça kusursuz döngü olacak şekilde üretilir: yankı ve nota kuyrukları baştaki
örneklere sarılır, böylece Godot'da loop=true ile dikiş duyulmaz.
Gereken: numpy, scipy.
"""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "audio", "music")
NOTE_INDEX = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name: str) -> int:
    """'D4', 'Bb3', 'F#5' -> MIDI numarası."""
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in "#b":
        acc += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NOTE_INDEX[letter] + acc


def hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def chord(names: str) -> list[int]:
    return [midi(n) for n in names.split()]


# ------------------------------------------------------------------ filtreler

def lowpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    sos = butter(order, min(cutoff, SR * 0.45), "low", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)


def highpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    sos = butter(order, cutoff, "high", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    sos = butter(order, [lo, hi], "band", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)


def env_adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    """Uzunluğu n olan zarf; r (sn) sona eklenmiş bırakma olarak n'nin içinde."""
    t = np.arange(n) / SR
    total = n / SR
    e = np.ones(n) * s
    if a > 0:
        e = np.where(t < a, t / a, e)
    dm = (t >= a) & (t < a + d)
    e = np.where(dm, 1.0 - (1.0 - s) * (t - a) / max(d, 1e-6), e)
    rel_start = max(total - r, 0.0)
    rm = t >= rel_start
    e = np.where(rm, e * np.clip(1.0 - (t - rel_start) / max(r, 1e-6), 0, 1), e)
    return e


# ------------------------------------------------------------------ çalgılar
# Her çalgı (frekans, süre_sn, şiddet, rng) alır ve mono numpy dizisi döndürür.

def inst_pluck(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Lavta / arp benzeri telli: tını yukarı harmoniklerde hızla söner."""
    n = int((dur + 1.6) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, 12):
        if f * k > 9000:
            break
        amp = (1.0 / k) * (0.6 if k % 2 == 0 else 1.0)
        dec = 1.2 + 0.9 * k
        detune = 1 + rng.uniform(-0.0008, 0.0008)
        y += amp * np.sin(2 * np.pi * f * k * detune * t + rng.uniform(0, 6.28)) * np.exp(-dec * t)
    y *= np.minimum(t / 0.003, 1.0)
    # tutulan sürenin sonunda yumuşak susturma
    cut = int(dur * SR) + int(0.9 * SR)
    fade = np.ones(n)
    fade[cut:] = np.exp(-np.arange(n - cut) / (0.12 * SR)) if cut < n else 1
    return y * fade * vel * 0.35


def inst_pad(f: float, dur: float, vel: float, rng, bright: float = 1.0, attack: float = 1.2) -> np.ndarray:
    """Yumuşak yaylı/koro yastığı: hafif ayrık üç ses, yavaş giriş."""
    n = int((dur + 1.5) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det in (-0.004, 0.0, 0.0045):
        ph = rng.uniform(0, 6.28)
        for k in range(1, 9):
            if f * k > 6000:
                break
            amp = (1.0 / k ** (1.6 / bright))
            vib = 0.0015 * np.sin(2 * np.pi * (4.7 + det * 100) * t + ph)
            y += amp * np.sin(2 * np.pi * f * k * (1 + det + vib) * t + ph * k)
    y /= 3
    e = env_adsr(n, attack, 0.5, 0.85, 1.5)
    return y * e * vel * 0.12


def inst_choir(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """'Aa' koro: testere dalgası + iki formant bandı."""
    n = int((dur + 1.4) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det in (-0.005, 0.0, 0.006):
        vib = 0.004 * np.sin(2 * np.pi * 5.2 * t + rng.uniform(0, 6.28))
        phase = np.cumsum(f * (1 + det + vib)) / SR
        y += 2 * (phase % 1.0) - 1
    y /= 3
    fm = bandpass(y, 550, 1000) * 1.4 + bandpass(y, 1050, 1400) * 0.8 + lowpass(y, 400) * 0.6
    e = env_adsr(n, 0.5, 0.3, 0.9, 1.3)
    return fm * e * vel * 0.25


def inst_flute(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Ney/flüt: sinüs + az harmonik, gecikmeli vibrato, nefes sesi."""
    n = int((dur + 0.5) * SR)
    t = np.arange(n) / SR
    vib_amt = 0.006 * np.clip((t - 0.25) / 0.4, 0, 1)
    vib = vib_amt * np.sin(2 * np.pi * 5.3 * t)
    phase = 2 * np.pi * np.cumsum(f * (1 + vib)) / SR
    y = np.sin(phase) + 0.22 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase)
    breath = bandpass(rng.standard_normal(n), f * 0.9, min(f * 3.5, 15000)) * 0.05
    e = env_adsr(n, 0.06, 0.2, 0.8, 0.35)
    return (y + breath) * e * vel * 0.22


def inst_fiddle(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Kemençe/keman: yay sürtmesi (testere, alçak geçiren), vibrato."""
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    vib = 0.005 * np.clip((t - 0.15) / 0.3, 0, 1) * np.sin(2 * np.pi * 5.8 * t)
    phase = np.cumsum(f * (1 + vib)) / SR
    saw = 2 * (phase % 1.0) - 1
    y = lowpass(saw, 2600, 2) + 0.4 * bandpass(saw, 900, 1600)
    e = env_adsr(n, 0.05, 0.15, 0.85, 0.25)
    return y * e * vel * 0.16


def inst_strings_short(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Dövüş ostinatosu için kısa, sert yaylı."""
    n = int((dur + 0.25) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det in (-0.003, 0.003):
        phase = np.cumsum(np.full(n, f * (1 + det))) / SR
        y += 2 * (phase % 1.0) - 1
    y = lowpass(y, 1800 + 1500 * vel, 2)
    e = env_adsr(n, 0.008, 0.08, 0.6, 0.12)
    return y * e * vel * 0.12


def inst_brass(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Boru: parlaklığı zarfla açılan testere."""
    n = int((dur + 0.5) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det in (-0.0025, 0.0025):
        phase = np.cumsum(np.full(n, f * (1 + det))) / SR
        y += 2 * (phase % 1.0) - 1
    e = env_adsr(n, 0.04, 0.2, 0.75, 0.4)
    # zarfa bağlı parlaklık: iki filtre arası geçiş
    dark = lowpass(y, 700, 2)
    bright = lowpass(y, 2800, 2)
    out = dark + (bright - dark) * np.clip(e * 1.2, 0, 1)
    return out * e * vel * 0.13


def inst_bell(f: float, dur: float, vel: float, rng) -> np.ndarray:
    n = int((dur + 4.0) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, dec in ((1.0, 1.0, 0.9), (2.0, 0.5, 1.4), (2.76, 0.45, 1.8),
                            (4.07, 0.3, 2.6), (5.4, 0.2, 3.4), (0.5, 0.35, 0.7)):
        y += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-dec * t)
    y *= np.minimum(t / 0.002, 1.0)
    return y * vel * 0.16


def inst_bass(f: float, dur: float, vel: float, rng) -> np.ndarray:
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t)
    e = env_adsr(n, 0.02, 0.3, 0.75, 0.3)
    return y * e * vel * 0.3


def inst_drone(f: float, dur: float, vel: float, rng) -> np.ndarray:
    """Uzun dem sesi (beşli üstüyle), çok yavaş nefes alır. Parçanın tamamını kaplar:
    her kısmi ses döngü süresine tam sayıda devir sığacak şekilde yuvarlanır (dikişsiz)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp in ((1.0, 1.0), (1.5, 0.45), (2.0, 0.35), (3.0, 0.12)):
        for det in (-0.002, 0.002):
            fq = round(f * ratio * (1 + det) * dur) / dur
            y += amp * np.sin(2 * np.pi * fq * t + rng.uniform(0, 6.28))
    swell = 0.8 + 0.2 * np.sin(2 * np.pi * t / dur * 2)
    return y * swell * vel * 0.06


# ---------------------------------------------------------------- vurmalılar

def drum_taiko(vel: float, rng, pitch: float = 1.0) -> np.ndarray:
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    f = (55 + 90 * np.exp(-t * 30)) * pitch
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6)
    slap = lowpass(rng.standard_normal(n), 2500) * np.exp(-t * 40) * 0.5
    return (body + slap) * vel * 0.6


def drum_frame(vel: float, rng) -> np.ndarray:
    """Def / bendir: tok ama hafif."""
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    f = 95 + 60 * np.exp(-t * 40)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11)
    skin = bandpass(rng.standard_normal(n), 300, 2000) * np.exp(-t * 35) * 0.35
    return (body + skin) * vel * 0.35


def drum_tick(vel: float, rng) -> np.ndarray:
    """Def zili / tef çıngırağı."""
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    y = highpass(rng.standard_normal(n), 6000) * np.exp(-t * 28)
    return y * vel * 0.07


def drum_snare(vel: float, rng) -> np.ndarray:
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    noise = bandpass(rng.standard_normal(n), 900, 7000) * np.exp(-t * 18)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25)
    return (noise * 0.7 + tone * 0.5) * vel * 0.3


def drum_boom(vel: float, rng) -> np.ndarray:
    """Çok derin, uzak gümbürtü (zindan kalp atışı)."""
    n = int(2.5 * SR)
    t = np.arange(n) / SR
    f = 38 + 30 * np.exp(-t * 12)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 2.5)
    return lowpass(body, 200) * vel * 0.7


# ---------------------------------------------------------------- miks

class Track:
    def __init__(self, bpm: float, bars: int, beats_per_bar: int = 4, seed: int = 1):
        self.bpm = bpm
        self.spb = 60.0 / bpm
        self.length = bars * beats_per_bar * self.spb
        self.n = int(round(self.length * SR))
        self.tail = int(6.0 * SR)
        self.buses: dict[str, np.ndarray] = {}
        self.rng = np.random.default_rng(seed)
        self.bpb = beats_per_bar

    def bus(self, name: str) -> np.ndarray:
        if name not in self.buses:
            self.buses[name] = np.zeros((self.n + self.tail, 2))
        return self.buses[name]

    def place(self, bus: str, sig: np.ndarray, beat: float, pan: float = 0.0) -> None:
        start = int(round(beat * self.spb * SR))
        b = self.bus(bus)
        end = min(start + len(sig), len(b))
        if start >= end:
            return
        s = sig[: end - start]
        l = np.cos((pan + 1) * np.pi / 4)
        r = np.sin((pan + 1) * np.pi / 4)
        b[start:end, 0] += s * l * 1.414
        b[start:end, 1] += s * r * 1.414

    def note(self, bus, inst, m, beat, dur_beats, vel=0.8, pan=0.0, **kw):
        sig = inst(hz(m), dur_beats * self.spb, vel, self.rng, **kw)
        # insan eli: çok hafif zamanlama sapması
        jitter = self.rng.uniform(-0.008, 0.008) / self.spb
        self.place(bus, sig, max(beat + jitter, 0.0), pan)

    def seq(self, bus, inst, notes, pan=0.0, vel=0.8, offset=0.0, **kw):
        """notes: [(vuruş, süre, 'D4' | midi | [akor]), ...]"""
        for item in notes:
            beat, dur, pitch = item[:3]
            v = item[3] if len(item) > 3 else vel
            if pitch is None:
                continue
            pitches = pitch if isinstance(pitch, list) else [pitch]
            for p in pitches:
                m = midi(p) if isinstance(p, str) else p
                self.note(bus, inst, m, beat + offset, dur, v, pan, **kw)

    def hit(self, bus, drum, beat, vel=0.8, pan=0.0, **kw):
        self.place(bus, drum(vel, self.rng, **kw), beat, pan)

    def render(self, mix: dict[str, tuple[float, float]], reverb_sec=2.5, target_rms=0.12) -> np.ndarray:
        """mix: bus -> (kuru kazanç, yankı gönderimi). Döngüye sarılmış stereo döndürür."""
        dry = np.zeros((self.n + self.tail, 2))
        send = np.zeros((self.n + self.tail, 2))
        for name, b in self.buses.items():
            g, s = mix.get(name, (1.0, 0.2))
            dry += b * g
            send += b * g * s
        # döngü: kuyruğu başa sar
        loop_dry = dry[: self.n].copy()
        loop_dry[: self.tail] += dry[self.n:]
        loop_send = send[: self.n].copy()
        loop_send[: self.tail] += send[self.n:]
        # sentetik oda yankısı (dairesel evrişim => döngü dikişsiz)
        ir_n = int(reverb_sec * SR)
        t = np.arange(ir_n) / SR
        rng = np.random.default_rng(7)
        ir = rng.standard_normal((ir_n, 2)) * np.exp(-t * 6.9 / reverb_sec)[:, None]
        ir = lowpass(ir, 5000)
        ir[: int(0.012 * SR)] = 0  # ön gecikme
        ir /= np.sqrt(np.sum(ir ** 2, axis=0, keepdims=True)) * 2.2
        wet = np.zeros_like(loop_send)
        tiled = np.concatenate([loop_send[-ir_n:], loop_send], axis=0)
        for ch in range(2):
            w = fftconvolve(tiled[:, ch], ir[:, ch])[ir_n: ir_n + self.n]
            wet[:, ch] = w
        out = loop_dry + wet
        # alçak frekans temizliği; döngünün sonunu başa ekleyerek filtrenin ilk geçişini gizle
        pre = int(1.0 * SR)
        out = highpass(np.concatenate([out[-pre:], out], axis=0), 28, 2)[pre:]
        rms = np.sqrt(np.mean(out ** 2))
        out *= target_rms / max(rms, 1e-9)
        out = np.tanh(out * 1.1) / np.tanh(1.1)  # yumuşak sınırlayıcı
        peak = np.max(np.abs(out))
        if peak > 0.95:
            out *= 0.95 / peak
        return out


def write_ogg(name: str, data: np.ndarray, quality: float = 1.0) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, name + ".wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(OUT_DIR, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis",
                        "-q:a", str(quality), "-ar", "44100", out], check=True)
        if os.environ.get("KEEP_WAV"):
            import shutil
            shutil.copy(wav_path, os.path.join(OUT_DIR, name + ".wav"))
    return out


# ================================================================ PARÇALAR

def _repeat(pattern, times, every):
    out = []
    for i in range(times):
        for it in pattern:
            out.append((it[0] + i * every,) + tuple(it[1:]))
    return out


def track_menu() -> np.ndarray:
    """'Külün Altındaki Kor' — re minör, 72 BPM. Ağır yastık, arp arpejleri, çan ve ney ezgisi."""
    tr = Track(72, 16, seed=11)
    prog = ["D3 F3 A3", "Bb2 D3 F3", "F2 A2 C3", "C3 E3 G3",
            "D3 F3 A3", "G2 Bb2 D3", "Bb2 D3 F3", "A2 C#3 E3"]
    bass = ["D2", "Bb1", "F2", "C2", "D2", "G1", "Bb1", "A1"]
    for rep in range(2):
        for i, c in enumerate(prog):
            bar = (rep * 8 + i) * 4
            tr.seq("pad", inst_pad, [(bar, 4, [m + 12 for m in chord(c)])], vel=0.75)
            tr.seq("bass", inst_bass, [(bar, 3.6, bass[i])], vel=0.55)
            # arpej: akor + oktav, sekizlik
            notes = chord(c) + [chord(c)[0] + 12]
            arp = [notes[0] + 12, notes[1] + 12, notes[2] + 12, notes[3] + 12,
                   notes[2] + 12, notes[1] + 12, notes[3] + 12, notes[2] + 12]
            for k, m in enumerate(arp):
                v = 0.55 if k % 2 == 0 else 0.4
                if rep == 0 and i < 2 and k > 3:
                    continue  # en başta seyrek giriş
                tr.note("harp", inst_pluck, m, bar + k * 0.5, 0.9, v, pan=-0.25 + 0.06 * (k % 4))
            if i in (0, 4):
                tr.note("bell", inst_bell, chord(c)[0] + 24, bar, 2, 0.5, pan=0.3)
    # ikinci turda ney ezgisi
    mel = [(0, 1.5, "A5"), (1.5, 0.5, "G5"), (2, 2, "F5"),
           (4, 1.5, "D5"), (5.5, 0.5, "E5"), (6, 2, "F5"),
           (8, 1, "C5"), (9, 1, "F5"), (10, 1.5, "A5"), (11.5, 0.5, "G5"),
           (12, 3.5, "E5"),
           (16, 1.5, "F5"), (17.5, 0.5, "E5"), (18, 2, "D5"),
           (20, 1, "G5"), (21, 1, "F5"), (22, 2, "D5"),
           (24, 1.5, "F5"), (25.5, 0.5, "G5"), (26, 2, "A5"),
           (28, 1.5, "C#5"), (29.5, 0.5, "E5"), (30, 2, "D5")]
    tr.seq("flute", inst_flute, mel, pan=0.15, vel=0.6, offset=32)
    return tr.render({"pad": (1.0, 0.5), "bass": (0.9, 0.15), "harp": (0.9, 0.45),
                      "bell": (0.55, 0.7), "flute": (0.95, 0.5)}, reverb_sec=3.2, target_rms=0.10)


def track_village() -> np.ndarray:
    """'Ocak Başında' — re dorian, 96 BPM. Lavta, def, kemençe; sıcak ve kıpır."""
    tr = Track(96, 16, seed=23)
    prog = ["D3 A3 D4 F4", "C3 G3 C4 E4", "D3 A3 D4 F4", "G2 D3 G3 B3",
            "F2 C3 F3 A3", "C3 G3 C4 E4", "G2 D3 G3 B3", "A2 E3 A3 C4"]
    roots = ["D2", "C2", "D2", "G1", "F2", "C2", "G1", "A1"]
    for rep in range(2):
        for i, c in enumerate(prog):
            bar = (rep * 8 + i) * 4
            ns = chord(c)
            # lavta: oom-pa çırpma deseni
            pattern = [(0, 1, [ns[0]]), (1, 0.5, ns[1:3]), (1.5, 0.5, ns[2:4]),
                       (2, 1, [ns[1]]), (3, 0.5, ns[1:4]), (3.5, 0.5, ns[2:4])]
            for b, d, ps in pattern:
                for p in ps:
                    tr.note("lute", inst_pluck, p + 12, bar + b, d, 0.5 if b in (0, 2) else 0.38,
                            pan=-0.35)
            tr.seq("bass", inst_bass, [(bar, 1.8, roots[i]), (bar + 2, 1.8, midi(roots[i]) + 7)], vel=0.5)
            tr.seq("pad", inst_pad, [(bar, 4, ns[1:])], vel=0.35, attack=0.6)
            # def deseni
            for b, v in ((0, 0.8), (1.5, 0.45), (2, 0.65), (3, 0.5), (3.5, 0.35)):
                tr.hit("drum", drum_frame, bar + b, v, pan=0.1)
            for k in range(8):
                tr.hit("drum", drum_tick, bar + k * 0.5, 0.5 if k % 2 else 0.25, pan=0.4)
    tune = [
        (0, 0.5, "D5"), (0.5, 0.5, "E5"), (1, 1, "F5"), (2, 0.5, "E5"), (2.5, 0.5, "D5"), (3, 1, "A4"),
        (4, 0.5, "G4"), (4.5, 0.5, "A4"), (5, 1, "C5"), (6, 1, "E5"), (7, 1, "C5"),
        (8, 0.5, "D5"), (8.5, 0.5, "E5"), (9, 1, "F5"), (10, 0.5, "A5"), (10.5, 0.5, "G5"), (11, 1, "F5"),
        (12, 1.5, "D5"), (13.5, 0.5, "B4"), (14, 2, "D5"),
        (16, 0.5, "C5"), (16.5, 0.5, "D5"), (17, 1, "F5"), (18, 1, "A5"), (19, 1, "F5"),
        (20, 0.5, "G5"), (20.5, 0.5, "F5"), (21, 1, "E5"), (22, 1, "C5"), (23, 1, "E5"),
        (24, 0.5, "D5"), (24.5, 0.5, "B4"), (25, 1, "G4"), (26, 1, "B4"), (27, 1, "D5"),
        (28, 1, "E5"), (29, 0.5, "C#5"), (29.5, 0.5, "E5"), (30, 2, "A4"),
    ]
    tr.seq("fiddle", inst_fiddle, tune, pan=0.3, vel=0.55, offset=32)
    # ilk turda ney, aynı ezginin sade hali, bir oktav yukarıda seyrek
    sparse = [it for it in tune if it[0] % 2 == 0]
    tr.seq("flute", inst_flute, sparse, pan=0.25, vel=0.4, offset=0)
    return tr.render({"lute": (1.0, 0.25), "bass": (0.9, 0.1), "pad": (0.8, 0.4), "drum": (0.75, 0.15),
                      "fiddle": (1.0, 0.35), "flute": (0.8, 0.4)}, reverb_sec=1.8, target_rms=0.11)


def track_explore() -> np.ndarray:
    """'Kül Ovası' — la eolyen, 60 BPM. Rüzgâr, dem sesi, uzak ney; ıssız ama umutlu."""
    tr = Track(60, 14, seed=37)
    total_beats = 14 * 4
    tr.seq("drone", inst_drone, [(0, total_beats, "A1")], vel=0.9)
    prog = [("A2 E3 C4", 8), ("F2 C3 A3", 8), ("G2 D3 B3", 8), ("E2 B2 G3", 8),
            ("A2 E3 C4", 8), ("D3 A3 F4", 8), ("E2 B2 G#3", 8)]
    b = 0
    for c, d in prog:
        tr.seq("pad", inst_pad, [(b, d, chord(c))], vel=0.55, bright=0.8, attack=2.5)
        b += d
    # seyrek arp damlaları
    drops = [(2, "E5"), (5, "C5"), (11, "A5"), (13.5, "E5"), (19, "B4"), (21, "D5"),
             (27, "G5"), (29.5, "E5"), (35, "C5"), (37, "E5"), (43, "F5"), (45.5, "A4"),
             (51, "B4"), (53, "G#4")]
    for beat, n in drops:
        tr.note("harp", inst_pluck, midi(n), beat, 1.5, 0.4, pan=-0.4)
    mel = [(8, 3, "E5"), (11, 1, "D5"), (12, 2, "C5"), (14, 2, "B4"),
           (16, 4, "A4"),
           (24, 2, "B4"), (26, 1, "C5"), (27, 1, "D5"), (28, 4, "E5"),
           (40, 3, "F5"), (43, 1, "E5"), (44, 2, "D5"), (46, 2, "C5"),
           (48, 2, "B4"), (50, 2, "G#4"), (52, 4, "A4")]
    tr.seq("flute", inst_flute, mel, pan=0.2, vel=0.5)
    tr.seq("bell", inst_bell, [(0, 2, "A4"), (32, 2, "E5")], vel=0.35, pan=0.4)
    # rüzgâr: süzülmüş gürültü, yavaşça dalgalanır
    n = tr.n
    t = np.arange(n) / SR
    wind = bandpass(tr.rng.standard_normal(n), 250, 1400)
    wind *= 0.5 + 0.5 * np.sin(2 * np.pi * t / tr.length * 3) ** 2
    tr.place("wind", wind * 0.05, 0)
    return tr.render({"drone": (1.0, 0.3), "pad": (1.0, 0.55), "harp": (0.8, 0.6), "flute": (0.9, 0.55),
                      "bell": (0.6, 0.8), "wind": (0.7, 0.2)}, reverb_sec=3.5, target_rms=0.085)


def track_dungeon() -> np.ndarray:
    """'Unutulmuş Mahzen' — do# frijyen, 50 BPM. Derin dem, küçük ikili çatışmalar, uzak çan ve gümbürtü."""
    tr = Track(50, 10, seed=41)
    total = 40
    tr.seq("drone", inst_drone, [(0, total, "C#1")], vel=1.2)
    tr.seq("pad", inst_pad, [(0, 8, chord("C#3 G#3 E4")), (8, 8, chord("D3 A3 F4")),
                             (16, 8, chord("C#3 G#3 E4")), (24, 8, chord("B2 F#3 D4")),
                             (32, 8, chord("C#3 G#3 D4"))], vel=0.5, bright=0.6, attack=3.0)
    tr.seq("choir", inst_choir, [(4, 6, "G#3"), (12, 4, "A3"), (16, 6, "G#3"), (28, 5, "F#3"),
                                 (34, 6, "G#3")], vel=0.35, pan=-0.2)
    for beat in (0, 1.0, 16, 17.0, 32, 33):
        tr.hit("boom", drum_boom, beat, 0.6 if beat % 16 == 0 else 0.4)
    tr.seq("bell", inst_bell, [(6, 1, "D5"), (22, 1, "C#5"), (30, 1, "G4"), (38, 1, "D5")], vel=0.3, pan=0.5)
    tr.seq("harp", inst_pluck, [(10, 1, "E4"), (10.5, 1, "D4"), (11, 2, "C#4"),
                                (26, 1, "G#4"), (26.5, 1, "A4"), (27, 2, "G#4")], vel=0.3, pan=-0.5)
    n = tr.n
    rumble = lowpass(tr.rng.standard_normal(n), 120) * 0.25
    drip = np.zeros(n)
    for k in range(9):
        pos = int(tr.rng.uniform(0.02, 0.95) * n)
        m = int(0.12 * SR)
        tt = np.arange(m) / SR
        f = 1600 + tr.rng.uniform(-300, 600)
        drip[pos:pos + m] += np.sin(2 * np.pi * (f + 900 * tt) * tt) * np.exp(-tt * 45) * 0.12
    tr.place("amb", rumble + drip, 0)
    return tr.render({"drone": (1.0, 0.35), "pad": (0.9, 0.6), "choir": (0.9, 0.7), "boom": (1.0, 0.4),
                      "bell": (0.6, 0.9), "harp": (0.7, 0.8), "amb": (0.8, 0.5)},
                     reverb_sec=4.5, target_rms=0.08)


def _taiko_bar(tr: Track, bar: float, heavy: bool, variant: int) -> None:
    pats = [
        [(0, 1.0, 1.0), (1.5, 0.6, 1.1), (2, 0.85, 1.0), (3, 0.55, 1.15), (3.5, 0.5, 1.15)],
        [(0, 1.0, 1.0), (0.75, 0.5, 1.1), (1.5, 0.7, 1.0), (2.5, 0.6, 1.1), (3, 0.8, 1.0), (3.5, 0.6, 1.2)],
        [(0, 1.0, 1.0), (1, 0.6, 1.1), (1.5, 0.6, 1.1), (2, 0.9, 1.0), (2.5, 0.5, 1.2), (3, 0.7, 1.2),
         (3.25, 0.55, 1.25), (3.5, 0.7, 1.3), (3.75, 0.8, 1.3)],
    ]
    for b, v, p in pats[variant]:
        tr.hit("taiko", drum_taiko, bar + b, v * (1.0 if heavy else 0.85), pan=(-0.2 if p > 1.05 else 0.1),
               pitch=p)
    for b in (1, 3):
        tr.hit("snare", drum_snare, bar + b, 0.55, pan=0.15)


def track_combat() -> np.ndarray:
    """'Solgunluk Geliyor' — re minör, 132 BPM. Taiko, on altılık yaylı ostinato, boru vuruşları."""
    tr = Track(132, 16, seed=53)
    prog = [("D", "D3 F3 A3"), ("Bb", "Bb2 D3 F3"), ("C", "C3 E3 G3"), ("D", "D3 F3 A3"),
            ("D", "D3 F3 A3"), ("Bb", "Bb2 D3 F3"), ("G", "G2 Bb2 D3"), ("A", "A2 C#3 E3")]
    roots = {"D": "D2", "Bb": "Bb1", "C": "C2", "G": "G1", "A": "A1"}
    for rep in range(2):
        for i, (r, c) in enumerate(prog):
            bar = (rep * 8 + i) * 4
            variant = 2 if i == 7 else (1 if i % 2 else 0)
            _taiko_bar(tr, bar, rep == 1, variant)
            root = midi(roots[r])
            ns = chord(c)
            # ostinato: kök-kök-beşli-kök-oktav deseni, on altılık
            figure = [0, 0, 12, 0, 7, 0, 12, 10]
            for k in range(16):
                m = root + 12 + figure[k % 8]
                tr.note("ost", inst_strings_short, m, bar + k * 0.25, 0.22, 0.75 if k % 4 == 0 else 0.5,
                        pan=-0.3)
            tr.seq("bass", inst_bass, [(bar, 0.75, root), (bar + 1.5, 0.5, root), (bar + 2, 0.75, root),
                                       (bar + 3, 0.9, root + 7)], vel=0.65)
            if rep == 1 or i >= 4:
                tr.seq("brass", inst_brass, [(bar, 0.5, [m + 12 for m in ns]),
                                             (bar + 1.5, 1.5, [m + 12 for m in ns])],
                       vel=0.5, pan=0.25)
            tr.seq("pad", inst_pad, [(bar, 4, [m + 12 for m in ns])], vel=0.35, attack=0.3)
    mel = [(0, 1.5, "A4"), (1.5, 0.5, "A4"), (2, 1, "D5"), (3, 1, "E5"),
           (4, 1.5, "F5"), (5.5, 0.5, "E5"), (6, 2, "D5"),
           (8, 1.5, "E5"), (9.5, 0.5, "F5"), (10, 1, "G5"), (11, 1, "E5"),
           (12, 3, "F5"), (15, 1, "E5"),
           (16, 1.5, "D5"), (17.5, 0.5, "E5"), (18, 1, "F5"), (19, 1, "A5"),
           (20, 2, "Bb5"), (22, 1, "A5"), (23, 1, "F5"),
           (24, 1.5, "G5"), (25.5, 0.5, "F5"), (26, 1, "E5"), (27, 1, "D5"),
           (28, 2, "C#5"), (30, 1, "E5"), (31, 1, "A4")]
    tr.seq("fiddle", inst_fiddle, mel, pan=0.2, vel=0.6, offset=32)
    tr.seq("brass", inst_brass, [(it[0], it[1], midi(it[2]) - 12) for it in mel[:8]], pan=0.1, vel=0.45,
           offset=32)
    return tr.render({"taiko": (1.0, 0.25), "snare": (0.55, 0.3), "ost": (0.9, 0.25), "bass": (0.9, 0.1),
                      "brass": (0.9, 0.35), "pad": (0.7, 0.4), "fiddle": (1.0, 0.3)},
                     reverb_sec=2.0, target_rms=0.14)


def track_boss() -> np.ndarray:
    """'Mezar Bekçisi' — mi frijyen, 144 BPM. Koro, ağır taiko, boru ezgisi; tehditkâr."""
    tr = Track(144, 16, seed=67)
    prog = [("E2", "E3 G3 B3"), ("F2", "F3 A3 C4"), ("E2", "E3 G3 B3"), ("D2", "D3 F3 A3"),
            ("C2", "C3 E3 G3"), ("F2", "F3 A3 C4"), ("D2", "D3 F#3 A3"), ("E2", "E3 G#3 B3")]
    for rep in range(2):
        for i, (r, c) in enumerate(prog):
            bar = (rep * 8 + i) * 4
            variant = 2 if i in (3, 7) else 1
            _taiko_bar(tr, bar, True, variant)
            tr.hit("taiko", drum_taiko, bar, 0.9, pitch=0.8)  # derin vuruş
            root = midi(r)
            figure = [0, 12, 0, 1, 0, 12, 0, 3] if i % 2 == 0 else [0, 12, 0, 7, 0, 12, 6, 7]
            for k in range(16):
                tr.note("ost", inst_strings_short, root + 12 + figure[k % 8], bar + k * 0.25, 0.22,
                        0.8 if k % 4 == 0 else 0.55, pan=-0.3)
            tr.seq("bass", inst_bass, [(bar, 1.5, root), (bar + 2, 1.5, root)], vel=0.75)
            tr.seq("choir", inst_choir, [(bar, 4, chord(c))], vel=0.45 if rep == 0 else 0.6, pan=0.0)
            tr.seq("brass", inst_brass, [(bar + 3.5, 0.5, [m + 12 for m in chord(c)])], vel=0.5, pan=0.3)
    mel = [(0, 2, "E4"), (2, 1, "F4"), (3, 1, "G4"), (4, 3, "F4"), (7, 1, "E4"),
           (8, 2, "B4"), (10, 1, "A4"), (11, 1, "G4"), (12, 3, "A4"), (15, 1, "F4"),
           (16, 2, "G4"), (18, 1, "A4"), (19, 1, "B4"), (20, 2, "C5"), (22, 2, "A4"),
           (24, 2, "A4"), (26, 1, "F#4"), (27, 1, "A4"), (28, 4, "G#4")]
    tr.seq("lead", inst_brass, mel, vel=0.7, pan=0.15, offset=32)
    tr.seq("lead", inst_brass, [(it[0], it[1], midi(it[2]) - 12) for it in mel], vel=0.5, pan=-0.1, offset=32)
    tr.seq("bell", inst_bell, [(0, 1, "E5"), (32, 1, "E5")], vel=0.45, pan=0.4)
    return tr.render({"taiko": (1.0, 0.3), "snare": (0.5, 0.3), "ost": (0.85, 0.25), "bass": (0.9, 0.1),
                      "choir": (1.0, 0.5), "brass": (0.9, 0.35), "lead": (1.0, 0.35), "bell": (0.6, 0.6)},
                     reverb_sec=2.6, target_rms=0.15)


TRACKS = {
    "menu": track_menu,
    "village": track_village,
    "explore": track_explore,
    "dungeon": track_dungeon,
    "combat": track_combat,
    "boss": track_boss,
}


def main(argv: list[str]) -> None:
    names = argv or list(TRACKS)
    for name in names:
        data = TRACKS[name]()
        path = write_ogg(name, data, quality=float(os.environ.get("OGG_Q", "1")))
        print(f"{name}: {len(data) / SR:.1f} sn, {os.path.getsize(path) / 1024:.0f} KB -> {path}")


if __name__ == "__main__":
    main(sys.argv[1:])
