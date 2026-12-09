"""Generate the four movement tracks for wave-game (loop-clean, stereo 44.1k).

Each movement has its own tempo, mode, chord loop, bass groove, drum kit and
lead texture so a region change is unmistakable. Arrangements are event-grid
based and all events land inside [0, loop_s), with pads releasing before the
loop point so LOOP_FORWARD is seamless.
"""
import numpy as np
import wave

SR = 44100
rng = np.random.default_rng(7)

def f_midi(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)

def place_l(buf, sig, t0, pan=0.0):
    i = int(t0 * SR)
    if i >= buf.shape[0]:
        return
    j = min(i + len(sig), buf.shape[0])
    s = sig[: j - i]
    gl = np.cos((pan + 1.0) * np.pi / 4.0)
    gr = np.sin((pan + 1.0) * np.pi / 4.0)
    buf[i:j, 0] += s * gl
    buf[i:j, 1] += s * gr

def pad(buf, freqs, t0, dur, amp, bright=(1.0, 0.42, 0.2, 0.09)):
    n = int(dur * SR)
    t = np.arange(n) / SR
    for side, det in ((0, -0.0035), (1, 0.0035)):
        sig = np.zeros(n)
        for f in freqs:
            for k, h in enumerate(bright, start=1):
                sig += h * np.sin(2 * np.pi * f * k * (1 + det) * t + rng.uniform(0, 6.28))
        a = np.clip(t / (dur * 0.3), 0, 1) ** 1.4
        r = np.clip((dur - t) / (dur * 0.35), 0, 1) ** 1.4
        sig *= a * r
        buf[:, side] += 0  # placeholder, real pan below
        place_l(buf, sig, t0, pan=side * 2.0 - 1.0)
    # scale after both pans placed
def pad_scaled(buf, freqs, t0, dur, amp):
    tmp = np.zeros((int(dur * SR) + SR // 2, 2))
    pad(tmp, freqs, 0, dur, amp)
    i = int(t0 * SR)
    j = min(i + tmp.shape[0], buf.shape[0])
    buf[i:j] += tmp[: j - i]

def pluck(buf, f, t0, amp=0.16, dur=0.6, pan=0.0, decay=7.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    sig = (np.sin(2 * np.pi * f * t) + 0.45 * np.sin(4 * np.pi * f * t)
           + 0.2 * np.sin(6 * np.pi * f * t)) * np.exp(-t * decay)
    sig *= np.clip(t / 0.004, 0, 1)
    place_l(buf, sig * amp, t0, pan)

def bell(buf, f, t0, amp=0.12, pan=0.0):
    n = int(1.8 * SR)
    t = np.arange(n) / SR
    sig = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.76 * t)
           + 0.12 * np.sin(2 * np.pi * f * 5.4 * t)) * np.exp(-t * 2.6)
    place_l(buf, sig * amp, t0, pan)

def bass(buf, f, t0, dur, amp=0.26):
    n = int(dur * SR)
    t = np.arange(n) / SR
    sig = np.tanh(1.9 * np.sin(2 * np.pi * f * t)) * np.exp(-t * 3.2)
    sig *= np.clip(t / 0.006, 0, 1)
    place_l(buf, sig * amp, t0)

def kick(buf, t0, amp=0.5):
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    f = 44 + 95 * np.exp(-t * 32)
    sig = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 13)
    place_l(buf, sig * amp, t0)

def hat(buf, t0, amp=0.1, dur=0.05):
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = np.diff(rng.standard_normal(n), prepend=0.0)
    place_l(buf, noise * np.exp(-t * 70) * amp, t0, pan=rng.uniform(-0.3, 0.3))

def snare(buf, t0, amp=0.26):
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n) * np.exp(-t * 24)
    tone = np.sin(2 * np.pi * 186 * t) * np.exp(-t * 32)
    place_l(buf, (noise * 0.75 + tone * 0.5) * amp, t0)

def siren(buf, f0, f1, t0, dur, amp=0.07):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.linspace(f0, f1, n) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t))
    sig = np.sin(2 * np.pi * np.cumsum(f) / SR)
    sig += 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    sig *= np.clip(t / 0.08, 0, 1) * np.clip((dur - t) / 0.25, 0, 1)
    place_l(buf, sig * amp, t0)

