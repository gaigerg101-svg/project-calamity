class_name AmbientMotes
extends Node2D
## Run 10 lane E: the air of a room, /World/WeatherBack (R10_CONTRACTS.md section 4: world z -8, BEHIND the tiles and every actor, so it
## never covers the hero). A fixed pool of single motes drawn in one canvas item (no nodes, no allocation after _ready), kept inside the
## camera's view (a mote that drifts out comes back in on the other side), each a 1 or 2 px square in palette colours, alpha 0 / 255 only.
## A mote twinkles in flat steps (bright, dim, gone), never a fade. Drawn unshaded: the room's darkness never turns the palette colours
## into in-between ones. Kinds:
##   &"dust"    bone and grey motes drifting slowly sideways and down, a few catching the light (labs, Bright room)
##   &"arcane"  violet motes rising slowly with a sway, the academy's magic in the air (combat lab)
##   &"embers"  orange sparks rising from below, flickering (Pitch-black room: the lanterns' warmth)
## Row: F2 > LIGHT > AMBIENT MOTES (OFF = none).

const KINDS: Dictionary[StringName, Dictionary] = {
	&"dust": {"count": 18, "bright": [Color("4a4166"), Color("4a4166")], "dim": [Color("2e2742"), Color("2e2742")],
		"vel": Vector2(9.0, 5.0), "sway": 6.0, "big": 0.0, "twinkle": 0.7},
	&"arcane": {"count": 40, "bright": [Color("8f80f0"), Color("d0c8ff")], "dim": [Color("2e2273"), Color("5b47c9")],
		"vel": Vector2(0.0, -6.0), "sway": 5.0, "big": 0.25, "twinkle": 0.8},
	&"embers": {"count": 34, "bright": [Color("e8823a"), Color("ffc890")], "dim": [Color("8a4410"), Color("bf5700")],
		"vel": Vector2(1.5, -10.0), "sway": 4.0, "big": 0.3, "twinkle": 0.9},
}
const MARGIN: float = 24.0
const VIEW: Vector2 = Vector2(640.0, 360.0)

@export var kind: StringName = &"dust"

var pos: PackedVector2Array = PackedVector2Array()
var phase: PackedFloat32Array = PackedFloat32Array()
var speed: PackedFloat32Array = PackedFloat32Array()
var size: PackedInt32Array = PackedInt32Array()
var tone: PackedInt32Array = PackedInt32Array()
var spec: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _t: int = 0
var _placed: bool = false


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


func _ready() -> void:
	register_f2()
	add_to_group(&"ambient_motes")
	z_index = -8
	z_as_relative = false
	material = LightRoom.emissive_material()  # its own palette colours: the room's darkness (CanvasModulate) does not dim the air
	_rng.seed = 1010
	spec = KINDS.get(kind, KINDS[&"dust"])
	var n: int = int(spec["count"])
	pos.resize(n)
	phase.resize(n)
	speed.resize(n)
	size.resize(n)
	tone.resize(n)
	for i: int in n:
		phase[i] = _rng.randf() * TAU
		speed[i] = _rng.randf_range(0.6, 1.4)
		size[i] = 2 if _rng.randf() < float(spec["big"]) else 1
		tone[i] = _rng.randi_range(0, 1)


func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	var c: Vector2 = cam.get_screen_center_position() if cam != null else VIEW * 0.5
	return Rect2(c - VIEW * 0.5 - Vector2(MARGIN, MARGIN), VIEW + Vector2(MARGIN, MARGIN) * 2.0)


func on() -> bool:
	return true


func _physics_process(delta: float) -> void:
	_t += 1
	visible = on()
	if not visible:
		return
	var r: Rect2 = _view()
	if not _placed:
		_placed = true
		for i: int in pos.size():
			pos[i] = r.position + Vector2(_rng.randf() * r.size.x, _rng.randf() * r.size.y)
	var v: Vector2 = spec["vel"]
	var sway: float = float(spec["sway"])
	for i: int in pos.size():
		var p: Vector2 = pos[i]
		p += (v * speed[i] + Vector2(sin(float(_t) * 0.02 * speed[i] + phase[i]) * sway, 0.0)) * delta
		# wrap inside the view (+ margin): the air is everywhere the camera looks
		if p.x < r.position.x:
			p.x += r.size.x
		elif p.x > r.end.x:
			p.x -= r.size.x
		if p.y < r.position.y:
			p.y += r.size.y
		elif p.y > r.end.y:
			p.y -= r.size.y
		pos[i] = p
	queue_redraw()


## The twinkle step of mote i now: 2 bright, 1 dim, 0 gone.
func step_of(i: int) -> int:
	var tw: float = float(spec["twinkle"])
	var s: float = sin(float(_t) * 0.035 * speed[i] + phase[i] * 3.0)
	if s > 1.0 - tw * 0.5:
		return 2
	if s > -0.6:
		return 1
	return 0


func _draw() -> void:
	var bright: Array = spec["bright"]
	var dim: Array = spec["dim"]
	for i: int in pos.size():
		var st: int = step_of(i)
		if st == 0:
			continue
		var col: Color = (bright[tone[i]] if st == 2 else dim[tone[i]]) as Color
		var p: Vector2 = pos[i].round()
		draw_rect(Rect2(p, Vector2(size[i], size[i])), col)
