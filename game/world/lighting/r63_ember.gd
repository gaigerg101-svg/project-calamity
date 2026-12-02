class_name R63Ember
extends Node2D
## Run 63 A (the lead 04:00: "the Wasteland trench / w2 have no light near his line: add 2-3 lantern or ember glow sources ON the play line";
## GG named that fight's light): a burning oil drum, a war-zone prop drawn by lane A (art/world/r63/ember_drum_<0..2>.png, 20 x 32, three
## flame drawings, the drum standing on its bottom row), and a glow SOURCE for WORLD > R63 LIGHT (group r63_glow: R63CharLight.sources
## turns his near side ember-orange within 48 px, the foes' too). No PointLight2D (no wall disc); the flame is its own drawing.
##   R63Ember.place(parent, Vector2(x, floor_y))  -> the drum, its bottom on floor_y, centred on x (W's / H's rooms call this behind their rows)

const ART: String = "res://art/world/r63/ember_drum_%d.png"
const FRAMES: int = 3
const TICKS: int = 7  ## a flame drawing every 7 ticks, in a 0-1-2-1 cycle (never a smooth flicker)

var glow_color: Color = Color("ff7a3a")  ## R63CharLight reads these two
var glow_on: bool = true
var _spr: Sprite2D = null
var _tex: Array[Texture2D] = []
var _t: int = 0


## Where its light comes from: the flame, not the drum's foot (R63CharLight aims his rim at this).
func glow_at() -> Vector2:
	return global_position + Vector2(0.0, -26.0)


static func place(parent: Node, at: Vector2) -> R63Ember:
	var e: R63Ember = R63Ember.new()
	e.name = "R63Ember"
	parent.add_child(e)
	e.global_position = at.round()
	return e


func _ready() -> void:
	add_to_group(&"r63_glow")
	for i: int in FRAMES:
		var p: String = ART % i
		if ResourceLoader.exists(p):
			_tex.append(load(p) as Texture2D)
	_spr = Sprite2D.new()
	_spr.centered = false
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.position = Vector2(-10.0, -32.0)  # 20 x 32: centred on x, its bottom row on the floor
	add_child(_spr)
	_show()


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % TICKS == 0:
		_show()


func _show() -> void:
	if _tex.is_empty():
		return
	var cyc: Array[int] = [0, 1, 2, 1]
	_spr.texture = _tex[cyc[(_t / TICKS) % cyc.size()] % _tex.size()]
