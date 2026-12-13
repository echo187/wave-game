"""Render the adaptive "heat" stems for the movement tracks (M1, ROADMAP).

A heat stem is the SAME movement -- identical tempo, chord loop and loop
length -- with a hotter arrangement (four-on-the-floor kick, 2+4 snare, 16th
hats, driving 16th arp, siren stabs). main.gd crossfades base -> heat on a
danger score, so sample-exact loop lengths are mandatory (same contract as the
boss a/b patterns). Run:  python tools/gen_music_heat.py
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_music as G


def heat_track(kick_amp=0.48, snare_half=False, siren_every=4,
               siren_f=(990.0, 740.0), arp_amp=0.05, pad_amp=0.075):
    """Factory: returns a movement-shaped heat arrangement function."""
    def fn(buf, loop_s, bpm, chords):
        beat = 60.0 / bpm
        bar = 4 * beat
        nb = int(loop_s // bar)
        for b in range(nb):
            ch = chords[b % len(chords)]
            t0 = b * bar
            G.pad_scaled(buf, [G.f_midi(m) for m in ch[:3]], t0, bar * 0.98, pad_amp)
            for e in range(8):  # driving 8th bass (same groove family as m1/m2)
                m = ch[0] - 12 if e % 4 != 3 else ch[2] - 12
                G.bass(buf, G.f_midi(m), t0 + e * beat / 2, beat * 0.46, 0.25)
            for e in range(4):  # four-on-the-floor kick
                G.kick(buf, t0 + e * beat, kick_amp)
            if snare_half:      # 94 BPM bloom: half-time snare keeps the sway
                G.snare(buf, t0 + 2 * beat, 0.24)
            else:               # 2 + 4 backbeat
                G.snare(buf, t0 + beat, 0.26)
                G.snare(buf, t0 + 3 * beat, 0.26)
            for s in range(16):  # 16th hats, accented on the beat
                G.hat(buf, t0 + s * beat / 4, 0.055 if s % 4 == 0 else 0.038)
            for s in range(16):  # 16th-note arp pluck, wide pan, second half up an octave
                note = ch[s % len(ch)] + 12 + (12 if s >= 8 else 0)
                G.pluck(buf, G.f_midi(note), t0 + s * beat / 4, amp=arp_amp,
                        dur=0.22, pan=-0.4 if s % 2 else 0.4, decay=10.0)
            if siren_every and b % siren_every == siren_every - 1:
                G.siren(buf, siren_f[0], siren_f[1], t0 + 3.5 * beat, 0.45 * beat, 0.05)
    return fn


M = r"C:\wave-game\assets\music"

if __name__ == "__main__":
    # loop lengths MUST match the base renders in gen_music.py sample-exactly
    l1 = 18 * 4 * 60 / 106.0   # movement_1: pulse,    106 BPM, Am7 Fmaj7 Cmaj7 Gsus
    l2 = 20 * 4 * 60 / 124.0   # movement_2: storm,    124 BPM, Em C D Gsus
    l3 = 16 * 4 * 60 / 94.0    # movement_3: bloom,     94 BPM, Fmaj7 Gsus Am7 Cmaj7

    def mk(bpm, chords, **kw):
        inner = heat_track(**kw)
        return lambda buf, loop_s: inner(buf, loop_s, bpm, chords)

    G.render(mk(106.0, [G.Am7, G.Fmaj7, G.Cmaj7, G.Gsus]),
             l1, os.path.join(M, "movement_1_heat.wav"))
    G.render(mk(124.0, [G.Em, G.C, G.D, G.Gsus], kick_amp=0.5, siren_every=2,
                siren_f=(1100.0, 820.0), arp_amp=0.045),
             l2, os.path.join(M, "movement_2_heat.wav"))
    G.render(mk(94.0, [G.Fmaj7, G.Gsus, G.Am7, G.Cmaj7], kick_amp=0.42,
                snare_half=True, siren_every=4, arp_amp=0.055, pad_amp=0.09),
             l3, os.path.join(M, "movement_3_heat.wav"))
    print("heat stems done")
