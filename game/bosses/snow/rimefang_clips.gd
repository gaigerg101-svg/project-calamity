class_name RimefangClips
extends RefCounted
## Run 46 lane A: Rimefang's drawn clips (assets/bosses/rimefang_r46/<id>.png + <id>.json), the one reader every caller uses.
##
## A clip JSON is the contract (tools/r46a/make_clip.py writes it):
##   cell [w, h]; frames n; holds [ticks per drawing at the first-meeting tempo]; events {tell_end, strike_on, strike_off, recover_end}
##   as FRAME INDICES; origin "feet": the feet line is row ground_y, the body's centre column anchor_x (facing right);
##   sockets [per frame {back_anchor, mouth, eye, tail_root}: [x, y] cell px, facing right, each ON a drawn body pixel];
##   kind "motion" | "idle" | "loop"; tempo {first: [tell, strike, recover], learned: [...]} (the ticks the clip was built to).
##
## Use:
##   var c: Dictionary = RimefangClips.clip(&"pounce")            # {} when the clip is missing
##   var f: int = RimefangClips.frame_at(c, tick)                 # by its own holds
##   var f2: int = RimefangClips.frame_warped(c, tick, 18, 16, 28) # time-warped to a tell/strike/recover table (F's move table)
##   sprite.region_rect = RimefangClips.region(c, f)
##   sprite.position = RimefangClips.origin_offset(c, flip)        # puts the feet line / anchor column on the node's origin
##   var p: Vector2 = RimefangClips.socket(c, f, &"back_anchor", flip)  # relative to the node's origin (feet, centre)

const DIR: String = "res://assets/bosses/rimefang_r46/"
const SOCKETS: Array[StringName] = [&"back_anchor", &"mouth", &"eye", &"tail_root"]

static var _cache: Dictionary = {}


## Every clip id that has both files.
static func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return out
	for f: String in d.get_files():
		if f.ends_with(".json") and ResourceLoader.exists(DIR + f.get_basename() + ".png"):
			out.append(f.get_basename())
	return out


static func has_clip(id: StringName) -> bool:
	return not clip(id).is_empty()


## The clip as a Dictionary: texture, cell (Vector2i), frames, holds (PackedInt32Array), events, sockets (Array of Dictionary of
## Vector2), ground_y, anchor_x, kind, total (ticks). {} when the files are missing or broken.
static func clip(id: StringName) -> Dictionary:
	var key: String = String(id)
	var dir: String = _dir_for(key)  # R47
	var ck: String = dir + key  # R47: the cache is per folder (the row can change while the game runs)
	if _cache.has(ck):
		return _cache[ck]
	var c: Dictionary = {}
	var jp: String = dir + key + ".json"
	var pp: String = dir + key + ".png"
	if FileAccess.file_exists(jp) and ResourceLoader.exists(pp):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		var tex: Texture2D = load(pp) as Texture2D
		if raw is Dictionary and tex != null:
			c = _parse(raw as Dictionary, tex)
			c["id"] = key
			# R50 begin: lane R (Run 50): a clip read from rimefang_r50 carries "r50" (R46Look._a_frame's float guard is for Run 50's clips only)
			c["r50"] = dir == DIR_R50
			# R50 end
			# R51 begin: lane R (Run 51): rimefang_r51's clips (lane R's bridges, tempo twins, multi-row re-bakes) get the same float guard as Run 50's
			if dir == DIR_R51:
				c["r50"] = true
				c["r51"] = true
				if c.has("bridge"):
					# a bridge answers to its <to> clip's id (the code that asks "is the flight on the body?" keeps working: a bare flight's squash); its own
					# id is "r51_id" (region() records it, resolve() keeps the bridge going on it). Its sheet holds the whole <to> clip past its drawings.
					c["r51_id"] = key
					c["id"] = String((c["bridge"] as Dictionary).get("to", key))
					# its tell variants ride on the dict (_put_a reads "texture_red" before it looks a variant up BY ID, which would now find <to>'s)
					for r51_v: String in ["_red", "_gold"]:
						if ResourceLoader.exists(DIR_R51 + key + r51_v + ".png"):
							c["texture" + r51_v] = load(DIR_R51 + key + r51_v + ".png") as Texture2D
			# R51 end
			# R52 begin: lane R (Run 52): a clip read from rimefang_r52 (F2 SNOW BOSS > R52 RIMEFANG) is a re-bake of Run 51's: the same flags
			if dir == DIR_R52:
				c["r50"] = true
				c["r51"] = true
				c["r52"] = true
			# R52 end
	_cache[ck] = c
	return c


