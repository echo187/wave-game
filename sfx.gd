class_name Sfx
extends RefCounted
#
# Synthesized sound effects. Each function renders a short PCM clip.

const RATE := 44100

# B10: re-render a fresh alternate take of a named sound (noise-based synths
# re-seed per call; `p` shifts the tonal/filter pitch). main.gd bakes these at
# setup into per-sound variant pools.
static func variant(name: String, p: float = 1.0) -> AudioStreamWAV:
	match name:
		"boom": return boom(p)
		"break": return break_hit(p)
		"hit": return hit(p)
		"pickup": return pickup_whoosh(p)
		"crash": return crash(p)
		"shoot": return shoot(p)
		"essence": return essence(p)
		_: return boom(p)

static func _stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	var buf := PackedByteArray()
	buf.resize(samples.size() * 2)
	for i in samples.size():
		buf.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 31000.0))
	s.data = buf
	return s

# B10 (T13): every synth takes an optional pitch multiplier `p` (1.0 = base).
# main.gd pre-renders timbre variants for frequent sounds and jitters pitch per
# play; explicit callers keep exact pitches.

# Laser zap: fast sine sweep down with a click transient
static func shoot(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.11)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(1500.0 * p, 220.0 * p, t)
		phase += TAU * freq / float(RATE)
		var env := pow(1.0 - t, 1.6)
		out[i] = sin(phase) * env * 0.75 + (randf_range(-1.0, 1.0) if i < 20 else 0.0) * 0.15
	return _stream(out)

