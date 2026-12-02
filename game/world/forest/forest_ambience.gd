class_name ForestAmbience
extends Node2D
## Run 28 W: the Forest's ambient movers (W12: >= 3 independent movers per screen, different periods): dead leaves falling (period 3-8 s,
## a sway), drips from the canopy onto the walk line (a 3-frame ripple at the landing, every 1-3 s), spores rising slowly in the shafts'
## air, a bird crossing the top now and then. World-space round the camera, whole pixels, alpha 0/255, all dim (nothing brighter than the
## painted light; danger stays the brightest); <= 30 loose bits on screen.

const LEAF: Color = Color("6b4230")
const LEAF_DARK: Color = Color("3b221f")
const DRIP: Color = Color("507a76")
const SPORE: Color = Color("3b666a")
const BIRD: Color = Color("070e15")
const MAX_LEAVES: int = 10
const MAX_SPORES: int = 14

@export var floor_y: float = 320.0
var cam: Camera2D = null
var leaves: Array[Vector4] = []  ## x, y, age, phase
var spores: Array[Vector3] = []  ## x, y, age
var drips: Array[Vector3] = []  ## x, y, state (-1 falling, >= 0 ripple frame)
var bird: Vector2 = Vector2(-1, -1)
var bird_wait: int = 400
var t: int = 0
var hush: bool = false
var no_leaves: bool = false  ## Run 30 F: A's falling leaves (the GG drop) fall instead of these  ## Run 30 F (the wake, beat 9): no new leaves, spores, drips or birds while the first enemy rises
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2828
	z_index = -9


func _view() -> Rect2:
	if cam == null:
		return Rect2(0, 0, 640, 360)
	var c: Vector2 = cam.get_screen_center_position()
	return Rect2(c - Vector2(320, 180), Vector2(640, 360))


func _physics_process(_d: float) -> void:
	t += 1
	var v: Rect2 = _view()
	if not hush and not no_leaves and leaves.size() < MAX_LEAVES and _rng.randi_range(0, 30) == 0:
		leaves.append(Vector4(v.position.x + _rng.randf() * v.size.x, v.position.y + _rng.randf() * 60.0, 0.0, _rng.randf() * TAU))
	var lk: Array[Vector4] = []
	for l: Vector4 in leaves:
		l.z += 1.0
		if l.y < floor_y - 1.0:
			l.y += 0.35
			l.x += 0.4 * sin(l.z / 24.0 + l.w)
		if l.z < 900.0 and v.grow(80).has_point(Vector2(l.x, l.y)):
			lk.append(l)
	leaves = lk
	if not hush and spores.size() < MAX_SPORES and _rng.randi_range(0, 12) == 0:
		spores.append(Vector3(v.position.x + _rng.randf() * v.size.x, floor_y - _rng.randf() * 40.0, 0.0))
	var sk: Array[Vector3] = []
	for s: Vector3 in spores:
		s.z += 1.0
		s.y -= 0.12
		s.x += 0.06 * sin(s.z / 30.0)
		if s.z < 600.0:
			sk.append(s)
	spores = sk
	if not hush and drips.size() < 3 and _rng.randi_range(0, 90) == 0:
		drips.append(Vector3(v.position.x + 40.0 + _rng.randf() * (v.size.x - 80.0), v.position.y + 30.0, -1.0))
	var dk: Array[Vector3] = []
	for d: Vector3 in drips:
		if d.z < 0.0:
			d.y += 3.0
			if d.y >= floor_y - 1.0:
				d.y = floor_y - 1.0
				d.z = 0.0
		else:
			d.z += 1.0
		if d.z < 18.0:
			dk.append(d)
	drips = dk
	if bird.x < 0.0:
		bird_wait -= 0 if hush else 1
		if bird_wait <= 0:
			bird = Vector2(v.end.x + 10.0, v.position.y + 30.0 + _rng.randf() * 40.0)
	else:
		bird.x -= 1.1
		bird.y += 0.1 * sin(float(t) / 25.0)
		if bird.x < v.position.x - 20.0:
			bird = Vector2(-1, -1)
			bird_wait = _rng.randi_range(900, 1500)
	queue_redraw()


func _draw() -> void:
	for l: Vector4 in leaves:
		var w: float = 2.0 if int(l.z / 14.0) % 2 == 0 else 1.0
		draw_rect(Rect2(roundf(l.x), roundf(l.y), w, 1.0), LEAF if int(l.w * 10.0) % 2 == 0 else LEAF_DARK)
	for s: Vector3 in spores:
		if int(s.z / 40.0) % 3 != 2:  # a slow two-state twinkle, never a glow
			draw_rect(Rect2(roundf(s.x), roundf(s.y), 1.0, 1.0), SPORE)
	for d: Vector3 in drips:
		if d.z < 0.0:
			draw_rect(Rect2(roundf(d.x), roundf(d.y), 1.0, 2.0), DRIP)
		else:  # the 3-frame ripple: a short line widening on the walk line
			var half: float = 1.0 + floorf(d.z / 6.0) * 2.0
			draw_rect(Rect2(roundf(d.x - half), floor_y - 1.0, half * 2.0 + 1.0, 1.0), DRIP)
	if bird.x >= 0.0:
		var up: bool = (t / 8) % 2 == 0
		draw_rect(Rect2(roundf(bird.x), roundf(bird.y), 3.0, 1.0), BIRD)
		draw_rect(Rect2(roundf(bird.x) - 2.0, roundf(bird.y) + (-1.0 if up else 1.0), 2.0, 1.0), BIRD)
		draw_rect(Rect2(roundf(bird.x) + 3.0, roundf(bird.y) + (-1.0 if up else 1.0), 2.0, 1.0), BIRD)
