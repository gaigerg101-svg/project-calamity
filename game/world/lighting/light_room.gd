class_name LightRoom
extends Node
## The light of one test room (Night 02 B1a). Add one to a room scene and set the exports before it enters the tree:
##   * a CanvasModulate for the room's ambient colour (HDR 2D glow stays on: only emissive things go above 1.0),
##   * an optional banded key light (the sun / a lamp): a PointLight2D with 3-4 flat bands, never a smooth falloff,
##   * the shared character light material (game/shaders/char_light_material.tres) with the room's key colour and rim
##     colour, put on every node in group `lit_actor` (actor.set_light_material(mat) when the actor has it, else on its
##     sprites that have no material of their own),
##   * a small banded light on gold and violet effects spawned under /World/Effects and on the hero's violet bolts.
## Every tunable number is an F2 row in the LIGHT tab (register_f2). The rows are read live every physics tick.

const TAB: String = "LIGHT"
const MATERIAL_PATH: String = "res://game/shaders/char_light_material.tres"
const CATALOGS: Array[String] = ["res://data/fx_catalog.json", "res://data/fx_catalog_relics.json", "res://data/fx_catalog_world.json"]
const GOLD_LIGHT: Color = Color("ffc934")    ## ichor_3
const VIOLET_LIGHT: Color = Color("8f80f0")  ## arcanum_3
const LIT_GROUP: StringName = &"lit_actor"
const EMISSIVE_GROUP: StringName = &"emissive_fx"  ## a canvas item that glows: in a room with unshaded_fx it is drawn unshaded, so the CanvasModulate cannot dim it
static var _emissive_mat: CanvasItemMaterial = null
const AUTO_RIG_FILL: float = 0.5  ## critic b2: with the arena's own hero light off (it drew a disc), half the darkness back and the outline
const FLASH_AMBIENT: Color = Color("d8e2ff")  ## the whole room under a lightning flash
const FLASH_COLOR: Color = Color("b5c8ff")
const FLASH_RIM: Color = Color("f4f8ff")
const FLASH_DIR: Vector2 = Vector2(-0.3, -1.0)

@export var ambient: Color = Color(0.82, 0.74, 0.82)  ## CanvasModulate colour at ambient scale 1.0
@export var key_color: Color = Color("ffb870")        ## the flat tint on lit characters
@export var rim_color: Color = Color("ffc890")        ## umbra_4: the warm rim
@export var key_dir: Vector2 = Vector2(-0.8, -0.6)    ## screen direction TOWARDS the light (x right, y down)
@export var sun_pos: Vector2 = Vector2.ZERO           ## where the banded key light sits (room coordinates)
@export var sun_color: Color = Color("ff9a52")
@export var has_sun: bool = true
@export var unshaded_fx: bool = false  ## dark rooms: gold and violet effects and the boss glow layers ignore the room's darkness (they ARE the light)

var material: ShaderMaterial = null
var canvas_mod: CanvasModulate = null
var sun: BandedLight = null
var lit: Array[Node] = []  ## the actors the material was put on
var fx_lights: Array[BandedLight] = []  ## live effect / bolt lights (tests)
var fx_lit_total: int = 0
var flash_f: int = 0  ## frames of lightning still to show (flash() sets it; each physics tick uses one)
var flash_k: float = 0.0  ## how bright the flash is (0..1)
var rim_scale: float = 1.0  ## a room can dim the rim by distance to its lights (the pitch-black room does)

static var _ramp_by_frames: Dictionary[String, StringName] = {}

var _projectile_lights: Dictionary[int, BandedLight] = {}  ## Projectile instance id -> its light
var _t: int = 0
var _sun_key: int = -1


