class_name WeaponLook
extends RefCounted
## Run 09 A4: the tier look of a drawn weapon (sword, bow, arrow): data/weapon_looks.json (tools/pixellab/weapon_tier_looks.py) through
## game/combat/weapon_tier.gdshader. Tier n = the tier-1 drawing recoloured (exact palette swap), a 1 px glow rim outside the silhouette from
## tier 4, and the particle pick from tier 6 (data/fx_picks.json row "weapon tier particle"). No new drawing, no scale.
##   apply(sprite, weapon, tier)   puts the look on a region Sprite2D (call after its region_rect is set); tier 1 clears it
##   look(weapon, tier)            {to: Array, glow: String, particle: bool} or {}

const PATH: String = "res://data/weapon_looks.json"
const SHADER: Shader = preload("res://game/combat/weapon_tier.gdshader")
const META: StringName = &"weapon_tier_mat"

static var _data: Dictionary = {}


static func _load() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if v is Dictionary:
			_data = v as Dictionary
	return _data


static func look(weapon: StringName, tier: int) -> Dictionary:
	var w: Dictionary = _load().get(String(weapon), {}) as Dictionary
	return (w.get("tiers", {}) as Dictionary).get(str(clampi(tier, 1, 8)), {}) as Dictionary


static func source_colours(weapon: StringName) -> Array:
	return (_load().get(String(weapon), {}) as Dictionary).get("from", []) as Array


## Tier 2+ gets its own ShaderMaterial (one per sprite: the rim reads the sprite's own cell); tier 1 (or an unknown weapon) clears it.
static func apply(s: CanvasItem, weapon: StringName, tier: int) -> void:
	var lk: Dictionary = look(weapon, tier)
	if tier <= 1 or lk.is_empty():
		if s.has_meta(META):
			s.material = null
			s.remove_meta(META)
		return
	var mat: ShaderMaterial = s.get_meta(META) as ShaderMaterial if s.has_meta(META) else null
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		s.set_meta(META, mat)
	s.material = mat
	s.use_parent_material = false
	var src: Array = source_colours(weapon)
	var froms: PackedVector3Array = PackedVector3Array()
	var tos: PackedVector3Array = PackedVector3Array()
	var to: Array = lk.get("to", []) as Array
	for i: int in 8:
		var a: Color = Color(String(src[i])) if i < src.size() else Color.BLACK
		var b: Color = Color(String(to[i])) if i < to.size() else Color.BLACK
		froms.append(Vector3(a.r, a.g, a.b))
		tos.append(Vector3(b.r, b.g, b.b))
	mat.set_shader_parameter(&"from_c", froms)
	mat.set_shader_parameter(&"to_c", tos)
	mat.set_shader_parameter(&"n_cols", mini(src.size(), 8))
	var g: String = String(lk.get("glow", ""))
	mat.set_shader_parameter(&"glow_on", g != "")
	if g != "":
		var gc: Color = Color(g)
		mat.set_shader_parameter(&"glow_c", Vector3(gc.r, gc.g, gc.b))
	var reg: Vector4 = Vector4(0.0, 0.0, 1.0, 1.0)
	var sp: Sprite2D = s as Sprite2D
	if sp != null and sp.texture != null and sp.region_enabled:
		var ts: Vector2 = sp.texture.get_size()
		var r: Rect2 = sp.region_rect
		reg = Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y)
	mat.set_shader_parameter(&"region", reg)


## Run 09 A3: the full-charge flash on the bow only: the tier look plus a white 1 px rim (tier 1 too), for the few ticks the caller asks.
static func apply_flash(s: CanvasItem, weapon: StringName, tier: int) -> void:
	apply(s, weapon, maxi(tier, 1))
	if not s.has_meta(META):  # tier 1 has no material: build one with the tier-1 colours
		_data_tier1_material(s, weapon)
	var mat: ShaderMaterial = s.get_meta(META) as ShaderMaterial
	var w: Color = Color(FLASH)
	mat.set_shader_parameter(&"glow_on", true)
	mat.set_shader_parameter(&"glow_c", Vector3(w.r, w.g, w.b))


const FLASH: String = "#f8f2e0"


static func _data_tier1_material(s: CanvasItem, _weapon: StringName) -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	s.set_meta(META, mat)
	s.material = mat
	s.use_parent_material = false
	mat.set_shader_parameter(&"n_cols", 0)
	var reg: Vector4 = Vector4(0.0, 0.0, 1.0, 1.0)
	var sp: Sprite2D = s as Sprite2D
	if sp != null and sp.texture != null and sp.region_enabled:
		var ts: Vector2 = sp.texture.get_size()
		var r: Rect2 = sp.region_rect
		reg = Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y)
	mat.set_shader_parameter(&"region", reg)
