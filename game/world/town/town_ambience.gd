class_name TownAmbience
extends Node2D
## Run 28 W: the town's ambient movers (W12: >= 3 independent movers, different periods): chimney smoke from the play houses' chimney tops,
## dead leaves dropping from the Ichor-sick tree, a crow crossing the sky now and then. Drawn as whole-pixel rects (alpha 0/255), no light,
## nothing bright (smoke luma ~94, leaves the tree's own rust). A child of the town's StorySpace (world px = the play layer's px).

const SMOKE: Color = Color("5e4f70")
const SMOKE_THIN: Color = Color("4e4262")
const LEAF: Color = Color("6b4230")
const CROW: Color = Color("17122b")

@export var chimneys: PackedVector2Array = PackedVector2Array()  ## chimney tops (play px)
@export var tree_crown: Rect2 = Rect2()  ## where the leaves let go
@export var floor_y: float = 320.0
@export var seed_value: int = 28

var puffs: Array[Vector4] = []  ## x, y, age, chimney
var leaves: Array[Vector4] = []  ## x, y, age, phase
var crow_x: float = -1.0
var crow_y: float = 60.0
var crow_wait: int = 300
var t: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_puff: PackedInt32Array = PackedInt32Array()


@export var hero_rim: bool = true  ## the lead's leftover (1): a warm rim on the hero as he passes the lit windows (a LightRig, as the Forest's)


func _ready() -> void:
	if hero_rim and get_tree().get_first_node_in_group(&"light_rig") == null:
		_add_rig.call_deferred()
	_rng.seed = seed_value
	_next_puff.resize(chimneys.size())
	for i: int in chimneys.size():
		_next_puff[i] = _rng.randi_range(0, 40)
	for i: int in 40:  # the smoke is already up when the scene opens
		_tick()


func _physics_process(_d: float) -> void:
	_tick()
	queue_redraw()


func _tick() -> void:
	t += 1
	for i: int in chimneys.size():
		_next_puff[i] -= 1
		if _next_puff[i] <= 0:
			puffs.append(Vector4(chimneys[i].x + float(_rng.randi_range(-1, 1)), chimneys[i].y - 1.0, 0.0, float(i)))
			_next_puff[i] = _rng.randi_range(6, 11)  # close together: one plume, never a dotted line of puffs
	var keep: Array[Vector4] = []
	for p: Vector4 in puffs:
		p.z += 1.0
		p.y -= 0.22
		p.x += 0.08 + 0.05 * sin((p.z + p.w * 30.0) / 40.0)
		if p.z < 150.0:
			keep.append(p)
	puffs = keep
	if tree_crown.size.x > 0.0 and leaves.size() < 6 and _rng.randi_range(0, 110) == 0:
		leaves.append(Vector4(tree_crown.position.x + _rng.randf() * tree_crown.size.x, tree_crown.position.y + _rng.randf() * tree_crown.size.y, 0.0, _rng.randf() * TAU))
	var lk: Array[Vector4] = []
	for l: Vector4 in leaves:
		l.z += 1.0
		if l.y < floor_y - 1.0:
			l.y += 0.32
			l.x += 0.35 * sin(l.z / 22.0 + l.w)
		if l.z < 600.0:
			lk.append(l)
	leaves = lk
	if crow_x < 0.0:
		crow_wait -= 1
		if crow_wait <= 0:
			crow_x = 680.0
			crow_y = float(_rng.randi_range(40, 96))
	else:
		crow_x -= 0.9
		crow_y += 0.12 * sin(float(t) / 30.0)
		if crow_x < -20.0:
			crow_x = -1.0
			crow_wait = _rng.randi_range(900, 1500)


func _draw() -> void:
	for p: Vector4 in puffs:
		var s: int = 4 if p.z < 50.0 else (3 if p.z < 110.0 else 2)  # take 2 (the judge): thicker smoke
		draw_rect(Rect2(roundf(p.x) - float(s / 2), roundf(p.y), float(s), float(s)), SMOKE if p.z < 100.0 else SMOKE_THIN)
	for l: Vector4 in leaves:
		var w: float = 2.0 if int(l.z / 12.0) % 2 == 0 else 1.0
		draw_rect(Rect2(roundf(l.x), roundf(l.y), w, 1.0), LEAF)
	if crow_x >= 0.0:
		var ct: Transform2D = get_viewport().get_canvas_transform()
		var left: Vector2 = ct.affine_inverse() * Vector2.ZERO - global_position
		var cx: float = roundf(left.x + crow_x)
		var cy: float = roundf(left.y + crow_y)
		var up: bool = (t / 8) % 2 == 0
		draw_rect(Rect2(cx, cy, 3.0, 1.0), CROW)
		draw_rect(Rect2(cx - 2.0, cy + (-1.0 if up else 1.0), 2.0, 1.0), CROW)
		draw_rect(Rect2(cx + 3.0, cy + (-1.0 if up else 1.0), 2.0, 1.0), CROW)


## The town's light on him: a LightRig beside the space (its CanvasModulate stays white: the pictures carry the dusk, danger never dims;
## no back wall), his 1 px rim warm from the lit windows' side (behind and above him on the street).
func _add_rig() -> void:
	var p: Node = get_parent()
	if p == null or not is_inside_tree():
		return
	if get_tree().get_first_node_in_group(&"post_grade") == null:  # no glow pass in the town (it bloomed the lit windows into halos)
		var hold: Node = Node.new()
		hold.name = "NoGlowPass"
		hold.add_to_group(&"post_grade")
		p.add_child(hold)
	var rig: LightRig = LightRig.new()
	rig.name = "TownLighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("dc9a64")
	rig.rim_color = Color("dc9a64")
	rig.hero_rim_strength = 0.9
	rig.key_dir = Vector2(0.35, -1.0)
	p.add_child(rig)
