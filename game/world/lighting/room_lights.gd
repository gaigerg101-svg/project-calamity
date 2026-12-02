class_name RoomLights
extends Node2D
## Run 25 lane L: the light of a Trials room. `TrialsRoom._ready()` calls `RoomLights.build(room, rd)` once, after the room's art and
## solids are built (the lead's seam). With F2 LIGHT > R25 ROOM LIGHTS on it adds:
##   * the room's LightRig (/World/Lighting, Run 10): the HERO KEY (his 1 px rim on the side towards the room's key), the shot glow and the
##     beam light, the Ichor shards' amber; one true-glow pass (PostGrade, glow only: colours left as they were);
##   * the room's AMBIENT: the room's own pictures (far, mid, play) dimmed by their self_modulate (data/trials_lights.json "ambient"). Only
##     the pictures: the hero, every enemy, every danger tell and the HUD stay exactly as Run 24 drew them, so danger stays the brightest and
##     he is never washed (a CanvasModulate would dim the tells too);
##   * the room's lights at their SOURCES: one banded light (BandedLight) per light anchor of the room's props manifest
##     (art/arenas/trials/<id>/props.json, lane C; props_r24.json while WORLD > R25 ROOM PROPS is off), parented to the layer the source is
##     painted on (far / mid ride their parallax), whole pixels. They light the room's pictures only (light layer ROOM_MASK): never him;
##   * the light CAP: never more than CAP lights on screen. Room lights come first, the rig's shots next, the Ichor shards last (the rig's
##     pool is held to CAP minus the room lights on screen each tick, and it lights shots before shards).
## OFF = Run 24, byte for byte: nothing is added (tests/r25_l_rig_test.gd).

const ROW: StringName = &"r25_room_lights"
## Lead 11:45: OFF until the look passes the lead's eye (round halos read as orbs; the Cistern's painted shafts dimmed away). Lane L flips it.
const DEFAULT_ON: bool = true
const NORMALS_ROW: StringName = &"r25_normal_maps"
const PROPS_ROW: StringName = &"r25c_room_props"  ## lane C's WORLD > R25 ROOM PROPS (off = the Run 24 pictures, <layer>_r24.png)
const LOFT_ROW: StringName = &"r26l_loft_bells"  ## Run 26 L3: the Loft's lanterns light its bells from below (no lantern halo, no floor oval)
const CHAPEL_ROW: StringName = &"r26l_chapel_rose"  ## Run 26 L3: the Chapel's rose window laid on the floor as solid colour (two failed takes: OFF)
const LOFT_LIP_ROW: StringName = &"r26l_loft_bell_lip"  ## Run 26: the kept Loft bell light with a brighter lip (the judge: "a bit flat"), OFF until kept
const GALLERY_ROW: StringName = &"r26l_gallery_desks"  ## Run 26 leftover: the Gallery's reading desks lit from above (no chandelier halo, no floor oval)
const SURFACE_ROW: StringName = &"r26l_surface_pools"  ## Run 26: in the rooms whose data says so (judged), every floor pool a strip on the walk line, no halo round a flame
const PROC_POOLS_ROW: StringName = &"r26l_processional_pools"  ## Run 26: the Processional's surface pools (its take 2, OFF until the judge keeps it)
const POLISH_ROW: StringName = &"r26c_room_polish"  ## lane C's WORLD > R26 ROOM POLISH (on = <layer>_r26.png + props_r26.json where they exist)
const DATA: String = "res://data/trials_lights.json"
const CAP: int = 16  ## lights on screen at once (Godot 2D reaches ~15-16 per canvas item: RESEARCH section 3)
const ROOM_MASK: int = 8  ## light layer 4: the room's pictures carry it, the room lights reach only it
const LAYERS: Array[String] = ["far", "mid", "play"]
const HEAD_Y: float = -30.0  ## his chest, from his feet: the rim's direction is from here to the key

## Tests and the still tool: entries merged over a room's data (per key), e.g. {"ambient": "#c0c0d0"}.
static var override: Dictionary = {}
## Where the props manifests live (tests point it at user://tests/...): <dir><room id>/props.json.
static var manifest_dir: String = "res://art/arenas/trials/"
static var _data: Dictionary = {}
static var ready_us: int = 0  ## the last room's light build (its _ready), microseconds (the hitch probe reads it)

var room: Node2D = null
var rd: Dictionary = {}
var cfg: Dictionary = {}  ## this room's entry of data/trials_lights.json (with the override)
var rig: LightRig = null
var lights: Array[BandedLight] = []  ## the room's source lights
var anchors: Array[Dictionary] = []  ## {light, layer, at (layer px), kind} per source light (the light check reads them)
var key_pos: Vector2 = Vector2.ZERO
var key_color: Color = Color("b5b4d0")
var ambient: Color = Color.WHITE
var dim_k: float = 1.0  ## a big moment's dim (lane A): the ambient x this while it holds
var _dim_left: int = 0
var cur_k: float = 1.0  ## the dim on the pictures now (1 = none): falls at once, comes back in steps (RETURN_STEP every RETURN_F ticks)
var _ret_f: int = 0
const RETURN_STEP: float = 1.05  ## each step back x1.05 on the modulate = about +11 % luminance (linear light, ^2.2): lane A's flash probe fails a rise over 25 % in 3 ticks
const RETURN_F: int = 3
var on_screen: int = 0  ## room lights on screen this tick (tests)
var manifest_path: String = ""
var emissive: Array[Sprite2D] = []  ## the emissive layers over the pictures (tests)
const GATED: Array[String] = ["door", "shrine", "reward"]  ## dark until the room is clear: the way on, the shrine's flame, the reward altar
const EMIT_GAIN: float = 1.15  ## the emissive mask holds each pixel at full value (its own hue): x this puts its top channel over 1.0 for the true glow


