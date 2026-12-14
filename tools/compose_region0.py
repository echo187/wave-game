"""N1(b): Region-0 score v1 — the handmade signature tune, expanded.

The original res://music.wav is 19.2 s mono: 8 bars @ 100 BPM of
|Am F C G| x2. This composer keeps that harmonic skeleton and tempo but
arranges it as a 16-bar (38.4 s) stereo four-act score, loop-clean via
gen_music.render's micro-fades:

  bars  0-3  A  statement  — soft pad, sparse bell motif, no drums
  bars  4-7  A' answer     — pluck arpeggios, light kick/hat, motif varied
  bars  8-11 B  lift       — fuller pads, bell melody up an octave, bass 5ths
  bars 12-15 A'' reprise   — motif quoted, then bar 15 strips to a ringing
                             E5 bell that pulls back into the loop-point Am

Output: assets/music/region0_v1.wav (installed over res://music.wav by hand
after an A/B listen; the original is archived first).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_music import (  # noqa: E402
    f_midi, pad_scaled, pluck, bell, bass, kick, hat, snare, render,
)

BPM = 100.0
BEAT = 60.0 / BPM          # 0.6 s
BAR = 4 * BEAT             # 2.4 s
BARS = 16
LOOP_S = BARS * BAR        # 38.4 s

# Chord vocabularies (pad voicings) + bass roots for |Am F C G|
AM = [57, 60, 64, 69]      # A3 C4 E4 A4
F_ = [53, 57, 60, 65]      # F3 A3 C4 F4
C_ = [55, 60, 64, 67]      # G3 C4 E4 G4  (C/E voicing, smooth voice-lead)
G_ = [55, 59, 62, 67]      # G3 B3 D4 G4
CHORDS = [AM, F_, C_, G_]
ROOTS = [45, 41, 36, 43]   # A2 F2 C2 G2
FIFTHS = [52, 48, 43, 50]  # E3 C3 G2 D3

# --- melody event grids: (bar, beat, midi, dur_beats, voice) ----------------
MOTIF_A = [   # statement, bells only
    (0, 0.0, 76, 2.0, "bell"), (0, 2.0, 72, 1.0, "bell"), (0, 3.0, 74, 1.0, "bell"),
    (1, 0.0, 72, 1.5, "bell"), (1, 2.0, 69, 2.0, "bell"),
    (2, 0.0, 76, 1.0, "bell"), (2, 1.0, 79, 1.0, "bell"), (2, 2.0, 76, 2.0, "bell"),
    (3, 0.0, 74, 2.0, "bell"), (3, 2.0, 71, 2.0, "bell"),
]
MOTIF_AP = [  # answer: 8th-note pluck lead-ins + bell targets
    (4, 0.0, 72, 0.5, "p"), (4, 0.5, 76, 0.5, "p"), (4, 1.0, 79, 1.0, "p"),
    (4, 2.0, 76, 2.0, "bell"),
    (5, 0.0, 69, 0.5, "p"), (5, 0.5, 72, 0.5, "p"), (5, 1.0, 77, 1.0, "p"),
    (5, 2.0, 77, 2.0, "bell"),
    (6, 0.0, 76, 0.5, "p"), (6, 0.5, 79, 0.5, "p"), (6, 1.0, 83, 1.0, "p"),
    (6, 2.0, 79, 2.0, "bell"),
    (7, 0.0, 74, 0.5, "p"), (7, 0.5, 71, 0.5, "p"), (7, 1.0, 74, 1.0, "p"),
    (7, 2.0, 74, 2.0, "bell"),
]
MOTIF_B = [   # lift: high bells
    (8, 0.0, 79, 1.5, "bell"), (8, 2.0, 81, 2.0, "bell"),
    (9, 0.0, 77, 1.5, "bell"), (9, 2.0, 72, 2.0, "bell"),
    (10, 0.0, 79, 1.5, "bell"), (10, 2.0, 76, 2.0, "bell"),
    (11, 0.0, 74, 1.5, "bell"), (11, 2.0, 71, 2.0, "bell"),
]
MOTIF_APP = [ # reprise quote (bars 12-13) + winding down (14) + resolve (15)
    (12, 0.0, 76, 2.0, "bell"), (12, 2.0, 72, 1.0, "bell"), (12, 3.0, 74, 1.0, "bell"),
    (13, 0.0, 72, 1.5, "bell"), (13, 2.0, 69, 2.0, "bell"),
    (14, 0.0, 74, 2.0, "p"), (14, 2.0, 71, 2.0, "p"),
    (15, 0.0, 69, 1.0, "bell"), (15, 1.0, 72, 1.0, "bell"), (15, 2.0, 76, 1.9, "bell"),
]


def score(buf, loop_s):
    for b in range(BARS):
        ci = b % 4
        t0 = b * BAR
        pad = CHORDS[ci]

        # --- pads: section-dependent fullness, always releasing before bar end
        if b < 4:
            amp = 0.085
        elif b < 8:
            amp = 0.10
        elif b < 12:
            amp = 0.13
        elif b < 14:
            amp = 0.11
        else:
            amp = 0.07
        pad_scaled(buf, [f_midi(m) for m in pad], t0, BAR * 0.96, amp)

        # --- bass: root on 1; fifths enter in the B section; bar 15 rings A
        if b < 15:
            bass(buf, f_midi(ROOTS[ci]), t0, BEAT * 3.4, 0.19)
            if 8 <= b < 12:
                bass(buf, f_midi(FIFTHS[ci]), t0 + 2 * BEAT, BEAT * 1.6, 0.13)
        else:
            bass(buf, f_midi(33), t0, BEAT * 3.8, 0.20)   # A1 resolve

        # --- drums per section
        if 4 <= b < 14:
            kick(buf, t0, 0.26 if b < 8 else 0.38)
            kick(buf, t0 + 2 * BEAT, 0.22 if b < 8 else 0.34)
            for hb in (1.0, 2.0, 3.0):
                hat(buf, t0 + hb * BEAT, 0.032 if b < 8 else 0.045)
            if b >= 8:
                snare(buf, t0 + 2 * BEAT, 0.15)
        if b == 11:   # fill into the reprise: three snare taps on beat 3
            for k, off in enumerate((0.0, 0.5, 0.75)):
                snare(buf, t0 + 2 * BEAT + off * BEAT, 0.12 + 0.05 * k)

        # --- arpeggio sparkle in A'/B (chord-tone 8ths, alternating pan)
        if 4 <= b < 12 and b not in (7, 11):
            for k, off in enumerate((0.5, 1.5, 2.5, 3.5)):
                note = pad[(b + k) % len(pad)] + 12
                pluck(buf, f_midi(note), t0 + off * BEAT, amp=0.055,
                      pan=(-0.45 if k % 2 else 0.45), decay=5.0)

    # --- melody events
    for bar, beat, midi, dur, voice in (MOTIF_A + MOTIF_AP + MOTIF_B + MOTIF_APP):
        t = bar * BAR + beat * BEAT
        d = dur * BEAT
        if voice == "bell":
            bell(buf, f_midi(midi), t, amp=0.115, pan=0.15 if bar % 2 else -0.15)
        else:
            pluck(buf, f_midi(midi), t, amp=0.10, dur=min(d, 0.9),
                  pan=-0.2 if bar % 2 else 0.2, decay=4.5)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else r"C:\wave-game\assets\music\region0_v1.wav"
    render(score, LOOP_S, out)
