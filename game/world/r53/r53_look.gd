class_name R53Look
extends Node2D
## Run 53 lane V (owner; the lead wrote the hook): layers, lights, grade, particles, bands. Called by R53Overlay.apply only when its row acts here (R53Scope:
## F2 WORLD > R53 LOOK in a Snow room or a Wasteland place, R53 LOOK BEGIN on the Forest / the Deep / the Sapheart's arena). Rows OFF: never called, nothing added.
## overlay = data/look_r53/<area>/<id>.json ({} when missing), merged over the area's own defaults data/look_r53/<area>/_area.json (a key in the room's file wins).
## One node "R53Look" under the room does it all:
##   haze   VISUAL.md 6-7: each painted band (the room's Band_<kind>_* holders) moves toward the area's haze colour by its depth (far most, near least), more at
##          its foot (the haze at the base of far mountains), in flat steps joined by an ordered dither on whole texels (r53_look_haze.gdshader). A band the
##          room's lights reach keeps glow_surface's light() (r53_look_haze_lit.gdshader, the same gain). Keys: haze {colour, base_from, <kind>: [k_top, k_base]}.
##   grade  the room's own PostGrade (the Snow's is glow-only): the shadow ink, the 2-band corner vignette and the area's saturation / contrast / tint.
##          Keys: grade {shadow_amt, vig_1, vig_2, sat, contrast, tint [r, g, b]}. Only a PostGrade inside this room is touched (it goes with the room).
##   flakes VISUAL.md 11 (one particle kind near the camera, faster, for parallax): a few large flakes IN FRONT of the play layer moving at `parallax` x the
##          camera (> 1: nearer than the world), falling and blown by the room's wind, whole pixels, never inside a box round him (the Snow's own three
##          depths all sit at parallax <= 0.7). Keys: flakes {n, size, colour, parallax, fall, wind, z}; none = no layer (inside the mountain).
##   hide   ["mid", ...]: a band that makes the room flatter than without it is not drawn.
##   bands  [{kind, path, scroll, x, y, z?}]: a NEW painted band (art/arenas/<area>/<room>/*_r53.png: one PixelLab picture, style = our kept art) in a holder
##          "Band_<kind>_r53<i>" the room moves with its other bands (SnowRoom.far_layers / far_factors: whole pixels, floored there).
##   rim    the sky's light on the PLAY pictures (each chunk's "Play" sprite): ledge tops and the key side take the area's sky colour in 1-2 whole-pixel rows
##          (r53_look_rim.gdshader; its light() is glow_surface's, so the room's pools still light the picture). Keys: rim {colour, top, side, key_x, depth, step_depth, step, deep, deep_colour, below, below_from}.
##   lights [{kind, x, y, w?, e?, c?, when?}]: "hearth" / "seep" = R53's own drawn source on the walk line (R53Hearth: a 10 px flame on 4 drawings or an
##          Ichor crack, a dithered floor pool, a banded wall wash); any other kind goes to the room's SnowLights (its kinds, pools and caps; a drawn host each:
##          lane F's lantern). when "r53_flow": only while R53 FLOW acts here (lane F's lantern).
##   shafts [{x, y, drop, top_half, bottom_half, lean, energy}]: the sky's cold light falling through an opening (SkyShaft: a dithered column + its light),
##          its light held to the pictures (ROOM_MASK 8), never on him or a danger mark.
##   front  {path, parallax, bottom, replace_drift}: the FRONT silhouette band (VISUAL.md 5: one dark plane nearer than the play layer, parallax > 1): a painted strip
##          (one PixelLab picture) along the screen's bottom edge in a CanvasLayer (20: over the world, under the grade at 38 and the HUD), tiled A|flip(A)
##          so it has no seam, moving `parallax` x the camera in whole pixels; its top never reaches the walk line (the camera keeps his floor 100+ px up).
##          replace_drift: the room's Run 45 FrontDrift layer is hidden (one front band, not two). guard (default true): the band sinks under any walkable
##          top in its rows (rd ground + plats); false = a fixed band (lower it with "bottom") that only sinks under his feet.
##   fog    [{colour, y, h, dens, scroll, drift, z}]: a FOG band that moves at its depth (VISUAL.md 7: in front of the mid band, drifting the way he goes):
##          a 256 px tileable strip baked once in an ordered dither (alpha 0/255; denser in its middle rows and in slow clumps along x), drawn as a repeating
##          region on a holder the room moves with its bands at `scroll`, its region sliding `drift` px a tick (whole pixels).
## Never the hero, Desire, an enemy, a danger mark or the HUD: the haze is on the painted bands only and the grade is the room's existing pass.

