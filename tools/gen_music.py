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

# --- Boss leitmotifs (6c) -----------------------------------------------------
# Two SAME-LENGTH tracks per boss so the phase a->b crossfade in main.gd is
# beat-clean: "a" = drive-only (enters the fight), "b" = full kit + lead
# (phase 2+ escalation). Rendered to assets/music/boss_<1|2|3>_<a|b>.wav.

# Solstice — D harmonic minor, 138 BPM (regal menace: major tonic, C# lead-tone)
D_HM = [50, 54, 57, 62]    # D3 F#3 A3 D4
S_GM = [55, 58, 62, 65]    # G3 Bb3 D4 F4
S_A7 = [57, 61, 64, 67]    # A3 C#4 E4 G4

def _boss_solstice(buf, loop_s, full):
    bpm = 138.0; beat = 60 / bpm; bar = 4 * beat
    roots = [38, 38, 43, 45]                 # D2 D2 G2 A2
    chords = [D_HM, D_HM, S_GM, S_A7]
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        for e in range(8):                   # galloping octave 8ths
            bass(buf, f_midi(r if e % 2 == 0 else r + 12), t0 + e * beat / 2, beat * 0.42, 0.25)
        kick(buf, t0, 0.5); kick(buf, t0 + 2 * beat, 0.5)
        for e in range(8):
            hat(buf, t0 + e * beat / 2 + beat / 4, 0.05 if e % 2 == 0 else 0.035)
        pad_scaled(buf, [f_midi(m) for m in chords[b % 4]], t0, bar * 0.95, 0.10 if full else 0.06)
        if full:
            snare(buf, t0 + beat, 0.28); snare(buf, t0 + 3 * beat, 0.28)
            for k, m in enumerate([74, 73, 69, 66]):   # D5 C#5 A4 F#4 riff
                pluck(buf, f_midi(m), t0 + k * beat, amp=0.11,
                      pan=0.4 if k % 2 else -0.4, decay=6.0, dur=0.5)
            if b % 4 == 3:
                siren(buf, f_midi(81), f_midi(74), t0 + 2 * beat, bar / 2, amp=0.06)

def boss_solstice_a(buf, loop_s): _boss_solstice(buf, loop_s, False)
def boss_solstice_b(buf, loop_s): _boss_solstice(buf, loop_s, True)

# Merkaba — E Phrygian, 152 BPM (spinning dark: b2 clash, 16th arp, sweeps)
E_PH = [52, 53, 55, 57, 59, 60, 62]          # E3 F3 G3 A3 B3 C4 D4

def _boss_merkaba(buf, loop_s, full):
    bpm = 152.0; beat = 60 / bpm; bar = 4 * beat
    roots = [40, 40, 41, 40]                 # E2 E2 F2 E2
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        for e in range(4):                   # quarter pulses, E/F clash
            bass(buf, f_midi(r if e % 2 == 0 else r + 1), t0 + e * beat, beat * 0.9, 0.24)
        for s16 in range(16):                # relentless 16th arp
            seq = [64, 65, 67, 65] if b % 2 == 0 else [64, 65, 67, 72]
            pluck(buf, f_midi(seq[(s16 + (2 if b % 2 else 0)) % 4]), t0 + s16 * beat / 4,
                  amp=0.05, pan=(-0.65 if s16 % 2 else 0.65), decay=13.0, dur=0.24)
        kick(buf, t0, 0.45); kick(buf, t0 + 2 * beat, 0.45)
        for e in range(8):
            hat(buf, t0 + e * beat / 2 + beat / 4, 0.045)
        pad_scaled(buf, [f_midi(m) for m in E_PH[:4]], t0, bar * 0.95, 0.07 if full else 0.045)
        if full:
            snare(buf, t0 + beat, 0.3); snare(buf, t0 + 3 * beat, 0.3)
            for k in range(4):
                bell(buf, f_midi(E_PH[(b + k) % 7] + 12), t0 + k * beat,
                     amp=0.085, pan=-0.7 if k % 2 else 0.7)
            if b % 2 == 1:
                siren(buf, f_midi(64), f_midi(77), t0 + beat, bar / 2, amp=0.055)

