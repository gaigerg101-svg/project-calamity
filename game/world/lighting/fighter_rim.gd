class_name FighterRim
extends Node
## Run 19 lane C (brief section 5, "contrast from light, not a backing plate"; art_checks contrast in the Hall): a 1 px rim of the
## space's main light on Desire's drawing, on the side that faces the light, with the character lighting shader the hero already uses
## (game/shaders/char_light.gdshader: the rim follows every drawing's own alpha, whole pixels, flip-aware). The hero's rim is the LightRig's.
##   the Hall      cool moonlight from the clerestory, upper right (the shafts lean from there)
##   the Cloister  cold storm light from the upper left
##   the Fall      the dawn from the lower left once it rises (rose, never gold), the storm before it
## F2 WORLD > DESIRE RIM LIGHT; numbers in data/world/touches.json "desire_rim". Only Desire's body sprite gets the material, and only
## while it has none of its own (a drawing that sets its own material wins).

const ROW: StringName = &"r19c_desire_rim"

var room: FinaleRoom = null
var mat: ShaderMaterial = null
var _body: Sprite2D = null


static func attach(r: FinaleRoom) -> FighterRim:
	var f: FighterRim = FighterRim.new()
	f.name = "FighterRim"
	f.room = r
	r.add_child(f)
	return f


func _ready() -> void:
	mat = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"key_strength", 0.0)
	mat.set_shader_parameter(&"shade_strength", 0.0)
	mat.set_shader_parameter(&"rim_px", 2)  # 2 px: the read is the band 2-4 px inside her outline (art_checks), a 1 px rim is only her line
	mat.set_shader_parameter(&"rim_bands", 1)
	mat.set_shader_parameter(&"normals_on", false)
	mat.set_shader_parameter(&"outline_strength", 0.0)


func _cfg(key: String, fallback: Variant) -> Variant:
	return (WorldTouches.cfg.get("desire_rim", {}) as Dictionary).get(key, fallback)


func _physics_process(_delta: float) -> void:
	if room == null or room.desire == null or room.desire.visual == null:
		return
	var body: Sprite2D = room.desire.visual.body
	var on: bool = true
	if not on:
		if body.material == mat:
			body.material = null
		return
	if body.material != null and body.material != mat:
		return  # its own material wins
	body.material = mat
	_body = body
	var space: String = "hall"
	var st: StringName = room.stage
	if st in [&"walk", &"ledge", &"offer", &"t2"]:
		space = "cloister"
	elif st in [&"fall", &"freeze", &"choose", &"ending", &"over"]:
		space = "fall"
	var row: Array = _cfg(space, []) as Array
	var col: Color = Color(str(row[0])) if row.size() > 0 else Color("b5b4d0")
	var dir: Vector2 = Vector2(float(row[1]), float(row[2])) if row.size() > 2 else Vector2(0.6, -0.8)
	var k: float = float(row[3]) if row.size() > 3 else 0.8
	mat.set_shader_parameter(&"rim_color", col)
	mat.set_shader_parameter(&"key_dir", dir)
	mat.set_shader_parameter(&"rim_strength", k)


## Tests: the material on Desire's body now (null when off).
func body_material() -> Material:
	return _body.material if _body != null else null