const HAZE_SHADER: String = "res://game/world/r53/r53_look_haze.gdshader"
const HAZE_LIT_SHADER: String = "res://game/world/r53/r53_look_haze_lit.gdshader"
const SURFACE_SHADER: String = "res://game/shaders/glow_surface.gdshader"
const AREA_PATH: String = "res://data/look_r53/%s/_area.json"
const KINDS: Array[String] = ["sky", "far", "mid", "near"]

static var last: R53Look = null  ## tests and the probe: the newest one made

var room: Node2D = null
var area: String = ""
var id: String = ""
var cfg: Dictionary = {}
var hazed: Dictionary[String, int] = {}  ## kind -> sprites given the haze (tests)
var graded: bool = false  ## the room's PostGrade took the area's grade (tests)
var _mats: Dictionary[String, ShaderMaterial] = {}
var _grade_tries: int = 0


static func apply(room_: Node2D, area_: String, id_: String, overlay: Dictionary) -> void:
	if room_ == null:
		return
	var d: Dictionary = merged(area_, overlay)
	if bool(d.get("off", false)):
		return
	var n: R53Look = R53Look.new()
	n.name = "R53Look"
	n.room = room_
	n.area = area_
	n.id = id_
	n.cfg = d
	room_.add_child(n)
	last = n


## The area's defaults (data/look_r53/<area>/_area.json) with the room's own file over them, one level deep (a room's "haze" replaces only the keys it names).
static func merged(area_: String, overlay: Dictionary) -> Dictionary:
	var base: Dictionary = {}
	var p: String = AREA_PATH % area_
	if FileAccess.file_exists(p):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if v is Dictionary:
			base = (v as Dictionary).duplicate(true)
	for k: Variant in overlay.keys():
		var nv: Variant = overlay[k]
		if nv is Dictionary and base.get(k, null) is Dictionary:
			(base[k] as Dictionary).merge(nv as Dictionary, true)
		else:
			base[k] = nv
	return base


## A picture the last room asked for on a worker thread (warm_next) is taken from there; else a plain load.
static func _tex(path: String) -> Texture2D:
	var st: int = ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return ResourceLoader.load_threaded_get(path) as Texture2D
	return load(path) as Texture2D


## The next room's R53 pictures (its bands and its front band, data/look_r53/<area>/<next id>.json) asked of the loader on a worker thread, the tick the
## room starts warming its next scene (SnowRoom._warmed_next, Run 52 J-05: 1600 px from the door), so the join's black never decodes them on the main thread.
var warmed_next: Array[String] = []  ## tests, the head message


func _warm_next() -> void:
	var rd: Variant = room.get("rd")
	if not (rd is Dictionary) or not (rd as Dictionary).has("next"):
		return
	var nx: String = String((rd as Dictionary)["next"])
	if not nx.begins_with("res://"):
		return
	var nid: String = nx.get_file().get_basename()
	var d: Dictionary = merged(area, R53Overlay.read("look_r53", area, nid))
	var paths: Array[String] = []
	for bv: Variant in (d.get("bands", []) as Array):
		paths.append(String((bv as Dictionary).get("path", "")))
	paths.append(String((d.get("front", {}) as Dictionary).get("path", "")))
	for p: String in paths:
		if p != "" and ResourceLoader.exists(p) and not ResourceLoader.has_cached(p) and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(p)
			warmed_next.append(p)


var ready_us: int = 0  ## this node's _ready (the band pictures' load is in it)
var _warm_asked: bool = false


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	_ready_body()
	ready_us = Time.get_ticks_usec() - t0


func _ready_body() -> void:
	add_to_group(&"r53_look")
	_hide_bands()
	_add_bands()
	_haze_bands()
	_grade()
	_make_flakes()
	_rim_play()
	_add_lights()
	_add_shafts()
	_make_front()
	_make_fog()


