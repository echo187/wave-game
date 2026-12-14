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
const HEAT_RAMP := 1.6   # seconds for a full 0 -> 1 fade

func danger(foes: int, shield_frac: float) -> float:
	return clampf(foes / 14.0, 0.0, 1.0) * 0.55 + (1.0 - clampf(shield_frac, 0.0, 1.0)) * 0.45

# Schmitt trigger: true above HEAT_ENTER, false below HEAT_EXIT, else hold `prev`.
func heat_wanted(prev: bool, d: float) -> bool:
	if d >= HEAT_ENTER:
		return true
	if d <= HEAT_EXIT:
		return false
	return prev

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
	return heat_wanted(game.heat_on, danger(game.enemies.size(), frac))
