class_name MoteMoth
extends IchorEnemy
## ENEMIES.md row 5, the Mote Swarm (animal: Ichor moths). One moth of the cloud (the Enemy Hall spawns 6). Its verb: the cloud drifts
## AROUND the hero (half the moths on each side, `side`), and each moth in turn DARTS in a straight line at him: a 12-tick red tell (a
## 1 px red streak from the moth toward where he is, plus the red rim), then a fast dash along that line (1 dmg).
## The answer: SWEEP. Wide sword arcs turning side to side, the Spin, the laser or a beam clear the cloud; shooting or slashing one way
## leaves the other side free to dart.

var side: int = 1  ## which side of him it hovers (-1 / 1); the hall alternates it
var slot: int = 0  ## its place in the cloud (the hall numbers them), sets its orbit phase and its turn to dart
var _dart_dir: Vector2 = Vector2.RIGHT
var _dart_wait: int = 0
var darts: int = 0  ## tests


func _setup() -> void:
	collision_mask = Actor.L_WORLD
	light_radius_px = 10
	_dart_wait = 60 + slot * int(int(data.get("dart_every_f", 150)) / 6)


func _move_body() -> void:
	if state == &"stagger" or state == &"spawn":
		velocity = velocity * 0.85
	move_and_slide()


func _think() -> void:
	if hero == null:
		return
	var orbit: float = float(data.get("orbit_px", 80))
	var ph: float = float(tick + slot * 41) * 0.035
	var target: Vector2 = hero.global_position + Vector2(float(side) * (orbit + sin(ph) * 14.0), -float(data.get("hover_px", 34)) + cos(ph * 1.3) * 12.0 - float(slot % 3) * 10.0)
	var to: Vector2 = target - global_position
	var sp: float = speed()
	velocity = to.limit_length(sp) if to.length() > 2.0 else Vector2.ZERO
	facing = 1 if hero.global_position.x > global_position.x else -1
	if state != &"move":
		set_state(&"move")
	_dart_wait -= 1
	if _dart_wait <= 0 and hero_dist() < 160.0:
		_dart_wait = int(data.get("dart_every_f", 150))
		begin_attack(&"dart")


func _on_tell_start(_id: StringName) -> void:
	velocity = Vector2.ZERO
	_aim()


func _tell_tick(_id: StringName, _f: int) -> void:
	velocity = Vector2.ZERO
	_aim()
	queue_redraw()


func _aim() -> void:
	if hero != null:
		var to: Vector2 = hero.global_position + Vector2(0.0, -24.0) - (global_position + Vector2(0.0, -8.0))
		_dart_dir = to.normalized() if to.length() > 1.0 else Vector2(float(facing), 0.0)
		facing = 1 if _dart_dir.x >= 0.0 else -1


func _on_attack_start(_id: StringName) -> void:
	darts += 1
	queue_redraw()


func _attack_tick(_id: StringName, _f: int) -> void:
	velocity = _dart_dir * float(data.get("dart_px_f", 5.0)) * 60.0 * (0.5 if slow_f > 0 else 1.0)
	queue_redraw()


func _on_attack_end(_id: StringName) -> void:
	velocity = Vector2.ZERO
	queue_redraw()


## The streak: a 1 px red line from the moth along its dart line, 18 px, drawn for the whole tell (bright / mid every 2 ticks).
func _draw() -> void:
	if state != &"tell" or dead:
		return
	var tc: Array = IchorEnemy.TELL_COLORS[&"red"]
	var col: Color = (tc[0] if (state_f / 2) % 2 == 0 else tc[1]) as Color
	var from: Vector2 = Vector2(0.0, -8.0)
	for i: int in range(6, 30):
		draw_rect(Rect2((from + _dart_dir * float(i)).round(), Vector2(2, 2) if i < 24 else Vector2.ONE), col if i < 24 else tc[1] as Color)  # 2 px (b2 critic)


func _animate() -> void:
	_show(&"idle")


## Run 23 C (item 2, every kill drawn): a moth no longer vanishes at the blow. Its burst plays and the body falls, its wings beating slower (a
## drawing every 6 ticks, never one held: r22_c_reactions_test), tumbling (a whole-sprite mirror every 8 ticks), to the floor, then the base's blink.
func _on_died() -> void:
	velocity = Vector2.ZERO


var _landed_f: int = -1  ## Run 31 F (R31 ENEMY DEATHS ON): the tick its body reached the floor; it lies still from there


func _tick_die() -> void:
	if IchorEnemy.deaths_on():
		if _landed_f < 0 and (is_on_floor() or state_f >= 90):
			_landed_f = state_f
			die_fade_f = state_f + DEATH_HOLD_F
			die_end_f = die_fade_f + DEATH_FADE_F
		elif _landed_f < 0:
			die_fade_f = 100000  # still falling: no dissolve in the air
			die_end_f = 100000
		super._tick_die()
		if _landed_f < 0:
			facing = 1 if (state_f / 8) % 2 == 0 else -1
		return
	super._tick_die()
	facing = 1 if (state_f / 8) % 2 == 0 else -1


func _frame_index() -> int:
	if dead and _landed_f >= 0:
		return 0  # Run 31 F: wings folded on the floor, still (no flutter after death)
	if dead:
		return (state_f / 6) % maxi(1, art.frame_count(&"idle"))
	return super._frame_index()
