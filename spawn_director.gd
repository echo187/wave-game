extends RefCounted
# B12: the SPAWN DIRECTOR's brain, lifted out of main.gd.
#
# main.gd keeps ALL director state (setpiece, setpiece_*, director_cd,
# last_setpiece, spawn_timer) and the tick loop - this script owns only the
# DECISIONS: which kinds the ambient pool offers at a level, which set-pieces
# are rollable, the scripted spawn tables themselves, the weighted pick, and
# the banner copy. main.gd's same-named methods are thin delegators, so every
# existing call site (and the whole test suite) is untouched.
#
# `game` is a back-reference to main, injected at construction.

var game  # main

const SETPIECES := ["wall_gauntlet", "swarm", "nova_storm", "pincer", "clockwork", "essence_rain", "duel",
	"ambush_warp", "mini_rush", "cache_vault"]

# Banner copy per set-piece archetype: {title, sub, col}.
const BANNERS := {
	"wall_gauntlet": {"title": "WALL GAUNTLET", "sub": "SHOOT THE GAPS - RIDE THE SEAMS", "col": Color(1.0, 0.5, 0.35)},
	"swarm":         {"title": "SWARM INBOUND", "sub": "HOLD FORMATION - CLEAR THE PATH", "col": Color(0.5, 1.0, 0.6)},
	"nova_storm":    {"title": "NOVA STORM",    "sub": "BARRAGE AHEAD - WEAVE THE BRIGHTS", "col": Color(0.75, 0.6, 1.0)},
	"pincer":        {"title": "PINCER",        "sub": "TWO FLANKS FALL - THREAD THE SEAM", "col": Color(1.0, 0.45, 0.5)},
	"clockwork":     {"title": "CLOCKWORK",     "sub": "BREAK THE RING - RIDE THE TICKS", "col": Color(0.95, 0.78, 0.4)},
	"essence_rain":  {"title": "ESSENCE RAIN",  "sub": "EVERY KILL PAYS DOUBLE", "col": Color(1.0, 0.85, 0.35)},
	"duel":          {"title": "DUEL",          "sub": "ONE TRUE CHALLENGER - READ AND PUNISH", "col": Color(0.92, 0.92, 1.0)},
	"ambush_warp":   {"title": "AMBUSH WARP",   "sub": "THEY WARP IN - SURROUND AND STRIKE", "col": Color(0.7, 0.55, 1.0)},
	"mini_rush":     {"title": "MINI RUSH",     "sub": "FAST CONTACT - CLEAR THE STREAM", "col": Color(1.0, 0.6, 0.25)},
	"cache_vault":   {"title": "CACHE VAULT",   "sub": "CRACK THE VAULT - CLAIM THE CACHE", "col": Color(0.4, 1.0, 0.85)},
}

# Ambient spawn table for a level: [kind, weight] rows gated by unlock level,
# then multiplied by the current region's bias (background.gd REGION_BIAS).
# Locked kinds simply aren't in the pool.
func ambient_pool(level: int) -> Array:
	var pool: Array = []
	pool.append(["wall", 30.0])
	pool.append(["chaser", 22.0])
	pool.append(["mine", 14.0])
	pool.append(["dart", 16.0])
	if level >= 2:
		pool.append(["spinner", 12.0])
		# G4.1: skitters weave through aimed fire - they pair with spinners
		pool.append(["skitter", 10.0])
		# B15: zigzagger ricochets wall-to-wall in hard Vs - fast and fragile
		pool.append(["zigzagger", 3.0])
	if level >= 3:
		pool.append(["nova", 10.0])
		# G4.1: strikers hold station and burst - pressure without contact
		pool.append(["striker", 10.0])
		# B3: orbiters spiral inward on the player - dodge while you shoot
		pool.append(["orbiter", 2.0])
		# B14: torus family - ring wardens with a genuinely passable hole
		pool.append(["halo", 8.0])
	if level >= 4:
		pool.append(["golem", 8.0])
		# G4.1: bulwarks are slow HP-sponge walls of a body
		pool.append(["bulwark", 7.0])
		# B3: snipers telegraph then fire; decoys lure with fake essence shards
		pool.append(["sniper", 1.5])
		pool.append(["decoy", 1.5])
		# B14: stellated family - spiked between volleys, soft in between
		pool.append(["stella", 6.0])
		# B15: shield-bearer fronts a +/-70deg arc - flank it or break the shield
		pool.append(["bearer", 2.0])
	if level >= 5:
		# B3: splinters split into three homing fragments on death
		pool.append(["splitter", 1.0])
		# B15: the miner holds station forward and seeds a drifting minefield
		pool.append(["miner", 2.0])
	if level >= Game.BOSS_ELITE_LEVEL:
		# from BOSS_ELITE_LEVEL (15) the boss archetypes roam normal waves
		pool.append(["boss_elite", 4.0])
	# L1 regional identity: multiply ambient weights by the current region's
	# bias (background.gd REGION_BIAS); locked kinds simply aren't in the pool.
	if game != null and game.bg != null and game.bg.has_method("bias_for"):
		var bias: Dictionary = game.bg.bias_for(game.bg.region_idx)
		for e in pool:
			if bias.has(e[0]):
				e[1] = float(e[1]) * float(bias[e[0]])
	return pool