## "hide": [kind, ...]: a band that makes the room flatter than without it (the mountain's strata wall hid the better far shaft) is not drawn.
var hidden_bands: Array[String] = []  ## tests


const BAND_Z: Dictionary = {"sky": -95, "far": -92, "mid": -85, "near": -75, "front": 30}  ## SnowRoom._build_layers' z per kind
var added: Array[String] = []  ## tests: the holders this node made


func _add_bands() -> void:
	var list: Array = cfg.get("bands", []) as Array
	var layers: Variant = room.get("far_layers")
	var factors: Variant = room.get("far_factors")
	if list.is_empty() or not (layers is Array) or not (factors is Array):
		return
	for i: int in list.size():
		var b: Dictionary = list[i] as Dictionary
		var path: String = String(b.get("path", ""))
		if not ResourceLoader.exists(path):
			continue
		var kind: String = String(b.get("kind", "mid"))
		var f: float = float(b.get("scroll", 0.2))
		var h: Node2D = Node2D.new()
		h.name = "Band_%s_r53%d" % [kind, i]
		h.z_index = int(b.get("z", BAND_Z.get(kind, -80)))
		room.add_child(h)
		(layers as Array).append(h)
		(factors as Array).append(f)
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "%s_%s_r53" % [id, kind]
		sp.texture = _tex(path)
		sp.centered = false
		sp.flip_h = bool(b.get("flip", false))
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))
		h.add_child(sp)
		added.append(String(h.name))


## A painted band's kind from its holder's name: the Snow's "Band_<kind>_<n>" (sky, far, mid, near, front) or the Forest's "Layer_<id>" (p0, gwf, l3, l5, fg);
## "" for anything else.
static func band_kind(h: Node) -> String:
	var nm: String = String(h.name)
	if nm.begins_with("Band_"):
		return nm.get_slice("_", 1)
	if nm.begins_with("Layer_"):
		return nm.substr(6).get_slice("_", 0)
	return ""


func _hide_bands() -> void:
	var kinds: Array = cfg.get("hide", []) as Array
	if kinds.is_empty():
		return
	for h: Node in room.get_children():
		if kinds.has(band_kind(h)) and h is CanvasItem:
			(h as CanvasItem).visible = false
			hidden_bands.append(String(h.name))


func _process(_d: float) -> void:
	if not graded and _grade_tries < 10:  # the room's rig may add its PostGrade after this node (a frame later)
		_grade()
	if front != null:
		_sink_front()
		front.queue_redraw()


# ------------------------------------------------------------------ haze
func _haze_bands() -> void:
	var hz: Dictionary = cfg.get("haze", {}) as Dictionary
	if hz.is_empty():
		return
	for h: Node in room.get_children():
		var kind: String = band_kind(h)
		if kind == "":
			continue
		var kk: Array = hz.get(kind, []) as Array
		if kk.size() < 2:
			continue
		for sp: Node in h.get_children():
			if not (sp is Sprite2D):
				continue
			var ci: Sprite2D = sp as Sprite2D
			var lit: bool = false
			var gain: float = 1.0
			if ci.material is ShaderMaterial:
				var sm: ShaderMaterial = ci.material as ShaderMaterial
				if sm.shader == null or sm.shader.resource_path != SURFACE_SHADER:
					continue  # someone else's material (the sky's dissolve): leave it
				lit = true
				gain = float(sm.get_shader_parameter(&"gain"))
			elif ci.material != null:
				continue
			ci.material = _mat(kind, kk, hz, lit, gain)
			hazed[kind] = int(hazed.get(kind, 0)) + 1


