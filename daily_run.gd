extends RefCounted
# Daily seed runs + local ghost replay (2026-12-17).
# Pure, local and deterministic: no network, no server, no profile save changes.
# A daily key is the local date "YYYYMMDD"; its 31-bit seed is a stable hash of
# that key. main.gd reseeds the sim RNG from (daily_seed, sim_tick) on every
# fixed step, so daily runs do not depend on FPS or cosmetic random calls.
# Ghosts are a 15 Hz sample stream of the best local daily run: [x, y, facing].
# Stored in user://daily.save (ver-stamped, junk-tolerant, never clobbers a
# newer version's file).

const SAVE_VER := 1
const SAVE_PATH := "user://daily.save"
const GHOST_EVERY := 4          # fixed steps between ghost samples (60 / 4 = 15 Hz)
const GHOST_MAX_TICKS := 54000  # 15 min at 60 fixed steps/s
const GHOST_MAX_SAMPLES := GHOST_MAX_TICKS / GHOST_EVERY + 2
const KEEP_DAYS := 14

static func key_for_date(y: int, m: int, d: int) -> String:
	return "%04d%02d%02d" % [y, m, d]

static func today_key() -> String:
	var dt := Time.get_date_dict_from_system()
	return key_for_date(int(dt.get("year", 1970)), int(dt.get("month", 1)), int(dt.get("day", 1)))

static func format_key(key: String) -> String:
	if key.length() != 8:
		return key
	return "%s-%s-%s" % [key.substr(0, 4), key.substr(4, 2), key.substr(6, 2)]

static func _mix32(v: int) -> int:
	var x: int = v & 0xFFFFFFFF
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xFFFFFFFF
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xFFFFFFFF
	x = (x ^ (x >> 16)) & 0x7fffffff
	return x if x > 0 else 1

static func seed_for_key(key: String) -> int:
	var h: int = 2166136261
	for b in key.to_utf8_buffer():
		h = ((h ^ int(b)) * 16777619) & 0xFFFFFFFF
	return _mix32(h ^ 0x5bd1e995)

# Seed for one fixed simulation step. Mixing both inputs means the random
# stream of a step never depends on how many draws earlier steps or render
# frames made.
static func step_seed(base_seed: int, tick: int) -> int:
	return _mix32((base_seed ^ ((tick + 1) * 0x9E3779B1)) & 0xFFFFFFFF)

static func _empty_data() -> Dictionary:
	return {"ver": SAVE_VER, "ghosts": {}}

static func _read_raw() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return _empty_data()
	var fr := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if fr == null:
		return _empty_data()
	var txt := fr.get_as_text()
	fr.close()
	var j := JSON.new()
	if j.parse(txt) != OK:
		return _empty_data()
	if typeof(j.data) != TYPE_DICTIONARY:
		return _empty_data()
	return j.data

static func _valid_frames(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for row in raw:
		if out.size() >= GHOST_MAX_SAMPLES:
			break
		if typeof(row) != TYPE_ARRAY or row.size() < 3:
			continue
		var x = row[0]
		var y = row[1]
		var fa = row[2]
		if typeof(x) != TYPE_FLOAT and typeof(x) != TYPE_INT:
			continue
		if typeof(y) != TYPE_FLOAT and typeof(y) != TYPE_INT:
			continue
		if typeof(fa) != TYPE_FLOAT and typeof(fa) != TYPE_INT:
			continue
		out.append([float(x), float(y), float(fa)])
	return out

static func _valid_entry(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var sc = raw.get("score", null)
	if typeof(sc) != TYPE_FLOAT and typeof(sc) != TYPE_INT:
		return {}
	var frames: Array = _valid_frames(raw.get("frames", []))
	if frames.is_empty():
		return {}
	var lv = raw.get("level", 1)
	var tm = raw.get("time", 0)
	var sd = raw.get("seed", 0)
	return {
		"seed": int(sd) if (typeof(sd) == TYPE_INT or typeof(sd) == TYPE_FLOAT) else 0,
		"score": maxi(0, int(sc)),
		"level": maxi(1, int(lv)) if (typeof(lv) == TYPE_INT or typeof(lv) == TYPE_FLOAT) else 1,
		"time": maxi(0, int(tm)) if (typeof(tm) == TYPE_INT or typeof(tm) == TYPE_FLOAT) else 0,
		"hull": str(raw.get("hull", "sierpinski")),
		"frames": frames,
	}

static func _parse_ghosts(raw: Dictionary) -> Dictionary:
	var out := {}
	var gs = raw.get("ghosts", {})
	if typeof(gs) != TYPE_DICTIONARY:
		return out
	for k in gs:
		if typeof(k) != TYPE_STRING or str(k) == "":
			continue
		var e := _valid_entry(gs[k])
		if not e.is_empty():
			out[str(k)] = e
	return out

static func load_ghosts() -> Dictionary:
	var raw := _read_raw()
	if int(raw.get("ver", 0)) > SAVE_VER:
		return {}
	return _parse_ghosts(raw)

static func ghost_for(key: String) -> Dictionary:
	if key == "":
		return {}
	return load_ghosts().get(key, {})

# Save a run as the local best ghost for its day. Only a higher score (or the
# same score with a longer run) replaces the existing ghost. Refuses to write
# over a file stamped by a newer game version.
static func record_ghost(key: String, score: int, level: int, time_s: int,
		hull: String, seed_value: int, frames: Array) -> bool:
	if key == "":
		return false
	var clean_frames: Array = _valid_frames(frames)
	if clean_frames.is_empty():
		return false
	var raw := _read_raw()
	if int(raw.get("ver", 0)) > SAVE_VER:
		return false
	var ghosts := _parse_ghosts(raw)
	var old: Dictionary = ghosts.get(key, {})
	if not old.is_empty():
		if score < int(old.get("score", 0)):
			return false
		if score == int(old.get("score", 0)) and time_s <= int(old.get("time", 0)):
			return false
	ghosts[key] = {
		"seed": seed_value,
		"score": maxi(0, score),
		"level": maxi(1, level),
		"time": maxi(0, time_s),
		"hull": hull if hull != "" else "sierpinski",
		"frames": clean_frames,
	}
	var keys: Array = ghosts.keys()
	keys.sort()
	while keys.size() > KEEP_DAYS:
		var drop_key: String = str(keys.pop_front())
		ghosts.erase(drop_key)
	var out := {"ver": SAVE_VER, "ghosts": ghosts}
	var fw := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fw == null:
		return false
	fw.store_string(JSON.stringify(out))
	fw.close()
	return true

# Interpolated ghost sample at a fixed-step tick, or [] once the ghost ends.
static func sample_at(frames: Array, tick: int) -> Array:
	if typeof(frames) != TYPE_ARRAY or frames.size() < 2 or tick < 0:
		return []
	var fi := float(tick) / float(GHOST_EVERY)
	var last_i := frames.size() - 1
	if fi > float(last_i):
		return []
	if fi >= float(last_i):
		var last = frames[last_i]
		if typeof(last) != TYPE_ARRAY or last.size() < 3:
			return []
		return [float(last[0]), float(last[1]), float(last[2])]
	var i := int(floor(fi))
	var a = frames[i]
	var b = frames[i + 1]
	if typeof(a) != TYPE_ARRAY or a.size() < 3 or typeof(b) != TYPE_ARRAY or b.size() < 3:
		return []
	var t := clampf(fi - float(i), 0.0, 1.0)
	return [
		lerpf(float(a[0]), float(b[0]), t),
		lerpf(float(a[1]), float(b[1]), t),
		lerp_angle(float(a[2]), float(b[2]), t),
	]
