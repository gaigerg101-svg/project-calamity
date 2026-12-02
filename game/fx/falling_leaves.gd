class_name FallingLeaves
extends Node2D
## Run 30 lane A (GG drop pick 4): falling leaves over a rectangle (game/fx/shaders/leaves_fall.gdshader), whole-pixel shapes that tumble
## by swapping poses, two palette colours, alpha 0/255. Place it at the rectangle's top-left (world px). F2 WORLD > R30 GROUND FOG's switch.

const SHADER: Shader = preload("res://game/fx/shaders/leaves_fall.gdshader")

@export var size: Vector2 = Vector2(640.0, 220.0)
@export var count: int = 18
@export var lit: Color = Color("8aa28f")
@export var shade: Color = Color("3b666a")
@export var seed_n: float = 3.0

var strip: Polygon2D = null


func _ready() -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"area", size)
	m.set_shader_parameter(&"count", clampi(count, 1, 32))
	m.set_shader_parameter(&"lit", lit)
	m.set_shader_parameter(&"shade", shade)
	m.set_shader_parameter(&"seed", seed_n)
	strip = Polygon2D.new()
	strip.name = "Strip"
	strip.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)])
	strip.material = m
	add_child(strip)


func _physics_process(_d: float) -> void:
	visible = GroundFog.enabled()
