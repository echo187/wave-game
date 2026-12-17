extends RefCounted
# B12: the MUSIC MIX's decision brain, lifted out of main.gd.
#
# main.gd keeps ALL music state (players, tracks, movement index, heat ramp,
# duck envelope, boss leitmotif slots) and every crossfade/phase-lock move -
# this script owns only the DECISIONS and the tuning constants: how dangerous
# the field feels, when the heat stem should light (Schmitt trigger), which
# movement a wave maps to, and constants shared by both sides. main.gd's
# same-named methods and constants are thin aliases, so every existing call
# site (and the whole test suite) is untouched.
#
# `game` is a back-reference to main, injected at construction.

var game  # main

# Tuning constants - main.gd aliases these (const MUSIC_VOL := MusicDirector.MUSIC_VOL ...)
const MUSIC_MOVEMENTS := 4
const MUSIC_VOL := -7.0
const MUSIC_FADE := 2.5

# M1: adaptive music intensity. Danger = on-screen enemy pressure + lost
# shield. Past the entry threshold the current movement's heat stem fades up
# over ~2 s (same tempo/chords/loop length as the base, so the crossfade is
# beat-clean); a Schmitt trigger keeps it lit until the field clearly clears.
# Boss music owns the mix while it plays.
const HEAT_ENTER := 0.55
const HEAT_EXIT := 0.30
const HEAT_RAMP := 1.6   # legacy full 0 -> 1 fade (kept for aliases/tests)
# ROADMAP #33 tuning pass: asymmetric heat ramp. The heat stem comes in a
# little faster than before when danger spikes, and lingers longer after the
# field clears so the intensity does not flicker on/off between waves.
const HEAT_ATTACK := 1.1   # seconds 0 -> 1 when heat turns on
const HEAT_RELEASE := 2.4  # seconds 1 -> 0 when the field clears

# Pure ramp step for main._update_music_heat: move toward 1/0 at the matching
# attack/release rate. Type matches the request so no main import is needed.
static func heat_step(level: float, want: bool, delta: float) -> float:
	if delta <= 0.0:
		return clampf(level, 0.0, 1.0)
	var ramp: float = HEAT_ATTACK if want else HEAT_RELEASE
	return move_toward(clampf(level, 0.0, 1.0), 1.0 if want else 0.0, delta / maxf(ramp, 0.001))

func danger(foes: int, shield_frac: float) -> float:
	return clampf(foes / 14.0, 0.0, 1.0) * 0.55 + (1.0 - clampf(shield_frac, 0.0, 1.0)) * 0.45

# --- N1(c) (ROADMAP §3b deferred v2): skill-adaptive intensity --------------
# The heat layer also reads how well the player is flying: a hot combo, lives
# intact, banked grazes and a clean no-hit stretch add a bounded bonus to the
# danger score and leave a small floor under the heat level so skilled play
# keeps the mix hot between waves. Pure helpers keep this testable.
const SKILL_DANGER_BONUS := 0.18   # max extra danger at skill = 1
const SKILL_HEAT_FLOOR := 0.35     # minimum heat level at skill = 1
const SKILL_DB_BONUS := 1.5        # extra heat-stem dB at skill = 1

# 0..1 skill measure: combo (45%), lives (20%), banked grazes (35%).
# All inputs clamp to their own bands.
static func skill_factor(combo: int, lives_left: int, grazes_banked: int) -> float:
	var c := clampf(float(combo) / 12.0, 0.0, 1.0) * 0.45
	var l := clampf(float(lives_left) / 3.0, 0.0, 1.0) * 0.20
	var g := clampf(float(grazes_banked) / 6.0, 0.0, 1.0) * 0.35
	return clampf(c + l + g, 0.0, 1.0)

