class_name WindowShafts
extends Node2D
## Run 30 lane A (GG drop 17 Nov, pick 2; notes 3/21: "window light that lands on walls and cobbles"): each lit window of a space lights
## a warm patch on the wall round it and a small warm rectangle on the cobbles in front (game/fx/shaders/warm_patch.gdshader; GG live 20:50:
## the first take, a wedge down to the cobbles, read as a lamp beam). Windows = (x, y, width) of each
## sill in world px; the wedge runs from the sill to floor_y + spill. The source is always a painted lit window (no light without one).
## F2 WORLD > R30 WINDOW LIGHT (ON); OFF = Run 29 (none).

const SHADER: Shader = preload("res://game/fx/shaders/window_shaft.gdshader")  ## the canopy wedge (game/fx/scenes/canopy_shafts.tscn uses its own)
const PATCH: Shader = preload("res://game/fx/shaders/warm_patch.gdshader")
const ROW: StringName = &"r30_window_light"

@export var windows: PackedVector3Array = PackedVector3Array()
@export var floor_y: float = 320.0
@export var spill: float = 12.0  ## px past the floor line (the cobbles in front)
@export var lean: float = 0.0  ## the beam's x per y (the moon/key light side)
@export var ray_color: Color = Color("dc9a64")  ## palette yard_10
@export var alphas: Vector3 = Vector3(0.10, 0.17, 0.24)

var beams: Array[Polygon2D] = []


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R30 WINDOW LIGHT", "ON (Run 30 A, GG drop 17 Nov): each lit window casts a warm stepped wedge down the wall and onto the cobbles. OFF = Run 29 (no window light)", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


func _ready() -> void:
	z_index = -8  # over the painted walls (play -10, its glow -9), under the fighters
	z_as_relative = false
	for w: Vector3 in windows:
		var half: float = maxf(2.0, w.z * 0.5)
		# the wall round the window: from 6 px above its top (a window ~26 px tall over its sill) to the sill + 4, 5 px wider each side
		_patch(Rect2(w.x - half - 5.0, w.y - 32.0, w.z + 10.0, 36.0), Vector2(0.06, 0.11))
		# the ground at the wall's foot below it (where a window's light lands in a side view): a low strip, a little wider than the window
		_patch(Rect2(w.x - half - 4.0, minf(w.y + 34.0, floor_y - 6.0), w.z + 8.0, 5.0), Vector2(0.05, 0.09))


func _patch(r: Rect2, a: Vector2) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = PATCH
	m.set_shader_parameter(&"warm", ray_color)
	m.set_shader_parameter(&"alphas", a)
	m.set_shader_parameter(&"rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var b: Polygon2D = Polygon2D.new()
	b.name = "Patch%d" % beams.size()
	var g: Rect2 = r.grow(4.0)
	b.polygon = PackedVector2Array([g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)])
	b.material = m
	add_child(b)
	beams.append(b)


func _physics_process(_d: float) -> void:
	visible = enabled()