# R50 begin
const DIR_R50: String = "res://assets/bosses/rimefang_r50/"  ## Run 50: lane R's twins and lane N's n_* clips


# R50 end
# R51 begin
const DIR_R51: String = "res://assets/bosses/rimefang_r51/"  ## Run 51 lane R: bridges x_<from>_<to>, tempo twins, multi-row re-bakes (F2 SNOW BOSS > R51 TRANSITIONS)


# R51 end
# R52 begin
const DIR_R52: String = "res://assets/bosses/rimefang_r52/"  ## Run 52 lane R: the gallop on the real far legs (tools/r52r/, F2 SNOW BOSS > R52 RIMEFANG)


# R52 end
# R47 begin
## Run 47 lane A (the leopard's reserve): the rake with REAL in-betweens (assets/bosses/rimefang_r47/, tools/r47/build_rake.py) instead of a one-tick snap.
## F2 SNOW BOSS > R47 SWING IN-BETWEENS (ON by default since the lead's look at 17:25; OFF = Run 46's clips exactly): a clip id that has a twin in rimefang_r47 reads that one (rake1, rake1_red, rake1_gold); the
## others stay Run 46's. Registered with the Snow boss's own rows (Rimefang.register_f2), never lazily.
const DIR_R47: String = "res://assets/bosses/rimefang_r47/"
const R47_ROW: StringName = &"r47a_leopard_swing"


static func register_r47() -> void:
	F2Tunables.add_toggle("SNOW BOSS", R47_ROW, "R47 SWING IN-BETWEENS", "ON (Run 47, default): the rake's swing is drawn (three in-between drawings, 1 tick each, between the cocked paw and the lunged paw, instead of one drawing that snapped) and the slam's strike drawing loses the model's painted floor splash. OFF: Run 46's clips exactly", true)


static func _dir_for(key: String) -> String:
	# R52 begin: lane R (Run 52): F2 SNOW BOSS > R52 RIMEFANG: a clip id with a twin in assets/bosses/rimefang_r52/ (tools/r52r/: the gallop, sprint and flights on the
	# real far legs) reads that one; OFF = Run 51's resolution exactly (the lines below). A n_* clip keeps lane N's gate (no n_ clip while R50 NEW ATTACKS is OFF)
	if F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT) and (not key.begins_with("n_") or F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, false)) and FileAccess.file_exists(DIR_R52 + key + ".json") and ResourceLoader.exists(DIR_R52 + key + ".png"):
		return DIR_R52
	# R52 end
	# R51 begin: lane R (Run 51): F2 SNOW BOSS > R51 TRANSITIONS: a clip id with a twin in assets/bosses/rimefang_r51/ (a bridge, a tempo twin, a re-bake past
	# 64 drawings) reads that one; OFF = Run 50's resolution exactly (the lines below)
	# (an n_* re-bake, the tail sweep's even rise, keeps lane N's gate: no n_ clip at all while R50 NEW ATTACKS is OFF)
	if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT) and (not key.begins_with("n_") or F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, false)) and FileAccess.file_exists(DIR_R51 + key + ".json") and ResourceLoader.exists(DIR_R51 + key + ".png"):
		return DIR_R51
	# R51 end
	# R50 begin: the lead (Run 50): lane N's new moves' clips (n_*) are read from assets/bosses/rimefang_r50/ while F2 SNOW BOSS > R50 NEW ATTACKS is ON (lane R adds its twins line below this one)
	if key.begins_with("n_") and F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, false) and FileAccess.file_exists(DIR_R50 + key + ".json") and ResourceLoader.exists(DIR_R50 + key + ".png"):
		return DIR_R50
	# R50 end
	# R50 begin: lane R (Run 50): F2 SNOW BOSS > R50 FRAMES (r50_frames, OFF until the lead's per-tick look): a clip id with a twin in
	# assets/bosses/rimefang_r50/ (tools/r50r/: the gallop, gallop_in, skid, the coil, the flight clip, the re-baked moves) reads that one;
	# lane N's n_* keep the line above; OFF = Run 49's resolution exactly (the R49 / R48 / R47 lines below)
	if not key.begins_with("n_") and F2Tunables.get_b(F2Tunables.R50_FRAMES, F2Tunables.R50_FRAMES_DEFAULT) and FileAccess.file_exists(DIR_R50 + key + ".json") and ResourceLoader.exists(DIR_R50 + key + ".png"):
		return DIR_R50
	# R50 end
	# R49 begin: Run 49 lane R (the leopard on a rig, tools/r49r/): F2 SNOW BOSS > R49 RIG ANIMATION (r49_rig_anim, registered by F in setup, OFF until the lead flips it): a clip
	# id that has a rig twin in rimefang_r49 reads that one (its drawings are the ONE approved leopard drawing cut into parts and moved offline, so the spots never redraw);
	# every other clip, and OFF, is today's resolution exactly (the R48 / R47 lines below)
	if F2Tunables.get_b(&"r49_rig_anim", F2Tunables.R49_RIG_ANIM_DEFAULT) and FileAccess.file_exists("res://assets/bosses/rimefang_r49/" + key + ".json") and ResourceLoader.exists("res://assets/bosses/rimefang_r49/" + key + ".png"):
		return "res://assets/bosses/rimefang_r49/"
	# R49 end
	# R48 begin: Run 48 lane M (the leopard's reserve, NEXT 8): F2 SNOW BOSS > R48 STAGGER IN-BETWEENS (r48m_leopard_stagger, registered by F at startup, OFF by
	# default): a clip id with a twin in rimefang_r48m reads that one (the stagger: its buckle and its rise each through one drawn in-between, the same ticks per
	# part, tools/r48m/leopard.py); OFF = Run 47's clips exactly
	if F2Tunables.get_b(&"r48m_leopard_stagger", false) and FileAccess.file_exists("res://assets/bosses/rimefang_r48m/" + key + ".json") and ResourceLoader.exists("res://assets/bosses/rimefang_r48m/" + key + ".png"):
		return "res://assets/bosses/rimefang_r48m/"
	# R48 end
	if F2Tunables.get_b(R47_ROW, true) and FileAccess.file_exists(DIR_R47 + key + ".json") and ResourceLoader.exists(DIR_R47 + key + ".png"):
		return DIR_R47
	return DIR