func _mat(kind: String, kk: Array, hz: Dictionary, lit: bool, gain: float) -> ShaderMaterial:
	var key: String = "%s|%s|%s" % [kind, str(lit), str(gain)]
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(HAZE_LIT_SHADER if lit else HAZE_SHADER) as Shader
	var c: Color = Color(str(hz.get("colour", "5c6488")))
	m.set_shader_parameter(&"haze", Vector3(c.r, c.g, c.b))
	if hz.has("below"):  # the view's lower part recedes (the Falls: the wall under him darker than at his height)
		m.set_shader_parameter(&"k_below", float(hz["below"]))
		m.set_shader_parameter(&"below_from", float(hz.get("below_from", 0.6)))
		var bc: Color = Color(str(hz.get("below_colour", "12162e")))
		m.set_shader_parameter(&"below_col", Vector3(bc.r, bc.g, bc.b))
	if hz.has("colour_top"):  # a value ramp down the band (the Falls: lighter toward the sky, darker at the foot)
		var ct: Color = Color(str(hz["colour_top"]))
		m.set_shader_parameter(&"haze_top", Vector3(ct.r, ct.g, ct.b))
	m.set_shader_parameter(&"k_top", float(kk[0]))
	m.set_shader_parameter(&"k_base", float(kk[1]))
	m.set_shader_parameter(&"base_from", float(kk[2]) if kk.size() > 2 else float(hz.get("base_from", 0.55)))  # [k_top, k_base, base_from]: a band's own ramp start (the Falls: 0 = top to bottom)
	m.set_shader_parameter(&"steps", float(hz.get("steps", 6.0)))
	if lit:
		m.set_shader_parameter(&"gain", gain)
	_mats[key] = m
	return m


# ------------------------------------------------------------------ grade
func _grade() -> void:
	_grade_tries += 1
	var g: Dictionary = cfg.get("grade", {}) as Dictionary
	if g.is_empty():
		graded = true
		return
	var pg: PostGrade = null
	for n: Node in get_tree().get_nodes_in_group(&"post_grade"):
		if n is PostGrade and room.is_ancestor_of(n):
			pg = n as PostGrade
			break
	if pg == null and _grade_tries >= 3 and bool(g.get("make", true)):
		pg = PostGrade.new()  # the room had none (no rig: the Rib Gate): the same glow-only pass the rig adds, then the grade
		pg.name = "R53PostGrade"
		pg.grade_only_glow = true
		room.add_child(pg)
	if pg == null or pg.mat == null:
		return
	var m: ShaderMaterial = pg.mat
	if g.has("shadow_amt"):
		m.set_shader_parameter(&"shadow_amt", float(g["shadow_amt"]))
	if g.has("vig_1"):
		m.set_shader_parameter(&"vig_1", float(g["vig_1"]))
	if g.has("vig_2"):
		m.set_shader_parameter(&"vig_2", float(g["vig_2"]))
	var t: Array = g.get("tint", [1.0, 1.0, 1.0]) as Array
	pg.set_mood(float(g.get("sat", 1.0)), float(g.get("contrast", 1.0)), Color(float(t[0]), float(t[1]), float(t[2])))
	graded = true


# ------------------------------------------------------------------ near flakes
const FLAKE_W: float = 704.0  ## the wrap window: the view + 32 px each side (SnowFall's)
const FLAKE_H: float = 400.0
const CLEAR_W: float = 44.0  ## no near flake inside this box round his chest (SnowFall's hero box)
const CLEAR_H: float = 60.0

var flakes_drawn: int = 0  ## this tick (tests, the budget line)
var _fl: Node2D = null
var _fpos: PackedVector2Array = PackedVector2Array()
var _fspd: PackedFloat32Array = PackedFloat32Array()
var _fph: PackedFloat32Array = PackedFloat32Array()
var _fcfg: Dictionary = {}
var _cam: Camera2D = null
var _last_cam: Vector2 = Vector2.INF
var _t: int = 0


func _make_flakes() -> void:
	_fcfg = cfg.get("flakes", {}) as Dictionary
	if _fcfg.is_empty() or int(_fcfg.get("n", 0)) <= 0:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5353
	for k: int in int(_fcfg.get("n", 0)):
		_fpos.append(Vector2(rng.randf() * FLAKE_W, rng.randf() * FLAKE_H))
		_fspd.append(0.8 + rng.randf() * 0.4)
		_fph.append(rng.randf() * TAU)
	_fl = Node2D.new()
	_fl.name = "NearFlakes"
	_fl.z_index = int(_fcfg.get("z", 26))
	_fl.z_as_relative = false
	_fl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_fl)
	_fl.draw.connect(_draw_flakes)


var cost_us: int = 0  ## the flakes' CPU time last tick (the budget line: <= +1 ms p95)
var cost_max_us: int = 0


