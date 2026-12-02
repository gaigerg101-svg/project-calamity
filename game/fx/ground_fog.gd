class_name GroundFog
extends Node2D
## Run 30 lane A (GG drop 17 Nov, pick 1): ground fog that drifts and parts around the hero (game/fx/shaders/ground_fog.gdshader).
## One Polygon2D strip over the walk line of a space, in WORLD pixels (no scaling: the strip's polygon is the band itself). The hero's
## feet and a short wake (a ring of his last 12 positions, one every WAKE_F ticks, fading) go to the shader as a uniform array: the fog
## opens round him and closes behind him. Colour: one entry of art/palette.json; 3 alpha steps (GG: "alpha stepped to 3 levels").
## F2 WORLD > R30 GROUND FOG (ON) turns every fog off (OFF = Run 29: no fog).

const SHADER: Shader = preload("res://game/fx/shaders/ground_fog.gdshader")
const RING: int = 12
const WAKE_F: int = 5  ## ticks between wake points (12 points = 1 s of wake)
const ROW: StringName = &"r30_ground_fog"

@export var x_from: float = -40.0
@export var x_to: float = 1000.0
@export var floor_y: float = 320.0
@export var band_h: float = 14.0
@export var below: float = 6.0
@export var fog_color: Color = Color("8173a6")  ## palette dream_06
@export var alphas: Vector3 = Vector3(0.08, 0.13, 0.19)
@export var thresholds: Vector3 = Vector3(0.43, 0.53, 0.63)
@export var drift_px_s: Vector2 = Vector2(7.0, 0.0)
@export var soft_edges: bool = false  ## Run 31 A: dither each density step's edge (OFF = Run 30's hard steps)
@export var dither_amp: float = 0.05

var strip: Polygon2D = null
var mat: ShaderMaterial = null
var _ring: Array[Vector4] = []
var _tick: int = 0
var _head: int = 0


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R30 GROUND FOG", "ON (Run 30 A, GG drop 17 Nov): ground fog over the walk line that drifts in whole-pixel steps and parts round the hero (town, training ground, road). OFF = Run 29 (no fog)", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


func _ready() -> void:
	z_index = 4  # over the play picture and the fighters' feet (the hole keeps him clear), under the HUD
	z_as_relative = false
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"fog_color", fog_color)
	mat.set_shader_parameter(&"alphas", alphas)
	mat.set_shader_parameter(&"thresholds", thresholds)
	mat.set_shader_parameter(&"floor_y", floor_y)
	mat.set_shader_parameter(&"band_h", band_h)
	mat.set_shader_parameter(&"below", below)
	mat.set_shader_parameter(&"drift_px_s", drift_px_s)
	mat.set_shader_parameter(&"soft_edges", soft_edges)
	mat.set_shader_parameter(&"dither_amp", dither_amp)
	strip = Polygon2D.new()
	strip.name = "Strip"
	var top: float = floor_y - band_h * 1.4
	strip.polygon = PackedVector2Array([Vector2(x_from, top), Vector2(x_to, top), Vector2(x_to, floor_y + below), Vector2(x_from, floor_y + below)])
	strip.material = mat
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(strip)
	for i: int in RING:
		_ring.append(Vector4.ZERO)
	_push()


func _physics_process(_delta: float) -> void:
	visible = enabled()
	if not visible:
		return
	_tick += 1
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if h != null and _tick % WAKE_F == 0:
		var p: Vector2 = (h.global_position - global_position).round()
		_head = (_head + 1) % RING
		_ring[_head] = Vector4(p.x, p.y - 20.0, 1.0, 0.0)
	for i: int in RING:
		if i != _head:
			_ring[i].z = maxf(0.0, _ring[i].z - 1.0 / float(RING * WAKE_F))
	if h != null:  # the newest point follows his feet every tick
		var f: Vector2 = (h.global_position - global_position).round()
		_ring[_head] = Vector4(f.x, f.y - 20.0, 1.0, 0.0)
	_push()


func _push() -> void:
	mat.set_shader_parameter(&"trail", PackedVector4Array(_ring))