static func register_f2() -> void:
	F2Tunables.add_toggle(LightRig.TAB, ROW, "R25 ROOM LIGHTS", "Run 25: every Trials room lit: warm light pooled on the walls and floor round every painted source, sky shafts, a cool shadow, his rim from the room's key (off = the Run 24 rooms)", DEFAULT_ON)
	F2Tunables.add_toggle(LightRig.TAB, LOFT_ROW, "R26 LOFT BELL LIGHT", "Run 26: the Bell Loft's lanterns light the bronze of its bells from below (no round halo round the lanterns, no oval pools on the deck); off = Run 25's lantern pools (kept by the blind judge 19:28, both orders: ON)", true)
	F2Tunables.add_toggle(LightRig.TAB, SURFACE_ROW, "R26 SURFACE POOLS", "Run 26 (the judge: 'flat oval' floor pools, the shrine candle's tall-oval halo): in the Yard, the Gallery and the Loft (kept by the blind judge) every floor pool lies on the walk line as a straight-sided strip and no flame has a wall halo (off = Run 25's ovals)", true)
	F2Tunables.add_toggle(LightRig.TAB, PROC_POOLS_ROW, "R26 PROCESSIONAL POOLS", "Run 26: the Processional's pools as strips and its lamps and lanterns without a wall halo (its take 2, off until the blind judge keeps it)", false)
	F2Tunables.add_toggle(LightRig.TAB, LOFT_LIP_ROW, "R26 LOFT BELL LIP", "Run 26: with R26 LOFT BELL LIGHT, the bells' lip catches the lanterns brighter and the bronze above falls off faster (the judge: 'a bit flat')", false)
	F2Tunables.add_toggle(LightRig.TAB, GALLERY_ROW, "R26 GALLERY DESK LIGHT", "Run 26: the Gallery's chandeliers light its reading desks and their books from above (no round halo round a chandelier, no oval pools on the floor); off = Run 25's candle pools (kept by the blind judge 19:30, both orders: ON)", true)
	F2Tunables.add_toggle(LightRig.TAB, CHAPEL_ROW, "R26 CHAPEL ROSE LIGHT", "Run 26: the Chapel's rose window lays its colours on the floor as solid light (off = Run 25's window pools)", false)
	F2Tunables.add_toggle(LightRig.TAB, NORMALS_ROW, "R25 NORMAL MAPS", "Run 25 (moonshot): the room lights shade the stone through the rooms' normal maps (off = flat stone)", false)


static func on() -> bool:
	return F2Tunables.get_b(ROW, DEFAULT_ON)


static func load_data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if v is Dictionary:
			_data = v
	return _data


## The room's light, or nothing at all when the row is off (the Run 24 picture).
static func build(r: Node2D, room_data: Dictionary) -> void:
	register_f2()
	if not on():
		return
	var rl: RoomLights = RoomLights.new()
	rl.name = "RoomLights"
	rl.room = r
	rl.rd = room_data
	r.add_child(rl)


## The room lights of the current scene, or null.
## The current scene's own when there is one, else the newest still in the tree (a room on its way out never answers for the next one: the
## sharded gate found an old room's lights answering a later test's call).
static func of(tree: SceneTree) -> RoomLights:
	if tree == null:
		return null
	var best: RoomLights = null
	for n: Node in tree.get_nodes_in_group(&"room_lights"):
		var rl: RoomLights = n as RoomLights
		if rl == null or not rl.is_inside_tree() or rl.is_queued_for_deletion() or (rl.room != null and rl.room.is_queued_for_deletion()):
			continue
		if tree.current_scene != null and rl.room == tree.current_scene:
			return rl
		best = rl  # tree order: the last one is the newest room
	return best


## Lane A's big moment: the room's pictures dim to `k` of the ambient for `ticks` physics ticks, then come back (a fall, never a rise).
static func dim(tree: SceneTree, k: float, ticks: int) -> bool:
	var rl: RoomLights = of(tree)
	if rl == null:
		return false
	if ticks <= 0:  # end it early (a skipped moment): the stepped return starts now, never a snap
		rl._dim_left = 0
		return true
	rl.dim_k = clampf(k, 0.2, 1.0)
	rl._dim_left = ticks
	rl.cur_k = minf(rl.cur_k, rl.dim_k)  # the fall is at once
	rl._ret_f = 0
	return true


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	add_to_group(&"room_lights")
	process_physics_priority = 99  # before the rig (100): it reads the cap set here
	var id: String = String(rd.get("id", ""))
	cfg = (load_data().get(id, {}) as Dictionary).duplicate(true)
	_apply_r26(cfg)
	cfg.merge(override, true)
	ambient = Color(str(cfg.get("ambient", "#ffffff")))
	var ak: float = float(cfg.get("ambient_k", 1.0))  # the still tool's candidates: the room's ambient x this
	ambient = Color(clampf(ambient.r * ak, 0.0, 1.0), clampf(ambient.g * ak, 0.0, 1.0), clampf(ambient.b * ak, 0.0, 1.0), 1.0)
	var k: Array = cfg.get("key", []) as Array
	if k.size() >= 3:
		key_pos = Vector2(float(k[0]), float(k[1]))
		key_color = Color(str(k[2]))
	else:
		key_pos = Vector2(float(rd.get("width", 1280)) * 0.5, -200.0)
	rig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE  # the ambient is on the pictures (above): the rig's CanvasModulate stays white
	rig.no_back_wall = true  # the room's far plate is its back wall
	rig.hero_fill = 1.0
	rig.lift = float(cfg.get("lift", 0.0))
	rig.hero_rim = key_color
	rig.hero_rim_strength = float(cfg.get("rim", 1.0))
	rig.rim_color = key_color
	rig.glow_scale = float(cfg.get("glow_scale", 1.0))
	room.add_child(rig)
	_mark_art()
	_build_sources()
	_build_emissive()
	_build_rain()
	_build_moon()
	_build_bell_lights()
	var steady: int = pools.size() + (1 if bool(cfg.get("moonlit", false)) else 0)  # the Yard: the moon is its key (its cool shadow is the tone)
	for a: Dictionary in anchors:
		if not GATED.has(String(a["kind"])):
			steady += 1
	if steady == 0:
		ambient = Color.WHITE  # no painted source lit yet (no manifest): no dim either (a darker room with no pools reads worse than Run 24: ITER_L 10:35)
	_apply_ambient()
	ready_us = Time.get_ticks_usec() - t0


## The room's pictures: they carry ROOM_MASK (the room lights reach them) on top of the default layer (shots still light them).
func _art_nodes() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for n: String in ["Backdrop_far", "Backdrop_mid", "PlayArt", "PlainArt"]:
		var ci: CanvasItem = room.get_node_or_null(NodePath(n)) as CanvasItem
		if ci != null:
			out.append(ci)
	return out


## The pictures also take the labs' lit surface (game/shaders/lit_surface.gdshader, Run 10): Godot's 2D light multiplies by the surface's
## colour, so on the rooms' near-black stone a candle lit almost nothing (the first stills: rings, no pool); with it each light adds its own
## colour x energy x (surface x albedo_k + wash), in the light's own flat bands. No light near: the picture is exactly as before.
var surface: ShaderMaterial = null


