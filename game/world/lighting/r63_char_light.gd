class_name R63CharLight
extends RefCounted
## Run 63 A (A1, WORLD > R63 LIGHT; GG 1 Dec: "lighting should affect character ... fighting the iron pricession at night and character sprite
## and lighting look the same as it was in the snow and day"). The place's light on HIM: every area (and an arena or a time of day inside it)
## gives his material (char_light.gdshader, LightRig.hero_mat) an ambient hue, how much of the room's darkness he keeps, a key colour, a rim
## colour and strength, and a core shadow. Data: the "char" block of data/light_<area>.json (area = R62Map.area_id_of(the scene): home,
## forest, deep, snow, wasteland, cairnspire), a scene's own block under "char" > "scenes" (keyed by the scene file's name, e.g.
## "wasteland_r57.tscn"), a room's under "char" > "rooms" (PlaceLights.scene_id). LightRig._update_hero_key calls apply() once a tick after
## it set his material; PlaceLights' near-side rim (a lamp, a glowcap, a vent) still turns his rim afterwards (it runs after the rig).
## Row OFF (or no block): nothing is set, the material's new uniforms stay 0: Run 62 exactly. The eye is its own sprite: never touched.
##   keys: ambient "rrggbb" (normalised here: brightest channel 1), ambient_k 0-1, fill 0-1 (LightRig.hero_fill: 1 = full colour),
##         key "rrggbb", key_k 0-1, rim "rrggbb", rim_k 0-1, shade 0-0.6, shade2 0-0.6, lift 0-1.5

const DATA: String = "res://data/light_%s.json"
const KEYS: Array[String] = ["ambient", "ambient_k", "fill", "key", "key_k", "rim", "rim_k", "shade", "shade2", "lift", "glows"]

static var _cache: Dictionary[String, Dictionary] = {}
static var override: Dictionary = {}  ## tools / tests: merged over the block found ({key: value})
static var last: Dictionary = {}  ## the block applied on the last tick (tests, the stills tool)
static var last_area: String = ""


static func on() -> bool:
	return R63Scope.light()


static func area_block(area: String) -> Dictionary:
	if area == "":
		return {}
	if not _cache.has(area):
		var d: Dictionary = {}
		var p: String = DATA % area
		if FileAccess.file_exists(p):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if v is Dictionary:
				d = (v as Dictionary).get("char", {}) as Dictionary
		_cache[area] = d
	return _cache[area]


static func reload() -> void:
	_cache.clear()


## The block for this scene path (and PlaceLights room id): the area's, a scene's over it, a room's over that, the override last.
static func block_for(scene_path: String, room_id: String = "", hero_x: float = -INF) -> Dictionary:
	var area: String = R62Map.area_id_of(scene_path)
	var base: Dictionary = area_block(area)
	var out: Dictionary = {}
	for k: String in KEYS:
		if base.has(k):
			out[k] = base[k]
	for bx: Variant in (base.get("by_x", []) as Array):  # a streaming place's light from a world x on (the Wasteland's dusk)
		var bxd: Dictionary = bx as Dictionary
		if hero_x >= float(bxd.get("from", INF)) and hero_x < float(bxd.get("to", INF)):
			var tb: Dictionary = (base.get("times", {}) as Dictionary).get(String(bxd.get("use", "")), {}) as Dictionary
			for k4: String in KEYS:
				if tb.has(k4):
					out[k4] = tb[k4]
	# a boss's phase turns the place (Cairnspire's windows go crimson in the Headmaster's phase 2): "phase": {"group", "at": {"2": time}}
	var ph: Dictionary = base.get("phase", {}) as Dictionary
	if not ph.is_empty() and Engine.get_main_loop() is SceneTree:
		for bn: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(StringName(String(ph.get("group", "")))):
			var p: int = int(bn.get(&"phase")) if bn.get(&"phase") != null else 1
			var use: String = ""
			for k5: Variant in (ph.get("at", {}) as Dictionary).keys():
				if p >= int(String(k5)):
					use = String((ph["at"] as Dictionary)[k5])
			if use != "":
				var tp: Dictionary = (base.get("times", {}) as Dictionary).get(use, {}) as Dictionary
				for k6: String in KEYS:
					if tp.has(k6):
						out[k6] = tp[k6]
	var sn: String = scene_path.get_file()
	for part: String in ["scenes", "rooms"]:
		var tab: Dictionary = base.get(part, {}) as Dictionary
		var key: String = sn if part == "scenes" else room_id
		if key != "" and tab.has(key):
			var sub: Variant = tab[key]
			if sub is String:  # a name of another entry ("night")
				sub = (base.get("times", {}) as Dictionary).get(String(sub), {})
			for k2: String in KEYS:
				if (sub as Dictionary).has(k2):
					out[k2] = (sub as Dictionary)[k2]
	for k3: Variant in override.keys():
		out[k3] = override[k3]
	last_area = area
	return out