# R47 end


# R51 begin: the lead (Run 51, RED TEAM 7): the one clip dispatch hook, called from R46Look.pick() and RimefangR46._put_a() with the move's tempo index
# (0 first, 1 middle, 2 learned) and the clip that was showing. Lane R fills the body (tempo twins, bridges x_<from>_<to>) behind F2 SNOW BOSS >
# R51 TRANSITIONS; with the row OFF it returns id, so OFF is Run 50 exactly. Nobody else edits the call sites.
static func resolve(id: String, tempo: int, prev_id: String) -> String:
	if not F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
		return id
	# Lane R (Run 51). A BRIDGE x_<from>_<to> (assets/bosses/rimefang_r51/index.json "clips") is drawn on the rig between the last drawings of
	# <from> and the first of <to>; its drawings are INDEXED AS <to>'s (bridge drawing i stands in for <to>'s drawing i, so every caller's frame
	# stays right) and its last drawing (index "drawn") is <to>'s own drawing. It starts when <to> starts while <from> is on the body, and ends
	# once its last drawing has shown (region() records what is on the body). A tempo TWIN (index "twins": [first, middle, learned]) is <id>
	# re-timed for a shorter tempo (more drawings, none skipped); R46Look.a_clip serves the same twin, so callers compute frames on it.
	var ix: Dictionary = r51_index()
	var br: Dictionary = ix.get("clips", {}) as Dictionary
	if br.has(id):
		return id  # a bridge already chosen (pick() then _put_a): itself
	var base: String = r51_base(id)
	if br.has(r51_last_id):
		var b: Dictionary = br[r51_last_id] as Dictionary
		if String(b.get("to", "")) == base and r51_last_f < int(b.get("drawn", 1)):
			return r51_last_id  # the bridge on the body keeps going into its <to> until its last own drawing has shown
	var from: String = r51_base(prev_id)
	if from != "" and from != base:
		for bid: String in br:
			var b2: Dictionary = br[bid] as Dictionary
			if String(b2.get("to", "")) != base or not (b2.get("from", []) as Array).has(from):
				continue
			var ffb: Dictionary = b2.get("from_frames_by", {}) as Dictionary  # {from: [first, last]}: the <from> drawings the bridge was drawn from
			var ff: Array = ffb.get(from, []) as Array
			if ff.size() == 2 and (r51_base(r51_last_id) != from or r51_last_f < int(ff[0]) or r51_last_f > int(ff[1])):
				continue
			if not clip(StringName(bid)).is_empty():
				return bid
	return r51_twin(id, tempo)


static var r51_last_id: String = ""  ## the clip region() cut last (the drawing on the body now)
static var r51_last_f: int = -1
static var _r51_ix: Dictionary = {}
static var _r51_ix_read: bool = false


## lane R's index of rimefang_r51 (bridges "clips", tempo "twins"); {} when missing.
static func r51_index() -> Dictionary:
	if not _r51_ix_read:
		_r51_ix_read = true
		var p: String = DIR_R51 + "index.json"
		if FileAccess.file_exists(p):
			var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if raw is Dictionary:
				_r51_ix = raw as Dictionary
	return _r51_ix