# Danger score with the skill bonus layered on top of the original formula.
# danger() itself is untouched so existing tuning / tests stay pinned.
static func danger_skill(foes: int, shield_frac: float, skill: float) -> float:
	var base := clampf(foes / 14.0, 0.0, 1.0) * 0.55 + (1.0 - clampf(shield_frac, 0.0, 1.0)) * 0.45
	return clampf(base + SKILL_DANGER_BONUS * clampf(skill, 0.0, 1.0), 0.0, 1.0)

# Ramp step with the skill floor: when skill is high the heat stem lingers at
# SKILL_HEAT_FLOOR * skill even after the field clears.
static func heat_step_skill(level: float, want: bool, delta: float, skill: float) -> float:
	var lvl := heat_step(level, want, delta)
	var s := clampf(skill, 0.0, 1.0)
	if s > 0.0:
		lvl = maxf(lvl, SKILL_HEAT_FLOOR * s)
	return clampf(lvl, 0.0, 1.0)

# Heat-stem volume with the skill dB lift (never louder than MUSIC_VOL).
static func heat_volume_db(level: float, skill: float) -> float:
	var base := lerpf(-60.0, MUSIC_VOL - 4.0, clampf(level, 0.0, 1.0))
	return minf(MUSIC_VOL, base + SKILL_DB_BONUS * clampf(skill, 0.0, 1.0))

# Read the live skill measure from main (all guarded so tests / early boot work).
func current_skill() -> float:
	if game == null:
		return 0.0
	var combo := 0
	var lives := 0
	if game.get("combo") != null:
		combo = int(game.get("combo"))
	if game.get("lives") != null:
		lives = int(game.get("lives"))
	var grazes := 0
	var pl = game.get("player")
	if pl != null:
		if pl.get("phase_charges") != null:
			grazes += int(pl.get("phase_charges"))
		if pl.get("graze_meter") != null:
			grazes += int(float(pl.get("graze_meter")) / 6.0)
	return skill_factor(combo, lives, grazes)

# Schmitt trigger: true above HEAT_ENTER, false below HEAT_EXIT, else hold `prev`.
func heat_wanted(prev: bool, d: float) -> bool:
	if d >= HEAT_ENTER:
		return true
	if d <= HEAT_EXIT:
		return false
	return prev

# --- N1(d) boss themes v2: phase 3 gets a "c" final-phase rendition --------
const BOSS_PHASE3_SUFFIX := "c"

# Phase 1 -> "a" (drive), phase 2 -> "b" (full kit + lead), phase 3+ -> "c"
# (final-phase v2 layer). main tries the c path and falls back to b if missing.
static func boss_variant_for_phase(phase: int) -> String:
	if phase >= 3:
		return BOSS_PHASE3_SUFFIX
	if phase == 2:
		return "b"
	return "a"

static func boss_track_path(boss_idx: int, phase: int) -> String:
	return "res://assets/music/boss_%d_%s.wav" % [boss_idx, boss_variant_for_phase(phase)]

static func boss_track_path_fallback(boss_idx: int, phase: int) -> String:
	var suffix := "b" if phase >= 3 else boss_variant_for_phase(phase)
	return "res://assets/music/boss_%d_%s.wav" % [boss_idx, suffix]

# Region music: 4 movements crossfaded as regions cycle (region % 4).
func movement_for_wave(wave: int) -> int:
	return game.bg.region_for_wave(wave) % MUSIC_MOVEMENTS

# The one-frame mix decision: should the heat stem be heading up right now?
# Computed purely from game state - the caller (main._update_music_heat) owns
# the ramp, the phase-lock and the volume plumbing.
func heat_target() -> bool:
	if game.state != "game" or game.player == null \
			or game.boss_music_idx >= 0 or not game.music_on:
		return false
	var mov := movement_for_wave(game.level)
	if mov >= game.heat_tracks.size():
		return false
	var st = game.heat_tracks[mov]
	if st == null:
		return false
	var frac := 1.0
	if game.player.shield_max > 0:
		frac = clampf(game.player.shield_hp / float(game.player.shield_max), 0.0, 1.0)
	return heat_wanted(game.heat_on, danger_skill(game.enemies.size(), frac, current_skill()))