func _mark_art() -> void:
	surface = ShaderMaterial.new()
	surface.shader = load(LightRig.SURFACE_SHADER) as Shader
	surface.set_shader_parameter(&"wash", float(cfg.get("wash", 0.06)))
	surface.set_shader_parameter(&"albedo_k", float(cfg.get("albedo_k", 2.0)))
	surface.set_shader_parameter(&"cap", float(cfg.get("cap", LIGHT_CAP)))
	var normals: bool = F2Tunables.get_b(NORMALS_ROW, false)
	for ci: CanvasItem in _art_nodes():
		ci.light_mask = ci.light_mask | ROOM_MASK
		if ci.material == null:
			ci.material = surface if not normals else _relief(String(ci.name))
	var rim: Variant = cfg.get("moon_rim", null)
	var play: CanvasItem = room.get_node_or_null(^"PlayArt") as CanvasItem
	if rim is Dictionary and play != null and play.material == surface:
		# the play picture alone (its shapes have tops; the far and mid plates are walls of sky and stone) takes the moon on its top rows
		var pm: ShaderMaterial = surface.duplicate() as ShaderMaterial
		var rc: Color = Color(str((rim as Dictionary).get("colour", "#a8b8f0")))
		var rk: float = float((rim as Dictionary).get("k", 0.3))
		pm.set_shader_parameter(&"top_rim", Vector3(rc.r * rk, rc.g * rk, rc.b * rk))
		play.material = pm


