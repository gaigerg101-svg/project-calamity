class_name LightShaft
extends Node2D
## Run 31 lane A (the Forest's look, taken over from F): one shaft of light falling through a gap (the canopy, a moon hole, a cave mouth)
## as a stepped wedge of rays (game/fx/shaders/window_shaft.gdshader: Run 30's wedge, 3 alpha steps, world pixels, a stepped sway).
## Place it at the gap (its position = the source, world px of the room); the wedge runs along `dir` for `length_px`. Every shaft needs a
## painted source above it (no light without one). Shares F2 WORLD > R30 WINDOW LIGHT's switch (OFF: none), z -8 (under the fighters).

const SHADER: Shader = preload("res://game/fx/shaders/window_shaft.gdshader")

@export var dir: Vector2 = Vector2(0.28, 1.0)
@export var half_w: float = 6.0
@export var spread: float = 0.3
@export var length_px: float = 200.0
@export var ray_color: Color = Color("aab394")  ## palette hollow (the Forest's canopy light)
@export var alphas: Vector3 = Vector3(0.05, 0.08, 0.12)
@export var seed_n: float = 5.0
@export var thresholds: Vector3 = Vector3(0.32, 0.46, 0.6)  ## higher = only the rays show (a slab below ~0.35)
@export var ray_density: float = 0.5  ## rays per px across (more = finer rays)

var beam: Polygon2D = null


func _ready() -> void:
	z_index = -8
	z_as_relative = false
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"ray_color", ray_color)
	m.set_shader_parameter(&"alphas", alphas)
	m.set_shader_parameter(&"src", global_position)
	m.set_shader_parameter(&"dir", dir)
	m.set_shader_parameter(&"half_w", half_w)
	m.set_shader_parameter(&"spread", spread)
	m.set_shader_parameter(&"length_px", length_px)
	m.set_shader_parameter(&"seed", seed_n)
	m.set_shader_parameter(&"thresholds", thresholds)
	m.set_shader_parameter(&"ray_density", ray_density)
	beam = Polygon2D.new()
	beam.name = "Beam"
	var d: Vector2 = dir.normalized()
	var n: Vector2 = Vector2(-d.y, d.x)
	var w1: float = half_w + length_px * spread + 2.0
	beam.polygon = PackedVector2Array([n * (half_w + 2.0), -n * (half_w + 2.0), d * length_px - n * w1, d * length_px + n * w1])
	beam.material = m
	add_child(beam)


func _physics_process(_d: float) -> void:
	visible = WindowShafts.enabled()
	if beam != null:
		(beam.material as ShaderMaterial).set_shader_parameter(&"src", global_position)