def boss_merkaba_a(buf, loop_s): _boss_merkaba(buf, loop_s, False)
def boss_merkaba_b(buf, loop_s): _boss_merkaba(buf, loop_s, True)

# Aegis — C minor pentatonic, 144 BPM half-time (monolithic shield)
C_PENT = [48, 51, 53, 55, 58, 60, 63, 65, 67, 70]

def _boss_aegis(buf, loop_s, full):
    bpm = 144.0; beat = 60 / bpm; bar = 4 * beat
    roots = [36, 36, 39, 34]                 # C2 C2 Eb2 Bb1
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        kick(buf, t0, 0.6)                   # half-time: kick on 1, snare on 3
        snare(buf, t0 + 2 * beat, 0.34 if full else 0.2)
        for e in range(2):
            bass(buf, f_midi(r), t0 + e * 2 * beat, beat * 1.8, 0.3)
        for e in range(4):
            hat(buf, t0 + e * beat + beat / 2, 0.04)
        pad_scaled(buf, [f_midi(r + 12), f_midi(r + 19)], t0, bar * 0.95, 0.06 if full else 0.04)
        if full:
            for k in range(8):
                pluck(buf, f_midi(C_PENT[(b * 3 + k * 2) % 10] + 12), t0 + k * beat / 2,
                      amp=0.065, pan=-0.5 if k % 2 else 0.5, decay=5.0, dur=0.55)
            bell(buf, f_midi(60), t0, amp=0.09)
            bell(buf, f_midi(58), t0 + 2 * beat, amp=0.07)
            if b % 4 == 3:
                siren(buf, f_midi(48), f_midi(60), t0 + 2 * beat, bar / 2, amp=0.06)

def boss_aegis_a(buf, loop_s): _boss_aegis(buf, loop_s, False)
def boss_aegis_b(buf, loop_s): _boss_aegis(buf, loop_s, True)

# --- R8 leitmotifs (bosses 4-8), same a/b same-length contract --------------

# Hydra — A minor, 146 BPM: interlocking polyrhythm bass (gallop vs off-beat
# accent) so the drive itself feels multi-headed.
A_MIN = [57, 60, 64, 69]    # A3 C4 E4 A4
G_MIN = [55, 58, 62, 67]    # G3 Bb3 D4 G4
F_MAJ = [53, 57, 60, 65]    # F3 A3 C4 F4

def _boss_hydra(buf, loop_s, full):
    bpm = 146.0; beat = 60 / bpm; bar = 4 * beat
    roots = [45, 45, 43, 41]                 # A2 A2 G2 F2
    chords = [A_MIN, A_MIN, G_MIN, F_MAJ]
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        for e in range(8):                   # straight gallop
            bass(buf, f_midi(r if e % 2 == 0 else r + 12), t0 + e * beat / 2, beat * 0.4, 0.2)
        for e in range(4):                   # off-beat accent answers it
            bass(buf, f_midi(r + 7), t0 + e * beat + beat / 2, beat * 0.3, 0.16)
        kick(buf, t0, 0.5); kick(buf, t0 + 2 * beat, 0.5)
        for e in range(8):
            hat(buf, t0 + e * beat / 2 + beat / 4, 0.04 if e % 2 == 0 else 0.055)
        pad_scaled(buf, [f_midi(m) for m in chords[b % 4]], t0, bar * 0.95, 0.09 if full else 0.055)
        if full:
            snare(buf, t0 + beat, 0.27); snare(buf, t0 + 3 * beat, 0.27)
            for k, m in enumerate([69, 72, 75, 72, 69, 67, 65, 67]):  # A4 C5 E5 ... climbing
                pluck(buf, f_midi(m), t0 + k * beat / 2, amp=0.095,
                      pan=0.45 if k % 2 else -0.45, decay=8.0, dur=0.4)
            if b % 4 == 3:
                siren(buf, f_midi(69), f_midi(62), t0 + 2 * beat, bar / 2, amp=0.055)

def boss_hydra_a(buf, loop_s): _boss_hydra(buf, loop_s, False)
def boss_hydra_b(buf, loop_s): _boss_hydra(buf, loop_s, True)

# Titan — C minor, 112 BPM: colossal quarter-note pulses, half the tempo of
# everything else; the slab's walk.
C_MIN7 = [48, 51, 55, 60]    # C3 Eb3 G3 C4
AB_MAJ = [44, 48, 51, 56]    # Ab2 C3 Eb3 Ab3
BB_MAJ = [46, 50, 53, 58]    # Bb2 D3 F3 Bb3