## L4 (F2 LIGHT > R25 NORMAL MAPS): the picture's own relief (game/shaders/lit_surface_n.gdshader): props round off at their silhouettes,
## the wall plates' bright stone stands out of its mortar. The room lights then stand LIGHT_HEIGHT px off the wall so N.L reads.
const LIGHT_CAP: float = 0.78  ## a room light never lifts a picture's pixel past this (lit_surface cap): no blown sticks, danger stays brightest
const NORMALS_SHADER: String = "res://game/shaders/lit_surface_n.gdshader"
const LIGHT_HEIGHT: float = 24.0
func _relief(node_name: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(NORMALS_SHADER) as Shader
	m.set_shader_parameter(&"wash", float(cfg.get("wash", 0.06)))
	m.set_shader_parameter(&"albedo_k", float(cfg.get("albedo_k", 2.0)))
	m.set_shader_parameter(&"cap", float(cfg.get("cap", LIGHT_CAP)))
	var play: bool = node_name == "PlayArt" or node_name == "PlainArt"
	m.set_shader_parameter(&"normal_k", float(cfg.get("normal_k", 1.0 if play else 0.6)))
	m.set_shader_parameter(&"lum_k", float(cfg.get("lum_k", 0.0 if play else 1.5)))
	return m


## The ambient is a TONE on the pictures (lit_surface tone_*: the darks and the middles take the room's cool shadow, the painted lights stay as
## painted); the self_modulate carries only lane A's dim (white otherwise).
func _apply_ambient() -> void:
	var a: Color = ramp_ambient() if cfg.has("ambient_ramp") and ambient != Color.WHITE else ambient
	var mid: Color = a.lerp(Color.WHITE, float(cfg.get("tone_mid_k", 0.5)))
	for ci: CanvasItem in _art_nodes():
		var m: ShaderMaterial = ci.material as ShaderMaterial
		if m != null and surface != null and (m.shader == surface.shader or m.shader.resource_path == NORMALS_SHADER):
			m.set_shader_parameter(&"tone_on", a != Color.WHITE)
			m.set_shader_parameter(&"tone_dark", Vector3(a.r, a.g, a.b))
			m.set_shader_parameter(&"tone_mid", Vector3(mid.r, mid.g, mid.b))
			m.set_shader_parameter(&"tone_t1", float(cfg.get("tone_t1", 0.22)))
			m.set_shader_parameter(&"tone_t2", float(cfg.get("tone_t2", 0.45)))
		ci.self_modulate = Color(cur_k, cur_k, cur_k, 1.0) if cur_k < 1.0 else Color.WHITE


## The lead's critic (12:20, the Yard "almost Run 24"): a room under the open sky (data "moon": {rx, ry, oy, colour, energy}) gets a cool
## moonlit key: one wide flat banded pool across the floor band of whatever the view shows (the moon is in the sky over every screen), on
## the pictures only (ROOM_MASK: never on him). It follows the view in whole pixels.
var moon: BandedLight = null


func _build_moon() -> void:
	var mv: Variant = cfg.get("moon", null)
	if not (mv is Dictionary):
		return
	var md: Dictionary = mv as Dictionary
	moon = BandedLight.new()
	moon.name = "Moon"
	moon.blend_mode = Light2D.BLEND_MODE_ADD
	moon.shadow_enabled = false
	moon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	moon.pixel_style = false
	moon.radius_px = int(md.get("rx", 340))
	moon.bands = int(md.get("bands", 4))
	moon.texture = BandedLight.shape_texture(String(md.get("shape", "band")), moon.radius_px, int(md.get("ry", 110)), moon.bands)
	moon.color = Color(str(md.get("colour", "#a8b8f0")))
	moon.base_energy = float(md.get("energy", 1.0)) * float(cfg.get("energy_k", 1.0))
	moon.energy = moon.base_energy
	moon.range_item_cull_mask = ROOM_MASK
	add_child(moon)
	lights.append(moon)
	_place_moon()


func _place_moon() -> void:
	if moon == null:
		return
	var md: Dictionary = cfg["moon"] as Dictionary
	moon.global_position = Vector2(roundf(screen_rect().get_center().x), float(rd.get("floor_y", 320)) + float(md.get("oy", -60)))


## The lead (12:10, the Run 24 critic's weather jump: the Processional dry under the Hall's storm beyond it): a few tiles of the rain room's
## far rain (RainWeather's pixelfx sheets world_rain_far_<lean>, the same frame clock), hung on a picture layer (data "rain": {"layer",
## "lean", "tiles": [[x, y], ...]} in that layer's px), more of them towards the gate. Behind the play picture and every actor; no new system.
var rain_tiles: Array[AnimatedSprite2D] = []
var _rain_t: int = 0


func _build_rain() -> void:
	var rv: Variant = cfg.get("rain", null)
	if not (rv is Dictionary):
		return
	var rdd: Dictionary = rv as Dictionary
	var parent: Node2D = layer_node(String(rdd.get("layer", "far")))
	if parent == null:
		return
	var id: StringName = StringName("world_rain_far_%d" % int(rdd.get("lean", 1)))
	for tv: Variant in (rdd.get("tiles", []) as Array):
		var ta: Array = tv as Array
		var sp: AnimatedSprite2D = AnimatedSprite2D.new()
		sp.name = "Rain%d" % rain_tiles.size()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if FxSpawner.configure(sp, id, 1, 0.0) == &"":
			sp.free()
			return
		sp.offset = Vector2.ZERO
		sp.stop()
		sp.position = Vector2(float(ta[0]), float(ta[1]))
		sp.light_mask = 0
		parent.add_child(sp)
		rain_tiles.append(sp)


func _step_rain() -> void:
	_rain_t += 1
	for i: int in rain_tiles.size():
		var sp: AnimatedSprite2D = rain_tiles[i]
		var count: int = maxi(1, sp.sprite_frames.get_frame_count(sp.animation))
		sp.frame = posmod(_rain_t / 2 + posmod(i * 7 + 3, count), count)  # RainWeather._tile_frame: each tile on its own frame


## Leftover 6 (a room's light story, data "ambient_ramp": [[x, colour], ...] in room px): the ambient follows the view's middle along the
## room, in RAMP_STEPS flat steps (never a smooth drift): the Processional goes from the cool night at its start to the warm gate of the Hall.
const RAMP_STEPS: int = 6
func ramp_ambient() -> Color:
	var pts: Array = cfg["ambient_ramp"] as Array
	if pts.is_empty():
		return ambient
	var x: float = screen_rect().get_center().x
	var prev: Array = pts[0] as Array
	if x <= float(prev[0]):
		return Color(str(prev[1]))
	for i: int in range(1, pts.size()):
		var nxt: Array = pts[i] as Array
		if x <= float(nxt[0]):
			var t: float = (x - float(prev[0])) / maxf(1.0, float(nxt[0]) - float(prev[0]))
			t = floorf(t * float(RAMP_STEPS)) / float(RAMP_STEPS)
			return Color(str(prev[1])).lerp(Color(str(nxt[1])), t)
		prev = nxt
	return Color(str(prev[1]))


## The layer node a source painted on `layer` hangs from (its lights ride its parallax).
func layer_node(layer: String) -> Node2D:
	match layer:
		"far":
			return room.get_node_or_null(^"Backdrop_far") as Node2D
		"mid":
			return room.get_node_or_null(^"Backdrop_mid") as Node2D
	return room


## The props manifest of the pictures that are on: props.json (Run 25 rooms) or props_r24.json (WORLD > R25 ROOM PROPS off).
func pick_manifest() -> String:
	var id: String = String(rd.get("id", ""))
	var props_on: bool = F2Tunables.get_b(PROPS_ROW, true) if F2Tunables.has(PROPS_ROW) else true
	var want: String = manifest_dir + id + "/" + ("props.json" if props_on else "props_r24.json")
	var polish: bool = props_on and F2Tunables.has(POLISH_ROW) and F2Tunables.get_b(POLISH_ROW, true)  # (Run 26 C: the row's default is ON)
	if polish and FileAccess.file_exists(manifest_dir + id + "/props_r26.json"):
		return manifest_dir + id + "/props_r26.json"  # Run 26: the room's polished take (its pictures are <layer>_r26.png)
	if FileAccess.file_exists(want):
		return want
	# a room lane C has not re-composed yet has no props.json: its pictures ARE the Run 24 ones, so their manifest is props_r24.json
	var old: String = manifest_dir + id + "/props_r24.json"
	return old if props_on and FileAccess.file_exists(old) else ""


## Every light anchor of the manifest gets one banded light (data "kinds": radius, bands, energy, colour per kind).
func _build_sources() -> void:
	manifest_path = pick_manifest()
	if manifest_path == "":
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not (v is Dictionary):
		return
	var vd: Dictionary = v as Dictionary
	_items = vd.get("items", vd.get("props", [])) as Array
	for p: Variant in _items:
		var pd: Dictionary = p as Dictionary
		var li: Variant = pd.get("light", null)
		if not (li is Dictionary):
			continue
		var ld: Dictionary = li as Dictionary
		var kind: String = String(ld.get("kind", "candle"))
		var kd: Dictionary = kind_def(kind, cfg)
		if kind == "window" and _rose_pool(layer_node(String(pd.get("layer", "far"))), pd, ld):
			pass  # Run 26 L3: the rose window lays its own colours on the floor (CHAPEL_ROW)
		elif kind == "window" or kind == "shaft":
			_window_pool(layer_node(String(pd.get("layer", "far"))), ld, light_colour(ld, kd), kind == "shaft")
		var parts: Array = shape_parts(kind)
		if (int(kd.get("radius", 40)) <= 0 or kind == "window") and parts.is_empty():
			continue  # a kind with no light of its own (a window: its panes glow and its pool lies on the floor)
		var at: Array = ld.get("at", []) as Array
		if at.size() < 2:
			continue
		var layer: String = String(pd.get("layer", "play"))
		var parent: Node2D = layer_node(layer)
		if parent == null:
			continue
		var col: Color = light_colour(ld, kd)
		var pos: Vector2 = Vector2(float(at[0]), float(at[1]))
		if not parts.is_empty():
			_build_parts(pd, ld, kind, kd, parts, parent, layer, pos, col)
			continue
		if kind == "shaft":  # a sky shaft: its light lands where the shaft ends (it leans `slant` px per row for `length` rows)
			pos += Vector2(float(ld.get("slant", 0.0)) * float(ld.get("length", 0.0)), float(ld.get("length", 0.0)))
		var rad: int = maxi(8, roundi(float(kd.get("radius", 40)) * float(cfg.get("radius_k", 1.0))))
		var l: BandedLight = BandedLight.make(rad, int(kd.get("bands", 3)), col, float(kd.get("energy", 0.6)) * float(cfg.get("energy_k", 1.0)))
		l.name = "Src_%s_%d" % [kind, lights.size()]
		l.range_item_cull_mask = ROOM_MASK
		l.position = pos.round()
		if F2Tunables.get_b(NORMALS_ROW, false):
			l.height = LIGHT_HEIGHT
		parent.add_child(l)
		lights.append(l)
		anchors.append({"light": l, "layer": layer, "at": l.position, "kind": kind})
		if GATED.has(kind):
			l.enabled = false  # lit when the room is clear (the door's spill grows as it swings open)


## Run 26 L3: a room's signature light behind its own F2 row (data "<room>"."r26": {"row": id, "override": {...}}): with the row on, the
## override is merged over the room's light data (one level deep: a "kinds" entry merges per kind). Off = Run 25's light, byte for byte.
static func _apply_r26(room_cfg: Dictionary) -> void:
	var r26: Variant = room_cfg.get("r26", null)
	var entries: Array = []
	if r26 is Dictionary:
		entries.append(r26)
	else:
		entries.append_array(r26 as Array if r26 is Array else [])  # a list: each a row and its override, later ones over earlier ones
	for e: Variant in entries:
		if e is Dictionary:
			_apply_one(room_cfg, e as Dictionary)


static func _apply_one(room_cfg: Dictionary, r26: Dictionary) -> void:
	var row: StringName = StringName(str(r26.get("row", "")))
	if row == &"" or not F2Tunables.has(row) or not F2Tunables.get_b(row, false):
		return
	var ov: Dictionary = r26.get("override", {}) as Dictionary
	for k: Variant in ov.keys():
		var nv: Variant = ov[k]
		if nv is Dictionary and room_cfg.get(k, null) is Dictionary:
			var merged: Dictionary = (room_cfg[k] as Dictionary).duplicate(true)
			for kk: Variant in (nv as Dictionary).keys():
				var sub: Variant = (nv as Dictionary)[kk]
				if sub is Dictionary and merged.get(kk, null) is Dictionary:
					(merged[kk] as Dictionary).merge(sub as Dictionary, true)
				else:
					merged[kk] = sub
			room_cfg[k] = merged
		else:
			room_cfg[k] = nv


## Run 26 L3 (the Loft: "lanterns lighting the bells from below, no floor ovals, no orb"; the Gallery: the desks lit from above): data
## "silhouette_light" {"items": {manifest id: texture path}, "colour", "energy"}: one light per piece, its texture the piece's own silhouette
## in flat bands from its lit edge (tools/r26/l_bells.py: a bell brightest at the mouth and the lip, a desk at its top), hung on the piece's
## layer over its rect: it lights that piece only, never the wall behind (no shape of its own).
var _items: Array = []


func _build_bell_lights() -> void:
	var bl: Variant = cfg.get("silhouette_light", cfg.get("bell_light", null))
	if not (bl is Dictionary):
		return
	var bd: Dictionary = bl as Dictionary
	var want: Dictionary = bd.get("items", {}) as Dictionary
	var col: Color = Color(str(bd.get("colour", "#f09868")))
	for p: Variant in _items:
		var pd: Dictionary = p as Dictionary
		var id: String = String(pd.get("id", ""))
		if not want.has(id):
			continue
		var wv: Variant = want[id]
		var tex_path: String = String((wv as Array)[0]) if wv is Array else String(wv)  # [path, energy x] or a path
		var e_k: float = float((wv as Array)[1]) if wv is Array and (wv as Array).size() > 1 else 1.0
		if not ResourceLoader.exists(tex_path):
			continue
		var r: Array = pd.get("rect", []) as Array
		var parent: Node2D = layer_node(String(pd.get("layer", "mid")))
		if r.size() < 4 or parent == null:
			continue
		var w: int = int(r[2])
		var h: int = int(r[3])
		var l: BandedLight = BandedLight.new()
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.pixel_style = false
		l.texture = load(tex_path) as Texture2D
		var hw: int = floori(float(w) * 0.5)
		var hh: int = floori(float(h) * 0.5)
		l.position = Vector2(float(int(r[0]) + hw), float(int(r[1]) + hh))  # whole px; the half px of an odd size goes in the offset
		l.offset = Vector2(float(w) * 0.5 - float(hw), float(h) * 0.5 - float(hh))
		l.color = col
		l.base_energy = float(bd.get("energy", 1.2)) * e_k
		l.energy = l.base_energy
		l.name = "Src_silhouette_%s" % id
		l.range_item_cull_mask = ROOM_MASK
		parent.add_child(l)
		lights.append(l)
		anchors.append({"light": l, "layer": String(pd.get("layer", "mid")), "at": l.position, "kind": "silhouette", "shape": "silhouette"})


## The lead (11:45): light lands on SURFACES, never a free circle round the source. A source's light is a few shaped banded lights (data
## "_shape_sets"[set][group], set = cfg "shape_set"): a pool on the wall behind the flame (a tall ellipse, or a cone falling from it), a flat
## pool on the floor under it, a sky shaft as a leaning band down to the floor. Sizes are x the kind's radius R (a floor pool's depth in px).
## Each light sits ON its anchor (the anchor check holds) and its picture is moved by `offset` (whole px).
const GROUPS: Dictionary = {"candle": "flame", "candelabrum": "flame", "lamp": "flame", "lantern": "hang", "door": "door",
	"shrine": "small", "reward": "small", "shaft": "shaft", "brazier": "brazier"}
func shape_parts(kind: String) -> Array:
	return parts_for(kind, cfg)


## A kind's light (data "_kinds"), with the room's own overrides (data "<room>"."kinds": {kind: {radius, energy, colour, ...}}).
static func kind_def(kind: String, room_cfg: Dictionary) -> Dictionary:
	var kinds: Dictionary = load_data().get("_kinds", {}) as Dictionary
	var kd: Dictionary = (kinds.get(kind, kinds.get("candle", {})) as Dictionary).duplicate()
	var own: Variant = (room_cfg.get("kinds", {}) as Dictionary).get(kind, null)
	if own is Dictionary:
		kd.merge(own as Dictionary, true)
	return kd


static func parts_for(kind: String, room_cfg: Dictionary) -> Array:
	var sets: Dictionary = load_data().get("_shape_sets", {}) as Dictionary
	var set_d: Dictionary = sets.get(String(room_cfg.get("shape_set", load_data().get("_shape_set", "A"))), {}) as Dictionary
	if kind == "window" and bool(room_cfg.get("window_light", false)):
		return set_d.get("window", []) as Array  # the lead's critic (the Loft): a window's cool light falls to the floor
	if not GROUPS.has(kind):
		return []  # a window: its panes glow and its pool lies on the floor (no light of its own)
	var group: String = String(GROUPS[kind])
	if (group == "hang" or group == "brazier") and not set_d.has(group):
		group = "flame"  # a set with no hanging-lantern (or brazier) shape lights it as a flame
	var parts: Array = set_d.get(group, []) as Array
	if surface_on(room_cfg):
		parts = surface_parts(parts, group)
	return parts


## SURFACE_ROW is on and the room's data says "surface_pools": true, or names its own row (a room's take before the judge keeps it).
static func surface_on(room_cfg: Dictionary) -> bool:
	if not (F2Tunables.has(SURFACE_ROW) and F2Tunables.get_b(SURFACE_ROW, false)):
		return false
	var sp: Variant = room_cfg.get("surface_pools", false)
	if sp is String:
		var row: StringName = StringName(sp as String)
		return F2Tunables.has(row) and F2Tunables.get_b(row, false)
	return bool(sp)


## Run 26 (SURFACE_ROW): a "floor" pool (an ellipse a few px tall: the judge's "flat oval") becomes a "strip" of the same size lying on the
## walk line; a flame's wall halo (groups small, flame, hang: the judge's "tall-oval halo" round the shrine candle, the "tall-arch halo" round
## the Processional's gate lamps) is dropped. A door keeps its low wall spill.
static func surface_parts(parts: Array, group: String) -> Array:
	var out: Array = []
	for pv: Variant in parts:
		var part: Dictionary = (pv as Dictionary).duplicate()
		var sh: String = String(part.get("shape", "ellipse"))
		if sh == "floor":
			part["shape"] = "strip"
		elif sh == "ellipse" and group in ["small", "flame", "hang"]:
			continue
		out.append(part)
	return out


## The sizes of one shaped part (shared by the room's build and the title's warm-up, so the warm-up makes exactly the pictures the room uses):
## {shape, rx, ry, slant, src, skip}. `src` moves for a window's shaft (from its glass), `skip` = a floor pool too far under its source.
static func part_args(pd: Dictionary, ld: Dictionary, kind: String, kd: Dictionary, part: Dictionary, room_d: Dictionary, src: Vector2) -> Dictionary:
	var big_r: float = float(maxi(8, int(kd.get("radius", 32))))
	var floor_y: float = float(room_d.get("floor_y", 320))
	var surf: Variant = pd.get("surface", null)
	if surf is Dictionary and String((surf as Dictionary).get("kind", "")) == "floor":
		floor_y = float((surf as Dictionary).get("y", floor_y))
	var shape: String = String(part.get("shape", "ellipse"))
	var e_k: float = 1.0
	if shape != "floor" and shape != "strip" and kd.has("wall_radius"):  # a room can keep a source's wall pool small while its floor pool grows (the Chapel's stand)
		big_r = float(maxi(8, int(kd["wall_radius"])))
		e_k = float(kd.get("wall_e_k", 1.0))
	var rx: int = maxi(2, roundi(float(part.get("rx", 0.5)) * big_r))
	var ry: int = maxi(2, roundi(float(part.get("ry", 1.0)) * big_r)) if shape != "floor" and shape != "strip" else maxi(2, int(part.get("ry", 6)))
	var slant: float = 0.0
	var skip: bool = false
	if shape == "floor" or shape == "strip":
		skip = floor_y - src.y > float(part.get("reach", 170)) or floor_y < src.y
	elif shape == "shaft":
		slant = float(ld.get("slant", 0.0))
		if kind == "window":
			var bx: Array = ld.get("box", [0, src.y, 0, 0]) as Array
			src = Vector2(src.x, float(bx[1]) + float(bx[3]) * 0.5)
		var box: Array = ld.get("box", []) as Array
		rx = maxi(4, int(float(box[2]) * 0.5 * float(part.get("w", 1.0)))) if box.size() >= 4 else rx
		ry = int(floor_y - src.y)
	return {"shape": shape, "rx": rx, "ry": ry, "slant": slant, "src": src, "skip": skip, "floor_y": floor_y, "big_r": big_r, "e_k": e_k}


func _build_parts(pd: Dictionary, ld: Dictionary, kind: String, kd: Dictionary, parts: Array, parent: Node2D, layer: String, src0: Vector2, col: Color) -> void:
	var e0: float = float(kd.get("energy", 1.6)) * float(cfg.get("energy_k", 1.0))
	var n: int = int(kd.get("bands", 3))
	for pv: Variant in parts:
		var part: Dictionary = pv as Dictionary
		var pa: Dictionary = part_args(pd, ld, kind, kd, part, rd, src0)
		if bool(pa["skip"]):
			continue  # too high over the floor to pool on it
		var shape: String = String(pa["shape"])
		var rx: int = int(pa["rx"])
		var ry: int = int(pa["ry"])
		var slant: float = float(pa["slant"])
		var src: Vector2 = pa["src"] as Vector2
		var floor_y: float = float(pa["floor_y"])
		var at: Vector2 = src
		var off: Vector2 = Vector2(0.0, roundf(float(part.get("oy", 0.0)) * float(pa["big_r"])))
		match shape:
			"floor":
				off = Vector2(0.0, floor_y - src.y - float(ry) * 0.5)
			"strip":
				off = Vector2(0.0, floor_y - src.y + float(ry) * 0.5 - 1.0)  # its top row on the walk line (floor_y - 1), its rows down the floor's face
			"cone":
				off.y += float(ry) * 0.5
			"shaft":
				var lean: float = ceilf(absf(slant) * float(ry))
				var tw: float = float(rx * 2) + lean + float(BandedLight.PAD * 2)
				# the texture's top-centre of the band at row 0 is at x PAD + rx (slant >= 0): move it onto the anchor
				off = Vector2(roundf(tw * 0.5 - float(BandedLight.PAD + rx)), float(ry) * 0.5)
		var l: BandedLight = BandedLight.new()
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.radius_px = rx
		l.bands = n
		l.pixel_style = false  # the shape keeps its picture (the F2 band rows rebuild round lights only)
		l.texture = BandedLight.shape_texture(shape, rx, ry, n, slant)
		l.offset = off.round()
		l.color = col
		l.base_energy = e0 * float(part.get("e", 1.0)) * float(pa["e_k"])
		l.energy = l.base_energy
		l.name = "Src_%s_%s_%d" % [kind, shape, lights.size()]
		l.range_item_cull_mask = ROOM_MASK
		l.position = at.round()
		if F2Tunables.get_b(NORMALS_ROW, false):
			l.height = LIGHT_HEIGHT
		parent.add_child(l)
		lights.append(l)
		anchors.append({"light": l, "layer": layer, "at": l.position, "kind": kind, "shape": shape})
		if GATED.has(kind):
			l.enabled = false


## The lead (Build 2: "the Yard's first frame took 1522 ms"): what the room lights cost on a room's first entry is made before it, a step a
## call, by the title's Preloader (Preloader._process): (1) every room's shaped light pictures (part_args: the very sizes the room asks
## for, so the room only finds them in BandedLight's cache) and its emissive masks, one room a call; (2) the lit pipelines: a 2 x 2 picture
## with the lit surface under a banded light, a dither pool and the true-glow pass drawn for WARM_F frames under the title's dark.
## False when all is made. (Measured cold: RoomLights' own build 17-40 ms a room, and the first frames' lit pipelines.)
const WARM_F: int = 20
static var _warm_room: int = 0
static var _warm_f: int = -1
static var _warm_layer: CanvasLayer = null
static var _warm_keep: Array[Resource] = []
static var warmed: bool = false


static func warm_step(host: Node) -> bool:
	if warmed:
		return false
	var rooms: Array = Trials.data().get("rooms", []) as Array
	if _warm_room < rooms.size():
		_warm_room_lights(rooms[_warm_room] as Dictionary)
		_warm_room += 1
		return true
	if _warm_f < 0:
		_warm_f = 0
		_warm_layer = CanvasLayer.new()
		_warm_layer.name = "LightWarm"
		_warm_layer.layer = -100
		host.add_child(_warm_layer)
		var img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.2, 0.2, 0.25, 1.0))
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = ImageTexture.create_from_image(img)
		sp.centered = false
		sp.position = Vector2(2, 2)
		sp.light_mask = 1 | ROOM_MASK
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(LightRig.SURFACE_SHADER) as Shader
		m.set_shader_parameter(&"tone_on", true)
		m.set_shader_parameter(&"top_rim", Vector3(0.1, 0.1, 0.1))
		m.set_shader_parameter(&"cap", LIGHT_CAP)
		sp.material = m
		_warm_layer.add_child(sp)
		var l: BandedLight = BandedLight.new()
		l.texture = BandedLight.shape_texture("ellipse", 8, 8, 3)
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.range_item_cull_mask = ROOM_MASK
		l.position = Vector2(3, 3)
		l.energy = 0.01
		_warm_layer.add_child(l)
		return true
	_warm_f += 1
	if _warm_f >= WARM_F:
		if _warm_layer != null and is_instance_valid(_warm_layer):
			_warm_layer.queue_free()
		_warm_layer = null
		warmed = true
		return false
	return true


