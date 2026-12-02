class_name LivePlace
extends Node2D
## Run 43 lane L (docs/goal43/ITER_L.md): the LIVING PLACE. Drawn loops (flames, steam, drips, cloth, mist: PixelLab clips baked by tools/r43l/bake.py, played by LiveSprite) placed from ONE data
## file per place, data/live_<place>.json (lane L's; lane A appends rows for the props it places under "scenes_a"). Built from inside PlaceLights.build (no new line in any room file).
##   kinds   {kind: {strip, driver, at [x, y], z, fps, ...}} what a sprite is. driver: "loop" (always), "lamp" (a rest lantern: low flame once he used it, high for 45 ticks after it heals him),
##           "brazier" (only while the brazier is lit; a kindle burst when it catches), "vent" (LiveVent: tell / burst / loop / end on the vent's cycle).
##   auto    [{group, kind}] nodes that already exist (hot_vent, snow_lantern, brazier): the sprite is their CHILD, so a chunk that streams out takes it away.
##   scenes  {scene id: [{kind, x, y, phase?}]} (lane L)   scenes_a: the same (lane A): world px, y = the sprite's anchor (the foot of a flame, the base of a plume, the top of a hanging thing).
## Every sprite is behind the hero (the host's own z), never lit by the room's lights (they reach the pictures only), a drawn thing in palette colours with alpha 0 or 255.
## F2 LIFE > R43 LIVING PLACES (ON; OFF = Run 42 exactly: no sprite is made). Numbers: data/config.json "r43l".

const ROW: StringName = &"r43l_live_places"
const ROW_R44: StringName = &"r44a_living_world"  ## Run 44 A: the place's "r44" block merged over its data (new strips, new rows); OFF = Run 43 exactly
const R44_DEFAULT: bool = true  ## ON since the lead's look (22 Nov 02:55; MIGRATIONS[6] row r44a_living_world false -> true)
const SECTION: String = "r43l"
const DATA_PATH: String = "res://data/live_%s.json"

static var _cache: Dictionary[String, Dictionary] = {}
static var override: Dictionary = {}  ## tests and stills: merged over a place's data (top level, per key)

var room: Node2D = null
var cam: Camera2D = null
var place: String = ""
var scene_id: String = ""
var pd: Dictionary = {}
var sprites: Array[Node2D] = []  ## every sprite / LiveVent made (tests)
var _t: int = 0
var _auto_seen: Dictionary[int, bool] = {}
var _drivers: Array[Dictionary] = []  ## {host, sprite, driver, kd}
var cost_us: int = 0
var cost_max_us: int = 0


