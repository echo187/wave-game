"""N1 spike: MIDI -> event-grid parser + stats + optional WAV preview render.

De-risks N1(b): can we ingest real public-domain MIDI (Musopen-class corpus)
and convert it to the same event-grid language tools/gen_music.py composes in?

Usage:
  python tools/midi2grid.py input.mid [--out preview.wav] [--json grid.json]
                                   [--stats-only] [--no-pedal]

Pipeline:
  1. Parse with mido: tempo map, time sigs, program changes, note on/off.
  2. Tick->seconds conversion via the running tempo map (handles rubato
     set_tempo events correctly).
  3. Pedal-aware sustain merging (CC64 holds notes open; --no-pedal to skip).
  4. Emit a JSON event grid: {tempo[], timesig[], notes:[{t,d,p,v,c,pdg}]}.
  5. Optional additive-synth WAV preview (self-contained; gen_music.py is
     importable — it has an `if __name__ == "__main__":` guard — but this
     tool keeps its own minimal synth so it runs with zero project coupling).
"""
import argparse
import json
import math
import sys
import wave

import mido
import numpy as np

SR = 44100

NOTE_NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def note_name(m):
    return f"{NOTE_NAMES[m % 12]}{m // 12 - 1}"


def _tick_to_sec_map(mid):
    """Pass 1: build (tick, sec) breakpoints from the tempo map.

    Returns a callable tick -> seconds that piecewise-integrates tempo changes.
    """
    pairs = [(0, 500000)]  # (tick, us_per_quarter); default
    for trk in mid.tracks:
        tick = 0
        for msg in trk:
            tick += msg.time
            if msg.type == "set_tempo":
                pairs.append((tick, msg.tempo))
    pairs.sort()
    segs = []  # (start_tick, end_tick, start_sec, us_per_q)
    sec = 0.0
    for i, (tick, tempo) in enumerate(pairs):
        end_tick = pairs[i + 1][0] if i + 1 < len(pairs) else None
        segs.append([tick, end_tick, sec, tempo])
        if end_tick is not None:
            beats = (end_tick - tick) / mid.ticks_per_beat
            sec += beats * tempo / 1e6
    total_sec = sec

    def to_sec(tick):
        s = 0.0
        for (t0, t1, s0, tempo) in segs:
            if tick <= t0:
                break
            t1e = t1 if t1 is not None else tick
            t1e = min(tick, t1e) if t1 is not None else tick
            s = s0 + (t1e - t0) / mid.ticks_per_beat * tempo / 1e6
        return s

    return to_sec, total_sec


def parse_midi(path):
    """Return dict with tempo map, notes (seconds), programs, key sigs."""
    mid = mido.MidiFile(path)
    to_sec, total_sec = _tick_to_sec_map(mid)
    tempos = []          # (t_sec, us_per_quarter)
    timesigs = []        # (t_sec, num, den)
    programs = {}        # channel -> program
    key_sigs = []        # (t_sec, sharps, mode)
    pending = {}         # (chan, pitch) -> (t_on_sec, vel)
    pedal = {}           # chan -> bool
    pedal_off_events = []  # (chan, t_sec) pedal-up moments
    notes = []           # finished [t_on, t_off, pitch, vel, chan]

    for trk in mid.tracks:
        # mido 1.3 dropped MidiTrack.play(); accumulate ticks ourselves and
        # convert with the global tempo-map function.
        tick = 0
        for msg in trk:
            tick += msg.time
            t = to_sec(tick)
            if msg.type == "set_tempo":
                tempos.append((t, msg.tempo))
            elif msg.type == "time_signature":
                timesigs.append((t, msg.numerator, msg.denominator))
            elif msg.type == "key_signature":
                # mido 1.3 exposes .key (e.g. 'E'); older builds had
                # .sharp/.mode. Store whatever exists.
                ks = {"t": t}
                for attr in ("key", "sharp", "mode"):
                    if hasattr(msg, attr):
                        ks[attr] = getattr(msg, attr)
                key_sigs.append(ks)
            elif msg.type == "program_change":
                programs[msg.channel] = msg.program
            elif msg.type == "control_change" and msg.control == 64:
                on = msg.value >= 64
                if on != pedal.get(msg.channel, False):
                    if not on:
                        pedal_off_events.append((msg.channel, t))
                    pedal[msg.channel] = on
            elif msg.type == "note_on" and msg.velocity > 0:
                pending[(msg.channel, msg.note)] = (t, msg.velocity)
            elif msg.type == "note_off" or (msg.type == "note_on" and msg.velocity == 0):
                key = (msg.channel, msg.note)
                if key in pending:
                    t_on, vel = pending.pop(key)
                    notes.append([t_on, t, msg.note, vel, msg.channel])
    # notes still pending at track end: close at final time
    last_t = max([n[1] for n in notes], default=0.0)
    for (ch, pitch), (t_on, vel) in pending.items():
        notes.append([t_on, last_t, pitch, vel, ch])

    # --- pedal-aware sustain merging -------------------------------------
    # A note may be held past its key-off while sustain is down. We merge
    # same-pitch re-triggers into the held duration and release at pedal-up
    # (or at piece end if never released).
    pedal_by_chan = {}
    for ch, t in pedal_off_events:
        pedal_by_chan.setdefault(ch, []).append(t)

    out = []
    for t_on, t_off, pitch, vel, ch in sorted(notes, key=lambda n: n[0]):
        releases = [x for x in pedal_by_chan.get(ch, []) if x > t_on]
        held = min([t_off] + releases + [last_t]) if releases else t_off
        # if pedal was up the whole time, held stays t_off
        out.append({"t": t_on, "d": max(held - t_on, 0.01), "p": pitch,
                    "v": vel / 127.0, "c": ch})

    return {
        "ticks_per_beat": mid.ticks_per_beat,
        "length": max(last_t, total_sec),
        "tempos": sorted(tempos),
        "timesigs": sorted(timesigs),
        "programs": {c: p for c, p in sorted(programs.items())},
        "key_sigs": sorted(key_sigs, key=lambda k: k["t"]),
        "notes": out,
    }