## The move a clip id belongs to: a bridge's <to>, a twin's base, a variant's base (_red / _gold), else the id itself.
static func r51_base(id: String) -> String:
	var ix: Dictionary = r51_index()
	var br: Dictionary = ix.get("clips", {}) as Dictionary
	if br.has(id):
		return String((br[id] as Dictionary).get("to", id))
	var tw: Dictionary = ix.get("twins", {}) as Dictionary
	for k: String in tw:
		if (tw[k] as Array).has(id):
			return k
	return id


## The twin of `id` for tempo index t (0 first, 1 middle, 2 learned) when the row is ON and one exists, else id.
static func r51_twin(id: String, t: int) -> String:
	if t <= 0 or not F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
		return id
	var tw: Dictionary = r51_index().get("twins", {}) as Dictionary
	if not tw.has(id):
		return id
	var arr: Array = tw[id] as Array
	var nm: String = String(arr[mini(t, arr.size() - 1)]) if not arr.is_empty() else ""
	if nm == "" or nm == id or clip(StringName(nm)).is_empty():
		return id
	return nm


static func r51_is_bridge(id: String) -> bool:
	return (r51_index().get("clips", {}) as Dictionary).has(id)


# R51 end
static func clear_cache() -> void:
	_cache.clear()


static func _parse(d: Dictionary, tex: Texture2D) -> Dictionary:
	var cell_a: Array = d.get("cell", [256, 176])
	var cell: Vector2i = Vector2i(int(cell_a[0]), int(cell_a[1]))
	# R51 begin: lane R (Run 51, the 64-drawing cap lifted): a sheet holds its drawings in rows (cols = width / cell.x, rows = height / cell.y); a one-row strip is Run 50's cap exactly
	var n: int = mini(int(d.get("frames", 1)), maxi(1, (tex.get_width() / maxi(1, cell.x)) * maxi(1, tex.get_height() / maxi(1, cell.y))))
	# R51 end
	var holds: PackedInt32Array = PackedInt32Array()
	var hs: Array = d.get("holds", [])
	for i: int in n:
		holds.append(maxi(1, int(hs[i]) if i < hs.size() else 4))
	var total: int = 0
	for h: int in holds:
		total += h
	var socks: Array[Dictionary] = []
	var sa: Array = d.get("sockets", [])
	for i: int in n:
		var s: Dictionary = {}
		var src: Dictionary = sa[i] if i < sa.size() and sa[i] is Dictionary else {}
		for k: StringName in SOCKETS:
			var p: Array = src.get(String(k), [cell.x / 2, cell.y / 2])
			s[k] = Vector2(float(p[0]), float(p[1]))
		socks.append(s)
	var ev: Dictionary = {}
	var evs: Dictionary = d.get("events", {})
	for k: String in ["tell_end", "strike_on", "strike_off", "recover_end"]:
		ev[StringName(k)] = clampi(int(evs.get(k, n - 1 if k == "recover_end" else 0)), 0, n - 1)
	var out: Dictionary = {
		"texture": tex, "cell": cell, "frames": n, "holds": holds, "total": total, "events": ev, "sockets": socks,
		"ground_y": int(d.get("ground_y", cell.y - 1)), "anchor_x": int(d.get("anchor_x", cell.x / 2)),
		"kind": String(d.get("kind", "motion")), "tempo": d.get("tempo", {}),
	}
	# frame-index ranges a caller loops or re-plays: "hold" [a, b] (roar peak, stagger sway), "recock" [a, b] (rake1), "hits" [[on, off], ...]
	for k: String in ["hold", "recock"]:
		var r: Array = d.get(k, [])
		if r.size() == 2:
			out[k] = [clampi(int(r[0]), 0, n - 1), clampi(int(r[1]), 0, n - 1)]
	var hits: Array = d.get("hits", [])
	if not hits.is_empty():
		var hs2: Array = []
		for h: Variant in hits:
			if h is Array and (h as Array).size() == 2:
				hs2.append([clampi(int(h[0]), 0, n - 1), clampi(int(h[1]), 0, n - 1)])
		out["hits"] = hs2
	# R50 begin: lane T (Run 50): the keys lane R's rimefang_r50 clips carry for the coil and the gait (keys {coil: [..]}, stride_px, origin), passed through as they are
	for k50: String in ["keys", "stride_px", "origin"]:
		if d.has(k50):
			out[k50] = d[k50]
	# R51 begin: lane R (Run 51): the angled flight's bins and paddle count, a bridge's facts, passed through as they are
	for k51: String in ["bins", "paddle", "launch", "bridge"]:
		if d.has(k51):
			out[k51] = d[k51]
	# R51 end
	# R50 end
	return out


