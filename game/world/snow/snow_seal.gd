class_name SnowSeal
extends Node2D
## Run 42 A (GG, Run 41 answers: "seal the yard's exit with ice until the third wave falls"): a wall of ice across the exam yard's exit (the ridge piece's item {"k": "seal", x, y = the floor, w, h}). It is solid until lane E's
## SnowExam (game/enemies/snow/snow_exam.gd, group `snow_exam`, bool `cleared`, set when the third wave is down) says it is done; then it cracks (8 ticks), bursts into falling shards (60 ticks) and is gone.
## SAFE BY CONSTRUCTION: it exists only with F2 WORLD > R42 NEW ASSETS ON, and only while a live exam exists: if no `snow_exam` node turns up within GRACE_F ticks (the exam row is OFF, the node freed) the seal removes
## itself without ever having blocked anything; an exam already cleared (a re-entry) opens it at once. Whole pixels, palette tones, no alpha: draw_rect only.

const GRACE_F: int = 150
const CRACK_F: int = 8
const BURST_F: int = 60
const ICE: Array[Color] = [Color("1a2a46"), Color("243a5a"), Color("3b5f86"), Color("56789e"), Color("7ea6c8")]  ## dark -> lit (never white: snow is dusk-blue)
const VEIN: Color = Color("2f8f86")  ## a dim teal vein: the Ichor under the ice
const VEIN_HI: Color = Color("4fbfb0")
const FROST: Color = Color("8fb8d8")

static var opened: bool = false  ## cleared this session: a re-entry builds nothing

var size: Vector2 = Vector2(18.0, 200.0)  ## w x h, the node sits at the floor (x = left edge)
var body: StaticBody2D = null
var exam: Node = null
var state: StringName = &"sealed"  ## sealed / cracking / bursting / gone
var _t: int = 0
var _look: int = 0
var _shards: Array[Dictionary] = []


static func make(it: Dictionary) -> SnowSeal:
	if opened or not WastelandRoom.assets_on():
		return null
	var s: SnowSeal = SnowSeal.new()
	s.name = "ExamSeal"
	s.size = Vector2(float(it.get("w", 18.0)), float(it.get("h", 200.0)))
	return s


static func reset_for_test() -> void:
	opened = false


func _ready() -> void:
	add_to_group(&"snow_seal")
	z_index = 2
	body = StaticBody2D.new()
	body.name = "Body"
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(size.x - 2.0, size.y)
	cs.shape = r
	cs.position = Vector2(size.x * 0.5, -size.y * 0.5)
	body.add_child(cs)
	add_child(body)
	body.set_deferred(&"collision_layer", 0)  # off until the exam is found (the first physics tick): a missing exam must never block him
	queue_redraw()


func _physics_process(_d: float) -> void:
	_t += 1
	match state:
		&"sealed":
			if exam == null or not is_instance_valid(exam):
				exam = get_tree().get_first_node_in_group(&"snow_exam")
				if exam == null:
					body.collision_layer = 0
					if _t >= GRACE_F:
						state = &"gone"
						queue_free()
					return
			if bool(exam.get("cleared")):
				if _t <= 2:
					_open_now()
				else:
					state = &"cracking"
					_t = 0
					body.collision_layer = 0
				return
			body.collision_layer = Actor.L_WORLD  # a live exam, not yet cleared: the wall is solid
		&"cracking":
			if _t >= CRACK_F:
				_burst()
		&"bursting":
			for s: Dictionary in _shards:
				var p: Vector2 = s["pos"] as Vector2
				var v: Vector2 = s["vel"] as Vector2
				v.y += 0.18
				s["pos"] = p + v
				s["vel"] = v
			queue_redraw()
			if _t >= BURST_F:
				state = &"gone"
				queue_free()


func _open_now() -> void:
	opened = true
	state = &"gone"
	queue_free()


func _burst() -> void:
	opened = true
	state = &"bursting"
	_t = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	for i: int in 30:
		var px: float = rng.randf_range(0.0, size.x)
		var py: float = -rng.randf_range(4.0, size.y)
		_shards.append({"pos": Vector2(px, py), "vel": Vector2(rng.randf_range(-1.3, 1.3) + (px - size.x * 0.5) * 0.06, rng.randf_range(-2.2, 0.4)), "w": rng.randi_range(2, 4), "h": rng.randi_range(2, 5), "c": rng.randi_range(1, 4)})
	queue_redraw()


func _draw() -> void:
	if state == &"bursting":
		for s: Dictionary in _shards:
			var p: Vector2 = s["pos"] as Vector2
			draw_rect(Rect2(floorf(p.x), floorf(p.y), float(s["w"]), float(s["h"])), ICE[int(s["c"])])
			draw_rect(Rect2(floorf(p.x), floorf(p.y), 1.0, 1.0), ICE[4])
		return
	if state == &"gone":
		return
	var w: int = int(size.x)
	var h: int = int(size.y)
	# the wall: columns with a jagged crown (shards of unequal height), a lit left face, a dark right face, teal veins, frost on the lit side
	for x: int in w:
		var peak: int = 6 + int(absf(sin(float(x) * 1.7 + 0.6) * 18.0)) + (x % 5) * 2
		var top: int = -h + peak
		for y: int in range(top, 0):
			var d: int = y - top
			var k: int = 2
			if x < 3:
				k = 4 if (y + x) % 11 != 0 else 3
			elif x >= w - 3:
				k = 0 if (y + x) % 9 != 0 else 1
			elif (x * 3 + y) % 17 == 0:
				k = 3
			elif d < 3:
				k = 3
			draw_rect(Rect2(x, y, 1, 1), ICE[k])
	for i: int in 7:  # veins: short diagonal runs of teal, brightest in the middle
		var vx: int = 3 + (i * 5) % (w - 6)
		var vy: int = -h + 30 + i * 24
		for k: int in 14:
			var yy: int = vy + k
			var xx: int = clampi(vx + (k / 3) * (1 if i % 2 == 0 else -1), 1, w - 2)
			if yy < -2:
				draw_rect(Rect2(xx, yy, 1, 1), VEIN_HI if k % 4 == 0 else VEIN)
	for i: int in 9:  # frost glints
		draw_rect(Rect2(2 + (i * 7) % (w - 4), -h + 20 + i * 21, 1, 2), FROST)
	# the foot: a glaze mound that spreads 5 px past the wall on both sides, so it sits on the floor and not on a line
	for x: int in range(-5, w + 5):
		var hh: int = 3 - int(float(abs(x - w / 2) - w / 2 + 1) * 0.5) if (x < 0 or x >= w) else 4
		for y: int in range(-maxi(hh, 1), 0):
			draw_rect(Rect2(x, y, 1, 1), ICE[3] if y == -maxi(hh, 1) else ICE[1])
	if state == &"cracking":  # the crack: bright lines down the face for 8 ticks
		for k: int in h / 3:
			draw_rect(Rect2(w / 2 + int(sin(float(k) * 0.8) * 3.0), -h + k * 3, 1, 3), ICE[4])