## A hue whose brightest channel is 1 (a tint that never dims him on its own).
static func hue(c: Color) -> Vector3:
	var m: float = maxf(c.r, maxf(c.g, c.b))
	return Vector3(c.r / m, c.g / m, c.b / m) if m > 0.001 else Vector3.ONE


## Rooms with no LightRig (the yard, Cairnspire's hall): hero.gd's one-line _ready hunk calls attach(self): a small node under him that, with the
## row ON and no rig in the scene, gives him his own copy of the character material and the place's block every tick. With a rig in the scene it
## does nothing (the rig's hook above does the work); with the row OFF it never makes a material (Run 62 exactly).
static func attach(h: Node2D) -> void:
	if h == null or not on() or h.get_node_or_null(^"R63CharLight") != null:
		return  # row OFF when he is made: no node at all (the OFF proofs compare his tree node for node); a row turned ON later acts from the next room
	var n: _OwnLight = _OwnLight.new()
	n.name = "R63CharLight"
	n.hero = h
	h.add_child(n)


class _OwnLight:
	extends Node
	var hero: Node2D = null
	var mat: ShaderMaterial = null
	var shadow: _Shadow = null
	var _t: int = 0
	var _given: bool = false

	func _ready() -> void:
		process_physics_priority = 100  # after the room moved its lights; PlaceLights (101) never exists without a rig
		shadow = _Shadow.new()
		shadow.name = "R63Shadow"
		shadow.hero = hero
		_place_shadow.call_deferred()

	## His first child, so it is drawn before his body's sprites at his own z (over the floor, under his feet).
	func _place_shadow() -> void:
		if hero == null or not is_instance_valid(hero) or shadow == null:
			return
		hero.add_child(shadow)
		hero.move_child(shadow, 0)

	func _physics_process(_d: float) -> void:
		_t += 1
		if hero == null or not is_instance_valid(hero):
			return
		var tree: SceneTree = get_tree()
		if shadow != null and is_instance_valid(shadow):
			shadow.tick()
		if not R63CharLight.on() or LightRig.of(tree) != null:
			if _given:
				hero.call(&"set_light_material", null)
				R63CharLight.unlight_enemies(tree)
				_given = false
			return
		var sc: Node = tree.current_scene
		var b: Dictionary = R63CharLight.block_for(sc.scene_file_path if sc != null else "", "", hero.global_position.x)
		R63CharLight.last = b
		if b.is_empty():
			if _given:
				hero.call(&"set_light_material", null)
				_given = false
			return
		if mat == null:
			mat = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
			mat.set_shader_parameter(&"key_dir", Vector2(-0.7, -0.7))
			mat.set_shader_parameter(&"rim_px", 1)
			mat.set_shader_parameter(&"rim_bands", 1)
			mat.set_shader_parameter(&"lift", 0.2)  # LightRig's own lift: he reads the same as in a lit room
		var mod: Color = Color.WHITE
		if sc != null:
			for cm: Node in sc.find_children("*", "CanvasModulate", true, false):
				if (cm as CanvasModulate).visible:
					mod = (cm as CanvasModulate).color
					break
		R63CharLight.set_params(mat, b, mod)
		R63CharLight.sources(mat, b, hero, tree, Vector2(-0.7, -0.7))
		if not _given or _t % 10 == 0:  # every 10 ticks too: a weapon swap rebuilds his sprites
			hero.call(&"set_light_material", mat)
			_given = true
		if _t % 10 == 0:
			R63CharLight.light_enemies(tree, b, Vector2(-0.7, -0.7))


