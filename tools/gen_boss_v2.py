"""Render final-phase (v2) "c" boss themes for ROADMAP N1(d).

Each boss already has an "a" (drive) and "b" (full kit + lead) leitmotif with
identical loop length. Phase 3 now gets a "c" track: the same boss b
arrangement plus a darker, fuller final-phase layer (sub-bass 16ths, high
16th arp, extra hats and snare pickups). Frame lengths are copied
sample-exactly from the existing boss_<n>_b.wav so the b -> c crossfade stays
beat-clean. Run:  py tools/gen_boss_v2.py
"""
import os
import sys
import wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_music as G

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
MUSIC = os.path.normpath(os.path.join(HERE, "..", "assets", "music"))

# Per-boss identity: bpm, bar roots and a high arp pitch set in the same mode.
BOSSES = {
    1: {"bpm": 138.0, "roots": [38, 38, 43, 45], "arp": [74, 73, 69, 66], "extra_kick": False},
    2: {"bpm": 152.0, "roots": [40, 40, 41, 40], "arp": [64, 65, 67, 72], "extra_kick": False},
    3: {"bpm": 144.0, "roots": [36, 36, 39, 34], "arp": [60, 63, 65, 67], "extra_kick": True},
    4: {"bpm": 146.0, "roots": [45, 45, 43, 41], "arp": [69, 72, 75, 72], "extra_kick": False},
    5: {"bpm": 112.0, "roots": [36, 36, 44, 34], "arp": [60, 63, 67, 72], "extra_kick": True},
    6: {"bpm": 158.0, "roots": [41, 41, 46, 48], "arp": [71, 72, 76, 79], "extra_kick": False},
    7: {"bpm": 128.0, "roots": [38, 38, 43, 33], "arp": [62, 66, 69, 74], "extra_kick": True},
    8: {"bpm": 96.0, "roots": [28, 28, 28, 28], "arp": [52, 53, 59, 64], "extra_kick": True},
}

B_FUNCS = {
    1: G.boss_solstice_b,
    2: G.boss_merkaba_b,
    3: G.boss_aegis_b,
    4: G.boss_hydra_b,
    5: G.boss_titan_b,
    6: G.boss_prism_b,
    7: G.boss_choir_b,
    8: G.boss_monolith_b,
}


def _frames(path):
    with wave.open(path, "rb") as w:
        return w.getnframes()


def make_final(boss_idx):
    cfg = BOSSES[boss_idx]
    inner = B_FUNCS[boss_idx]

    def fn(buf, loop_s):
        inner(buf, loop_s)                     # full b kit is the base
        bpm = cfg["bpm"]
        beat = 60.0 / bpm
        bar = 4.0 * beat
        roots = cfg["roots"]
        arp = cfg["arp"]
        for b in range(8):
            t0 = b * bar
            r = roots[b % 4]
            # darker sub-bass 16th drive low under the existing bass
            for s in range(16):
                G.bass(buf, G.f_midi((r - 12) if s % 4 else r),
                       t0 + s * beat / 4.0, beat * 0.22, 0.085)
            # extra 16th hats for urgency
            for s in range(16):
                G.hat(buf, t0 + s * beat / 4.0, 0.026 if s % 4 else 0.04)
            # snare pickups into the next bar
            G.snare(buf, t0 + 2.5 * beat, 0.11)
            G.snare(buf, t0 + 3.5 * beat, 0.11)
            # high 16th arp in the boss's own mode
            for s in range(16):
                m = arp[s % len(arp)] + (12 if (s // 4) % 2 else 0)
                G.pluck(buf, G.f_midi(m), t0 + s * beat / 4.0, amp=0.042,
                        dur=0.2, pan=0.65 if s % 2 else -0.65, decay=12.0)
            # closing siren every 4th bar
            if b % 4 == 3:
                G.siren(buf, G.f_midi(arp[0]), G.f_midi(arp[0] - 5),
                        t0 + 2.0 * beat, bar / 2.0, amp=0.045)
            if cfg["extra_kick"] and b % 2 == 0:
                G.kick(buf, t0 + 2.0 * beat, 0.34)
    return fn


def main():
    for idx in range(1, 9):
        b_path = os.path.join(MUSIC, "boss_%d_b.wav" % idx)
        c_path = os.path.join(MUSIC, "boss_%d_c.wav" % idx)
        frames = _frames(b_path)
        # +0.25 sample keeps int(loop_s*SR) on the exact b frame count
        loop_s = (frames + 0.25) / float(SR)
        G.render(make_final(idx), loop_s, c_path)
        got = _frames(c_path)
        if got != frames:
            raise SystemExit("frame mismatch boss %d: c=%d b=%d" % (idx, got, frames))
    print("boss v2 c tracks done")


if __name__ == "__main__":
    main()