static func _warm_room_lights(room_d: Dictionary) -> void:
	var id: String = String(room_d.get("id", ""))
	var room_cfg: Dictionary = load_data().get(id, {}) as Dictionary
	for file: String in ["props.json", "props_r24.json", "props_r26.json"]:
		var path: String = manifest_dir + id + "/" + file
		if not FileAccess.file_exists(path):
			continue
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (v is Dictionary):
			continue
		var vd: Dictionary = v as Dictionary
		for p: Variant in (vd.get("items", vd.get("props", [])) as Array):
			var pd: Dictionary = p as Dictionary
			var li: Variant = pd.get("light", null)
			if not (li is Dictionary):
				continue
			var ld: Dictionary = li as Dictionary
			var kind: String = String(ld.get("kind", "candle"))
			var kd: Dictionary = kind_def(kind, room_cfg)
			var at: Array = ld.get("at", []) as Array
			if at.size() < 2:
				continue
			for pv: Variant in parts_for(kind, room_cfg):
				var pa: Dictionary = part_args(pd, ld, kind, kd, pv as Dictionary, room_d, Vector2(float(at[0]), float(at[1])))
				if not bool(pa["skip"]):
					BandedLight.shape_texture(String(pa["shape"]), int(pa["rx"]), int(pa["ry"]), int(kd.get("bands", 3)), float(pa["slant"]))
	for layer: String in LAYERS:
		for suf: String in ["", "_r24", "_r26"]:
			var ep: String = "res://art/arenas/trials/%s/%s%s_emit.png" % [id, layer, suf]
			if ResourceLoader.exists(ep):
				_warm_keep.append(load(ep))


