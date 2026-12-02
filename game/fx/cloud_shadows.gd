class_name CloudShadows
extends Node2D
## Run 30 lane A (GG drop 17 Nov, pick 3b): cloud shadows drifting over a space's ground (game/fx/shaders/cloud_shadow.gdshader): one
## Polygon2D over the ground band in world pixels, under the fighters (z -9: over the play picture, never on the hero or a tell).
## Shares F2 WORLD > R30 GROUND FOG's switch (one atmosphere switch; OFF = Run 29).

const SHADER: Shader = preload("res://game/fx/shaders/cloud_shadow.gdshader")

@export var x_from: float = -40.0
@export var x_to: float = 1000.0
@export var y_from: float = 300.0
@export var y_to: float = 360.0

var strip: Polygon2D = null


func _ready() -> void:
	z_index = -9
	z_as_relative = false
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	strip = Polygon2D.new()
	strip.name = "Strip"
	strip.polygon = PackedVector2Array([Vector2(x_from, y_from), Vector2(x_to, y_from), Vector2(x_to, y_to), Vector2(x_from, y_to)])
	strip.material = m
	add_child(strip)


func _physics_process(_d: float) -> void:
	visible = GroundFog.enabled()