static func register_f2() -> void:
	WlGroundLook.register_f2()  # Run 44 A: WORLD > R44 WL GROUND, registered in setup with the life rows
	if not F2Tunables.has(ROW_R44):
		F2Tunables.add_toggle("LIFE", ROW_R44, "R44 LIVING WORLD",
			"ON (Run 44 A, NEXT item 1): more of the world moves. The Snow's braziers burn with a drawn brazier fire (PixelLab clip, four warm tones, never gold), water still runs out under the Frozen Falls' ice wall onto its mound with a little spray, the Deep Forest's glowcap cluster breathes (its caps step down and back up one tone in a slow wave), hanging moss sways under the canopy, and the Wasteland's vent steam is one grey step dimmer so a vent's tell stays brighter than its steam. All behind you, silent, whole pixels. Data: the \"r44\" block of data/live_<place>.json. OFF: Run 43 exactly", R44_DEFAULT)
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("LIFE", ROW, "R43 LIVING PLACES",
		"ON (Run 43 L, GG 21 Nov: 'use way more generations ... real animation'): the places move. Drawn loops (PixelLab clips) on the lamps, braziers and hot vents the rooms already have and at placed spots: a flame that licks and flares when a lantern heals you, a brazier that catches, steam that grows through a vent's tell and boils out when it blows. All behind you, silent, whole pixels, never brighter than a danger mark. Data: data/live_<place>.json. OFF: the places as Run 42 left them", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


static func r44_on() -> bool:
	return F2Tunables.get_b(ROW_R44, R44_DEFAULT) if F2Tunables.has(ROW_R44) else R44_DEFAULT  # unregistered (a test, a tool): the default


## Run 44 A: a place's "r44" block over its Run 43 data: kinds merged key by key, auto / scenes / scenes_a rows appended (per scene id).
static func merge_r44(base: Dictionary) -> Dictionary:
	var r: Dictionary = base.get("r44", {}) as Dictionary
	if r.is_empty():
		return base
	var m: Dictionary = base.duplicate(true)
	for k: Variant in r.keys():
		var key: String = String(k)
		var v: Variant = r[k]
		if key == "kinds" and v is Dictionary:
			m["kinds"] = _deep_merge(m.get("kinds", {}) as Dictionary, v as Dictionary)
		elif key == "auto" and v is Array:
			var arr: Array = (m.get("auto", []) as Array).duplicate(true)
			arr.append_array(v as Array)
			m["auto"] = arr
		elif (key == "scenes" or key == "scenes_a") and v is Dictionary:
			var sc: Dictionary = (m.get(key, {}) as Dictionary).duplicate(true)
			for sid: Variant in (v as Dictionary).keys():
				var rows: Array = (sc.get(sid, []) as Array).duplicate(true)
				rows.append_array((v as Dictionary)[sid] as Array)
				sc[sid] = rows
			m[key] = sc
	return m


## The place's data file (cached; the override is merged on every read).
static func data(place_id: String) -> Dictionary:
	if not _cache.has(place_id):
		var path: String = DATA_PATH % place_id
		var d: Dictionary = {}
		if FileAccess.file_exists(path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary:
				d = v as Dictionary
		_cache[place_id] = d
	var out: Dictionary = (_cache[place_id] as Dictionary).duplicate(true)
	if r44_on():
		out = merge_r44(out)
	for k: Variant in override.keys():
		var nv: Variant = override[k]
		if nv is Dictionary and out.get(k, null) is Dictionary:
			out[k] = _deep_merge(out[k] as Dictionary, nv as Dictionary)
		else:
			out[k] = nv
	return out


## `over` merged into a copy of `base`, key by key all the way down (a candidate's {"kinds": {"vent_steam": {"strips": ..}}} keeps the kind's driver).
static func _deep_merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var m: Dictionary = base.duplicate(true)
	for kk: Variant in over.keys():
		if over[kk] is Dictionary and m.get(kk, null) is Dictionary:
			m[kk] = _deep_merge(m[kk] as Dictionary, over[kk] as Dictionary)
		else:
			m[kk] = over[kk]
	return m


static func build(host: Node2D, camera: Camera2D, place_id: String, scene: String) -> LivePlace:
	register_f2()
	if host == null or not on():
		return null
	var p: LivePlace = LivePlace.new()
	p.name = "LivePlace"
	p.room = host
	p.cam = camera
	p.place = place_id
	p.scene_id = scene
	host.add_child(p)
	return p


static func of(tree: SceneTree) -> LivePlace:
	return tree.get_first_node_in_group(&"live_place") as LivePlace if tree != null else null


func _ready() -> void:
	add_to_group(&"live_place")
	pd = data(place)
	process_priority = 26
	for key: String in ["scenes", "scenes_a"]:
		for rv: Variant in ((pd.get(key, {}) as Dictionary).get(scene_id, []) as Array):
			_add_row(rv as Dictionary)
	_scan_auto()


func _kind(k: String) -> Dictionary:
	return (pd.get("kinds", {}) as Dictionary).get(k, {}) as Dictionary


# ------------------------------------------------------------------ placed rows
func _add_row(d: Dictionary) -> void:
	var kd: Dictionary = _kind(String(d.get("kind", "")))
	if kd.is_empty():
		return
	var s: LiveSprite = LiveSprite.make(String(kd.get("strip", d.get("kind", ""))), float(kd.get("fps", 0.0)))
	if s == null:
		return
	s.position = Vector2(roundf(float(d.get("x", 0.0))), roundf(float(d.get("y", 0.0))))
	s.z_index = int(kd.get("z", -1))
	s.phase = int(d.get("phase", 0))
	add_child(s)
	sprites.append(s)
	_drivers.append({"host": self, "sprite": s, "driver": String(kd.get("driver", "loop")), "kd": kd, "ring": null, "at": s.position})


# ------------------------------------------------------------------ nodes that exist already (lamps, braziers, vents)
func _scan_auto() -> void:
	for av: Variant in (pd.get("auto", []) as Array):
		var a: Dictionary = av as Dictionary
		var kd: Dictionary = _kind(String(a.get("kind", "")))
		if kd.is_empty():
			continue
		for n: Node in get_tree().get_nodes_in_group(StringName(String(a.get("group", "")))):
			var n2: Node2D = n as Node2D
			if n2 == null or _auto_seen.has(n2.get_instance_id()) or room == null or not room.is_ancestor_of(n2):
				continue
			_auto_seen[n2.get_instance_id()] = true
			_attach(n2, kd, String(a.get("kind", "")))


func _attach(n: Node2D, kd: Dictionary, kind: String) -> void:
	var drv: String = String(kd.get("driver", "loop"))
	if drv == "vent":
		if not (n is HotVent):
			return
		var lv: LiveVent = LiveVent.make(n as HotVent, kd)
		lv.z_index = int(kd.get("z", 0))
		n.add_child(lv)
		sprites.append(lv)
		_drivers.append({"host": n, "sprite": lv, "driver": "vent", "kd": kd})
		return
	var s: LiveSprite = LiveSprite.make(String(kd.get("strip", kind)), float(kd.get("fps", 0.0)))
	if s == null:
		return
	var at: Array = kd.get("at", [0, 0]) as Array
	s.position = Vector2(float(at[0]), float(at[1]))
	s.z_index = int(kd.get("z", 0))
	var g: float = float(kd.get("glow", 1.0))  # > 1: HDR so the true glow blooms the flame a pixel or two (a lamp's painted flame did; a drawn flame over it must keep that light)
	if g > 1.001:
		s.self_modulate = Color(g, g, g, 1.0)
	n.add_child(s)
	if bool(kd.get("hide_host_draw", false)):  # Run 44 A: the host stops drawing its own flame (SnowBrazier reads the meta); only the r44 block sets it
		n.set_meta(&"live_drawn", true)
		(n as CanvasItem).queue_redraw()
	sprites.append(s)
	_drivers.append({"host": n, "sprite": s, "driver": drv, "kd": kd, "was_lit": false, "kindle": 0})


# ------------------------------------------------------------------ each tick
func _physics_process(_d: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t += 1
	if _t % 20 == 1:
		_scan_auto()
	var i: int = _drivers.size() - 1
	while i >= 0:
		var dv: Dictionary = _drivers[i]
		if not is_instance_valid(dv["host"]) or not is_instance_valid(dv["sprite"]):  # a chunk that streamed out took its lamp / vent with it
			_drivers.remove_at(i)
			i -= 1
			continue
		match String(dv["driver"]):
			"lamp":
				_drive_lamp(dv)
			"brazier":
				_drive_brazier(dv)
			"ring_pulley":
				_drive_ring_pulley(dv)
		i -= 1
	cost_us = Time.get_ticks_usec() - t0
	cost_max_us = maxi(cost_max_us, cost_us)


## A rest lantern: a low flame once he has used it, a high flare for the 45 ticks after it heals him, the full flicker otherwise.
func _drive_lamp(dv: Dictionary) -> void:
	var host: Node = dv["host"] as Node
	var s: LiveSprite = dv["sprite"] as LiveSprite
	var kd: Dictionary = dv["kd"] as Dictionary
	var given: bool = int(host.get(&"_glow")) > 0
	var used: bool = bool(host.get(&"used"))
	var sets: Dictionary = s.meta.get("sets", {}) as Dictionary
	var want: String = "high" if given else ("low" if used else "")
	if want == "":
		if not s.seq.is_empty():
			s.seq = []
		s.tpf = clampi(roundi(60.0 / maxf(1.0, float(kd.get("fps", s.meta.get("fps", 10))))), 1, 12)
	else:
		var arr: Array = sets.get(want, []) as Array
		var sq: Array[int] = []
		for v: Variant in arr:
			sq.append(int(v))
		if s.seq != sq:
			s.seq = sq
		s.tpf = int(kd.get("tpf_" + want, 4 if want == "high" else 8))
	s.step_now()


## A brazier burns only while it is lit; the tick it catches the flame plays its HIGH frames once at double speed (the kindle), then the loop.
func _drive_brazier(dv: Dictionary) -> void:
	var host: Node = dv["host"] as Node
	var s: LiveSprite = dv["sprite"] as LiveSprite
	var lit: bool = bool(host.get(&"lit"))
	if lit and not bool(dv["was_lit"]):
		dv["kindle"] = int((dv["kd"] as Dictionary).get("kindle_ticks", 24))
	dv["was_lit"] = lit
	s.hold_hidden = not lit
	if not lit:
		s.frame_now = -1
		return
	var sets: Dictionary = s.meta.get("sets", {}) as Dictionary
	if int(dv["kindle"]) > 0:
		dv["kindle"] = int(dv["kindle"]) - 1
		var sq: Array[int] = []
		for v: Variant in (sets.get("high", []) as Array):
			sq.append(int(v))
		if s.seq != sq:
			s.seq = sq
		s.tpf = 3
	else:
		if not s.seq.is_empty():
			s.seq = []
		s.tpf = clampi(roundi(60.0 / maxf(1.0, float((dv["kd"] as Dictionary).get("fps", s.meta.get("fps", 12))))), 1, 12)
	s.step_now()


## Run 44 A (3b2, the lead + D: the let-go CUE): a pulley block over a hook ring. Its ring is the grapple_ring node right under it (found by position, within 6 px across and
## 40 px down). Slack while nobody hangs on it; taut while the hero's rope pulls him to it; on the tick he ARRIVES (the pull becomes the hold) it snaps down and its sheave turns
## for `snap_ticks` (the moment a let-go flings him); taut again while he hangs. Reads the hero's Grapple only (no hook in the ring).
func _drive_ring_pulley(dv: Dictionary) -> void:
	var s: LiveSprite = dv["sprite"] as LiveSprite
	var kd: Dictionary = dv["kd"] as Dictionary
	var ring: Node2D = dv["ring"] as Node2D if is_instance_valid(dv["ring"]) else null
	if ring == null and _t % 15 == 1:
		var at: Vector2 = to_global(dv["at"] as Vector2)
		for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
			var r: Node2D = n as Node2D
			if r != null and absf(r.global_position.x - at.x) <= 6.0 and r.global_position.y > at.y and r.global_position.y - at.y <= 40.0:
				ring = r
				break
		dv["ring"] = ring
	var want: String = "slack"
	var hero: Hero = room.get(&"hero") as Hero if room != null else null
	if ring != null and hero != null and hero.grapple != null and hero.grapple.anchor_node == ring:
		want = pulley_state(hero.grapple.phase, hero.tick - int(hero.grapple.get(&"_arrive_tick")), int(kd.get("snap_ticks", 8)))
	dv["state"] = want
	var arr: Array = (s.meta.get("sets", {}) as Dictionary).get(want, [0]) as Array
	var sq: Array[int] = [int(arr[0]) if not arr.is_empty() else 0]
	if s.seq != sq:
		s.seq = sq
	s.step_now()


## The pulley's drawing for the rope on its ring: taut on the pull, snap for the first `snap_ticks` of the hold (he has just arrived), taut after, slack otherwise.
static func pulley_state(phase: StringName, since_arrive: int, snap_ticks: int) -> String:
	if phase == Grapple.PHASE_PULL:
		return "taut"
	if phase == Grapple.PHASE_HOLD:
		return "snap" if since_arrive >= 0 and since_arrive < snap_ticks else "taut"
	return "slack"
