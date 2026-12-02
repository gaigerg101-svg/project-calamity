extends "res://tools/r63b/serpent_bot.gd"
## Run 64 lane B: the serpent's person bot under BOSSES > R64 CONTACT (a constant active hitbox: every part above the floor hurts in every state) =
## Run 63's serpent bot BY PATH (its move answers, its reaction 22-32 ticks / 16-20 after 3 touches, its misreads 35 % then 12 %) + the answer a
## person gives to a body that ALWAYS hurts, written here BEFORE the first 12-fight reading (Run 63 lesson 4: the frozen bot fought from inside the body):
##  - he keeps a margin: a read part is danger from MARGIN_PX (24) outside its drawn edge (Run 63: 10), so a hump that travels toward him is left
##    while it is still a margin away, never once it is on him;
##  - the head is danger in EVERY state while it shows (Run 63: in the swim only), except the face he is hitting in its own window (he stands in front);
##  - he hops only a really low part (top under 40 px over the floor; Run 63: 64): a hop over a taller coil lands in it;
##  - after a touch he leaves the body's line at once (Run 63's 30-tick escape, kept).
## With the row OFF this bot is Run 63's serpent bot exactly. FROZEN at the first R64 reading's sha (ITER_B).

const MARGIN_PX: float = 24.0
const HOP_PX: float = 40.0
var _move_t0: int = 0  ## the boss tick the running move started (its tell is on screen from then)
var _last_state: StringName = &""


func _physics_process(delta: float) -> void:
	if boss != null and is_instance_valid(boss):
		if boss.state == &"attack" and _last_state != &"attack":
			_move_t0 = boss.tick
		_last_state = boss.state
	super._physics_process(delta)


func _danger_now() -> Array:
	if not R64Contact.on():
		return super._danger_now()
	var out: Array = []
	var band_top: float = boss.floor_y - 56.0
	for i: int in boss.n_seg:
		if boss.r63_edge(i) <= 0:
			continue
		var st: int = boss.r63_start[i]
		# not READ yet (the reaction); once read it is tracked as it moves. A hump that rises IN a move whose tell he has watched for _react ticks
		# is read with the move (he saw the ground crack at that x: the body follows the head out of it)
		var watched: bool = boss.state == &"attack" and boss.tick - _move_t0 >= _react
		if boss.tick - st < _react and not watched:
			continue
		if not _judged.has(st):
			_judged[st] = true
			_misread[st] = rng.randf() < (0.35 if _humps_met < 3 else 0.12)
			_humps_met += 1
		if bool(_misread.get(st, false)):
			continue
		var p: Vector2 = boss.seg_pos[i]
		var rr: float = boss.seg_r[i] * 0.82
		if p.y + rr < band_top or p.y - rr > boss.floor_y:
			continue
		out.append([p.x - rr - MARGIN_PX, p.x + rr + MARGIN_PX, p.y - rr])
	if boss.head.y < boss.floor_y - 2.0 and not boss.exposed:
		var hc: Vector2 = boss.head + boss.hdir * (RotSerpent.HEAD_AHEAD * 0.6)
		if hc.y + 18.0 >= band_top and hc.y - 18.0 <= boss.floor_y:
			out.append([hc.x - 24.0 - MARGIN_PX, hc.x + 24.0 + MARGIN_PX, hc.y - 18.0])
	return out


func _walk_to(x: float) -> void:
	if not R64Contact.on():
		super._walk_to(x)
		return
	if _answering:
		var s0: float = signf(x - hero.global_position.x)
		if absf(x - hero.global_position.x) > 6.0 and not _span_at(hero.global_position.x + s0 * LOOK_PX).is_empty() and _span_at(hero.global_position.x).is_empty():
			return  # a move's answer never steps INTO the read body (he stays out and takes the move's own read)
		super._walk_to(x)
		return
	if _escape_f > 0:
		return
	var dx: float = x - hero.global_position.x
	if absf(dx) <= 6.0:
		return
	var s: float = signf(dx)
	var hit: Array = _span_at(hero.global_position.x + s * LOOK_PX)
	if not hit.is_empty():
		if float(hit[2]) > boss.floor_y - HOP_PX and hero.is_on_floor() and _jump_cd == 0:
			_press(&"jump", 16)
			_jump_cd = 30
			_press(&"move_right" if s > 0.0 else &"move_left", 2)
		return
	_press(&"move_right" if s > 0.0 else &"move_left", 2)
