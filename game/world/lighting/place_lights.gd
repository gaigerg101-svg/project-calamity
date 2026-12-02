class_name PlaceLights
extends Node2D
## Run 42 lane L (docs/goal42/ITER_L.md): the light of a PLACE, from ONE data file per place (data/light_<place>.json, lane L's; lane A appends rows
## for the lamps, vents, braziers it places under "scenes_a"). A room calls `PlaceLights.build(room, cam, place, scene_id)` once, near the end of its _ready.
##   kinds   {colour, bands, energy, mode, parts[], rim{reach, colour}}: every light is a few flat banded lights (BandedLight shapes: round, strip on the walk line,
##           shaft, plume) in the source's own colour, on ROOM_MASK (they light the PICTURES only: never the hero's body, an enemy, or a danger mark: crimson stays the
##           brightest thing). A drawn host + a light + a reason (Run 36 rule L2): no host, no light.
##   scenes  {scene id: [{kind, x, y, e?}]} world px, y = the source's anchor (the lamp's foot on the walk line, the vent's foot, a glow's centre).
##   auto    [{group, kind}] nodes that already exist (hot vents, rest lamps) get their light as a child, so no coordinates and a streamed chunk takes it away.
##   pictures true = this place has no tracker of its own (the Wasteland): the sky/far/mid/near bands and each chunk's "Play" picture take the place's ambient and
##           the glow_surface material (light adds the picture's own texel in the light's colour; the painting returns in the glow).
## THE HERO'S NEAR SIDE: when he stands within a lit source's `rim.reach`, the char_light 1 px RIM of the LightRig turns to it: its colour, its direction, 3 steps
## (0.35 / 0.65 / 1.0) by distance. A rim on his silhouette's near edge, never a fill or a halo (no body aura, GG 12 Nov).
## F2 LIGHT > R42 PLACE LIGHTS (ON; OFF = v3-r37-final exactly). Numbers: data/config.json "r42l" (energy_k, ambient_k, rim_k, max_on_screen).

const ROW: StringName = &"r42l_place_lights"
const GLOW_ROW: StringName = &"r42l_glow_tune"
const SECTION: String = "r42l"
const DATA_PATH: String = "res://data/light_%s.json"
const ROOM_MASK: int = 8  ## RoomLights.ROOM_MASK: the pictures carry it, these lights reach only it
const SURFACE_SHADER: String = "res://game/shaders/glow_surface.gdshader"
const RIM_STEPS: Array[float] = [0.35, 0.65, 1.0]
const CHEST_Y: float = -26.0

static var _cache: Dictionary[String, Dictionary] = {}
## Tests and the still tool: entries merged over a place's data (top level, per key), e.g. {"kinds": {"vent": {"energy": 2.0}}}.
static var override: Dictionary = {}

var room: Node2D = null
var cam: Camera2D = null
var place: String = ""
var scene_id: String = ""
var pd: Dictionary = {}
var cfg: Dictionary = {}
var rig: LightRig = null
var lights: Array[PointLight2D] = []  ## every light made (tests, the cap)
var on_screen: int = 0
var rim_step: float = 0.0  ## the hero's near-side rim now (0 = none; tests)
var rim_kind: String = ""
var cost_us: int = 0  ## CPU time of the last tick (the frame-time check reads it)
var cost_max_us: int = 0  ## the worst tick so far (the first tick that makes a light also makes its pictures)
var ready_us: int = 0  ## this node's _ready (the data file, the rows, the pictures)
var _t: int = 0
var _items: Array[Dictionary] = []  ## {node, role, last}: the pictures this node dims
var _seen: Dictionary[int, bool] = {}
var _auto_seen: Dictionary[int, bool] = {}
var _surfaces: Dictionary[String, ShaderMaterial] = {}
var _rim_src: Array[Dictionary] = []  ## {node, at (local to node), kind}
var _rim_dirty: bool = false
var _lights_on: bool = true