func _physics_process(_d: float) -> void:
	if not _warm_asked and room.get("_warmed_next") == true:  # null in a room with no warm (the Forest)
		_warm_asked = true
		_warm_next()
	_fog_tick()
	if _fl == null:
		return
	var t0: int = Time.get_ticks_usec()
	_flakes_tick()
	cost_us = Time.get_ticks_usec() - t0
	cost_max_us = maxi(cost_max_us, cost_us)


func _flakes_tick() -> void:
	_t += 1
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
		if _cam == null:
			return
	var c: Vector2 = _cam.get_screen_center_position()
	var tl: Vector2 = Vector2(roundf(c.x - 320.0), roundf(c.y - 180.0))
	var dc: Vector2 = Vector2.ZERO if _last_cam == Vector2.INF else tl - _last_cam
	_last_cam = tl
	_fl.global_position = tl - Vector2(32.0, 20.0)
	var wind: float = 0.0
	var rw: Variant = room.get("wind")
	if rw != null:
		wind = clampf(float(rw), -1.0, 1.0)
	var g: Variant = room.get("gust")
	var gust: float = clampf(float(g), 0.0, 1.0) if g != null else 0.0
	var par: float = float(_fcfg.get("parallax", 1.35))
	var fall: float = float(_fcfg.get("fall", 1.1))
	var wk: float = float(_fcfg.get("wind", 3.4)) * (1.0 + gust)
	for k: int in _fpos.size():
		var p: Vector2 = _fpos[k]
		p.y += fall * _fspd[k]
		p.x += wind * wk * _fspd[k] + sin(float(_t) * 0.017 + _fph[k]) * 0.25 - dc.x * (par - 1.0)
		p.y -= dc.y * (par - 1.0)
		_fpos[k] = Vector2(fposmod(p.x, FLAKE_W), fposmod(p.y, FLAKE_H))
	_fl.queue_redraw()


func _draw_flakes() -> void:
	var col: Color = Color(str(_fcfg.get("colour", "9a9cb8")))
	var sz: float = float(int(_fcfg.get("size", 3)))
	var box: Rect2 = Rect2(-1000.0, -1000.0, 0.0, 0.0)
	var h: Variant = room.get("hero")
	if h is Node2D and is_instance_valid(h):
		var hs: Vector2 = (h as Node2D).global_position - _fl.global_position + Vector2(0.0, -26.0)
		box = Rect2(hs - Vector2(CLEAR_W, CLEAR_H) * 0.5, Vector2(CLEAR_W, CLEAR_H))
	flakes_drawn = 0
	for k: int in _fpos.size():
		var x: float = floorf(_fpos[k].x)
		var y: float = floorf(_fpos[k].y)
		if box.intersects(Rect2(x, y, sz, sz)):
			continue
		if sz >= 3.0:  # a round-ish flake: a plus with its corners left out (whole pixels, one colour)
			_fl.draw_rect(Rect2(x, y + 1.0, sz, sz - 2.0), col)
			_fl.draw_rect(Rect2(x + 1.0, y, sz - 2.0, sz), col)
		else:
			_fl.draw_rect(Rect2(x, y, sz, sz), col)
		flakes_drawn += 1


# ------------------------------------------------------------------ the sky's rim on the play pictures
const RIM_SHADER: String = "res://game/world/r53/r53_look_rim.gdshader"

var rimmed: int = 0  ## Play pictures given the rim (tests)
var _rim_mat: ShaderMaterial = null


