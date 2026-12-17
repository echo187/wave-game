class_name AudioBus
extends RefCounted
# ROADMAP item 6 — audio quality pass.
#
# Bus layout, created at runtime and IDEMPOTENT (safe across scene reloads,
# which the headless tests do constantly):
#
#   Master : EQ10 (sub trim + air lift) -> Compressor (glue) -> Limiter
#   Music  : EQ10 carve — low-mids ducked so boom()/crash() own that range,
#            slight top lift for presence over the SFX wash
#   Sfx    : 30 Hz high-pass — removes sub energy no speaker reproduces and
#            reclaims headroom for the loud layer
#
# Master chain order matters: EQ shapes what the compressor sees, the
# compressor glues overlapping SFX, the limiter is the last word so the mix
# can never clip no matter how many voices stack (max_polyphony voices add).
#
# Trims: music.wav was already at -7 dB on its player; the bus trim pushes it
# further behind the SFX so gameplay always reads on top. SFX sources are
# peak-clamped in Sfx._stream, so the bus trim is deliberately small.

const MUSIC_BUS := "Music"
const SFX_BUS := "Sfx"
const MUSIC_TRIM_DB := -3.0
const SFX_TRIM_DB := -1.5
const LIMITER_CEILING_DB := -1.0    # 1 dB headroom: nothing can clip
const LIMITER_THRESHOLD_DB := -4.0
const COMP_THRESHOLD_DB := -12.0
const COMP_RATIO := 3.0
const COMP_RELEASE_MS := 250.0
const SFX_HIGHPASS_HZ := 30.0
# ROADMAP #34: sidechain duck under boss stingers. The Sfx bus dips for a
# short window when a boss entrance/phase stinger lands, then releases back to
# its slider base. Constants + pure math live here; main owns the timer.
const SFX_DUCK_DB := -5.0
const SFX_DUCK_TIME := 1.4
const SFX_DUCK_MIN_DB := -18.0

static func sfx_duck_curve(duck_left: float, dur: float, depth_db: float) -> float:
	if duck_left <= 0.0 or dur <= 0.0 or depth_db >= 0.0:
		return 0.0
	var d := maxf(depth_db, SFX_DUCK_MIN_DB)
	var k := clampf(duck_left / dur, 0.0, 1.0)
	return d * k

static func sfx_bus_db(base_db: float, duck_left: float, dur: float, depth_db: float) -> float:
	return base_db + sfx_duck_curve(duck_left, dur, depth_db)

# Music EQ10 carve (band property names verified against the 4.7 API).
const MUSIC_EQ := {
	"band_db/31_hz": -6.0, "band_db/62_hz": -4.0, "band_db/125_hz": -3.0,
	"band_db/250_hz": -2.0, "band_db/500_hz": 0.0, "band_db/1000_hz": 0.0,
	"band_db/2000_hz": 0.0, "band_db/4000_hz": 1.0, "band_db/8000_hz": 1.5,
	"band_db/16000_hz": 1.0,
}
# Master EQ10: barely-there house curve (sub rumble out, a touch of air).
const MASTER_EQ := {
	"band_db/31_hz": -2.0, "band_db/16000_hz": 1.0,
}

static func bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)

static func _apply_eq(eq: AudioEffectEQ10, curve: Dictionary) -> void:
	for k in curve:
		eq.set(k, curve[k])

static func setup() -> void:
	# --- Master: EQ10 > Compressor > Limiter (guard: build once) ---
	var mi := AudioServer.get_bus_index("Master")
	if mi >= 0 and AudioServer.get_bus_effect_count(mi) == 0:
		var eq := AudioEffectEQ10.new()
		_apply_eq(eq, MASTER_EQ)
		AudioServer.add_bus_effect(mi, eq)
		var comp := AudioEffectCompressor.new()
		comp.threshold = COMP_THRESHOLD_DB
		comp.ratio = COMP_RATIO
		comp.release_ms = COMP_RELEASE_MS
		AudioServer.add_bus_effect(mi, comp)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = LIMITER_CEILING_DB
		lim.threshold_db = LIMITER_THRESHOLD_DB
		AudioServer.add_bus_effect(mi, lim)
	# --- Music bus ---
	if AudioServer.get_bus_index(MUSIC_BUS) < 0:
		var idx := AudioServer.get_bus_count()
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, MUSIC_BUS)
		AudioServer.set_bus_send(idx, "Master")
		var meq := AudioEffectEQ10.new()
		_apply_eq(meq, MUSIC_EQ)
		AudioServer.add_bus_effect(idx, meq)
		AudioServer.set_bus_volume_db(idx, MUSIC_TRIM_DB)
	# --- Sfx bus ---
	if AudioServer.get_bus_index(SFX_BUS) < 0:
		var idx2 := AudioServer.get_bus_count()
		AudioServer.add_bus(idx2)
		AudioServer.set_bus_name(idx2, SFX_BUS)
		AudioServer.set_bus_send(idx2, "Master")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = SFX_HIGHPASS_HZ
		AudioServer.add_bus_effect(idx2, hp)
		AudioServer.set_bus_volume_db(idx2, SFX_TRIM_DB)
