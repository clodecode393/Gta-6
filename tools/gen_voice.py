#!/usr/bin/env python3
"""Generate voice-over for story dialogue and NPC barks with RHVoice (free, offline TTS).
Output: game/assets/voice/*.ogg  (mono, 22 kHz, Vorbis q2)."""
import json, os, subprocess, sys, tempfile, hashlib
import numpy as np, wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "voice")
os.makedirs(OUT, exist_ok=True)
MALE = ["aleksandr", "mikhail", "pavel", "vitaliy", "yuriy"]
FEMALE = ["anna", "elena", "irina", "tatiana", "victoria"]

def tts(text, voice, path, rate=100, pitch=100):
    if os.path.exists(path):
        return
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "v.wav")
        subprocess.run(["RHVoice-test", "-p", voice, "-r", str(rate), "-t", str(pitch), "-o", wav],
                       input=text.encode("utf-8"), check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        w = wave.open(wav)
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
        # trim silence, normalize, tiny fade
        nz = np.where(np.abs(x) > 0.01)[0]
        if len(nz):
            x = x[max(0, nz[0] - 800): min(len(x), nz[-1] + 2400)]
        x = x / max(1e-4, np.max(np.abs(x))) * 0.85
        f = min(200, len(x) // 4)
        x[:f] *= np.linspace(0, 1, f); x[-f:] *= np.linspace(1, 0, f)
        out = os.path.join(td, "o.wav")
        ww = wave.open(out, "wb"); ww.setnchannels(1); ww.setsampwidth(2); ww.setframerate(sr)
        ww.writeframes((x * 32767).astype(np.int16).tobytes()); ww.close()
        subprocess.run(["oggenc", "-Q", "-q", "2", "--resample", "22050", "-o", path, out], check=True)

def main():
    d = json.load(open(os.path.join(ROOT, "game", "data", "dialogue.json"), encoding="utf-8"))
    sp = d["speakers"]
    for lid, (spk, text) in d["lines"].items():
        s = sp[spk]
        if spk == "alex":
            tts(text, s["voice_m"], os.path.join(OUT, f"{lid}_m.ogg"))
            tts(text, s["voice_f"], os.path.join(OUT, f"{lid}_f.ogg"))
        else:
            tts(text, s["voice"], os.path.join(OUT, f"{lid}.ogg"), s.get("rate", 100), s.get("pitch", 100))
    b = json.load(open(os.path.join(ROOT, "game", "data", "barks.json"), encoding="utf-8"))
    for cat, lines in b.items():
        for i, text in enumerate(lines):
            h = int(hashlib.md5(f"{cat}{i}".encode()).hexdigest(), 16)
            mv = MALE[h % len(MALE)]; fv = FEMALE[(h // 7) % len(FEMALE)]
            rate = 100 + (h % 25); pm = 90 + (h % 20); pf = 100 + (h % 15)
            if cat in ("scared",):
                rate += 15
            tts(text, mv, os.path.join(OUT, f"bark_{cat}_{i}_m.ogg"), rate, pm)
            tts(text, fv, os.path.join(OUT, f"bark_{cat}_{i}_f.ogg"), rate, pf)
    print("voice files:", len(os.listdir(OUT)))

if __name__ == "__main__":
    main()