static func register_f2() -> void:
	LivePlace.register_f2()  # Run 43 L: LIFE > R43 LIVING PLACES (registered with the light rows, in setup)
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("LIGHT", ROW, "R42 PLACE LIGHTS",
		"ON (Run 42 L, GG 21 Nov: 'better lighting feel, glow'): every lamp, fire, vent, crack and cap lights what is round it (flat banded pools and strips on the ground and the walls, in the source's own colour; the pictures only, never him or a danger mark) and his near edge takes the light's colour as a 1 px rim, 3 steps. Data: data/light_<place>.json. OFF: the places as Run 37 left them", true)
	F2Tunables.add_toggle("LIGHT", NOTE_ROW, "R43 LIGHT NOTE",
		"ON (Run 43 L, GG 21 Nov: the lamp pool and the glowcaps 'a step stronger', the searchlight's crimson pool readable, and no lit BOX): every lamp, sap and fire pool is a half ellipse on the floor's top rows with an ordered-dither rim (nothing above the line, nothing below it), the Wasteland lamp and the Forest glowcaps one step stronger, the Warden's searchlight lands in a larger, stronger pool (crimson at lock). Data: kinds.<kind>.r43 in data/light_<place>.json. OFF: Run 42's numbers", true)
	F2Tunables.add_toggle("LIGHT", GLOW_ROW, "R42 GLOW TUNE",
		"ON (Run 42 L): the glow tuned per place so lights bloom by a few pixels and never wash the art: the Fortress's lit windows bloom in the Wasteland, and each place sets its glow strength and ceiling (data/light_<place>.json 'glow'). Danger (crimson tells) and pickups keep the strongest glow; lamps and the hero's eye sit under them. OFF: Run 41's glow numbers, no lit windows", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


const NOTE_ROW: StringName = &"r43l_light_note"


## F2 LIGHT > R43 LIGHT NOTE (ON; OFF = Run 42's numbers): GG's note, a lamp's pool is a falloff hugging the floor, not a lit box; the Wasteland lamp, the Forest glowcaps and the searchlight's landing pool a step stronger.
static func note_on() -> bool:
	return F2Tunables.has(NOTE_ROW) and F2Tunables.get_b(NOTE_ROW, true)


static func glow_on() -> bool:
	return F2Tunables.has(GLOW_ROW) and F2Tunables.get_b(GLOW_ROW, true)


static var _glow_data: Dictionary = {}


## FxSpawner's one-line hook (F2 LIGHT > R42 GLOW TUNE): the sword's light blow and the guard's steel flare get their drawing's colours a step above 1.0 (data/light_glow.json hit_ids),
## so the true glow blooms them a pixel or two and they read at 1x. The sheet is untouched; OFF = Run 41.
static func glow_hit(sprite: AnimatedSprite2D, game_id: StringName) -> void:
	if not glow_on() or sprite == null:
		return
	if _glow_data.is_empty() and FileAccess.file_exists("res://data/light_glow.json"):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/light_glow.json"))
		if v is Dictionary:
			_glow_data = v as Dictionary
	var ids: Dictionary = _glow_data.get("hit_ids", {}) as Dictionary
	if ids.has(String(game_id)):
		var g: float = float(ids[String(game_id)])
		sprite.self_modulate = Color(g, g, g, 1.0)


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
	for k: Variant in override.keys():
		var nv: Variant = override[k]
		if nv is Dictionary and out.get(k, null) is Dictionary:
			var merged: Dictionary = (out[k] as Dictionary).duplicate(true)
			for kk: Variant in (nv as Dictionary).keys():
				var sub: Variant = (nv as Dictionary)[kk]
				if sub is Dictionary and merged.get(kk, null) is Dictionary:
					(merged[kk] as Dictionary).merge(sub as Dictionary, true)
				else:
					merged[kk] = sub
			out[k] = merged
		else:
			out[k] = nv
	return out


static func build(host: Node2D, camera: Camera2D, place_id: String, scene: String) -> PlaceLights:
	register_f2()
	LivePlace.build(host, camera, place_id, scene)  # Run 43 L: the drawn loops of the place (data/live_<place>.json); no room file changes
	if host == null or not (on() or glow_on()):
		return null
	var p: PlaceLights = PlaceLights.new()
	p.name = "PlaceLights"
	p.room = host
	p.cam = camera
	p.place = place_id
	p.scene_id = scene
	host.add_child(p)
	return p


## The place lights of the current scene's room, or null.
static func of(tree: SceneTree) -> PlaceLights:
	return tree.get_first_node_in_group(&"place_lights") as PlaceLights if tree != null else null


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	add_to_group(&"place_lights")
	cfg = CombatConfig.section(SECTION)
	pd = data(place)
	process_priority = 24
	process_physics_priority = 101  # after the LightRig (100): the near-side rim is set over its own
	_lights_on = on()
	_find_rig()
	if _lights_on:
		_build_lights()
	if glow_on():
		_build_emit()
		var gl: Dictionary = pd.get("glow", {}) as Dictionary
		PostGrade.tune_gain = float(gl.get("gain", 1.0))
		PostGrade.tune_max = float(gl.get("max", 1.0))
	ready_us = Time.get_ticks_usec() - t0


func _build_lights() -> void:
	for key: String in ["scenes", "scenes_a"]:
		var sc: Dictionary = pd.get(key, {}) as Dictionary
		for rv: Variant in (sc.get(scene_id, []) as Array):
			_add_row(rv as Dictionary)
	if bool(pd.get("rd_lights", false)):  # the room's own light rows (the Snow's rd["lights"]): the same positions, the place's own kinds
		var rdv: Variant = room.get("rd")
		if rdv is Dictionary:
			for lv: Variant in ((rdv as Dictionary).get("lights", []) as Array):
				_add_row(lv as Dictionary)
	if bool(pd.get("pictures", false)):
		_track_room()
	elif _lights_on and not ((pd.get("light_extra_roles", {}) as Dictionary).get(scene_id, []) as Array).is_empty():
		_light_extra_roles()


func _exit_tree() -> void:
	PostGrade.tune_gain = 1.0  # the next room starts from Run 41's glow
	PostGrade.tune_max = 1.0


func _find_rig() -> void:
	if room == null:
		return
	for c: Node in room.get_children():
		if c is LightRig:
			rig = c as LightRig
			return


func _kind(k: String) -> Dictionary:
	var kd: Dictionary = (pd.get("kinds", {}) as Dictionary).get(k, {}) as Dictionary
	if kd.has("r43") and note_on():  # F2 LIGHT > R43 LIGHT NOTE: the kind's "r43" keys replace its Run 42 numbers (parts are replaced whole)
		var m: Dictionary = kd.duplicate(true)
		for kk: Variant in (kd["r43"] as Dictionary).keys():
			m[kk] = (kd["r43"] as Dictionary)[kk]
		m.erase("r43")
		if m.has("r44") and LivePlace.r44_on():  # Run 44 A (NEXT 3: the S5 lantern pool was faint): F2 LIFE > R44 LIVING WORLD layers the kind's "r44" keys on top
			for kk2: Variant in (m["r44"] as Dictionary).keys():
				m[kk2] = (m["r44"] as Dictionary)[kk2]
		m.erase("r44")
		return m
	return kd


func _ek() -> float:
	return float(cfg.get("energy_k", 1.0))


# ------------------------------------------------------------------ lights
func _add_row(d: Dictionary) -> void:
	var kd: Dictionary = _kind(String(d.get("kind", "")))
	if kd.is_empty():
		return
	var at: Vector2 = Vector2(roundf(float(d.get("x", 0.0))), roundf(float(d.get("y", 0.0))))
	if not bool(kd.get("no_light", false)):  # a kind that only turns his rim (the room's own system draws its light)
		_make(self, at, kd, String(d.get("kind", "")), float(d.get("e", 1.0)), null)
	if kd.has("rim"):
		_rim_src.append({"node": self, "at": at, "kind": String(d.get("kind", ""))})


## The few banded lights of one kind at `at` (local to `parent`), one work item per part: each part's picture is made by the budgeted queue (_drain_work: at most WORK_BUDGET_US a tick, at
## least one part), never all at once, so a first lamp or vent never costs one 70 ms frame (Run 42 L: the first scan measured 68 ms in one tick). `bound`: the node whose state drives the
## light (a vent, a lamp).
func _make(parent: Node2D, at: Vector2, kd: Dictionary, kind: String, e_row: float, bound: Node2D) -> void:
	var parts: Array = kd.get("parts", []) as Array
	if parts.is_empty():
		parts = [{"shape": "round", "r": int(kd.get("radius", 64)), "oy": 0, "e": 1.0}]
	for pv: Variant in parts:
		_work.append({"parent": parent, "at": at, "kd": kd, "kind": kind, "e_row": e_row, "bound": bound, "part": pv})


const WORK_BUDGET_US: int = 8000
var _work: Array[Dictionary] = []  ## {parent, at, kd, kind, e_row, bound, part}: lights still to make
var work_done: int = 0  ## tests


func _drain_work() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _work.is_empty():
		var it: Dictionary = _work.pop_front() as Dictionary
		if is_instance_valid(it["parent"]) and (it["bound"] == null or is_instance_valid(it["bound"])):  # a chunk that streamed out before its turn took its lamp with it
			_make_part(it["parent"] as Node2D, it["at"] as Vector2, it["kd"] as Dictionary, String(it["kind"]), float(it["e_row"]), it["bound"] as Node2D, it["part"] as Dictionary)
			work_done += 1
		if Time.get_ticks_usec() - t0 >= WORK_BUDGET_US:
			return


func _make_part(parent: Node2D, at: Vector2, kd: Dictionary, kind: String, e_row: float, bound: Node2D, part: Dictionary) -> void:
	var col: Color = Color(str(kd.get("colour", "cf9d68")))
	var e0: float = float(kd.get("energy", 1.0)) * e_row * _ek()
	var mode: String = String(kd.get("mode", "steady"))
	var shape: String = String(part.get("shape", "round"))
	var bands: int = int(part.get("bands", int(kd.get("bands", 3))))
	var pe: float = e0 * float(part.get("e", 1.0))
	var l: PointLight2D = null
	var reach: float = 0.0
	var oy: float = float(part.get("oy", 0.0))
	var ox: float = float(part.get("ox", 0.0))
	var outer: float = float(part.get("outer", kd.get("outer", -1.0)))
	if shape == "round" and outer < 0.0:
		var r: int = int(part.get("r", 64))
		l = BandedLight.make(r, bands, col, pe)
		l.position = at + Vector2(ox, oy)
		reach = float(r)
	else:
		if shape == "round":
			shape = "ellipse"  # a round pool with its own faintest band: the shaped-light picture of a circle
		var rx: int = int(part.get("rx", part.get("r", 32)))
		var ry: int = int(part.get("ry", part.get("r", 8)))
		l = PointLight2D.new()
		l.texture = BandedLight.shape_texture(shape, rx, ry, bands, float(part.get("slant", 0.0)), outer)
		l.color = col
		l.energy = pe
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# the picture's own box: a strip hangs from its top row (on the walk line), a shaft from its top, a plume stands on its foot, a round shape is centred
		var off: Vector2 = Vector2.ZERO
		match shape:
			"strip", "pool":
				off = Vector2(0.0, float(ry) * 0.5 - 1.0)
			"shaft", "cone":
				off = Vector2(0.0, float(ry) * 0.5)
			"plume":
				off = Vector2(0.0, -float(ry) * 0.5)
		l.offset = off.round()
		l.position = at + Vector2(ox, oy)
		reach = float(maxi(rx, ry)) + 16.0
	l.name = "PL_%s_%s_%d" % [kind, shape, lights.size()]
	l.range_item_cull_mask = ROOM_MASK
	l.set_meta(&"kind", kind)
	l.set_meta(&"reach", reach)
	l.set_meta(&"energy", pe)
	l.set_meta(&"mode", mode)
	if String(kd.get("gate", "")) != "":
		l.set_meta(&"gate", String(kd["gate"]))
		l.set_meta(&"anchor", parent.to_global(at))
	if bound != null:
		l.set_meta(&"bound", bound.get_instance_id())
	l.enabled = false
	parent.add_child(l)
	lights.append(l)


# ------------------------------------------------------------------ nodes that exist already (vents, lamps)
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
			var at: Vector2 = Vector2.ZERO
			if n2 is HotVent:
				var hv: HotVent = n2 as HotVent
				at = Vector2(roundf(hv.column.position.x + hv.column.size.x * 0.5), roundf(hv.column.position.y + hv.column.size.y))
			_make(n2, at, kd, String(a.get("kind", "")), 1.0, n2)
			if kd.has("rim"):
				_rim_src.append({"node": n2, "at": at, "kind": String(a.get("kind", ""))})


## Another system's glows get a ground pool under them (data "pool_from": [{node, kinds: {their kind: my kind}, floor_y}]): the Forest's vein and cap lights (DarkGlow) each get a
## flat pool on the walk line under their x, parented to the same chunk (so it streams away with it). Once per light.
func _scan_pools() -> void:
	for pf: Variant in (pd.get("pool_from", []) as Array):
		var pfd: Dictionary = pf as Dictionary
		var host: Node = room.get_node_or_null(NodePath(String(pfd.get("node", "")))) if room != null else null
		if host == null:
			continue
		var kinds: Dictionary = pfd.get("kinds", {}) as Dictionary
		var floor_y: float = float(pfd.get("floor_y", 320.0))
		var rdv: Variant = room.get("rd")
		if rdv is Dictionary and (rdv as Dictionary).has("floor_y"):
			floor_y = float((rdv as Dictionary)["floor_y"])
		var ls: Variant = host.get(&"lights")
		if not (ls is Array):
			continue
		for lv: Variant in (ls as Array):
			if not is_instance_valid(lv):
				continue
			var l: PointLight2D = lv as PointLight2D
			var kk: String = String(l.get_meta(&"kind", ""))
			if not kinds.has(kk) or _auto_seen.has(l.get_instance_id()):
				continue
			_auto_seen[l.get_instance_id()] = true
			var par: Node2D = l.get_parent() as Node2D
			var kd: Dictionary = _kind(String(kinds[kk]))
			if par == null or kd.is_empty():
				continue
			_make(par, Vector2(l.position.x, floor_y - par.global_position.y + 0.0), kd, String(kinds[kk]), 1.0, null)


# ------------------------------------------------------------------ a searchlight shaft lights what it touches (the Warden's Eye, lane E's WardenShaft)
## A node in group `light_sources` that exposes `beam_from`, `beam_to` (world px), `beam_half_px` and `locked` (lane E's contract) gets ONE landing pool where its ray ends (a flat banded
## ellipse on the pictures: the trench floor, the gantry, a sandbag pile), pale while it sweeps, crimson at a low energy while it is locked (the shaft's own lock colour stays the
## brightest thing: this never adds glow over it). Hidden or absent shaft (visible false, from == to) = the pool is off. data kind "searchlight".
var _beams: Array[Dictionary] = []  ## {node, light}


func _scan_beams() -> void:
	var kd: Dictionary = _kind("searchlight")
	if kd.is_empty() or room == null:
		return
	for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
		if _auto_seen.has(n.get_instance_id()) or not (n is Node2D) or n.get(&"beam_to") == null or n.get(&"beam_from") == null or not room.is_ancestor_of(n):
			continue
		_auto_seen[n.get_instance_id()] = true
		var part: Dictionary = (kd.get("parts", [{}]) as Array)[0] as Dictionary
		var l: PointLight2D = PointLight2D.new()
		l.texture = BandedLight.shape_texture("ellipse", int(part.get("rx", 70)), int(part.get("ry", 24)), int(kd.get("bands", 3)), 0.0, float(part.get("outer", 0.3)))
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.range_item_cull_mask = ROOM_MASK
		l.name = "PL_searchlight_%d" % _beams.size()
		l.enabled = false
		add_child(l)  # not in `lights`: the cap and the flicker steps of the room's lights never touch a shaft's pool
		_beams.append({"node": n, "light": l})


## A bool property of a node that may not have it (a fake shaft in a test, an older shaft): false then.
func _flag(n: Object, prop: StringName) -> bool:
	var v: Variant = n.get(prop)
	return v is bool and v as bool


func _tick_beams() -> void:
	if _beams.is_empty():
		return
	var kd: Dictionary = _kind("searchlight")
	var part: Dictionary = (kd.get("parts", [{}]) as Array)[0] as Dictionary
	var i: int = _beams.size() - 1
	while i >= 0:
		var b: Dictionary = _beams[i]
		i -= 1
		if not is_instance_valid(b["node"]) or not is_instance_valid(b["light"]):
			_beams.remove_at(i + 1)
			continue
		var n: Node2D = b["node"] as Node2D
		var l: PointLight2D = b["light"] as PointLight2D
		var from_v: Vector2 = n.get(&"beam_from") as Vector2
		var to_v: Vector2 = n.get(&"beam_to") as Vector2
		var live: bool = n.is_visible_in_tree() and from_v.distance_to(to_v) > 4.0
		var locked: bool = _flag(n, &"locked") or _flag(n, &"warn") or _flag(n, &"fire")  # the shaft's own crimson tones: the warning, the lock, the guns
		l.enabled = live
		if not live:
			continue
		l.global_position = to_v.round() + Vector2(0.0, float(part.get("oy", 0.0)))
		var lk: Dictionary = kd.get("locked", {}) as Dictionary
		l.color = Color(str(lk.get("colour", "e0314a"))) if locked else Color(str(kd.get("colour", "b5b4d0")))
		l.energy = (float(lk.get("energy", 0.5)) if locked else float(kd.get("energy", 1.0)) * float(part.get("e", 1.0))) * _ek()


# ------------------------------------------------------------------ painted windows that light up (far bands)
## data "emit": [{layer, check, colour, gain, rects: [[x, y, w, h], ...]}]: the painted dark windows of a far picture (the Wasteland's Fortress on its mesa) drawn again
## in the lamp colour over their own pixels, above 1.0 so the true glow blooms them a pixel or two (HDR self_modulate). Each rect is a child of the picture's own sprite, so it rides
## the picture's parallax; it is made only when the picture still has the window's dark `check` colour at the rect's first pixel (a repainted band is left alone). Unlit, whole pixels.
var emit_sprites: Array[Sprite2D] = []  ## tests


func _build_emit() -> void:
	var fl: Variant = room.get("far_layers") if room != null else null
	if not (fl is Array):
		return
	for ev: Variant in (pd.get("emit", []) as Array):
		var e: Dictionary = ev as Dictionary
		var host: Sprite2D = null
		for h: Variant in (fl as Array):
			for c: Node in (h as Node2D).get_children():
				if c is Sprite2D and String(c.name) == String(e.get("layer", "")):
					host = c as Sprite2D
		if host == null or host.texture == null:
			continue
		var img: Image = host.texture.get_image()
		var check: Color = Color(str(e.get("check", "251c27")))
		var col: Color = Color(str(e.get("colour", "e08a14")))
		var g: float = float(e.get("gain", 2.6)) * float(cfg.get("emit_k", 1.0))
		for rv: Variant in (e.get("rects", []) as Array):
			var r: Array = rv as Array
			var rx: int = int(r[0])
			var ry: int = int(r[1])
			if img == null or rx >= img.get_width() or ry >= img.get_height() or not img.get_pixel(rx, ry).is_equal_approx(check):
				continue
			var patch: Image = Image.create(int(r[2]), int(r[3]), false, Image.FORMAT_RGBA8)
			patch.fill(Color(1.0, 1.0, 1.0, 1.0))
			var sp: Sprite2D = Sprite2D.new()
			sp.name = "LitWindow%d" % emit_sprites.size()
			sp.texture = ImageTexture.create_from_image(patch)
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(float(rx), float(ry))
			sp.light_mask = 0
			sp.self_modulate = Color(col.r * g, col.g * g, col.b * g, 1.0)
			host.add_child(sp)
			emit_sprites.append(sp)


# ------------------------------------------------------------------ the pictures (a place with no tracker of its own)
func _track_room() -> void:
	var fl: Variant = room.get("far_layers")
	if fl is Array:
		for h: Variant in (fl as Array):
			var holder: Node2D = h as Node2D
			if holder == null:
				continue
			var parts: PackedStringArray = String(holder.name).split("_")
			var role: String = parts[1] if parts.size() > 1 else "far"
			for c: Node in holder.get_children():
				if c is Sprite2D:
					track(c as Sprite2D, role)
	var ch: Variant = room.get("chunks_host")
	if ch is Node2D:
		for c: Node in (ch as Node2D).get_children():
			_on_chunk(c)
		(ch as Node2D).child_entered_tree.connect(_on_chunk)


## A place that has a tracker of its own (the Snow's SnowLights lights the play and near pictures only) can let more picture roles take the place's lights (data "light_extra_roles": {scene id: ["mid"]},
## gain from "role_gain"; the Mountain only: on the open snow the hills behind a lamp lit as a grey disc): the rock wall behind a fire or a brazier is warmed too. Their ambient is left alone (no dim): the lights add only.
func _light_extra_roles() -> void:
	var fl: Variant = room.get("far_layers")
	if not (fl is Array):
		return
	var want: Array = (pd.get("light_extra_roles", {}) as Dictionary).get(scene_id, []) as Array
	for h: Variant in (fl as Array):
		var holder: Node2D = h as Node2D
		if holder == null:
			continue
		var parts: PackedStringArray = String(holder.name).split("_")
		var role: String = parts[1] if parts.size() > 1 else ""
		if not want.has(role):
			continue
		for c: Node in holder.get_children():
			var sp: Sprite2D = c as Sprite2D
			if sp != null and sp.material == null:
				sp.light_mask = sp.light_mask | ROOM_MASK
				sp.material = _surface(role)


func _on_chunk(n: Node) -> void:
	for c: Node in n.get_children():
		if c is Sprite2D and String(c.name) == "Play":
			track(c as Sprite2D, "play")


## A picture the place draws: dim it by the place's ambient for its role and, for the lit roles, let the lights light it.
func track(ci: CanvasItem, role: String) -> void:
	if ci == null or _seen.has(ci.get_instance_id()):
		return
	_seen[ci.get_instance_id()] = true
	var lit: Array = pd.get("lit_roles", ["play", "near"]) as Array
	if lit.has(role):
		ci.light_mask = ci.light_mask | ROOM_MASK
		if ci.material == null:
			ci.material = _surface(role)
	_items.append({"node": ci, "role": role, "last": Color(-1.0, 0.0, 0.0)})


func _surface(role: String) -> ShaderMaterial:
	if _surfaces.has(role):
		return _surfaces[role]
	var gains: Dictionary = pd.get("role_gain", {}) as Dictionary
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SURFACE_SHADER) as Shader
	m.set_shader_parameter(&"gain", float(gains.get(role, 1.0)))
	_surfaces[role] = m
	return m