## The LIGHT tab rows (safe to call any number of times: a re-add keeps the current value).
static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"light_key_strength", "KEY TINT", "flat tint of the key colour on lit characters (0 = none)", 0.0, 1.0, 0.05, 0.18)
	F2Tunables.add_number(TAB, &"light_rim_strength", "RIM STRENGTH", "how much of the rim colour the lit edge gets (0 = no rim)", 0.0, 1.0, 0.05, 1.0)
	F2Tunables.add_number(TAB, &"light_rim_px", "RIM WIDTH", "rim width in pixels", 1.0, 2.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"light_rim_bands", "RIM BANDS", "steps in the rim: 1 = a flat line, 2 = full then half", 1.0, 2.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"light_shade", "CORE SHADOW", "the 1 px darker edge on the side away from the light", 0.0, 0.6, 0.05, 0.15)
	F2Tunables.add_number(TAB, &"light_ambient", "AMBIENT", "brightness of the room's base light (1.0 = the room's own)", 0.3, 1.3, 0.05, 1.0)
	F2Tunables.add_number(TAB, &"light_sun_energy", "KEY LIGHT", "strength of the banded key light (the sun)", 0.0, 1.5, 0.05, 0.9)
	F2Tunables.add_number(TAB, &"light_radius", "LIGHT RADIUS", "radius of the key light in pixels", 80.0, 400.0, 20.0, 320.0)
	F2Tunables.add_number(TAB, &"light_bands", "LIGHT BANDS", "flat steps in every light's falloff (3-4 reads best)", 2.0, 6.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"light_outer_band", "OUTER BAND", "brightness of the faint outermost ring of every light (0 = no ring at all)", 0.0, 0.5, 0.02, 0.10)
	F2Tunables.add_number(TAB, &"light_dither", "BAND DITHER", "half width in pixels of the ordered-dither step between bands (0 = hard rings)", 0.0, 3.0, 0.5, 1.5)
	F2Tunables.add_number(TAB, &"light_fx_energy", "EFFECT LIGHT POWER", "strength of the light a gold or violet effect throws", 0.0, 1.5, 0.1, 0.7)


## The dark rooms' rows (the Pitch-black room and Desire's arena): the hero's own light and how dark the room is.
static func register_dark_f2() -> void:
	F2Tunables.add_number(TAB, &"light_hero_radius", "HERO LIGHT RADIUS", "radius of the faint light the hero carries in the dark (pixels)", 20.0, 160.0, 4.0, 56.0)
	F2Tunables.add_number(TAB, &"light_hero_power", "HERO LIGHT POWER", "strength of the hero's own light (0 = he is only lit by lanterns)", 0.0, 1.0, 0.05, 0.55)
	F2Tunables.add_number(TAB, &"light_dark_ambient", "DARKNESS", "how much of the room shows without any light (0 = pitch black)", 0.0, 0.5, 0.01, 0.1)


## The shared unshaded material of emissive effects.
static func emissive_material() -> CanvasItemMaterial:
	if _emissive_mat == null:
		_emissive_mat = CanvasItemMaterial.new()
		_emissive_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _emissive_mat