# Explosion: noise through a falling low-pass, heavy decay (noise re-seeds
# per render — repeated calls already differ in texture)
static func boom(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(1600.0 * p, 70.0 * p, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		out[i] = lp * pow(1.0 - t, 2.2) * 1.4
	return _stream(out)

# Singularity unfold (#36): a low gravitational groan — detuned sub sines
# sweeping 110->30 Hz under a swelling, slowly-decaying filtered-noise bed.
static func hole(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 1.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(110.0 * p, 30.0 * p, t * t)  # sags faster near the end
		ph1 += TAU * freq / float(RATE)
		ph2 += TAU * freq * 1.007 / float(RATE)        # detune -> slow beating
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(90.0 * p, 420.0 * p, t)         # noise bed opens up
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		var trem := 0.75 + 0.25 * sin(TAU * 6.5 * t)
		var env := minf(t * 6.0, 1.0) * (1.0 - t)
		out[i] = ((sin(ph1) + sin(ph2)) * 0.5 * trem + lp * 0.55 * t) * env * 1.2
	return _stream(out)

# Singularity collapse (#36): short reverse-suck — rising pitched noise gulp
# that cuts to a soft low thump.
static func hole_collapse(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(200.0 * p, 2400.0 * p, t * t)   # gulp opens upward
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		var freq := lerpf(70.0 * p, 190.0 * p, t)
		ph += TAU * freq / float(RATE)
		var gulp := lp * t * (1.0 - t) * 2.2
		var thump := 0.0
		if t > 0.82:                                     # closing thud
			thump = sin(ph * 0.35) * (t - 0.82) / 0.18 * 0.5
		out[i] = (gulp * (1.0 if t <= 0.82 else 0.0) + thump) * 0.9
	return _stream(out)

# Wall break: short noise crack + high tick
static func break_hit(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * 2400.0 * p / float(RATE)
		out[i] = randf_range(-1.0, 1.0) * (1.0 - t) * 0.45 + sin(phase) * (1.0 - t) * 0.55
	return _stream(out)

# Blaster impact (2026-12-13): player shots landing on bosses/enemies. The
# old `break` tick (2.4 kHz sine + bare noise) read as glass clinking; this
# is a downward square "pew-thud" with a low-passed noise crack and a sub
# thump — a bolt hitting armour, not porcelain.
static func hit(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var sub := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * lerpf(420.0 * p, 90.0 * p, pow(t, 0.6)) / float(RATE)
		var sq := signf(sin(phase)) * 0.5 + sin(phase) * 0.3
		sub += TAU * lerpf(110.0 * p, 48.0 * p, t) / float(RATE)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(2600.0, 500.0, minf(1.0, t * 6.0))
		lp += (1.0 - exp(-TAU * fc / float(RATE))) * (x - lp)
		out[i] = (sq * 0.5 + sin(sub) * 0.55 + lp * 0.5) * pow(1.0 - t, 1.8) * 0.85
	return _stream(out)

# Power-up: rising triangle arpeggio C5 G5 C6
static func powerup(p: float = 1.0) -> AudioStreamWAV:
	var notes := [523.25, 783.99, 1046.5]
	var per := int(RATE * 0.09)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per] * p
		var tt := float(i % per) / float(per)
		var env := minf(tt * 10.0, 1.0) * (1.0 - tt * 0.6)
		var tri := 2.0 * absf(2.0 * (float(i) * f / float(RATE) - floor(float(i) * f / float(RATE) + 0.5)) - 1.0)
		out[i] = tri * env * 0.45
	return _stream(out)

# Shooting a powerup drop (2026-12-14): bright glass "tink" - an inharmonic
# high ping (G6 + its 1.5x partial) over a fast-decaying noise tick, so it
# reads as metal-on-crystal and never confuses with the soft pickup whoosh.
static func powshot(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var tone := sin(TAU * 1567.98 * p * t) * 0.55 + sin(TAU * 2352.0 * p * t) * 0.3 \
				+ sin(TAU * 3135.96 * p * t) * 0.15
		var tick := randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.5
		out[i] = (tone * exp(-t * 26.0) + tick) * 0.55
	return _stream(out)

# Essence pickup: bright rising two-note ding (A5 -> E6, bell-like)
static func essence(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := (1.0 - t) * (1.0 - t)
		p1 += TAU * 880.0 * p / float(RATE)
		p2 += TAU * 1320.0 * p / float(RATE)
		out[i] = (sin(p1) * 0.5 + sin(p2) * 0.4 + sin(p2 * 2.0) * 0.15) * env * 0.55
	return _stream(out)

# Enemy shot: short descending blip (the star nova's fire)
static func enemy_shot(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.10)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := 1.0 - t
		phase += TAU * p * (520.0 - 300.0 * t) / float(RATE)
		out[i] = sin(phase) * env * 0.22
	return _stream(out)

# #8 perfect-parry chime: a bright metallic clang — two detuned high sines
# (octave + fifth shimmer) under a fast bell decay, with a short noise transient
# at the front (the "catch" of the shot on the arc). Distinct from `break`
# (the dull absorb thud) so a perfect parry reads instantly.
static func parry(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph1 += TAU * 1760.0 * p / float(RATE)
		ph2 += TAU * 2637.0 * p / float(RATE)
		var env := pow(1.0 - t, 2.4)
		var click := 0.0
		if i < 12:
			click = randf_range(-1.0, 1.0) * 0.25
		out[i] = (sin(ph1) * 0.6 + sin(ph2) * 0.4) * env * 0.8 + click
	return _stream(out)

# Denied: short low buzz (can't afford / maxed)
static func denied(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * 110.0 * p / float(RATE)
		var env := (1.0 - t)
		out[i] = (sin(phase) * 0.5 + sin(phase * 1.5) * 0.3) * env * 0.4
	return _stream(out)

# Pickup whoosh: rising noise sweep + rising sine, snappy up-and-down envelope
static func pickup_whoosh(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(400.0 * p, 4200.0 * p, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		phase += TAU * lerpf(300.0 * p, 1400.0 * p, t) / float(RATE)
		var env := sin(t * PI)
		out[i] = (lp * 0.5 + sin(phase) * 0.5) * env * 0.6
	return _stream(out)

# Level-up: rising sine run A4 C5 E5 A5
static func levelup(p: float = 1.0) -> AudioStreamWAV:
	var notes := [440.0, 554.37, 659.25, 880.0]
	var per := int(RATE * 0.13)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per] * p
		var tt := float(i % per) / float(per)
		var env := minf(tt * 12.0, 1.0) * (1.0 - tt * 0.4)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Crash: long noise + falling saw
static func crash(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(1100.0 * p, 50.0 * p, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		var freq := lerpf(150.0 * p, 28.0 * p, t)
		phase += TAU * freq / float(RATE)
		var frac: float = fposmod(phase, 1.0)
		var saw: float = frac * 2.0 - 1.0
		out[i] = (lp * 0.9 + saw * 0.35) * pow(1.0 - t, 1.4)
	return _stream(out)

# N5: ship death — the deepest boom in the kit, distinct from crash(): a sub
# sine hull-collapse sweep (95->22 Hz) under a low noise blast, with a brief
# detuned groan transient (hull tearing) in the first tenth. Long 1.3 s tail.
static func ship_death(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 1.3)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	var gphase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(600.0 * p, 30.0 * p, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		var fsub := lerpf(95.0 * p, 22.0 * p, minf(t / 0.7, 1.0))
		phase += TAU * fsub / float(RATE)
		var sub := sin(phase) * pow(1.0 - t, 1.1)
		var groan := 0.0
		if t < 0.10:
			gphase += TAU * lerpf(240.0 * p, 90.0 * p, t / 0.10) / float(RATE)
			groan = sin(gphase) * (1.0 - t / 0.10) * 0.3
		out[i] = (sub * 0.85 + lp * 0.8 + groan) * pow(1.0 - t, 0.9)
	return _stream(out)

# Dash: quick whoosh (bandpassed noise sweep up)
static func dash(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(400.0 * p, 2400.0 * p, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		out[i] = lp * sin(t * PI) * 1.1
	return _stream(out)

# Buy: coin-like double blip
static func buy(p: float = 1.0) -> AudioStreamWAV:
	var notes := [880.0, 1318.5]
	var per := int(RATE * 0.07)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per] * p
		var tt := float(i % per) / float(per)
		var env := minf(tt * 15.0, 1.0) * (1.0 - tt * 0.5)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Charge ready: bright double blip (lock-in)
static func charge_ready(p: float = 1.0) -> AudioStreamWAV:
	var notes := [1046.5, 1567.98]
	var per := int(RATE * 0.06)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per] * p
		var tt := float(i % per) / float(per)
		var env := minf(tt * 12.0, 1.0) * (1.0 - tt * 0.5)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Combo tick: very short bright blip. Kept short (~55ms) and quiet because it fires on
# every single kill; the rising PITCH is applied by the caller via pitch_scale, so this is
# rendered at a base note and pitched up as the chain grows.
static func combo(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.055)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var f := 880.0   # A5 - pitched up per chain step by main.gd
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * (f * p * (1.0 + t * 0.35)) / float(RATE)   # slight upward chirp
		var env := pow(1.0 - t, 2.2) * minf(t * 30.0, 1.0)   # fast attack, snappy tail
		out[i] = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.25) * env * 0.5
	return _stream(out)

# Charge shot: heavy falling zap (saw sweep) + noise crack
static func charge_shot(p: float = 1.0) -> AudioStreamWAV:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(2200.0 * p, 90.0 * p, t * t)
		phase += TAU * freq / float(RATE)
		var frac: float = fposmod(phase, 1.0)
		var saw: float = frac * 2.0 - 1.0
		var x := randf_range(-1.0, 1.0)
		var a := 1.0 - exp(-TAU * 3000.0 * p / float(RATE))
		lp += a * (x - lp)
		var env := pow(1.0 - t, 1.3)
		out[i] = (saw * 0.55 + lp * 0.8) * env
	return _stream(out)