## The frame shown at `tick` (0 = the first tick of the clip) by the clip's own holds. Loops when kind is idle/loop, else holds the last.
static func frame_at(c: Dictionary, tick: int) -> int:
	if c.is_empty():
		return 0
	var holds: PackedInt32Array = c["holds"]
	var total: int = int(c["total"])
	var t: int = maxi(0, tick)
	if String(c["kind"]) != "motion":
		t = t % maxi(1, total)
	var acc: int = 0
	for i: int in holds.size():
		acc += holds[i]
		if t < acc:
			return i
	return holds.size() - 1


## The frame at `tick` when the clip is stretched to a tell/strike/recover table: frames [0, tell_end) over tell_ticks,
## [tell_end, strike_off) over strike_ticks, [strike_off, last] over recover_ticks, each segment in proportion to its own holds.
static func frame_warped(c: Dictionary, tick: int, tell_ticks: int, strike_ticks: int, recover_ticks: int) -> int:
	if c.is_empty():
		return 0
	var ev: Dictionary = c["events"]
	var n: int = int(c["frames"])
	var a: int = int(ev[&"tell_end"])
	var b: int = maxi(a, int(ev[&"strike_off"]))
	var segs: Array = [[0, a, tell_ticks], [a, b, strike_ticks], [b, n, recover_ticks]]
	var t: int = maxi(0, tick)
	for s: Array in segs:
		var f0: int = int(s[0])
		var f1: int = int(s[1])
		var ticks: int = int(s[2])
		if f1 <= f0:
			continue
		if t < ticks:
			return _seg_frame(c, f0, f1, float(t) / float(maxi(1, ticks)))
		t -= ticks
	return n - 1


static func _seg_frame(c: Dictionary, f0: int, f1: int, u: float) -> int:
	var holds: PackedInt32Array = c["holds"]
	var tot: int = 0
	for i: int in range(f0, f1):
		tot += holds[i]
	var target: float = u * float(tot)
	var acc: float = 0.0
	for i: int in range(f0, f1):
		acc += float(holds[i])
		if target < acc:
			return i
	return f1 - 1


## Total ticks of the warped clip.
static func warped_total(tell_ticks: int, strike_ticks: int, recover_ticks: int) -> int:
	return tell_ticks + strike_ticks + recover_ticks


static func region(c: Dictionary, f: int) -> Rect2:
	var cell: Vector2i = c.get("cell", Vector2i(256, 176))
	var n: int = int(c.get("frames", 1))
	var i: int = clampi(f, 0, n - 1)
	# R51 begin: lane R (Run 51, the 64-drawing cap lifted): drawing i at column i % cols, row i / cols (cols = texture width / cell.x); a one-row strip is Run 50's rect exactly
	var tex: Texture2D = c.get("texture", null) as Texture2D
	var cols: int = maxi(1, tex.get_width() / maxi(1, cell.x)) if tex != null else maxi(1, n)
	r51_last_id = String(c.get("r51_id", c.get("id", "")))  # what is on the body now (a bridge by its own id): resolve() ends a bridge on it
	r51_last_f = i
	return Rect2(float((i % cols) * cell.x), float((i / cols) * cell.y), float(cell.x), float(cell.y))
	# R51 end


## Sprite2D position (centered = false) that puts the feet line and the anchor column on the node's origin. `flip` = facing left.
static func origin_offset(c: Dictionary, flip: bool) -> Vector2:
	var cell: Vector2i = c.get("cell", Vector2i(256, 176))
	var ax: int = int(c.get("anchor_x", cell.x / 2))
	var gy: int = int(c.get("ground_y", cell.y - 1))
	return Vector2(-float(cell.x - 1 - ax) if flip else -float(ax), -float(gy))


## A socket of frame f, relative to the node's origin (the feet line, the anchor column), mirrored when `flip`.
static func socket(c: Dictionary, f: int, name: StringName, flip: bool = false) -> Vector2:
	if c.is_empty():
		return Vector2.ZERO
	var socks: Array = c["sockets"]
	var i: int = clampi(f, 0, socks.size() - 1)
	var p: Vector2 = (socks[i] as Dictionary).get(name, Vector2.ZERO)
	var ax: float = float(int(c["anchor_x"]))
	var gy: float = float(int(c["ground_y"]))
	# a flipped Sprite2D placed by origin_offset draws pixel x at (ax - x)
	return Vector2((ax - p.x) if flip else (p.x - ax), p.y - gy)