func _ready() -> void:
	add_to_group(&"light_room")
	register_f2()
	material = (load(MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial  # one per room: a room never leaks into the next
	canvas_mod = CanvasModulate.new()
	canvas_mod.name = "Ambient"
	add_child(canvas_mod)
	if has_sun:
		sun = BandedLight.make(int(F2Tunables.get_f(&"light_radius", 320.0)), int(F2Tunables.get_f(&"light_bands", 4.0)), sun_color, 0.9, false)  # the sun keeps even bands
		sun.name = "KeyLight"
		sun.position = sun_pos.round()
		add_child(sun)
	_sync()
	get_tree().node_added.connect(_on_node_added)
	scan_actors()
	_ensure_rig.call_deferred()


## Run 11 E-2 (critic b1: in Desire's room the hero was the darkest thing on screen): a light room without a LightRig (the boss
## arenas) gets one, so the hero gets his key (lift + rim) there too, and bolts, arrows and beams light the room. F2 LIGHT > HERO KEY
## and GLOW LIGHTS switch both parts off as everywhere.
func _ensure_rig() -> void:
	if not is_inside_tree() or LightRig.of(get_tree()) != null or get_parent() == null:
		return
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.hero_fill = AUTO_RIG_FILL  # a dark arena: half the darkness back, the rim and a 1 px cool outline (E-2, critic b2)
	rig.lift = 0.1
	rig.hush_hero_light = true
	rig.hero_outline = 0.5
	get_parent().add_child(rig)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _physics_process(_delta: float) -> void:
	_t += 1
	_sync()
	if flash_f > 0:
		flash_f -= 1
	if unshaded_fx:
		for n: Node in get_tree().get_nodes_in_group(EMISSIVE_GROUP):
			var ci: CanvasItem = n as CanvasItem
			if ci != null and ci.material == null:
				ci.material = emissive_material()
	if _t % 10 == 1:
		scan_actors()
	_update_projectile_lights()


## Reads the F2 rows and pushes them into the material, the ambient and the key light.
func _sync() -> void:
	var on: bool = true
	var fl: float = flash_k if flash_f > 0 else 0.0  # a lightning flash: the room and the characters' rim go white-blue
	material.set_shader_parameter(&"light_on", on)
	material.set_shader_parameter(&"key_color", key_color.lerp(FLASH_COLOR, fl))
	material.set_shader_parameter(&"rim_color", rim_color.lerp(FLASH_RIM, fl))
	material.set_shader_parameter(&"key_dir", key_dir.lerp(FLASH_DIR, fl))
	material.set_shader_parameter(&"key_strength", lerpf(F2Tunables.get_f(&"light_key_strength", 0.18), 0.45, fl))
	material.set_shader_parameter(&"rim_strength", clampf(F2Tunables.get_f(&"light_rim_strength", 1.0) * rim_scale, 0.0, 1.0) if fl <= 0.0 else 1.0)
	material.set_shader_parameter(&"shade_strength", F2Tunables.get_f(&"light_shade", 0.15))
	material.set_shader_parameter(&"rim_px", int(F2Tunables.get_f(&"light_rim_px", 1.0)))
	material.set_shader_parameter(&"rim_bands", int(F2Tunables.get_f(&"light_rim_bands", 1.0)))
	var k: float = F2Tunables.get_f(&"light_ambient", 1.0)
	var base: Color = Color(clampf(ambient.r * k, 0.0, 1.0), clampf(ambient.g * k, 0.0, 1.0), clampf(ambient.b * k, 0.0, 1.0), 1.0)
	canvas_mod.color = base.lerp(FLASH_AMBIENT, fl) if fl > 0.0 else base
	if sun != null:
		var r: int = int(F2Tunables.get_f(&"light_radius", 320.0))
		var b: int = int(F2Tunables.get_f(&"light_bands", 4.0))
		var key: int = r * 16 + b
		if key != _sun_key:
			_sun_key = key
			sun.rebuild(r, b)
		sun.base_energy = F2Tunables.get_f(&"light_sun_energy", 0.9)
		sun.energy = sun.base_energy
		sun.color = sun_color


## A lightning flash: the room's ambient, the character light's key and rim all go white-blue for `frames` physics ticks.
func flash(frames: int, power: float) -> void:
	flash_f = maxi(frames, 0)
	flash_k = clampf(power, 0.0, 1.0)  # the next `frames` physics ticks show it, no more


# ------------------------------------------------------------------ characters
## Puts the room's character light on every node in group lit_actor that does not have it yet.
func scan_actors() -> void:
	for n: Node in get_tree().get_nodes_in_group(LIT_GROUP):
		if not lit.has(n):
			apply_to(n)


## actor.set_light_material(mat) when the actor has that method (the hero), else the material on its sprites that have none.
func apply_to(actor: Node) -> void:
	if lit.has(actor):
		return
	lit.append(actor)
	if actor.has_method(&"set_light_material"):
		actor.call(&"set_light_material", material)
		return
	_set_on_sprites(actor)


func _set_on_sprites(n: Node) -> void:
	for c: Node in n.get_children():
		if (c is AnimatedSprite2D or c is Sprite2D) and (c as CanvasItem).material == null:
			(c as CanvasItem).material = material
		_set_on_sprites(c)


## True when the actor's sprites (or the actor itself) carry this room's material (tests).
func is_lit(actor: Node) -> bool:
	if actor is CanvasItem and _is_mine((actor as CanvasItem).material):
		return true
	for c: Node in actor.get_children():
		if c is CanvasItem and _is_mine((c as CanvasItem).material):
			return true
		if is_lit(c):
			return true
	return false


## This room's material, or the hero's own copy of it (Run 10 LightRig: his copy carries the lift and fill on top of the room's light).
func _is_mine(m: Material) -> bool:
	return m != null and (m == material or (m.has_meta(&"copy_of") and m.get_meta(&"copy_of") == material))


# ------------------------------------------------------------------ effects
func _on_node_added(n: Node) -> void:
	if n is AnimatedSprite2D:
		var fx_root: Node = get_tree().root.get_node_or_null(^"World/Effects")
		if fx_root != null and n.get_parent() == fx_root:
			_light_effect(n as AnimatedSprite2D)
	elif n is Projectile and not _projectile_lights.has(n.get_instance_id()):
		var l: BandedLight = BandedLight.make(26, 3, VIOLET_LIGHT, 0.0)
		l.enabled = false
		n.add_child(l)
		_projectile_lights[n.get_instance_id()] = l


## A banded light on a gold or violet effect (by the palette ramp the catalog gives its sheet).
func _light_effect(s: AnimatedSprite2D) -> void:
	if s.sprite_frames == null:
		return
	var col: Color = _light_color_for(s.sprite_frames)
	if col.a < 0.5:
		return
	if unshaded_fx and s.material == null:
		s.material = emissive_material()
	var frames: SpriteFrames = s.sprite_frames
	var anim: StringName = s.animation
	var tex: Texture2D = frames.get_frame_texture(anim, 0) if frames.has_animation(anim) and frames.get_frame_count(anim) > 0 else null
	var size: Vector2 = tex.get_size() if tex != null else Vector2(32, 32)
	var radius: int = clampi(int(maxf(size.x, size.y) * 0.5) + 10, 24, 56)
	var energy: float = F2Tunables.get_f(&"light_fx_energy", 0.7)
	var l: BandedLight = BandedLight.make(radius, 3, col, energy)
	l.position = (s.offset + size * 0.5).round()
	s.add_child(l)
	fx_lights.append(l)
	fx_lit_total += 1
	var count: int = maxi(1, frames.get_frame_count(anim)) if frames.has_animation(anim) else 1
	var looped: bool = frames.has_animation(anim) and frames.get_animation_loop(anim)
	# the light dims in 3 steps as the effect plays (a flat step per third, no smooth fade)
	var steps: Array[float] = [1.0, 0.66, 0.33]
	s.frame_changed.connect(func() -> void:
		if is_instance_valid(l) and not looped:
			var third: int = mini(2, int(float(s.frame) / float(count) * 3.0))
			l.energy = l.base_energy * steps[third])


## The light colour for a sheet: violet for the arcanum ramp, gold for ichor / mercy / the parry tell, else transparent.
static func _light_color_for(frames: SpriteFrames) -> Color:
	if _ramp_by_frames.is_empty():
		for path: String in CATALOGS:
			if not FileAccess.file_exists(path):
				continue
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				for id: Variant in (parsed as Dictionary).keys():
					var e: Dictionary = (parsed as Dictionary)[id]
					_ramp_by_frames[String(e.get("sprite_frames", ""))] = StringName(String(e.get("palette_ramp", "")))
	var ramp: StringName = _ramp_by_frames.get(frames.resource_path, &"")
	match ramp:
		&"arcanum":
			return VIOLET_LIGHT
		&"ichor", &"mercy", &"tell_parry", &"golem_ichor":
			return GOLD_LIGHT
	return Color(0, 0, 0, 0)


## The hero's bolts: the pooled Projectile carries one violet light, on while it flies (gold enemy shots light gold).
func _update_projectile_lights() -> void:
	var dead: Array[int] = []
	for id: int in _projectile_lights.keys():
		var l: BandedLight = _projectile_lights[id]
		var p: Projectile = instance_from_id(id) as Projectile
		if p == null or not is_instance_valid(l):
			dead.append(id)
			continue
		var want: bool = p.active
		if want and p.is_in_group(&"light_sources") and LightRig.of(get_tree()) != null:
			want = false  # Run 10: the room's LightRig lights it (one light per source, never two)
		var col: Color = Color(0, 0, 0, 0)
		if p.data != null:
			col = VIOLET_LIGHT if p.data.type == &"arcanum" else Color(0, 0, 0, 0)
		elif p.kind == &"gold" or p.kind == &"reflected":
			col = GOLD_LIGHT
		l.enabled = want and col.a > 0.5
		if l.enabled:
			l.color = col
			l.base_energy = F2Tunables.get_f(&"light_fx_energy", 0.7) * (0.5 if p.kind == &"reflected" else 1.0)  # Run 12 C2: the streak carries it, not a lantern disc
			l.energy = l.base_energy
	for id: int in dead:
		_projectile_lights.erase(id)