## L3: the room's emissive masks (tools/r25/l_emissive.py: the brightest ramp of each painted source's own pixels, by script, never a blur):
## <layer>_emit.png (<layer>_r24_emit.png with ROOM PROPS off) drawn over its picture at EMIT_GAIN, unlit (light_mask 0), so a flame's core and
## a window's lit panes reach the true glow; nothing else in the picture does. A child of the picture: it rides its parallax, and the
## picture's self_modulate (the ambient) never dims it.
func _build_emissive() -> void:
	var id: String = String(rd.get("id", ""))
	var r24: bool = manifest_path.ends_with("props_r24.json")
	var r26: bool = manifest_path.ends_with("props_r26.json")
	var gain: float = float(cfg.get("emit_gain", EMIT_GAIN))
	for layer: String in LAYERS:
		var path: String = "res://art/arenas/trials/%s/%s%s_emit.png" % [id, layer, "_r24" if r24 else ""]
		if r26 and ResourceLoader.exists("res://art/arenas/trials/%s/%s_r26_emit.png" % [id, layer]):
			path = "res://art/arenas/trials/%s/%s_r26_emit.png" % [id, layer]  # a polished layer has its own mask; an untouched one keeps the Run 25 mask
		if manifest_path == "" or not ResourceLoader.exists(path):
			continue
		var host: Node2D = room.get_node_or_null(^"PlayArt") as Node2D if layer == "play" else layer_node(layer)
		if host == null or host == room:
			continue
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Emissive"
		sp.centered = false
		sp.texture = load(path) as Texture2D
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.light_mask = 0
		sp.self_modulate = Color(gain, gain, gain, 1.0)
		host.add_child(sp)
		emissive.append(sp)