func _rim_play() -> void:
	var rc: Dictionary = cfg.get("rim", {}) as Dictionary
	var host: Variant = room.get("chunks_host")
	if rc.is_empty() or not (host is Node2D):
		return
	_rim_mat = ShaderMaterial.new()
	_rim_mat.shader = load(RIM_SHADER) as Shader
	var c: Color = Color(str(rc.get("colour", "d8c0b0")))
	_rim_mat.set_shader_parameter(&"rim", Vector3(c.r, c.g, c.b))
	_rim_mat.set_shader_parameter(&"k_top", float(rc.get("top", 0.35)))
	_rim_mat.set_shader_parameter(&"k_side", float(rc.get("side", 0.15)))
	_rim_mat.set_shader_parameter(&"key_x", float(rc.get("key_x", -1.0)))
	_rim_mat.set_shader_parameter(&"depth", float(rc.get("depth", 0.0)))  # px of lit face under the top row (the ridge's black mass gets a moonlit top)
	_rim_mat.set_shader_parameter(&"step_depth", float(rc.get("step_depth", 0.0)))  # the broad value step on a mass's upper band (the lead: 'its upper third one ramp step lighter')
	_rim_mat.set_shader_parameter(&"k_step", float(rc.get("step", 0.0)))
	_rim_mat.set_shader_parameter(&"k_deep", float(rc.get("deep", 0.0)))  # the mass's shadow deep inside it (the trail's flat slab recedes)
	_rim_mat.set_shader_parameter(&"k_below", float(rc.get("below", 0.0)))  # the screen's lower part recedes (the Falls: looking down the shaft)
	_rim_mat.set_shader_parameter(&"below_from", float(rc.get("below_from", 0.62)))
	var dc: Color = Color(str(rc.get("deep_colour", "12142a")))
	_rim_mat.set_shader_parameter(&"deep_col", Vector3(dc.r, dc.g, dc.b))
	for ch: Node in (host as Node2D).get_children():
		_rim_chunk(ch)
	(host as Node2D).child_entered_tree.connect(_rim_chunk)  # after SnowLook's own handler (connected first): its "Play" sprite is in


func _rim_chunk(n: Node) -> void:
	var sp: Sprite2D = n.get_node_or_null(^"Play") as Sprite2D if n != null else null
	if sp == null or _rim_mat == null or sp.material == _rim_mat:
		return
	if sp.material is ShaderMaterial:
		var sm: ShaderMaterial = sp.material as ShaderMaterial
		if sm.shader == null or sm.shader.resource_path != SURFACE_SHADER:
			return  # someone else's material
		_rim_mat.set_shader_parameter(&"gain", float(sm.get_shader_parameter(&"gain")))
	elif sp.material != null:
		return
	sp.material = _rim_mat
	rimmed += 1


# ------------------------------------------------------------------ lights and shafts
const ROOM_MASK: int = 8  ## the pictures' light layer (SnowLights / PlaceLights): a light here never reaches him, an enemy or a danger mark

var lights_added: int = 0  ## tests
var hearths: Array[R53Hearth] = []  ## R53's own drawn sources (tests)
var shafts: Array[Node2D] = []  ## tests


func _add_lights() -> void:
	var list: Array = cfg.get("lights", []) as Array
	if list.is_empty():
		return
	var sl: Node = room.get_node_or_null(^"SnowLights")
	for v: Variant in list:
		var d: Dictionary = v as Dictionary
		if String(d.get("when", "")) == "r53_flow" and not R53Scope.flow():
			continue
		var k: String = String(d.get("kind", ""))
		if k == "hearth" or k == "seep" or k == "vein":  # R53's own drawn source (R53Hearth: a flame / a crack, a dithered floor pool, a wall wash)
			var hd: Dictionary = d.duplicate()
			hd["kind"] = "fire" if k == "hearth" else k
			var h: R53Hearth = R53Hearth.make(hd)
			room.add_child(h)
			hearths.append(h)
			lights_added += 1
			continue
		if sl == null or not sl.has_method(&"_add_source"):
			continue
		sl.call(&"_add_source", d)
		lights_added += 1
		var made: Variant = sl.get("lights")
		if made is Array and not (made as Array).is_empty() and (made as Array).back() is PointLight2D:
			var l: PointLight2D = (made as Array).back() as PointLight2D
			if d.has("e"):  # this source's own energy
				l.energy = float(d["e"])
				l.set_meta(&"energy", float(d["e"]))
			if d.has("c"):  # this source's own pool colour (R53's ember, under the parry ramp: gold is the parry's alone)
				l.color = Color(str(d["c"]))


func _add_shafts() -> void:
	for v: Variant in (cfg.get("shafts", []) as Array):
		var d: Dictionary = v as Dictionary
		var sh: SkyShaft = SkyShaft.new()
		sh.name = "R53Shaft%d" % shafts.size()
		sh.drop = int(d.get("drop", 300))
		sh.top_half = int(d.get("top_half", 6))
		sh.bottom_half = int(d.get("bottom_half", 30))
		sh.lean = int(d.get("lean", 18))
		sh.energy = float(d.get("energy", 0.9))
		sh.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		room.add_child(sh)
		sh.z_index = int(d.get("z", -41))  # after its _ready (which sets -15): behind the play pictures (-40) unless the data says
		if sh.light != null:
			sh.light.range_item_cull_mask = ROOM_MASK
		shafts.append(sh)


