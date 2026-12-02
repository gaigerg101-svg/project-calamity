class_name BossArenaLight
extends Node2D
## Run 36 lane L item 4 (docs/goal36/LIGHT_RULES.md L1, L2, L7; the lead 19:34: "the arena is uniform grey-teal haze, no depth separation... give it a cool moon/rim key so the
## worm's silhouette separates, the wounds as the warm sources, keep crimson brightest but the play space must stay readable"). F2 WORLD > R36 DARK GLOW (the same row as the Forest).
## The Forest boss room (rooms/boss/forest_boss.gd) calls BossArenaLight.build(self) after its backdrop:
##   * the arena's pictures (Art_arena_back / mid / play / fg) take a cool, READABLE ambient (config r36l.dark.boss: the play picture the lightest, so the floor and the shelves read);
##   * a cool MOON COLUMN falls through the canopy gap over the arena's middle (the serpent erupts there): a banded light (SkyShaft.shaft_texture, the same picture the labs' ceiling
##     shafts use) that reveals the back and mid pictures in pale moon colour, so a dark body in front of it stands out as a silhouette;
##   * the wounds, sap globs and heart slit are GlowSources (group light_sources): the room's LightRig turns each into a warm banded light that reveals the arena in its colour
##     (glow_surface.gdshader), so they are literally the light of the room; this node only makes the pictures able to receive them;
##   * LookAtmosphere "boss": an amber-grey mist ribbon and spores (R36 ATMOSPHERE).
## The hero, the boss, projectiles and danger marks carry no darkness (the Run 25 design), so crimson stays the brightest thing. OFF = Run 35 exactly.

const ROOM_MASK: int = 8

var room: Node2D = null
var cfg: Dictionary = {}
var moon: PointLight2D = null
var lit_pictures: int = 0
var dimmed: int = 0
var _mats: Dictionary[String, ShaderMaterial] = {}


## The arena's light, or null while R36 DARK GLOW is off (then nothing is touched).
static func build(r: Node2D) -> BossArenaLight:
	DarkGlow.register_f2()  # the boss room is not a ForestRoom: register the rows here (setup, never lazily per frame)
	LookAtmosphere.register_f2()
	if r == null or not DarkGlow.on():
		return null
	var b: BossArenaLight = BossArenaLight.new()
	b.name = "ArenaLight"
	b.room = r
	r.add_child(b)
	return b


func _ready() -> void:
	add_to_group(&"boss_arena_light")
	cfg = DarkGlow.section()
	var art: Variant = room.get("art_layers")
	if art is Array:
		for s: Variant in (art as Array):
			var sp: Sprite2D = s as Sprite2D
			if sp != null:
				_dim(sp)
	_build_moon()
	var cam: Variant = room.get("cam")
	if cam is Camera2D:
		LookAtmosphere.build(room, cam as Camera2D, "boss")


func _material_for(role: String) -> ShaderMaterial:
	if _mats.has(role):
		return _mats[role]
	var gains: Dictionary = (cfg.get("boss_light", {}) as Dictionary).get("gain", {}) as Dictionary
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(DarkGlow.SURFACE_SHADER) as Shader
	m.set_shader_parameter(&"gain", float(gains.get(role, 1.5)))
	_mats[role] = m
	return m


func _dim(sp: Sprite2D) -> void:
	var role: String = String(sp.name).trim_prefix("Art_arena_")
	if role == "emit":
		return  # the glow host (the heart's veins): left as painted
	var cols: Dictionary = (cfg.get("dark", {}) as Dictionary).get("boss", {}) as Dictionary
	sp.self_modulate = DarkGlow.col3(cols.get(role, [1.0, 1.0, 1.0]), Color.WHITE)
	dimmed += 1
	if role == "back" or role == "mid" or role == "play":
		sp.light_mask = sp.light_mask | ROOM_MASK
		if sp.material == null:
			sp.material = _material_for(role)
		lit_pictures += 1


func _build_moon() -> void:
	var mc: Dictionary = (cfg.get("boss_light", {}) as Dictionary).get("moon", {}) as Dictionary
	if mc.is_empty():
		return
	var at: Array = mc.get("at", [320, -130]) as Array
	var drop: int = int(mc.get("drop", 450))
	var lean: int = int(mc.get("lean", 12))
	moon = PointLight2D.new()
	moon.name = "MoonColumn"
	moon.texture = SkyShaft.shaft_texture(drop, int(mc.get("top_half", 18)), int(mc.get("bottom_half", 58)), lean)
	moon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	moon.color = Color(str(mc.get("colour", "9db4e8")))
	moon.energy = float(mc.get("energy", 1.15))
	moon.blend_mode = Light2D.BLEND_MODE_ADD
	moon.shadow_enabled = false
	moon.range_item_cull_mask = ROOM_MASK  # the pictures only: never the hero, the boss or a danger mark
	moon.position = Vector2(float(at[0]) + float(lean) * 0.5, float(at[1]) + float(drop) * 0.5).round()
	add_child(moon)