## Compositing (GG: "lighting, shading, compositing all of that"): a contact shadow under his feet while he stands on the floor, so he sits IN the
## place instead of over it: an ellipse 16 x 3 px of ordered dither (half the pixels, the room's ink), never alpha, never under him in the air.
## Row OFF: nothing drawn. One per hero (R63CharLight.attach).
class _Shadow:
	extends Node2D
	const W: int = 16
	var hero: Node2D = null
	var _on: bool = false

	func tick() -> void:
		var want: bool = R63CharLight.on() and hero != null and is_instance_valid(hero) and hero.is_visible_in_tree() \
			and hero.has_method(&"is_on_floor") and bool(hero.call(&"is_on_floor"))
		if want != _on:
			_on = want
			queue_redraw()

	func _draw() -> void:
		if not _on:
			return
		var ink: Color = Color("0b0912")
		for dy: int in [-1, 0, 1]:
			var half: int = W / 2 - (3 if dy != 0 else 0)
			for dx: int in range(-half, half):
				if (dx + dy) % 2 == 0:  # ordered dither: every other pixel, the floor shows through
					draw_rect(Rect2(float(dx), float(dy), 1.0, 1.0), ink)


## The block's numbers on a character material (the rig's hook and the rig-less node share it).
static func set_params(m: ShaderMaterial, b: Dictionary, mod: Color) -> void:
	if b.has("ambient"):
		m.set_shader_parameter(&"ambient_tint", hue(Color(String(b["ambient"]))))
	m.set_shader_parameter(&"ambient_k", clampf(float(b.get("ambient_k", 0.0)), 0.0, 1.0))
	if b.has("fill"):
		var k: float = clampf(float(b["fill"]), 0.0, 1.0)
		var fc: Array[float] = []
		for c: float in [mod.r, mod.g, mod.b]:
			fc.append(lerpf(c, 1.0, k) / maxf(c, 0.02))
		m.set_shader_parameter(&"fill_comp", Vector3(fc[0], fc[1], fc[2]))
	if b.has("key"):
		m.set_shader_parameter(&"key_color", Color(String(b["key"])))
	if b.has("key_k"):
		m.set_shader_parameter(&"key_strength", clampf(float(b["key_k"]), 0.0, 1.0))
	if b.has("rim"):
		m.set_shader_parameter(&"rim_color", Color(String(b["rim"])))
	if b.has("rim_k"):
		m.set_shader_parameter(&"rim_strength", clampf(float(b["rim_k"]), 0.0, 1.0))
	if b.has("shade"):
		m.set_shader_parameter(&"shade_strength", clampf(float(b["shade"]), 0.0, 0.6))
	m.set_shader_parameter(&"shade2_strength", clampf(float(b.get("shade2", 0.0)), 0.0, 0.6))
	if b.has("lift"):
		m.set_shader_parameter(&"lift", clampf(float(b["lift"]), 0.0, 1.5))


## The same place's light on the ENEMIES (GG: "on character and in other areas"): every live foe's body sprite with no material of its own gets
## one shared copy of the character material per block: the ambient hue and the rim at ENEMY_K of the hero's, the core shadows, no lift and no
## fill (they keep the room's darkness: he reads first). A foe's own material (the death dissolve, a wisp's glow) is never replaced; a boss
## (group bosses) keeps its own look. Every 10 ticks (a foe that streamed in, a foe walking past a glow).
const ENEMY_K: float = 0.7
static var _enemy_mats: Dictionary[String, ShaderMaterial] = {}
static var enemies_lit: int = 0  ## tests / the stills tool
static var enemies_by_source: int = 0  ## foes lit by a glow source on the last pass (tests)