# Rollable set-pieces at a level: pool gates (clockwork and cache_vault lean
# on the L4 unlocks, duel crowns an elite) and the never-twice-in-a-row guard.
func setpiece_pool(level: int, last: String) -> Array:
	var pool: Array = []
	for k in SETPIECES:
		if (k == "clockwork" or k == "cache_vault") and level < 4:
			continue
		if k == "duel" and level < 3:
			continue
		if k != last:
			pool.append(k)
	return pool

# Weighted pick over a [kind, weight] table; r is in [0, total).
func pick(pool: Array, r: float) -> String:
	var total := 0.0
	for e in pool:
		total += e[1]
	var left := r
	var choice := "wall"
	for e in pool:
		left -= e[1]
		if left <= 0.0:
			choice = str(e[0])
			break
	return choice

# Random weighted roll over a [kind, weight] table (the spawn_enemy path).
func roll(pool: Array) -> String:
	var total := 0.0
	for e in pool:
		total += e[1]
	return pick(pool, randf() * total)

# --- N2: the boss <-> enemy cycle -------------------------------------------
# Demotion: a boss killed in this run can come back as an ELITE ENEMY (its
# "fallen champion" revenge visit) instead of only re-running its full-boss
# slot on the 8-cycle. Promotion: a B6/roaming elite that SURVIVES long
# enough on the field is promoted to a mini-boss. Both decisions live here as
# pure functions; main.gd owns the state (fallen_bosses, per-enemy life timers
# via node meta) and the ceremonies.

const FALLEN_MIN_LEVEL := 6      # earliest level a fallen champion may roam
const FALLEN_CHANCE := 0.14      # ambient-spawn override chance when one awaits
const PROMOTE_AFTER := 18.0      # sim-seconds a elite must survive to promote
const PROMOTE_HP_MULT := 1.6     # mini-boss max-HP multiplier (and full heal)
# N2 v2 (ROADMAP §3b): essence-feeding trigger for a forced revenge visit.
# main accumulates the essence value gained from shard pickups while
# fallen_ok(level, fallen_bosses) is true; when the feed total reaches
# FALLEN_FEED_NEED the NEXT ambient spawn forces a fallen-champion visit and
# resets the accumulator to feed_consume(). Pure helpers so this stays testable.
const FALLEN_FEED_NEED := 60.0
# N2 v2 decision: a fallen revenge visit NEVER consumes or converts the boss
# cadence slot. Bosses keep their own 8-cycle schedule; the visit is an
# extra ambient champion (full boss archetype, elite-scaled).
const FALLEN_REVISIT_CONVERTS_SLOT := false

# Gate for the ambient fallen-champion override: enough runs depth for the
# kill to matter, and at least one champion actually fallen.
func fallen_ok(level: int, fallen: Array) -> bool:
	return level >= FALLEN_MIN_LEVEL and not fallen.is_empty()

# Uniform pick over the fallen registry; r in [0,1). Empty registry -> -1
# (caller must have checked fallen_ok first; the -1 keeps it safe anyway).
func pick_fallen(fallen: Array, r: float) -> int:
	if fallen.is_empty():
		return -1
	return clampi(int(r * fallen.size()), 0, fallen.size() - 1)

# Once-per-elite promotion check: true exactly when an unpromoted elite has
# survived PROMOTE_AFTER sim-seconds. `already` is the per-enemy meta flag.
func should_promote(life_t: float, already: bool) -> bool:
	return not already and life_t >= PROMOTE_AFTER

