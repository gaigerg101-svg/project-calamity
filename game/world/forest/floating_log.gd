class_name FloatingLog
extends MovingPlatform  ## Run 31 F: a MovingPlatform, so standing on it never records a "safe" respawn spot over the water (the hero skips them)
## Run 31 F (the Deep Forest's d1, the flooded stretch): a fallen log floating on the river, drifting between x_from and x_to (local, the
## chunk's) on the current and bobbing a whole pixel. A one-way top (he rides it; Down drops through like any ledge). Drawn by its sprite
## (`art`), or a greybox plate while it has none. Moves in whole pixels only (zero-mixel).

@export var x_from: float = 220.0
@export var x_to: float = 700.0
@export var speed_px_s: float = 54.0
@export var length_px: float = 76.0
@export var water_y: float = 326.0  ## the log's top rides here
@export var pause_f: int = 50  ## it rests at each bank so he can step on
@export var ferry: bool = true  ## it waits moored at the near bank until he stands on it (no waiting on the bank for it to come back)
@export var art: Texture2D = null
@export var art_offset: Vector2 = Vector2(-4.0, -4.0)  ## the drawing's top-left from the collider's top-left (its mossy top = the ride line)

var dir: float = 1.0
var _x: float = 0.0
var _rest: int = 0
var _tick: int = 0
var _art: Sprite2D = null


func _ready() -> void:
	sync_to_physics = true
	z_index = -2  # the log and its reflection on the water, behind him
	collision_layer = Actor.L_ONEWAY
	collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(length_px, 8.0)
	cs.shape = r
	cs.position = Vector2(length_px * 0.5, 4.0)
	cs.one_way_collision = true
	add_child(cs)
	_x = x_from
	position = Vector2(roundf(_x), water_y)
	if art != null:
		var s: Sprite2D = Sprite2D.new()
		s.texture = art
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = art_offset
		_art = s
		s.z_index = 0
		add_child(s)
	add_to_group(&"floating_logs")


func _physics_process(delta: float) -> void:
	_tick += 1
	var riding: bool = rider_on()
	if ferry and _x <= x_from and dir > 0.0 and not riding:
		pass  # moored at the near bank: waits for him
	elif ferry and _x >= x_to and riding:
		pass  # at the far bank: waits while he is still on it
	elif _rest > 0:
		_rest -= 1
	else:
		_x += dir * speed_px_s * delta
		if _x >= x_to:
			_x = x_to
			dir = -1.0
			_rest = pause_f
		elif _x <= x_from:
			_x = x_from
			dir = 1.0
			_rest = pause_f
	position = Vector2(roundf(_x), water_y)  # level with the banks: he walks on and off it (no step up into a one-way top)
	if _art != null:
		_art.position.y = art_offset.y + (1.0 if (_tick / 40) % 2 == 0 else 0.0)  # the drawing bobs a whole pixel; the ride line never moves


func _process(_d: float) -> void:
	queue_redraw()


## The log's reflection on the water (the lead's look note): a dithered dark band the log's length just under its waterline, broken by the
## ripples (whole pixels; drawn behind the water's lip by z).
## True while the hero stands on the log's top.
func rider_on() -> bool:
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null or not h.is_on_floor():
		return false
	var p: Vector2 = h.global_position
	return absf(p.y - global_position.y) < 4.0 and p.x > global_position.x - 4.0 and p.x < global_position.x + length_px + 4.0


func _draw() -> void:
	var refl_y: float = water_y - position.y + 14.0
	for row: int in 4:
		var x: float = float(row % 2)
		while x < length_px:
			if (int(x) + row + _tick / 12) % 5 != 0:
				draw_rect(Rect2(x, refl_y + float(row), 1.0, 1.0), Color("0a1418"))
			x += 2.0
	if art != null:
		return
	draw_rect(Rect2(0, 0, length_px, 10), Color("3a2a22"))
	draw_rect(Rect2(0, 0, length_px, 2), Color("5c4434"))
	draw_rect(Rect2(2, 10, length_px - 4, 2), Color("193340"))