## A stained-glass window throws its own colours onto the floor below it: a dithered pool (game/shaders/dither_light.gdshader shape 1,
## added light, the dither fixed to whole pixels) on the floor line, as wide as the glass, hung under the window's layer (it rides the
## window's parallax), drawn over the floor picture and behind every actor. Not a Light2D: it never counts against the cap.
const POOL_DENS: float = 16.0  ## solid (GG: a dithered pool read as a dotted strip); the shader halves it only at the two ends
const POOL_TINT_K: float = 0.3
var pools: Array[ColorRect] = []


func _window_pool(parent: Node2D, ld: Dictionary, col: Color, shaft: bool = false) -> void:
	if parent == null:
		return
	var box: Array = ld.get("box", []) as Array
	var at: Array = ld.get("at", [0, 0]) as Array
	var w: float = float(box[2]) if box.size() >= 4 else 48.0
	w = floorf(w * 1.4 * float(cfg.get("pool_w_k", 1.0)) / 4.0) * 4.0
	var fy: float = float(rd.get("floor_y", 320))
	var cx: float = float(at[0])
	if shaft:  # a sky shaft (its top at `at`, leaning `slant` px per row): its pool lies where its line meets the floor
		cx += float(ld.get("slant", 0.0)) * (fy - float(at[1]))
		w = floorf(float(box[2]) * 1.6 / 4.0) * 4.0 if box.size() >= 4 else 48.0
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(WorldTouches.LIGHT_SHADER) as Shader
	m.set_shader_parameter(&"shape", 1)
	m.set_shader_parameter(&"size", Vector2(w, 8.0))
	m.set_shader_parameter(&"width", w)
	m.set_shader_parameter(&"dens_top", float(cfg.get("pool_dens", POOL_DENS)))
	var tk: float = float(cfg.get("pool_tint_k", POOL_TINT_K))
	m.set_shader_parameter(&"tint", Color(col.r * tk, col.g * tk, col.b * tk, 1.0))
	var r: ColorRect = ColorRect.new()
	r.name = "WindowPool%d" % pools.size()
	r.position = Vector2(floorf((cx - w * 0.5) / 4.0) * 4.0, fy)
	r.size = Vector2(w, 8.0)
	r.color = Color.WHITE
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 15  # over the floor picture (z -10), under every actor (z 0): the backdrop's own z is -20
	parent.add_child(r)
	pools.append(r)


