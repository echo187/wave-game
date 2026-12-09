class_name Sfx
extends RefCounted
#
# Synthesized sound effects. Each function renders a short PCM clip.

const RATE := 44100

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

# Laser zap: fast sine sweep down with a click transient
static func shoot() -> AudioStreamWAV:
	var n := int(RATE * 0.11)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(1500.0, 220.0, t)
		phase += TAU * freq / float(RATE)
		var env := pow(1.0 - t, 1.6)
		out[i] = sin(phase) * env * 0.75 + (randf_range(-1.0, 1.0) if i < 20 else 0.0) * 0.15
	return _stream(out)

# Explosion: noise through a falling low-pass, heavy decay
static func boom() -> AudioStreamWAV:
	var n := int(RATE * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(1600.0, 70.0, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		out[i] = lp * pow(1.0 - t, 2.2) * 1.4
	return _stream(out)

# Wall break: short noise crack + high tick
static func break_hit() -> AudioStreamWAV:
	var n := int(RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * 2400.0 / float(RATE)
		out[i] = randf_range(-1.0, 1.0) * (1.0 - t) * 0.45 + sin(phase) * (1.0 - t) * 0.55
	return _stream(out)

# Power-up: rising triangle arpeggio C5 G5 C6
static func powerup() -> AudioStreamWAV:
	var notes := [523.25, 783.99, 1046.5]
	var per := int(RATE * 0.09)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per]
		var tt := float(i % per) / float(per)
		var env := minf(tt * 10.0, 1.0) * (1.0 - tt * 0.6)
		var tri := 2.0 * absf(2.0 * (float(i) * f / float(RATE) - floor(float(i) * f / float(RATE) + 0.5)) - 1.0)
		out[i] = tri * env * 0.45
	return _stream(out)

# Essence pickup: bright rising two-note ding (A5 -> E6, bell-like)
static func essence() -> AudioStreamWAV:
	var n := int(RATE * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := (1.0 - t) * (1.0 - t)
		p1 += TAU * 880.0 / float(RATE)
		p2 += TAU * 1320.0 / float(RATE)
		out[i] = (sin(p1) * 0.5 + sin(p2) * 0.4 + sin(p2 * 2.0) * 0.15) * env * 0.55
	return _stream(out)

# Enemy shot: short descending blip (the star nova's fire)
static func enemy_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.10)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := 1.0 - t
		phase += TAU * (520.0 - 300.0 * t) / float(RATE)
		out[i] = sin(phase) * env * 0.22
	return _stream(out)

# Denied: short low buzz (can't afford / maxed)
static func denied() -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * 110.0 / float(RATE)
		var env := (1.0 - t)
		out[i] = (sin(phase) * 0.5 + sin(phase * 1.5) * 0.3) * env * 0.4
	return _stream(out)

# Pickup whoosh: rising noise sweep + rising sine, snappy up-and-down envelope
static func pickup_whoosh() -> AudioStreamWAV:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(400.0, 4200.0, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		phase += TAU * lerpf(300.0, 1400.0, t) / float(RATE)
		var env := sin(t * PI)
		out[i] = (lp * 0.5 + sin(phase) * 0.5) * env * 0.6
	return _stream(out)

# Level-up: rising sine run A4 C5 E5 A5
static func levelup() -> AudioStreamWAV:
	var notes := [440.0, 554.37, 659.25, 880.0]
	var per := int(RATE * 0.13)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per]
		var tt := float(i % per) / float(per)
		var env := minf(tt * 12.0, 1.0) * (1.0 - tt * 0.4)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Crash: long noise + falling saw
static func crash() -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(1100.0, 50.0, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		var freq := lerpf(150.0, 28.0, t)
		phase += TAU * freq / float(RATE)
		var frac: float = fposmod(phase, 1.0)
		var saw: float = frac * 2.0 - 1.0
		out[i] = (lp * 0.9 + saw * 0.35) * pow(1.0 - t, 1.4)
	return _stream(out)

# Dash: quick whoosh (bandpassed noise sweep up)
static func dash() -> AudioStreamWAV:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		var fc := lerpf(400.0, 2400.0, t)
		var a := 1.0 - exp(-TAU * fc / float(RATE))
		lp += a * (x - lp)
		out[i] = lp * sin(t * PI) * 1.1
	return _stream(out)

# Buy: coin-like double blip
static func buy() -> AudioStreamWAV:
	var notes := [880.0, 1318.5]
	var per := int(RATE * 0.07)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per]
		var tt := float(i % per) / float(per)
		var env := minf(tt * 15.0, 1.0) * (1.0 - tt * 0.5)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Charge ready: bright double blip (lock-in)
static func charge_ready() -> AudioStreamWAV:
	var notes := [1046.5, 1567.98]
	var per := int(RATE * 0.06)
	var n := per * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f: float = notes[i / per]
		var tt := float(i % per) / float(per)
		var env := minf(tt * 12.0, 1.0) * (1.0 - tt * 0.5)
		out[i] = sin(TAU * f * float(i % per) / float(RATE)) * env * 0.5
	return _stream(out)

# Combo tick: very short bright blip. Kept short (~55ms) and quiet because it fires on
# every single kill; the rising PITCH is applied by the caller via pitch_scale, so this is
# rendered at a base note and pitched up as the chain grows.
static func combo() -> AudioStreamWAV:
	var n := int(RATE * 0.055)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var f := 880.0   # A5 - pitched up per chain step by main.gd
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * (f * (1.0 + t * 0.35)) / float(RATE)   # slight upward chirp
		var env := pow(1.0 - t, 2.2) * minf(t * 30.0, 1.0)   # fast attack, snappy tail
		out[i] = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.25) * env * 0.5
	return _stream(out)

# Charge shot: heavy falling zap (saw sweep) + noise crack
static func charge_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(2200.0, 90.0, t * t)
		phase += TAU * freq / float(RATE)
		var frac: float = fposmod(phase, 1.0)
		var saw: float = frac * 2.0 - 1.0
		var x := randf_range(-1.0, 1.0)
		var a := 1.0 - exp(-TAU * 3000.0 / float(RATE))
		lp += a * (x - lp)
		var env := pow(1.0 - t, 1.3)
		out[i] = (saw * 0.55 + lp * 0.8) * env
	return _stream(out)
