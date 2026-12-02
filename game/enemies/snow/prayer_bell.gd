class_name PrayerBell
extends IchorEnemy
## Run 37 lane E, ENEMIES.md E3 (data/enemies/snow_bell.json). A cast bell in an iron frame, one of the pass's bells that toll on a beat. Question: RHYTHM.
## While the hero is within range_px it counts a beat (beat_f ticks, offset by where it stands so two bells are out of step); then its rim glows crimson and it swings 36 ticks (the tell is
## its own body), then TOLLS: two low shock lines (BellShock: a wave 16 px tall, 180 px/s, 120 px) run along its ledge both ways and stop at the ledge's end. Jump them between tolls; strike
## the bell between tolls (12 HP; it never moves or turns).

var tolls: int = 0  ## tests
var _beat_t: int = 0


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return
	ShotLooks.register_f2()
	_beat_t = int(absf(global_position.x)) % 50


func _think() -> void:
	velocity.x = 0.0
	if hero == null:
		return
	if hero_dist() > float(data.get("range_px", 400)) or absf(hero.global_position.y - global_position.y) > float(data.get("dy_px", 240)):
		_beat_t = mini(_beat_t, 0)
		return
	_beat_t += 1
	if cooldown_f <= 0 and _beat_t >= int(data.get("beat_f", 110)) and SnowEnemies.ready():
		_beat_t = 0
		var a: Dictionary = attack_data(&"toll")
		SnowEnemies.claim(int(a.get("tell_f", 36)) + int(a.get("active_f", 8)))
		begin_attack(&"toll")


## Run 41 E (lead 01:20, the Exam asks for RHYTHM): the toll's REACH is shown on the ledge before the toll, from tick 8 of the tell: a solid crimson line along the floor each way to where the
## shock stops (its 120 px, or the ledge's end), a post at each end, hot in the tell's last 8 ticks (rule P9: the path is shown, solid, never dotted). Row: F2 BOSSES > R41 SNOW EXAM (OFF = today).
func _on_tell_start(_id: StringName) -> void:
	if not SnowEnemies.exam_on() or get_parent() == null:
		return
	var m: ReachMark = ReachMark.new()
	m.name = "ReachMark"
	m.y = roundf(global_position.y)
	var reach: float = float(data.get("shock_len_px", 120))
	for d: int in [-1, 1]:
		var x: float = global_position.x + float(d) * 22.0
		var x0: float = x
		var tr: float = 0.0
		while tr < reach:
			var nx: float = x + float(d) * 3.0
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(nx + float(d) * 4.0, global_position.y - 3.0), Vector2(nx + float(d) * 4.0, global_position.y + 8.0), Actor.L_WORLD | Actor.L_ONEWAY)
			if get_world_2d().direct_space_state.intersect_ray(q).is_empty():
				break
			x = nx
			tr += 3.0
		m.segs.append(Vector3(x0, x, float(d)))
	get_parent().add_child(m)


class ReachMark extends Node2D:
	const LINE: Color = Color("e0314a")
	const HOT: Color = Color("ff5a5a")
	var segs: Array[Vector3] = []  ## (from x, to x, side) in world px
	var y: float = 0.0
	var t: int = 0

	func _ready() -> void:
		top_level = true
		global_position = Vector2.ZERO
		z_index = 4

	func _physics_process(_d: float) -> void:
		t += 1
		if t > 40:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if t < 8:
			return
		var c: Color = HOT if t >= 28 else LINE
		for sg: Vector3 in segs:
			var a: int = int(minf(sg.x, sg.y))
			var b: int = int(maxf(sg.x, sg.y))
			if b - a >= 2:
				draw_rect(Rect2(float(a), y - 2.0, float(b - a), 2.0), c)
			var end_x: int = int(sg.y)
			draw_rect(Rect2(float(end_x if sg.z > 0.0 else end_x - 1), y - 9.0, 2.0, 9.0), c)


func _on_attack_start(_id: StringName) -> void:
	tolls += 1
	var speed: float = float(data.get("shock_px_s", 180)) * DT
	var reach: float = float(data.get("shock_len_px", 120))
	for d: int in [-1, 1]:
		var s: BellShock = BellShock.new()
		s.name = "BellShock"
		s.dir = d
		s.speed = speed
		s.reach = reach
		s.h = float(data.get("shock_h_px", 16))
		s.damage = int((atk.get("damage", 1)))
		s.owner_node = self
		s.wave = ShotLooks.enabled() and ShotLooks.look_of(&"snow_bell") == &"floor_wave"  # Run 38 E (rule P1, F2 R38 SHOT LOOKS): a wave of ice spikes crawls the ledge
		if s.wave:
			s.h = float(data.get("shock_wave_h_px", 12))  # the crest's box is the drawn blades' height (they stand about 12 px)
		s.start = global_position + Vector2(float(d) * 22.0, 0.0)
		var k: Array = atk.get("knock", [220, -170]) as Array
		s.knock = Vector2(float(k[0]), float(k[1]))
		get_parent().add_child(s)