func _ambient(role: String) -> Color:
	var roles: Dictionary = (pd.get("dark", {}) as Dictionary).get("roles", {}) as Dictionary
	var rc: Array = roles.get(role, [1.0, 1.0, 1.0]) as Array
	var k: float = float(cfg.get("ambient_k", 1.0)) * float(pd.get("ambient_k", 1.0))
	return Color(lerpf(1.0, float(rc[0]), k), lerpf(1.0, float(rc[1]), k), lerpf(1.0, float(rc[2]), k), 1.0)


func _process(_d: float) -> void:
	var cache: Dictionary = {}
	var i: int = _items.size() - 1
	while i >= 0:
		var it: Dictionary = _items[i]
		if not is_instance_valid(it["node"]):  # a chunk that streamed out took its picture with it
			_items.remove_at(i)
			i -= 1
			continue
		var role: String = String(it["role"])
		if not cache.has(role):
			cache[role] = _ambient(role)
		var want: Color = cache[role] as Color
		if not (it["last"] as Color).is_equal_approx(want):
			(it["node"] as CanvasItem).self_modulate = want
			it["last"] = want
		i -= 1


# ------------------------------------------------------------------ each tick
func _physics_process(_d: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t += 1
	if not _lights_on:
		return
	if rig == null and _t % 30 == 1:
		_find_rig()
	_drain_work()
	if _t % 20 == 1:
		_scan_auto()
		_scan_pools()
		_scan_beams()
	_tick_beams()
	var c: Camera2D = cam
	if c == null or not is_instance_valid(c):
		c = get_viewport().get_camera_2d()
	if c != null:
		_tick_lights(c)
	_tick_rim()
	cost_us = Time.get_ticks_usec() - t0
	cost_max_us = maxi(cost_max_us, cost_us)


func _tick_lights(c: Camera2D) -> void:
	var view: Rect2 = Rect2(c.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	var cap: int = int(cfg.get("max_on_screen", 10))
	var flick: Array = cfg.get("flicker_steps", [1.0, 0.86, 0.94]) as Array
	var ft: int = int(cfg.get("flicker_ticks", 7))
	var pulse: Array = cfg.get("pulse_steps", [1.0, 0.8]) as Array
	var pt: int = int(cfg.get("pulse_ticks", 180))
	on_screen = 0
	var i: int = lights.size() - 1
	while i >= 0:
		if not is_instance_valid(lights[i]):  # its host streamed out: check before the typed assignment
			lights.remove_at(i)
			i -= 1
			continue
		var l: PointLight2D = lights[i]
		var reach: float = float(l.get_meta(&"reach", 64.0))
		var near: bool = view.grow(reach).has_point(l.global_position)
		var want: bool = near and on_screen < cap
		if want and l.has_meta(&"gate") and not _gate_open(String(l.get_meta(&"gate")), l.get_meta(&"anchor") as Vector2):
			want = false  # a source that is not burning lights nothing
		if want:
			on_screen += 1
		if l.enabled != want:
			l.enabled = want
		if want:
			l.energy = float(l.get_meta(&"energy", 1.0)) * _mode_k(l, flick, ft, pulse, pt)
		i -= 1


## The flat step a light's energy is at this tick (never a smooth wobble).
func _mode_k(l: PointLight2D, flick: Array, ft: int, pulse: Array, pt: int) -> float:
	var mode: String = String(l.get_meta(&"mode", "steady"))
	match mode:
		"fire":
			return float(flick[(_t / maxi(1, ft)) % flick.size()])
		"pulse":
			return float(pulse[(_t / maxi(1, pt)) % pulse.size()])
		"lamp":
			var lamp: Node = instance_from_id(int(l.get_meta(&"bound", 0))) as Node
			var given: bool = lamp != null and int(lamp.get(&"_glow")) > 0
			var steps: Array = cfg.get("lamp_steps", [1.0, 0.94, 0.97]) as Array
			return (float(cfg.get("lamp_give_k", 1.5)) if given else 1.0) * float(steps[(_t / 20) % steps.size()])
		"vent":
			var vn: Node = instance_from_id(int(l.get_meta(&"bound", 0))) as Node
			if vn is HotVent:
				return _vent_k(vn as HotVent)
	return 1.0


## A vent: a cold ember while dormant, three steps through the TELL, full while it blows (a flat two-step flicker with it).
func _vent_k(v: HotVent) -> float:
	var st: int = v.state()
	if st == HotVent.DORMANT:
		return float(cfg.get("vent_dormant", 0.12))
	if st == HotVent.TELL:
		var ph: int = (v.clock() + v.phase) % maxi(1, v.period)
		var k: float = float(ph - (v.period - v.tell)) / float(maxi(1, v.tell))
		var step: int = clampi(int(k * 3.0), 0, 2)
		return float((cfg.get("vent_tell", [0.3, 0.55, 0.8]) as Array)[step])
	return 1.0 if (_t / 6) % 2 == 0 else float(cfg.get("vent_blow_dip", 0.9))


# ------------------------------------------------------------------ the hero's near side
## The nearest LIT source within its rim reach turns the hero's rim to it: colour, direction, 3 steps by distance. Set after the rig's own tick (physics priority 101).
## Sources: the rows and nodes made above (_rim_src) and the lights of another system named in data "rim_from" ([{node, kinds: {kind: {reach, colour, oy, horizontal}}}], e.g. DarkGlow).
var _b_d: float = INF
var _b_at: Vector2 = Vector2.ZERO
var _b_col: Color = Color.WHITE
var _b_reach: float = 0.0
var _b_kind: String = ""


func _rim_consider(chest: Vector2, at: Vector2, rm: Dictionary, col_fallback: Color, kind: String) -> void:
	var reach: float = float(rm.get("reach", 64.0))
	var d: float = absf(at.x - chest.x) if bool(rm.get("horizontal", false)) else at.distance_to(chest)
	if d > reach or d >= _b_d:
		return
	_b_d = d
	_b_at = Vector2(at.x, chest.y) if bool(rm.get("horizontal", false)) else at
	_b_col = Color(str(rm.get("colour", col_fallback.to_html(false))))
	_b_reach = reach
	_b_kind = kind


func _tick_rim() -> void:
	rim_step = 0.0
	rim_kind = ""
	if rig == null or not is_instance_valid(rig) or rig.hero_mat == null or rig.hero == null or not is_instance_valid(rig.hero):
		return
	var chest: Vector2 = rig.hero.global_position + Vector2(0.0, CHEST_Y)
	_b_d = INF
	var i: int = _rim_src.size() - 1
	while i >= 0:
		var s: Dictionary = _rim_src[i]
		if not is_instance_valid(s["node"]):  # a chunk that streamed out took its lamp with it (check before any cast: a freed cast is an error)
			_rim_src.remove_at(i)
			i -= 1
			continue
		var n: Node2D = s["node"] as Node2D
		i -= 1
		var kd: Dictionary = _kind(String(s["kind"]))
		var rm: Dictionary = kd.get("rim", {}) as Dictionary
		var at: Vector2 = n.to_global(s["at"] as Vector2) + Vector2(float(rm.get("ox", 0.0)), float(rm.get("oy", 0.0)))
		if not _src_lit(n, kd, n.to_global(s["at"] as Vector2)):
			continue
		_rim_consider(chest, at, rm, Color(str(kd.get("colour", "cf9d68"))), String(s["kind"]))
	for rf: Variant in (pd.get("rim_from", []) as Array):
		var rfd: Dictionary = rf as Dictionary
		var host: Node = room.get_node_or_null(NodePath(String(rfd.get("node", "")))) if room != null else null
		if host == null:
			continue
		var kinds: Dictionary = rfd.get("kinds", {}) as Dictionary
		var ls: Variant = host.get(&"lights")
		if not (ls is Array):
			continue
		for lv: Variant in (ls as Array):
			if not is_instance_valid(lv):
				continue
			var l: PointLight2D = lv as PointLight2D
			var kk: String = String(l.get_meta(&"kind", ""))
			if not l.enabled or not kinds.has(kk):
				continue
			var rm2: Dictionary = kinds[kk] as Dictionary
			_rim_consider(chest, l.global_position + Vector2(float(rm2.get("ox", 0.0)), float(rm2.get("oy", 0.0))), rm2, l.color, kk)
	if _b_d == INF:
		if _rim_dirty:
			rig.hero_mat.set_shader_parameter(&"key_dir", rig.key_dir)  # the room's own key again
			_rim_dirty = false
		return
	var u: float = _b_d / maxf(_b_reach, 1.0)
	var step: float = RIM_STEPS[2] if u <= 0.34 else (RIM_STEPS[1] if u <= 0.67 else RIM_STEPS[0])
	step *= float(cfg.get("rim_k", 1.0))
	var dir: Vector2 = (_b_at - chest).normalized()
	if absf(dir.x) < 0.2:  # standing right under it: the rim stays on his upper edge, never lost
		dir = Vector2(0.0 if absf(dir.x) < 0.01 else signf(dir.x) * 0.2, -1.0).normalized()
	rig.hero_mat.set_shader_parameter(&"rim_color", _b_col)
	rig.hero_mat.set_shader_parameter(&"key_dir", dir)
	rig.hero_mat.set_shader_parameter(&"rim_strength", clampf(step, 0.0, 1.0))
	rig.hero_mat.set_shader_parameter(&"rim_px", 1)
	rig.hero_mat.set_shader_parameter(&"rim_bands", 1)
	_rim_dirty = true
	rim_step = step
	rim_kind = _b_kind


## Tests and the still tool: what is tracked and what is lit right now.
func debug_text() -> String:
	var s: PackedStringArray = PackedStringArray()
	s.append("items=%d" % _items.size())
	for it: Dictionary in _items:
		var ci: CanvasItem = it["node"] as CanvasItem
		if ci != null and is_instance_valid(ci) and String(it["role"]) == "play":
			s.append("play(mask=%d mat=%s mod=%s)" % [ci.light_mask, str(ci.material != null), str(ci.self_modulate)])
	for lv: Variant in lights:
		if not is_instance_valid(lv):
			continue
		var l: PointLight2D = lv as PointLight2D
		if l.enabled:
			s.append("%s at %s e=%.2f mask=%d tex=%s" % [l.name, str(l.global_position), l.energy, l.range_item_cull_mask, str(l.texture.get_size() if l.texture != null else Vector2.ZERO)])
	return "; ".join(s)


## A vent that is cold lights no rim; every other source is lit while it exists.
func _src_lit(n: Node2D, kd: Dictionary, at: Vector2 = Vector2.ZERO) -> bool:
	if String(kd.get("mode", "")) == "vent" and n is HotVent:
		return (n as HotVent).state() != HotVent.DORMANT
	if String(kd.get("gate", "")) != "":
		return _gate_open(String(kd["gate"]), at)
	return true


## A gated source burns only while the thing it belongs to does: "brazier_lit" = a SnowBrazier (group brazier) within 70 px of the anchor has `lit` set.
func _gate_open(gate: String, anchor: Vector2) -> bool:
	if gate == "brazier_lit":
		for n: Node in get_tree().get_nodes_in_group(&"brazier"):
			var n2: Node2D = n as Node2D
			if n2 != null and bool(n2.get(&"lit")) and n2.global_position.distance_to(anchor) < 70.0:
				return true
		return false
	return true