def _boss_titan(buf, loop_s, full):
    bpm = 112.0; beat = 60 / bpm; bar = 4 * beat
    roots = [36, 36, 44, 34]                 # C2 C2 Ab2 Bb1
    chords = [C_MIN7, C_MIN7, AB_MAJ, BB_MAJ]
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        for e in range(4):                   # ponderous quarters, octave lift
            bass(buf, f_midi(r if e % 2 == 0 else r + 12), t0 + e * beat, beat * 0.92, 0.3)
        kick(buf, t0, 0.62); kick(buf, t0 + 2 * beat, 0.62)
        if full:
            snare(buf, t0 + beat, 0.3); snare(buf, t0 + 3 * beat, 0.3)
        for e in range(4):
            hat(buf, t0 + e * beat + beat / 2, 0.035)
        pad_scaled(buf, [f_midi(m) for m in chords[b % 4]], t0, bar * 0.95, 0.09 if full else 0.055)
        if full:
            for k in range(4):               # anvil strikes on the chord tones
                bell(buf, f_midi(chords[b % 4][k] + 12), t0 + k * beat,
                     amp=0.08, pan=-0.6 if k % 2 else 0.6)
            if b % 4 == 3:
                siren(buf, f_midi(48), f_midi(41), t0 + 2 * beat, bar / 2, amp=0.05)

def boss_titan_a(buf, loop_s): _boss_titan(buf, loop_s, False)
def boss_titan_b(buf, loop_s): _boss_titan(buf, loop_s, True)

# Prism — F Lydian, 158 BPM: bright climbing arps with the #4 (B natural)
# as the signature tone; relentless and refracting.
F_LYD = [65, 67, 69, 71, 72, 74, 76]         # F3 G3 A3 B3 C4 D4 E4