def render(track_fn, loop_s, name):
    buf = np.zeros((int(loop_s * SR) + SR // 4, 2))
    track_fn(buf, loop_s)
    # micro-fades at the loop point to avoid clicks
    n_out = int(loop_s * SR)
    fi = int(0.008 * SR)
    buf[:fi] *= np.linspace(0, 1, fi)[:, None]
    buf[n_out - fi:n_out] *= np.linspace(1, 0, fi)[:, None]
    peak = np.max(np.abs(buf))
    if peak > 0.89:
        buf *= 0.89 / peak
    data = (buf[:n_out] * 32767).astype(np.int16)
    with wave.open(name, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(name, round(data.shape[0] / SR, 1), "s")

# --- chord vocabularies (midi notes) ---------------------------------------
Dm7  = [50, 57, 60, 64, 69]   # D3 A3 C4 E4 A4
Bbm7 = [46, 53, 58, 62, 65]
Fmaj7= [41, 53, 57, 60, 64]
Am7  = [45, 52, 55, 60, 64]
Em   = [52, 59, 62, 67]
C    = [48, 55, 60, 64]
G    = [43, 50, 55, 59]
D    = [50, 57, 62, 66]
Fm7  = [41, 53, 56, 60, 63]
Cmaj7= [48, 55, 59, 64, 67]
Gsus = [43, 50, 55, 60]

def m0_drift(buf, loop_s):
    bpm = 82.0; beat = 60 / bpm; bar = 4 * beat
    chords = [Dm7, Bbm7, Fmaj7, Am7]
    nb = int(loop_s // bar)
    for b in range(nb):
        ch = chords[b % 4]
        t0 = b * bar
        pad_scaled(buf, [f_midi(m) for m in ch], t0, bar * 0.98, 0.16)
        bass(buf, f_midi(ch[0] - 12), t0, beat * 3.6, 0.2)
        # sparse arpeggio
        for k, off in enumerate([1.0, 2.5]):
            pluck(buf, f_midi(ch[(b + k) % len(ch)] + 12), t0 + off * beat,
                  amp=0.09, pan=(-0.5 if k else 0.5), decay=4.0)
        if b % 2 == 0:
            kick(buf, t0, 0.3)
        hat(buf, t0 + 2 * beat, 0.045)

def m1_pulse(buf, loop_s):
    bpm = 106.0; beat = 60 / bpm; bar = 4 * beat
    chords = [Am7, Fmaj7, Cmaj7, Gsus]
    nb = int(loop_s // bar)
    for b in range(nb):
        ch = chords[b % 4]
        t0 = b * bar
        pad_scaled(buf, [f_midi(m) for m in ch[:4]], t0, bar * 0.98, 0.11)
        for e in range(8):  # driving 8th bass
            m = ch[0] - 12 if e % 4 != 3 else ch[2] - 12
            bass(buf, f_midi(m), t0 + e * beat / 2, beat * 0.46, 0.24)
        kick(buf, t0, 0.45); kick(buf, t0 + 2 * beat, 0.45)
        if b % 2 == 1: snare(buf, t0 + 2 * beat, 0.2)
        for e in range(8): hat(buf, t0 + e * beat / 2 + beat / 4, 0.07)
        for s16 in range(16):  # 16th arp
            m = ch[s16 % len(ch)] + 12
            pluck(buf, f_midi(m), t0 + s16 * beat / 4, amp=0.055,
                  pan=(-0.6 if s16 % 2 else 0.6), decay=11.0, dur=0.3)

def m2_storm(buf, loop_s):
    bpm = 124.0; beat = 60 / bpm; bar = 4 * beat
    chords = [Em, C, D, Gsus]
    nb = int(loop_s // bar)
    for b in range(nb):
        ch = chords[b % 4]
        t0 = b * bar
        pad_scaled(buf, [f_midi(m) for m in ch[:3]], t0, bar * 0.98, 0.09)
        for e in range(8):  # octave-jump bass
            m = ch[0] - 12 if e % 2 == 0 else ch[0]
            bass(buf, f_midi(m), t0 + e * beat / 2, beat * 0.4, 0.27)
        for k in range(4): kick(buf, t0 + k * beat, 0.5)
        snare(buf, t0 + beat, 0.3); snare(buf, t0 + 3 * beat, 0.3)
        for e in range(16): hat(buf, t0 + e * beat / 4, 0.075 if e % 2 else 0.05)
        if b % 4 == 3:
            siren(buf, f_midi(ch[2] + 12), f_midi(ch[2] + 24), t0 + 2 * beat, bar / 2)

def m3_bloom(buf, loop_s):
    bpm = 94.0; beat = 60 / bpm; bar = 4 * beat
    chords = [Fmaj7, Gsus, Am7, Cmaj7]
    nb = int(loop_s // bar)
    for b in range(nb):
        ch = chords[b % 4]
        t0 = b * bar
        pad_scaled(buf, [f_midi(m) for m in ch], t0, bar * 0.98, 0.17)
        for k, off in enumerate([0.5, 1.5, 2.5, 3.5]):
            bell(buf, f_midi(ch[(b * 2 + k) % len(ch)] + 12), t0 + off * beat,
                 amp=0.1, pan=(-0.7 if k % 2 else 0.7))
        bass(buf, f_midi(ch[0] - 12), t0, beat * 3.4, 0.18)
        kick(buf, t0, 0.3); kick(buf, t0 + 2 * beat, 0.3)
        hat(buf, t0 + beat, 0.04); hat(buf, t0 + 3 * beat, 0.04)

if __name__ == "__main__":
    render(m0_drift,  14 * 4 * 60 / 82.0,  r"C:\wave-game\assets\music\movement_0.wav")
    render(m1_pulse,  18 * 4 * 60 / 106.0, r"C:\wave-game\assets\music\movement_1.wav")
    render(m2_storm,  20 * 4 * 60 / 124.0, r"C:\wave-game\assets\music\movement_2.wav")
    render(m3_bloom,  16 * 4 * 60 / 94.0,  r"C:\wave-game\assets\music\movement_3.wav")