## A shock line along the ledge: crimson, hot at its edge, a few px of ice dust behind it; hurts once; stops at the ledge's end or its reach.
class BellShock extends Node2D:
	const CRIMSON: Color = Color("e0314a")
	const HOT: Color = Color("ff5a5a")
	const ICE: Color = Color("9cc4de")
	var dir: int = 1
	var speed: float = 3.0
	var reach: float = 120.0
	var h: float = 16.0
	var damage: int = 1
	var knock: Vector2 = Vector2(220.0, -170.0)
	var owner_node: Node = null
	var start: Vector2 = Vector2.ZERO
	var traveled: float = 0.0
	var wave: bool = false
	var _t: int = 0
	var _spent_t: int = -1  ## >= 0 once the crest has stopped (a reach, a ledge's end): the spikes hold, then shatter
	var _marked: Array[Hurtbox] = []

	## Run 41 E (rule P12): the toll's knock along the ledge stops at the ledge's end (a hero on the lip is not thrown off it)
	func _knock_v() -> Vector2:
		var kx: float = float(dir) * absf(knock.x)
		var h_node: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		return Vector2(SnowEnemies.edge_knock(h_node, kx, float(dir)), knock.y)

	func _ready() -> void:
		add_to_group(&"forest_hazard")
		top_level = true
		global_position = start.round()
		z_index = 5

	func _physics_process(_delta: float) -> void:
		if wave:
			_wave_tick()
			return
		var nx: float = global_position.x + float(dir) * speed
		if traveled >= reach or not _floor_at(nx + float(dir) * 4.0):
			queue_free()
			return
		global_position = Vector2(nx, global_position.y).round()
		traveled += speed
		var rect: Rect2 = Rect2(global_position.x - 5.0, global_position.y - h, 10.0, h)
		ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, global_position, _knock_v(), _marked, false, null)
		queue_redraw()

	## The wave look: the crest hurts exactly as before (10 x 16 at the front, once), but it is drawn as pixelfx ice/ice-spikes (pick r38e_floor_wave): the blades burst up behind the front,
	## hold a few ticks and shatter (the frames after the front's stop); nothing hurts behind the crest.
	func _wave_tick() -> void:
		_t += 1
		if _spent_t < 0:
			var nx: float = global_position.x + float(dir) * speed
			if traveled >= reach or not _floor_at(nx + float(dir) * 4.0):
				_spent_t = 0
			else:
				global_position = Vector2(nx, global_position.y).round()
				traveled += speed
				var rect: Rect2 = Rect2(global_position.x - 5.0, global_position.y - h, 10.0, h)
				ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, global_position, _knock_v(), _marked, false, null)
		else:
			_spent_t += 1
			if _spent_t >= 6 + 20:
				queue_free()
				return
		queue_redraw()

	func _draw_wave() -> void:
		var look: StringName = &"floor_wave"
		var sh: Dictionary = ShotLooks.sheet(look)
		if sh.is_empty():
			return
		var erupt: int = int(sh.get("erupt", 19))
		var col: int = 0
		if _spent_t < 0:
			col = mini(erupt - 1, int(traveled / maxf(1.0, reach) * float(erupt - 1)))
		else:
			col = erupt - 1 if _spent_t < 6 else mini(int(sh["frames"]) - 1, erupt + (_spent_t - 6) / 2)
		ShotLooks.draw_wave(self, look, Vector2(-float(dir) * traveled, 0.0), col, dir < 0, traveled)

	func _floor_at(x: float) -> bool:
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, global_position.y - 3.0), Vector2(x, global_position.y + 8.0), Actor.L_WORLD | Actor.L_ONEWAY)
		return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()

	func _draw() -> void:
		if wave:
			_draw_wave()
			return
		var d: float = float(dir)
		var hh: int = int(h)
		# the wave: a tall crimson edge, a lower body behind it, ice dust trailing
		for i: int in range(0, 14):
			var x: int = -int(d) * i
			var th: int = maxi(2, hh - i * 1)
			var col: Color = HOT if i == 0 else (CRIMSON if i < 7 else ICE)
			if i > 8 and (i + int(traveled)) % 2 == 0:
				continue
			draw_rect(Rect2(x, -th, 1, th), col)


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)