# N2 v2 essence feeding: add `gained` (never negative) to the feed total and
# report whether the next fallen visit is armed. Collected essence is clamped
# to [0, need] so a big pickup cannot bank credit for a later visit.
func feed_tick(total: float, gained: float, need: float = FALLEN_FEED_NEED) -> Dictionary:
	var cap := maxf(need, 0.001)
	var t := clampf(total + maxf(gained, 0.0), 0.0, cap)
	return {"total": t, "ready": t >= cap}

# Feed state after a forced visit fires: back to zero (next visit must be fed
# from scratch). Returns the reset accumulator value for callers to assign.
func feed_consume() -> float:
	return 0.0

# Forced fallback gate for the ambient-spawn override: a fed (ready) charge
# only fires when at least one fallen champion exists to answer it. The level
# gate stays with fallen_ok (main checks it before feeding/forcing).
func fallen_forced(ready: bool, fallen: Array) -> bool:
	return ready and not fallen.is_empty()

# Explicit policy hook for the revisit-converts-slot question (see constant).
func revisit_converts_slot() -> bool:
	return FALLEN_REVISIT_CONVERTS_SLOT

func banner(kind: String) -> Dictionary:
	return BANNERS.get(kind, {"title": kind.to_upper(), "sub": "", "col": Color.WHITE})