static func light_enemies(tree: SceneTree, b: Dictionary, key_dir: Vector2) -> void:
	if tree == null or b.is_empty():
		return
	var id: String = JSON.stringify(b)
	if not _enemy_mats.has(id):
		var m: ShaderMaterial = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
		var eb: Dictionary = b.duplicate()
		eb["ambient_k"] = float(b.get("ambient_k", 0.0)) * ENEMY_K
		eb["rim_k"] = float(b.get("rim_k", 0.0)) * ENEMY_K
		eb["key_k"] = float(b.get("key_k", 0.0)) * ENEMY_K
		eb.erase("fill")
		eb.erase("lift")
		set_params(m, eb, Color.WHITE)
		m.set_shader_parameter(&"key_dir", key_dir)
		m.set_shader_parameter(&"rim_px", 1)
		m.set_shader_parameter(&"rim_bands", 1)
		m.set_meta(&"r63_char", true)
		_enemy_mats[id] = m
	var mat: ShaderMaterial = _enemy_mats[id]
	enemies_lit = 0
	enemies_by_source = 0
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		if n.is_in_group(&"bosses") or n.is_queued_for_deletion():
			continue
		var bs: Variant = n.get(&"body_sprite")
		if not (bs is CanvasItem) or not is_instance_valid(bs):
			continue
		var ci: CanvasItem = bs as CanvasItem
		if n is Node2D and not n.has_meta(&"r63_shadow") and n.has_method(&"is_on_floor"):  # its contact shadow too (once; on the floor only)
			var sh: _Shadow = _Shadow.new()
			sh.name = "R63Shadow"
			sh.hero = n as Node2D
			n.add_child(sh)
			n.move_child(sh, 0)
			n.set_meta(&"r63_shadow", sh)
		if n.has_meta(&"r63_shadow"):
			var sh2: Variant = n.get_meta(&"r63_shadow")
			if sh2 is _Shadow and is_instance_valid(sh2):
				(sh2 as _Shadow).tick()
		if ci.material == null or ci.material.has_meta(&"r63_char"):
			# the source pass on a foe (the lead 02:50): a glow within SRC_REACH of its middle gives it its OWN copy of the place's material with
			# the key / rim turned to that glow (at ENEMY_K); away from every glow it goes back to the shared one
			var near: Array[Dictionary] = []
			if n is Node2D and not _src.is_empty():
				near = _near((n as Node2D).global_position + Vector2(0.0, -16.0))
			if near.is_empty():
				if ci.material != mat:
					ci.material = mat
			else:
				var own: ShaderMaterial = ci.get_meta(&"r63_own") as ShaderMaterial if ci.has_meta(&"r63_own") else null
				if own == null:
					own = mat.duplicate() as ShaderMaterial
					own.set_meta(&"r63_char", true)
					ci.set_meta(&"r63_own", own)
				for p: StringName in [&"key_color", &"key_strength", &"rim_color", &"rim_strength", &"key_dir"]:
					own.set_shader_parameter(p, mat.get_shader_parameter(p))
				_put_sources(own, b, near, (n as Node2D).global_position + Vector2(0.0, -16.0), ENEMY_K)
				if ci.material != own:
					ci.material = own
				enemies_by_source += 1
			enemies_lit += 1


## Row OFF after it was ON (F2): the foes get their own look back (only the material this file gave them).
static func unlight_enemies(tree: SceneTree) -> void:
	if tree == null or _enemy_mats.is_empty():
		return
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		var bs: Variant = n.get(&"body_sprite")
		if bs is CanvasItem and is_instance_valid(bs) and (bs as CanvasItem).material != null and (bs as CanvasItem).material.has_meta(&"r63_char"):
			(bs as CanvasItem).material = null
		if n.has_meta(&"r63_shadow"):
			var sh: Variant = n.get_meta(&"r63_shadow")
			if sh is _Shadow and is_instance_valid(sh):
				(sh as _Shadow).tick()  # the row is OFF now: it hides
	enemies_lit = 0


## GLOW SOURCES light him as he passes (the lead, 02:05: "glowcaps and the Ichor in the Forest / Deep, lanterns and beacons, embers in the
## Wasteland, the crimson windows"): every PointLight2D the place made (DarkGlow's glows, PlaceLights' lamps and vents, SnowLights, RoomLights,
## a lantern's own light; never the rig's shot / beam / glint pool, never his own key) and every node in group r63_glow (a drawn glow with no
## light: `glow_color` Color, `glow_on` bool, e.g. W's beacons) counts. The two nearest within SRC_REACH of his chest turn his key toward their
## colour (+ up to SRC_KEY of key) and his rim toward the nearest one (its colour, aimed at it), in three flat steps by distance (never a smooth
## ramp). Cheap: the list is made again every 30 ticks, a tick is one distance per source. Nothing near: the place's block stands.
const SRC_REACH: float = 48.0
const SRC_KEY: float = 0.4
const SRC_STEPS: Array[float] = [0.34, 0.67, 1.0]
const CHEST: Vector2 = Vector2(0.0, -26.0)
static var _src: Array[Node2D] = []
static var _virtual: Array[Dictionary] = []  ## NOT RUN (r63next_a): {at, colour, reach} from the char block's "glows"
static var _src_scene: int = 0
static var _src_t: int = -1000
static var near_sources: Array[Dictionary] = []  ## this tick's sources on him: {at, colour, w} (tests, the strip tool)
static var _src_dirty: bool = false