def _boss_prism(buf, loop_s, full):
    bpm = 158.0; beat = 60 / bpm; bar = 4 * beat
    roots = [41, 41, 46, 48]                 # F2 F2 Bb2 C3
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        for e in range(8):
            bass(buf, f_midi(r if e % 2 == 0 else r + 12), t0 + e * beat / 2, beat * 0.4, 0.22)
        for s16 in range(16):                # climbing 16th arps, direction flips
            seq = [69, 71, 72, 76] if b % 2 == 0 else [76, 72, 71, 69]
            pluck(buf, f_midi(seq[s16 % 4] + (12 if (s16 // 4) % 2 else 0)),
                  t0 + s16 * beat / 4, amp=0.048,
                  pan=(-0.7 if s16 % 2 else 0.7), decay=14.0, dur=0.22)
        kick(buf, t0, 0.45); kick(buf, t0 + 2 * beat, 0.45)
        for e in range(8):
            hat(buf, t0 + e * beat / 2 + beat / 4, 0.045)
        pad_scaled(buf, [f_midi(m) for m in F_LYD[:4]], t0, bar * 0.95, 0.07 if full else 0.045)
        if full:
            snare(buf, t0 + beat, 0.28); snare(buf, t0 + 3 * beat, 0.28)
            bell(buf, f_midi(83), t0, amp=0.07)                 # B5 — the #4 shines
            if b % 2 == 1:
                bell(buf, f_midi(79), t0 + 2 * beat, amp=0.06, pan=0.5)

def boss_prism_a(buf, loop_s): _boss_prism(buf, loop_s, False)
def boss_prism_b(buf, loop_s): _boss_prism(buf, loop_s, True)

# Choir — D Ionian, 128 BPM: cathedral organ; whole-note bell chords, no
# hats, snare only in the full mix. The choir sings in parallel sixths.
D_MAJ = [50, 54, 57, 62]     # D3 F#3 A3 D4
B_MIN = [47, 50, 54, 59]     # B2 D3 F#3 B3
G_MAJ7 = [43, 47, 50, 55]    # G2 B2 D3 G3
A_MAJ7 = [45, 49, 52, 57]    # A2 C#3 E3 A3

def _boss_choir(buf, loop_s, full):
    bpm = 128.0; beat = 60 / bpm; bar = 4 * beat
    roots = [38, 38, 43, 33]                 # D2 D2 G2 A1
    chords = [D_MAJ, B_MIN, G_MAJ7, A_MAJ7]
    for b in range(8):
        t0 = b * bar
        r = roots[b % 4]
        bass(buf, f_midi(r), t0, bar * 0.9, 0.24)      # one drone per bar
        kick(buf, t0, 0.4)
        pad_scaled(buf, [f_midi(m) for m in chords[b % 4]], t0, bar * 0.95,
                   0.11 if full else 0.07)
        # parallel sixths: the chord's top tone + its third above
        top = chords[b % 4][3]
        bell(buf, f_midi(top + 12), t0, amp=0.09, pan=-0.5)
        bell(buf, f_midi(top + 16), t0 + 2 * beat, amp=0.08, pan=0.5)
        if full:
            snare(buf, t0 + 2 * beat, 0.2)
            for k in range(4):               # slow processional plucks
                pluck(buf, f_midi(chords[b % 4][k] + 24), t0 + k * beat,
                      amp=0.06, pan=-0.4 if k % 2 else 0.4, decay=4.0, dur=0.9)
            if b % 4 == 3:
                siren(buf, f_midi(62), f_midi(69), t0 + 2 * beat, bar / 2, amp=0.05)

def boss_choir_a(buf, loop_s): _boss_choir(buf, loop_s, False)
def boss_choir_b(buf, loop_s): _boss_choir(buf, loop_s, True)

# Monolith Null — E Phrygian, 96 BPM: a dirge. One low drone, bell tolls on
# the b2 (F), and a slow siren under everything. The erasure approaches.
E_DRONE = [40, 47, 52]       # E2 B2 E3
F_MAJ3 = [53, 56, 60]        # F3 A3 C4 — the Phrygian b2 stab

def _boss_monolith(buf, loop_s, full):
    bpm = 96.0; beat = 60 / bpm; bar = 4 * beat
    for b in range(8):
        t0 = b * bar
        bass(buf, f_midi(28), t0, bar * 0.98, 0.3)     # E1 floor drone
        bass(buf, f_midi(40), t0, bar * 0.9, 0.18)
        pad_scaled(buf, [f_midi(m) for m in E_DRONE], t0, bar * 0.95,
                   0.06 if full else 0.04)
        kick(buf, t0, 0.55)
        if b % 2 == 1:
            bell(buf, f_midi(53), t0 + 2 * beat, amp=0.1)   # the F tolls
        if full:
            snare(buf, t0 + 2 * beat, 0.24)
            pad_scaled(buf, [f_midi(m) for m in F_MAJ3], t0 + 2 * beat, beat * 1.8, 0.07)
            if b % 4 == 3:
                siren(buf, f_midi(40), f_midi(39), t0, bar, amp=0.06)  # semitone collapse

def boss_monolith_a(buf, loop_s): _boss_monolith(buf, loop_s, False)
def boss_monolith_b(buf, loop_s): _boss_monolith(buf, loop_s, True)

# --- Lobby / hangar theme ----------------------------------------------------
# The out-of-combat home track (title screen + hangar): no kick, no snare —
# just a warm sub drone, slow seventh-chord pads and sparse bells/plucks that
# breathe. Calm counterpoint to the combat movements; re-enters whenever the
# player is in a menu, so it must never feel urgent.
# Cmaj7 | Am7 | Fmaj7 | Gsus — 72 BPM, 4 bars (~13.3 s loop).
LOBBY_CHORDS = [Cmaj7, Am7, Fmaj7, Gsus]
LOBBY_ROOTS = [36, 33, 29, 31]   # C2 A1 F1 G1

def lobby_track(buf, loop_s):
    bpm = 72.0; beat = 60 / bpm; bar = 4 * beat
    for b in range(4):
        t0 = b * bar
        ch = LOBBY_CHORDS[b % 4]
        bass(buf, f_midi(LOBBY_ROOTS[b % 4]), t0, bar * 0.98, 0.20)  # warm floor
        pad_scaled(buf, [f_midi(m) for m in ch], t0, bar * 0.98, 0.12)
        # sparse bell answers on the off-beats, panned wide
        bell(buf, f_midi(ch[3] + 12), t0 + 1.5 * beat, amp=0.075, pan=-0.55)
        fifth = ch[4] if len(ch) > 4 else ch[0] + 24   # Gsus lists no 5th tone
        bell(buf, f_midi(fifth + 12), t0 + 3.0 * beat, amp=0.065, pan=0.55)
        # a slow pluck melody drifting between chord tones
        pluck(buf, f_midi(ch[1] + 24), t0 + 0.5 * beat, amp=0.055, pan=0.3,
              decay=3.0, dur=1.2)
        if b % 2 == 1:
            pluck(buf, f_midi(ch[2] + 24), t0 + 2.5 * beat, amp=0.05,
                  pan=-0.35, decay=3.0, dur=1.2)

def lobby_a(buf, loop_s): lobby_track(buf, loop_s)

def _render_lobby():
    render(lobby_track, 4 * 4 * 60 / 72.0, r"C:\wave-game\assets\music\lobby.wav")

if __name__ == "__main__":
    import sys
    if "lobby" in sys.argv:
        _render_lobby()
    # Movements are already on disk — only re-render when intentionally changed:
    # render(m0_drift,  14 * 4 * 60 / 82.0,  r"C:\wave-game\assets\music\movement_0.wav")
    # render(m1_pulse,  18 * 4 * 60 / 106.0, r"C:\wave-game\assets\music\movement_1.wav")
    # render(m2_storm,  20 * 4 * 60 / 124.0, r"C:\wave-game\assets\music\movement_2.wav")
    # render(m3_bloom,  16 * 4 * 60 / 94.0,  r"C:\wave-game\assets\music\movement_3.wav")
    S_LOOP = 8 * 4 * 60 / 138.0   # Solstice: 8 bars @ 138
    M_LOOP = 8 * 4 * 60 / 152.0   # Merkaba:  8 bars @ 152
    A_LOOP = 8 * 4 * 60 / 144.0   # Aegis:    8 bars @ 144
    render(boss_solstice_a, S_LOOP, r"C:\wave-game\assets\music\boss_1_a.wav")
    render(boss_solstice_b, S_LOOP, r"C:\wave-game\assets\music\boss_1_b.wav")
    render(boss_merkaba_a, M_LOOP, r"C:\wave-game\assets\music\boss_2_a.wav")
    render(boss_merkaba_b, M_LOOP, r"C:\wave-game\assets\music\boss_2_b.wav")
    render(boss_aegis_a, A_LOOP, r"C:\wave-game\assets\music\boss_3_a.wav")
    render(boss_aegis_b, A_LOOP, r"C:\wave-game\assets\music\boss_3_b.wav")
    H_LOOP = 8 * 4 * 60 / 146.0   # Hydra:    8 bars @ 146
    T_LOOP = 8 * 4 * 60 / 112.0   # Titan:    8 bars @ 112
    P_LOOP = 8 * 4 * 60 / 158.0   # Prism:    8 bars @ 158
    C_LOOP = 8 * 4 * 60 / 128.0   # Choir:    8 bars @ 128
    N_LOOP = 8 * 4 * 60 / 96.0    # Monolith: 8 bars @ 96
    render(boss_hydra_a, H_LOOP, r"C:\wave-game\assets\music\boss_4_a.wav")
    render(boss_hydra_b, H_LOOP, r"C:\wave-game\assets\music\boss_4_b.wav")
    render(boss_titan_a, T_LOOP, r"C:\wave-game\assets\music\boss_5_a.wav")
    render(boss_titan_b, T_LOOP, r"C:\wave-game\assets\music\boss_5_b.wav")
    render(boss_prism_a, P_LOOP, r"C:\wave-game\assets\music\boss_6_a.wav")
    render(boss_prism_b, P_LOOP, r"C:\wave-game\assets\music\boss_6_b.wav")
    render(boss_choir_a, C_LOOP, r"C:\wave-game\assets\music\boss_7_a.wav")
    render(boss_choir_b, C_LOOP, r"C:\wave-game\assets\music\boss_7_b.wav")
    render(boss_monolith_a, N_LOOP, r"C:\wave-game\assets\music\boss_8_a.wav")
    render(boss_monolith_b, N_LOOP, r"C:\wave-game\assets\music\boss_8_b.wav")