# The scripted spawn table for a set-piece: [frame, kind, x, y] rows;
# x/y of -1 mean "edge default". Pure data - the director steps it.
func script(kind: String) -> Array:
	var s: Array = []
	var W := float(Game.WIDTH)
	var H := float(Game.HEIGHT)
	match kind:
		"wall_gauntlet":
			# four breach walls, staggered, with dart runners threading the seams
			for i in 4:
				s.append([i * 150, "wall", -1.0, -1.0])
				if i < 3:
					s.append([i * 150 + 70, "dart", -1.0, -1.0])
		"swarm":
			# two chaser V-formations bracketing two dart lines
			var cy := H * 0.5
			var rows := [[0.0, 0.0], [6.0, -70.0], [6.0, 70.0], [12.0, -140.0], [12.0, 140.0]]
			for r0 in rows:
				s.append([r0[0], "chaser", W + 40.0 + r0[0] * 6.0, cy + r0[1]])
			for i in 5:
				s.append([150.0 + i * 8.0, "dart", -1.0, H * (0.15 + 0.175 * i)])
			for r1 in rows:
				s.append([320.0 + r1[0], "chaser", W + 40.0 + r1[0] * 6.0, cy + r1[1]])
			for i in 3:
				s.append([470.0 + i * 10.0, "dart", -1.0, H * (0.3 + 0.2 * i)])
			# G4.1: skitter echelon trailing the dart lines - three evaders
			# staggered down the field so aimed fire can't pin them together
			for i in 3:
				s.append([500.0 + i * 16.0, "skitter", -1.0, H * (0.35 + 0.15 * i)])
		"nova_storm":
			# vanguard of novas raining bullets, spinner sweeping the middle line
			s.append([0.0, "nova", W + 80.0, H * 0.25])
			s.append([45.0, "nova", W + 80.0, H * 0.75])
			s.append([90.0, "nova", W + 80.0, H * 0.5])
			# G4.1: a striker holds the middle lane so the barrage has an anchor
			s.append([240.0, "striker", W + 80.0, H * 0.5])
			s.append([330.0, "spinner", -1.0, -1.0])
			s.append([520.0, "nova", W + 80.0, H * 0.18])
			s.append([565.0, "nova", W + 80.0, H * 0.82])
			if game != null and game.level >= 4:
				s.append([700.0, "golem", -1.0, -1.0])
		"essence_rain":
			# B4: the REWARD piece - a gentle rain of fodder whose shards all
			# pay double (boosted in main._setpiece_spawn).
			for i in 6:
				s.append([i * 18.0, "chaser", W + 50.0 + i * 26.0, H * (0.18 + 0.13 * i)])
			for i in 5:
				s.append([30.0 + i * 18.0, "dart", -1.0, H * (0.2 + 0.15 * i)])
			s.append([150.0, "spinner", -1.0, -1.0])
			for i in 4:
				s.append([200.0 + i * 18.0, "skitter", W + 50.0 + i * 26.0, H * (0.25 + 0.16 * i)])
			for i in 3:
				s.append([260.0 + i * 20.0, "dart", -1.0, H * (0.3 + 0.2 * i)])
			s.append([430.0, "nova", W + 80.0, H * 0.5])
		"duel":
			# B4: one true challenger - a single elite boss archetype takes the
			# field centre ALONE: no escorts, no body wall.
			s.append([30.0, "boss_elite", W * 0.66, H * 0.5])
			for i in 3:
				s.append([160.0 + i * 30.0, "dart", -1.0, H * (0.3 + 0.2 * i)])
			s.append([420.0, "spinner", -1.0, -1.0])
		"pincer":
			# B4: a VERTICAL pincer - the squeeze is in y, not x.
			var cy2 := H * 0.5
			for i in 5:
				s.append([i * 6.0, "chaser", W + 60.0 + i * 30.0, H * 0.12 + i * 24.0])
			for i in 5:
				s.append([45.0 + i * 6.0, "chaser", W + 60.0 + i * 30.0, H * 0.88 - i * 24.0])
			s.append([110.0, "striker", W + 80.0, cy2])
			s.append([140.0, "spinner", -1.0, -1.0])
			for i in 4:
				s.append([180.0 + i * 10.0, "dart", -1.0, H * (0.25 + 0.17 * i)])
			for i in 3:
				s.append([300.0 + i * 16.0, "skitter", -1.0, H * (0.35 + 0.15 * i)])
			if game != null and game.level >= 4:
				s.append([420.0, "bulwark", -1.0, -1.0])
		"clockwork":
			# B4: a ring of mines unfolds around the arena core while dart
			# volleys tick across the field in counter-phase.
			var cx := W * 0.5
			var ccy := H * 0.5
			for i in 6:
				var a := TAU * float(i) / 6.0
				s.append([i * 8.0, "mine", cx + cos(a) * 280.0, ccy + sin(a) * 210.0])
			for i in 3:
				s.append([120.0 + i * 8.0, "dart", -1.0, H * (0.3 + 0.2 * i)])
			s.append([260.0, "spinner", -1.0, -1.0])
			for i in 3:
				s.append([340.0 + i * 8.0, "dart", -1.0, H * (0.7 - 0.2 * i)])
			s.append([440.0, "bulwark", -1.0, -1.0])
			s.append([540.0, "golem", -1.0, -1.0])
		"ambush_warp":
			# #18: two warp rings flash in INSIDE the arena around the core
			# (skitters first, then darts), then chasers close the trap.
			var acx := W * 0.5
			var acy := H * 0.5
			for i in 4:
				var aa0 := TAU * (float(i) + 0.5) / 4.0
				s.append([0.0, "skitter", acx + cos(aa0) * 240.0, acy + sin(aa0) * 170.0])
			for i in 4:
				var aa1 := TAU * float(i) / 4.0
				s.append([24.0, "dart", acx + cos(aa1) * 330.0, acy + sin(aa1) * 230.0])
			for i in 3:
				s.append([48.0 + i * 8.0, "chaser", acx + 120.0 + i * 36.0, H * (0.3 + 0.2 * i)])
			s.append([96.0, "spinner", -1.0, -1.0])
		"mini_rush":
			# #18: a short, fast contact stream - 19 ships in ~2.3 s, then a
			# spinner anchor. The breather that follows is the same tail.
			for i in 6:
				s.append([i * 5.0, "dart", -1.0, H * (0.12 + 0.15 * i)])
			for i in 4:
				s.append([34.0 + i * 5.0, "zigzagger", W + 40.0, H * (0.2 + 0.2 * i)])
			for i in 5:
				s.append([66.0 + i * 5.0, "chaser", W + 60.0 + i * 24.0, H * (0.18 + 0.16 * i)])
			s.append([112.0, "spinner", -1.0, -1.0])
			for i in 3:
				s.append([124.0 + i * 6.0, "skitter", -1.0, H * (0.3 + 0.2 * i)])
		"cache_vault":
			# #18: a guarded cache - two bulwark doors and a golem core warp in
			# at mid-field; their drops are guaranteed (main._setpiece_spawn).
			s.append([0.0, "bulwark", W * 0.62, H * 0.34])
			s.append([10.0, "bulwark", W * 0.62, H * 0.66])
			s.append([30.0, "golem", W * 0.56, H * 0.5])
			for i in 4:
				s.append([50.0 + i * 8.0, "chaser", W + 50.0 + i * 24.0, H * (0.18 + 0.21 * i)])
			for i in 3:
				s.append([90.0 + i * 8.0, "dart", -1.0, H * (0.25 + 0.25 * i)])
			s.append([150.0, "spinner", -1.0, -1.0])
	return s