static var _scan_root_for_test: Node = null  ## tests: scan this node instead of the current scene


static var scan_us: int = 0  ## the last source scan's CPU time (the frame-time check, the stills tool)
static var scan_max_us: int = 0


static func _scan(tree: SceneTree, hero: Node2D) -> void:
	var t0: int = Time.get_ticks_usec()
	_scan_body(tree, hero)
	scan_us = Time.get_ticks_usec() - t0
	scan_max_us = maxi(scan_max_us, scan_us)


static func _scan_body(tree: SceneTree, hero: Node2D) -> void:
	_src.clear()
	var sc: Node = _scan_root_for_test if _scan_root_for_test != null else tree.current_scene
	if sc == null:
		return
	_src_scene = sc.get_instance_id()
	for n: Node in sc.find_children("*", "PointLight2D", true, false):
		var l: PointLight2D = n as PointLight2D
		if l.blend_mode == Light2D.BLEND_MODE_SUB or hero.is_ancestor_of(l):
			continue
		var p: Node = l.get_parent()
		var rig_owned: bool = false
		while p != null and p != sc:
			if p is LightRig:
				rig_owned = true
				break
			p = p.get_parent()
		if not rig_owned:
			_src.append(l)
	for g: Node in tree.get_nodes_in_group(&"r63_glow"):
		if g is Node2D:
			_src.append(g as Node2D)
	# NOT RUN (r63next_a): the painted glows a place has no light node for (Cairnspire's candles): the char block's "glows" for this scene
	# ([{x, y, colour, reach?}] in world px) become plain points the pass reads like a drawn glow (R63Glow below).
	_virtual.clear()
	var b: Dictionary = last
	for gv: Variant in (b.get("glows", []) as Array):
		var gd: Dictionary = gv as Dictionary
		_virtual.append({"at": Vector2(float(gd.get("x", 0.0)), float(gd.get("y", 0.0))), "colour": Color(String(gd.get("colour", "ffb070"))),
			"reach": float(gd.get("reach", SRC_REACH))})


static func sources(m: ShaderMaterial, b: Dictionary, hero: Node2D, tree: SceneTree, default_dir: Vector2) -> void:
	near_sources.clear()
	if hero == null or not is_instance_valid(hero) or tree == null:
		return
	var t: int = Engine.get_physics_frames()
	var sc: Node = _scan_root_for_test if _scan_root_for_test != null else tree.current_scene
	if t - _src_t >= 30 or sc == null or sc.get_instance_id() != _src_scene:
		_src_t = t
		_scan(tree, hero)
	var chest: Vector2 = hero.global_position + CHEST
	var best: Array[Dictionary] = _near(chest)
	if best.is_empty():
		if _src_dirty:
			m.set_shader_parameter(&"key_dir", default_dir)
			_src_dirty = false
		return
	near_sources = best
	_put_sources(m, b, best, chest, 1.0)
	_src_dirty = true