## Run 26 L3 (the Chapel: "the rose window's colour laid on the floor as light, solid bands, no dotted dither strips"): data "rose_pool"
## {"item": manifest id, "tex": picture}: the picture is the window's own pane colours by column in blocks, solid, its two ends at half
## (tools/r26/l_rose.py), ADDED over the floor picture on the floor line under the window (hung under the window's layer like its Run 25
## pool), under every actor. Not a Light2D (never counts against the cap). True when it replaced the window's plain pool.
func _rose_pool(parent: Node2D, pd: Dictionary, ld: Dictionary) -> bool:
	var rp: Variant = cfg.get("rose_pool", null)
	if parent == null or not (rp is Dictionary) or String((rp as Dictionary).get("item", "")) != String(pd.get("id", "")):
		return false
	var tp: String = String((rp as Dictionary).get("tex", ""))
	if not ResourceLoader.exists(tp):
		return false
	var tex: Texture2D = load(tp) as Texture2D
	var at: Array = ld.get("at", [0, 0]) as Array
	var fy: float = float(rd.get("floor_y", 320))
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "RosePool"
	sp.texture = tex
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m: CanvasItemMaterial = CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sp.material = m
	sp.light_mask = 0
	sp.position = Vector2(floorf((float(at[0]) - float(tex.get_width()) * 0.5) / 4.0) * 4.0, fy + float((rp as Dictionary).get("oy", 0)))
	sp.z_index = 15  # over the floor picture (z -10), under every actor (z 0), as the Run 25 pools
	parent.add_child(sp)
	rose.append(sp)
	return true


var rose: Array[Sprite2D] = []  ## tests


## A source's light colour: the manifest's colour is the painted source's own (its mean, dark); the light keeps its hue and takes the
## kind's value, its saturation held under SAT_MAX (a light is paler than the glass or the flame it comes from). No colour: the kind's.
const SAT_MAX: float = 0.6
static func light_colour(ld: Dictionary, kd: Dictionary) -> Color:
	var kc: Color = Color(str(kd.get("colour", "#e8b0a0")))
	if not ld.has("colour") or bool(kd.get("own_colour", false)):  # the door and the shrine: cool moonlight whatever the manifest samples
		return kc
	var c: Color = Color(str(ld["colour"]))
	if c.s < 0.08:
		return kc
	var h: float = c.h
	var sat: float = minf(c.s, SAT_MAX)
	if h * 360.0 > 30.0 and h * 360.0 < 66.0:  # gold means parry only: a yellow-gold sample turns to the candle's own warm rose-amber, paler
		h = 26.0 / 360.0
		sat = minf(sat, 0.42)
	return Color.from_hsv(h, sat, kc.v)


func _physics_process(_delta: float) -> void:
	if not rain_tiles.is_empty():
		_step_rain()
	_place_moon()
	if _dim_left > 0:
		_dim_left -= 1
		cur_k = minf(cur_k, dim_k)
	elif cur_k < 1.0:
		_ret_f += 1
		if _ret_f % RETURN_F == 0:
			cur_k = minf(1.0, cur_k * RETURN_STEP)
	_apply_ambient()
	_gate_sources()
	on_screen = 0
	var scr: Rect2 = screen_rect()
	var seen: Array[BandedLight] = []
	for l: BandedLight in lights:
		l.visible = true
		if l.enabled and l.is_visible_in_tree() and scr.intersects(light_rect(l)):
			seen.append(l)
	if seen.size() > CAP:  # the room's own lights past the cap: the ones nearest the view's middle stay, the rest wait off screen
		var c: Vector2 = scr.get_center()
		seen.sort_custom(func(a: BandedLight, b: BandedLight) -> bool: return a.global_position.distance_squared_to(c) < b.global_position.distance_squared_to(c))
		for i: int in range(CAP, seen.size()):
			seen[i].visible = false
		seen.resize(CAP)
	on_screen = seen.size()
	if rig != null:
		rig.pool_cap = maxi(0, CAP - on_screen)
		_aim_rim()


## The door's spill and the shrine's flame: dark while the room is shut; the door's light grows with the doors' swing (_ExitGlow.OPEN_F).
func _gate_sources() -> void:
	var open: bool = bool(room.get(&"exit_open"))
	for a: Dictionary in anchors:
		var kind: String = String(a["kind"])
		if not GATED.has(kind):
			continue
		var l: BandedLight = a["light"] as BandedLight
		l.enabled = open
		if kind == "reward":  # the lead (12:40): the altar's light is the waiting item's own colour, lit while it waits, gone once taken
			var alt: Node = room.get(&"reward_node") as Node
			var waiting: bool = alt != null and is_instance_valid(alt) and alt.has_method(&"lit") and bool(alt.call(&"lit")) and not bool(alt.get(&"fired"))
			l.enabled = waiting
			if waiting:
				var rp: Array[Color] = BigMoment.ramp(StringName(str(alt.get(&"item"))))
				if rp.size() > 3:
					l.color = rp[3]
		if open and kind == "door":
			var eg: Node = room.get(&"exit_glow") as Node
			var f: int = int(eg.get(&"open_f")) if eg != null else 24
			var steps: int = clampi(f * 3 / 24 + 1, 1, 3)  # three flat steps: a third, two thirds, full (no smooth fade)
			l.energy = l.base_energy * float(steps) / 3.0


## His rim faces the room's key: the direction from his chest to the key, every tick.
func _aim_rim() -> void:
	if rig.hero == null or not is_instance_valid(rig.hero) or rig.hero_mat == null:
		return
	var d: Vector2 = key_pos - (rig.hero.global_position + Vector2(0.0, HEAD_Y))
	if d.length() < 1.0:
		d = Vector2(0.0, -1.0)
	d = d.normalized()
	rig.key_dir = d
	rig.hero_mat.set_shader_parameter(&"key_dir", d)


## The world rect the camera shows now.
func screen_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Rect2(0, 0, 640, 360)
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	return Rect2(inv * Vector2.ZERO, Vector2(640, 360))


## The world rect a light's picture covers (its radius round its position).
static func light_rect(l: PointLight2D) -> Rect2:
	if l.texture == null:
		return Rect2(l.global_position - Vector2(32, 32), Vector2(64, 64))
	var half: Vector2 = Vector2(float(l.texture.get_width()), float(l.texture.get_height())) * 0.5 - Vector2(BandedLight.PAD, BandedLight.PAD)
	half = half.max(Vector2.ONE)  # Run 28 W (the lead): a texture smaller than 2 x PAD made a negative Rect2 (~720 engine errors a walk)
	return Rect2(l.global_position + l.offset - half, half * 2.0)


## Every light on screen now (the cap's measure, tests): enabled, visible, its picture inside the camera's rect.
static func lights_on_screen(tree: SceneTree) -> int:
	var rl: RoomLights = of(tree)
	var scr: Rect2 = rl.screen_rect() if rl != null else Rect2(0, 0, 640, 360)
	var n: int = 0
	for l: Node in tree.root.find_children("*", "PointLight2D", true, false):
		var pl: PointLight2D = l as PointLight2D
		if pl.enabled and pl.is_visible_in_tree() and pl.energy > 0.0 and scr.intersects(light_rect(pl)):
			n += 1
	return n