# ------------------------------------------------------------------ the front silhouette band
var front: Node2D = null  ## tests
var _front_tex: Array[Texture2D] = []
var _front_cfg: Dictionary = {}


func _make_front() -> void:
	_front_cfg = cfg.get("front", {}) as Dictionary
	var path: String = String(_front_cfg.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var t: Texture2D = _tex(path)
	var img: Image = t.get_image()
	img.flip_x()  # the mirror copy, baked once (pixel-exact): A|flip(A) has no seam
	_front_tex = [t, ImageTexture.create_from_image(img)]
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "R53Front"
	layer.layer = 20
	room.add_child(layer)
	front = Node2D.new()
	front.name = "Strip"
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(front)
	front.draw.connect(_draw_front)
	if bool(_front_cfg.get("replace_drift", false)):
		var fd: Node = room.get_node_or_null(^"FrontLayer")
		if fd is CanvasLayer:
			(fd as CanvasLayer).visible = false


const FRONT_CLEAR: float = 6.0  ## the band's top stays this far under his feet
var _walk_cache: float = -2.0
var _front_frames: int = 0
const FRONT_CLEAR_TICKS: int = 240  ## the band's rows clear this long (4 s) before it rises again: at most one rise every 4 s
var _front_hidden: bool = false
var _front_clear_t: int = 0
const FRONT_SINK_STEP: float = 2.0  ## px a frame the band sinks or rises (no one-frame jump)
var front_sink: float = 0.0  ## px the band is pushed down now (tests)


## On the room's lowest floor the camera stops and his feet can be ~40 px from the screen's bottom: the band sinks (2 px a frame) so its top stays
## FRONT_CLEAR px under his feet, and rises back when he climbs. It never covers him.
func _sink_front() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var h: Variant = room.get("hero")
	if cam == null or not (h is Node2D) or not is_instance_valid(h):
		return
	var tl: Vector2 = cam.get_screen_center_position() - Vector2(320.0, 180.0)
	var feet: float = (h as Node2D).global_position.y - tl.y
	var top: float = 360.0 - float(_front_tex[0].get_height()) + float(_front_cfg.get("bottom", 0))
	if not bool(_front_cfg.get("guard", true)):  # the lead's fallback: a fixed lower band (its "bottom" sets the height) that only sinks under his feet
		_walk_cache = -1.0
	elif Engine.get_process_frames() % 4 == 0 or _walk_cache < -1.5:  # the floors in the band's rows, every 4 frames (a scan of the room's polylines)
		_walk_cache = _walk_top_in_band(tl, top)
	var lowest: float = maxf(feet, _walk_cache)  # the band never covers a floor he (or an enemy) can stand on: the lead's rule
	var full: float = float(_front_tex[0].get_height())
	var need: float = clampf(lowest + FRONT_CLEAR - top, 0.0, full)
	# Two states, never a strip peeking in and out (the first version sank by the exact amount: a 5-10 px edge rose and fell ~1.5 times a second on
	# the trail): SHOWN (0) or HIDDEN (full height). Hide at once (3 px a frame) when anything walkable or his feet enter its rows; show again only
	# after its rows have been clear for FRONT_CLEAR_TICKS.
	if need > 0.0:
		_front_clear_t = 0
		_front_hidden = true
	else:
		_front_clear_t += 1
		if _front_clear_t >= FRONT_CLEAR_TICKS:
			_front_hidden = false
	var want: float = full if _front_hidden else 0.0
	_front_frames += 1
	if _front_frames <= 45:  # the room's first frames (a join's ink, the iris opening): straight to where it belongs, no slide in view
		front_sink = want
		return
	front_sink = roundf(move_toward(front_sink, want, FRONT_SINK_STEP * (1.5 if _front_hidden else 1.0)))


## The lowest walkable top on screen inside the band's rows (screen y; -1 when none): the room's ground polylines and platforms (SnowRoom rd["ground"],
## rd["plats"] = [x0, y, w]) sampled every 16 px across the view. A floor in the band's height pushes the band under it.
func _walk_top_in_band(tl: Vector2, top: float) -> float:
	var rd: Variant = room.get("rd")
	if not (rd is Dictionary):
		return -1.0
	var best: float = -1.0
	var x0: float = tl.x
	var x1: float = tl.x + 640.0
	for pv: Variant in ((rd as Dictionary).get("plats", []) as Array):
		var pa: Array = pv as Array
		var sy: float = float(pa[1]) - tl.y
		if sy >= top and sy <= 360.0 and float(pa[0]) < x1 and float(pa[0]) + float(pa[2]) > x0:
			best = maxf(best, sy)
	for gv: Variant in ((rd as Dictionary).get("ground", []) as Array):
		var pl: Array = gv as Array
		for i: int in range(pl.size() - 1):
			var a: Array = pl[i] as Array
			var b: Array = pl[i + 1] as Array
			if float(b[0]) < x0 or float(a[0]) > x1:
				continue
			for yv: float in [float(a[1]), float(b[1])]:
				var sy2: float = yv - tl.y
				if sy2 >= top and sy2 <= 360.0:
					best = maxf(best, sy2)
	return best


func _draw_front() -> void:
	if _front_tex.is_empty():
		return
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	var w: int = _front_tex[0].get_width()
	var h: int = _front_tex[0].get_height()
	var par: float = float(_front_cfg.get("parallax", 1.3))
	var lx: float = floorf((cam.get_screen_center_position().x - 320.0) * par)
	var period: int = w * 2
	var off: int = -int(posmod(int(lx), period))
	var y: float = 360.0 - float(h) + float(_front_cfg.get("bottom", 0)) + front_sink
	var x: int = off
	var i: int = 0
	while x < 640:
		front.draw_texture(_front_tex[i % 2], Vector2(float(x), y))
		x += w
		i += 1


# ------------------------------------------------------------------ drifting fog bands
const FOG_TILE: int = 256
var fogs: Array[Sprite2D] = []  ## tests
var _fog_drift: Array[float] = []
var _fog_acc: Array[float] = []


func _make_fog() -> void:
	var list: Array = cfg.get("fog", []) as Array
	var layers: Variant = room.get("far_layers")
	var factors: Variant = room.get("far_factors")
	if list.is_empty() or not (layers is Array) or not (factors is Array):
		return
	for i: int in list.size():
		var d: Dictionary = list[i] as Dictionary
		var hh: int = int(d.get("h", 40))
		var img: Image = Image.create(FOG_TILE, hh, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var col: Color = Color(str(d.get("colour", "8a90b0")))
		var dmax: float = float(d.get("dens", 0.45))
		for y: int in hh:
			var vy: float = 1.0 - absf(float(y) - float(hh) * 0.5) / (float(hh) * 0.5)  # 1 in the middle row -> 0 at the edges
			for x: int in FOG_TILE:
				var clump: float = 0.55 + 0.3 * sin(TAU * float(x) / float(FOG_TILE)) + 0.15 * sin(TAU * 3.0 * float(x) / float(FOG_TILE) + 1.7)  # tiles: whole periods
				var th: float = (float([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
				if vy * clump * dmax > th:
					img.set_pixel(x, y, col)
		var tex: ImageTexture = ImageTexture.create_from_image(img)
		var h: Node2D = Node2D.new()
		h.name = "Band_fog_r53%d" % i
		h.z_index = int(d.get("z", -80))
		room.add_child(h)
		(layers as Array).append(h)
		(factors as Array).append(float(d.get("scroll", 0.3)))
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Fog"
		sp.texture = tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sp.region_enabled = true
		var w: float = float(d.get("w", 4096))
		sp.region_rect = Rect2(0.0, 0.0, w, float(hh))
		sp.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		h.add_child(sp)
		fogs.append(sp)
		_fog_drift.append(float(d.get("drift", 0.25)))
		_fog_acc.append(0.0)


func _fog_tick() -> void:
	for i: int in fogs.size():
		_fog_acc[i] += _fog_drift[i]
		var step: int = int(_fog_acc[i])
		if step != 0:
			_fog_acc[i] -= float(step)
			var r: Rect2 = fogs[i].region_rect
			r.position.x = float(posmod(int(r.position.x) - step, FOG_TILE))  # the strip slides the way he goes (region moves back)
			fogs[i].region_rect = r