## The (at most two) lit sources within SRC_REACH of `at`, strongest first: {at, colour, w, d}.
static func _near(at: Vector2) -> Array[Dictionary]:
	var best: Array[Dictionary] = []
	for s: Node2D in _src:
		if not is_instance_valid(s):
			continue
		var col: Color
		var e: float
		if s is PointLight2D:
			var l: PointLight2D = s as PointLight2D
			if not l.enabled or not l.is_visible_in_tree():
				continue
			col = l.color
			e = l.energy
		else:
			if not bool(s.get(&"glow_on")) or not s.is_visible_in_tree():
				continue
			col = s.get(&"glow_color") as Color
			e = 1.0
		if e < 0.05:
			continue
		var sp: Vector2 = s.call(&"glow_at") as Vector2 if s.has_method(&"glow_at") else s.global_position  # a drawn glow names where its light is
		var d: float = sp.distance_to(at)
		if d > SRC_REACH:
			continue
		var u: float = 1.0 - d / SRC_REACH
		var w: float = (SRC_STEPS[2] if u > 0.67 else (SRC_STEPS[1] if u > 0.34 else SRC_STEPS[0])) * clampf(e, 0.3, 1.0)
		best.append({"at": sp, "colour": col, "w": w, "d": d})
	for v: Dictionary in _virtual:  # NOT RUN (r63next_a): the painted glows from data
		var vd: float = (v["at"] as Vector2).distance_to(at)
		var vr: float = float(v["reach"])
		if vd > vr:
			continue
		var vu: float = 1.0 - vd / vr
		best.append({"at": v["at"], "colour": v["colour"], "w": SRC_STEPS[2] if vu > 0.67 else (SRC_STEPS[1] if vu > 0.34 else SRC_STEPS[0]), "d": vd})
	best.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["w"]) > float(y["w"]) or (float(x["w"]) == float(y["w"]) and float(x["d"]) < float(y["d"])))
	if best.size() > 2:
		best.resize(2)
	return best


## The sources' key / rim / direction on a material, at k of the hero's strength (foes: ENEMY_K).
static func _put_sources(m: ShaderMaterial, b: Dictionary, best: Array[Dictionary], chest: Vector2, k_all: float) -> void:
	var sw: float = 0.0
	var mixc: Color = Color(0, 0, 0)
	for s2: Dictionary in best:
		sw += float(s2["w"])
		mixc += (s2["colour"] as Color) * float(s2["w"])
	mixc = mixc / maxf(sw, 0.001)
	var k: float = minf(1.0, sw)
	var key0: Color = Color(String(b.get("key", "ffffff")))
	m.set_shader_parameter(&"key_color", key0.lerp(Color(mixc.r, mixc.g, mixc.b), k))
	m.set_shader_parameter(&"key_strength", clampf((float(b.get("key_k", 0.0)) + SRC_KEY * k) * k_all, 0.0, 1.0))
	var top: Dictionary = best[0]
	var tc: Color = top["colour"] as Color
	var mx: float = maxf(tc.r, maxf(tc.g, tc.b))
	m.set_shader_parameter(&"rim_color", Color(tc.r / mx, tc.g / mx, tc.b / mx) if mx > 0.001 else tc)  # the source's hue at full value
	m.set_shader_parameter(&"rim_strength", maxf(float(b.get("rim_k", 0.0)), float(top["w"])) * k_all)
	var dir: Vector2 = (top["at"] as Vector2) - chest
	if absf(dir.x) < 0.2 * dir.length():  # straight above or below: keep the rim on a side
		dir.x = signf(dir.x if dir.x != 0.0 else 1.0) * 0.3 * dir.length()
	m.set_shader_parameter(&"key_dir", dir.normalized())


## LightRig._update_hero_key's one-line hook: the place's light on his material this tick.
static func apply(rig: LightRig, key_on: bool, mod: Color) -> void:
	if rig == null or rig.hero_mat == null or not key_on or not on():
		if rig != null and rig.hero_mat != null and not last.is_empty():
			rig.hero_mat.set_shader_parameter(&"ambient_k", 0.0)
			rig.hero_mat.set_shader_parameter(&"shade2_strength", 0.0)
			unlight_enemies(rig.get_tree() if rig.is_inside_tree() else null)
			last = {}
		return
	var sc: Node = rig.get_tree().current_scene if rig.is_inside_tree() else null
	var room_id: String = ""
	var pl: PlaceLights = PlaceLights.of(rig.get_tree())
	if pl != null:
		room_id = pl.scene_id
	var hx: float = rig.hero.global_position.x if rig.hero != null and is_instance_valid(rig.hero) else -INF
	var b: Dictionary = block_for(sc.scene_file_path if sc != null else "", room_id, hx)
	last = b
	if b.is_empty():
		rig.hero_mat.set_shader_parameter(&"ambient_k", 0.0)
		rig.hero_mat.set_shader_parameter(&"shade2_strength", 0.0)
		return
	set_params(rig.hero_mat, b, mod)
	sources(rig.hero_mat, b, rig.hero, rig.get_tree(), rig.key_dir)
	if Engine.get_physics_frames() % 10 == 0:
		light_enemies(rig.get_tree(), b, rig.key_dir)