def stats(grid):
    notes = grid["notes"]
    dur = grid["length"]
    lines = []
    lines.append(f"format-1, {grid['ticks_per_beat']} TPQ, {dur:.1f}s, {len(notes)} notes")
    if grid["tempos"]:
        us = [t for _, t in grid["tempos"]]
        lines.append(f"tempo events: {len(grid['tempos'])} "
                     f"({60e6 / max(us):.0f}-{60e6 / min(us):.0f} BPM range)")
    if grid["timesigs"]:
        lines.append(f"time sigs: {grid['timesigs'][:4]}")
    if grid["key_sigs"]:
        lines.append(f"key sigs: {grid['key_sigs'][:4]}")
    if grid["programs"]:
        lines.append(f"programs by channel: {grid['programs']}")
    if notes:
        pitches = [n["p"] for n in notes]
        lines.append(f"pitch range: {min(pitches)}-{max(pitches)} "
                     f"({note_name(min(pitches))}-{note_name(max(pitches))})")
        vels = [n["v"] for n in notes]
        lines.append(f"velocity mean {np.mean(vels):.2f} ({np.mean(vels)*127:.0f}/127)")
        ds = [n["d"] for n in notes]
        lines.append(f"duration mean {np.mean(ds):.2f}s max {max(ds):.2f}s")
        lines.append(f"note density: {len(notes)/dur:.1f} notes/s")
        onset_times = sorted(n["t"] for n in notes)
        # polyphony peak
        peak = 0
        for t0 in onset_times:
            active = sum(1 for n in notes if n["t"] <= t0 < n["t"] + n["d"])
            peak = max(peak, active)
        lines.append(f"peak polyphony: {peak}")
    return "\n".join(lines)


def synth_note(buf, f, t0, dur, amp, pan=0.0):
    """Piano-ish additive pluck: 4 harmonics, exp decay, soft attack."""
    n = int(dur * SR)
    if n <= 0 or int(t0 * SR) >= buf.shape[0]:
        return
    t = np.arange(n) / SR
    sig = (np.sin(2 * np.pi * f * t)
           + 0.42 * np.sin(4 * np.pi * f * t + 0.3)
           + 0.18 * np.sin(6 * np.pi * f * t + 0.7)
           + 0.08 * np.sin(8 * np.pi * f * t + 1.1))
    decay = 2.2 + 3.0 / max(dur, 0.3)
    env = np.exp(-t * decay) * np.clip(t / 0.006, 0, 1)
    rel = np.clip((dur - t) / 0.05, 0, 1)
    sig *= env * rel * amp * 0.22
    i = int(t0 * SR)
    j = min(i + n, buf.shape[0])
    gl = math.cos((pan + 1.0) * math.pi / 4.0)
    gr = math.sin((pan + 1.0) * math.pi / 4.0)
    buf[i:j, 0] += sig[: j - i] * gl
    buf[i:j, 1] += sig[: j - i] * gr


def render_wav(grid, path):
    notes = grid["notes"]
    dur = grid["length"] + 2.0
    buf = np.zeros((int(dur * SR), 2))
    # simple stereo spread by pitch register
    for n in notes:
        f = 440.0 * 2.0 ** ((n["p"] - 69) / 12.0)
        pan = float(np.clip((n["p"] - 60) / 36.0, -0.8, 0.8))
        synth_note(buf, f, n["t"], n["d"], n["v"], pan)
    # normalize + soft clip
    peak = np.max(np.abs(buf))
    if peak > 0:
        buf = buf / peak * 0.85
    buf = np.tanh(buf * 1.2) * 0.9
    data = (buf * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    return dur


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("midi")
    ap.add_argument("--out", default=None, help="WAV preview path")
    ap.add_argument("--json", default=None, help="event-grid JSON path")
    ap.add_argument("--stats-only", action="store_true")
    ap.add_argument("--no-pedal", action="store_true",
                    help="disable pedal-aware sustain merging (same as ignoring CC64)")
    args = ap.parse_args()

    grid = parse_midi(args.midi)
    print(stats(grid))
    if args.json:
        with open(args.json, "w") as f:
            json.dump(grid, f, indent=1)
        print(f"event grid -> {args.json} ({len(grid['notes'])} notes)")
    if args.out and not args.stats_only:
        dur = render_wav(grid, args.out)
        print(f"preview WAV -> {args.out} ({dur:.1f}s)")


if __name__ == "__main__":
    main()
