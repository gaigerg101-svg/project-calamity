class_name RotCrow
extends IchorEnemy
## Run 28 lane F, the Forest's enemy #3 (game/enemies/forest/forest_rot_crow.json; forest_enemies.md rank 3): the AIR enemy.
## Spawned on its perch (its position: W gives the perch y). Below it within trigger_px the hero makes it crouch and ruffle (tell, 38
## ticks; the shape first, its eye and beak crimson from lock_f 26, when the dive line locks on where he stands), then it DIVES along the
## locked line at dive_px_f until it hits the floor (or a wall): STUCK for the recovery (50 ticks, x2 damage), then flies straight back to
## its perch (no gravity while perched or flying). Clips (assets/enemies/forest/rot_crow/): idle (perched), tell, dive, stuck, fly, hurt, death.
##
## Run 35 lane C (F2 FEEL > R35 FAIR FIGHTS, ON; GG live 19 Nov 10:10: "crow enemy just floats and its attack looks awful, they should be more like the
## vulture from Terraria"). The BEHAVIOUR of a vulture (Terraria's code is closed and never copied; the steering is Reynolds' published "seek": a desired
## velocity toward a target and a limited correction per tick, so it overshoots and turns in arcs), nothing else:
##   perched (idle clip) until the hero comes within wake_px  ->  takeoff (24 ticks, a climb with the wings flapping)  ->  flight: it steers at a point
##   hover_dx to one side of him and hover_dy above, the side flips every side_ticks or when it has crossed, so it passes over him in arcs, bobbing on its wingbeat
##   (never still)  ->  swoop: wings up and a slow rise for the 38-tick tell (the crimson eye from lock_f, the line locks 12 ticks before), a ramp up to swoop_px_f along
##   the locked line THROUGH his position, then it pulls up and away for 34 ticks (no crash, no stuck), and a gap (cooldown_f 90 + the climb) follows.
## A hero more than 720 px away: it flies home and perches again. OFF = the Run 28 crow above, exactly.

const R35_RECOVER_F: int = 34
const R35_TAKEOFF_F: int = 24
const R35_STALL_PX_F: float = 1.0  ## the slowest it flies (60 px a second)

var home: Vector2 = Vector2.ZERO
var dive_dir: Vector2 = Vector2.DOWN
var dives: int = 0  ## tests
var crashes: int = 0  ## tests
var _homing: bool = false
var r35_ph: int = 0  ## Run 35 C: 0 perched, 1 takeoff, 2 flying, 3 flying home
var r35_vel: Vector2 = Vector2.ZERO  ## px per tick
var r35_side: int = 1
var r35_side_f: int = 0
var r35_t0: int = 0
var r35_goal: Vector2 = Vector2.ZERO  ## the swoop's locked point (his chest when the line locked)
var r35_pull: Vector2 = Vector2(0.0, -1.0)
var r35_flaps: int = 0  ## tests: wingbeats since takeoff
var r35_swoops: int = 0  ## tests
var r45_dmg0: int = 0  ## Run 45 M: damage_dealt when the swoop began (a swoop that landed rests long: no second swoop on a hero who was just hit, e.g. mid-climb)
var r45_pair: int = 0  ## Run 45 M: 0 = the next swoop is the first of a pair, 1 = the second (the pair's gap, then the rest)


func _setup() -> void:
	if motes != null:
		motes.color = aura_color


func _ready() -> void:
	super._ready()
	home = global_position


func _perched() -> bool:
	return global_position.distance_to(home) < 2.0


func _think() -> void:
	if hero == null:
		return
	if R35Combat.crow_on():
		_think_r35()
		return
	if not _perched():
		_homing = true
		var to: Vector2 = home - global_position
		var step: float = speed() * DT
		global_position = home if to.length() <= step else global_position + to.normalized() * step
		facing = 1 if to.x > 0.0 else (-1 if to.x < 0.0 else facing)
		if state != &"move":
			set_state(&"move")
		return
	_homing = false
	face_hero()
	var dx: float = absf(hero.global_position.x - global_position.x)
	if cooldown_f <= 0 and dx <= float(data.get("trigger_px", 160)) and hero.global_position.y > global_position.y + 24.0:
		begin_attack(&"dive")
		return
	if state != &"idle":
		set_state(&"idle")


func _end_attack() -> void:
	super._end_attack()
	if r45_on and damage_dealt > r45_dmg0:  # it hit him: the long rest, and the next swoop is the first of a new pair
		cooldown_f = int(data.get("pair_rest_f", 110))
		r45_pair = 0


func _on_tell_start(_id: StringName) -> void:
	if tell_mark != null:
		tell_mark.visible = false


func _tell_tick(_id: StringName, f: int) -> void:
	var lock: int = int(data.get("lock_f", 26))
	if tell_mark != null:
		tell_mark.visible = f >= lock
	if R35Combat.crow_on():
		r35_vel = r35_vel * 0.93 + Vector2(0.0, -0.05)  # the wind-up: it slows into a climb, wings up, instead of hanging in the air
	if f <= lock and hero != null:  # the line follows him until it locks
		var target: Vector2 = hero.global_position + Vector2(0.0, 4.0 if r45_on else -12.0)  # Run 45 M: the big raven's drawing stands 36 px over its position, so its position aims at his feet and its body sweeps through his chest
		dive_dir = (target - global_position).normalized()
		facing = 1 if dive_dir.x >= 0.0 else -1
		r35_goal = target


func _on_attack_start(_id: StringName) -> void:
	dives += 1
	R29Fx.spawn(get_tree(), &"r29f_crow_dive", global_position, facing)  # Run 29 F: calamity/dash-wind in bark as it leaves the perch
	if tell_mark != null:
		tell_mark.visible = true
	if R35Combat.crow_on():
		r35_swoops += 1
		atk = atk.duplicate()
		atk["recover_f"] = R35_RECOVER_F
	r45_dmg0 = damage_dealt
	if r45_on:  # Run 45 M: a pair of swoops (the first leaves a short gap, the second a long rest); the steeper the locked line the steeper the drawn dive
		atk = atk.duplicate()
		atk["cooldown_f"] = int(data.get("pair_gap_f", 26)) if r45_pair == 0 else int(data.get("pair_rest_f", 110))
		r45_pair = 1 - r45_pair
		atk["clip_attack"] = "dive_steep" if dive_dir.y > 0.82 else "dive_strike"


func _attack_tick(_id: StringName, f: int) -> void:
	if R35Combat.crow_on():
		_attack_tick_r35(f)
		return
	velocity = dive_dir * float(data.get("dive_px_f", 6.0)) * 60.0
	if _hit_world():
		crashes += 1
		velocity = Vector2.ZERO
		_scan_hitbox()  # the crash tick still bites what it lands on
		hitbox.deactivate()
		set_state(&"recover")
		_on_attack_end(atk_id)


## The floor or a wall (never a body: it dives through his position, the hitbox does the hitting).
func _hit_world() -> bool:
	for i: int in get_slide_collision_count():
		var c: Object = get_slide_collision(i).get_collider()
		if not (c is Actor):
			return true
	return false


func _move_body() -> void:
	if R35Combat.crow_on():
		_move_body_r35()
		return
	if state == &"attack":
		move_and_slide()
		return
	if state in [&"recover", &"stagger"] and not _perched() and not is_on_floor() and not _homing:
		super._move_body()  # knocked off its perch or stuck: it falls to the floor
		return
	velocity = Vector2.ZERO  # perched, telling or flying home: no gravity


func _modify_damage(info: HitInfo) -> int:
	if state == &"recover" and not R35Combat.crow_on():
		return roundi(float(info.damage) * float(data.get("stuck_dmg_mult", 2.0)))
	return info.damage


func tell_kind_now() -> StringName:
	if state == &"tell" and state_f < int(data.get("lock_f", 26)):
		return &""
	return super.tell_kind_now()


func _animate() -> void:
	if r45_on and state in [&"tell", &"attack", &"recover"]:
		super._animate()  # Run 45 M: the redone dive: its own tell, strike and recover drawings (the clip names in data r45m.attacks.dive)
		return
	if R35Combat.crow_on():
		match state:
			&"attack":
				_show(&"dive")
				return
			&"tell", &"recover":
				_show(&"fly")
				return
			&"move":
				_show(&"fly")
				return
		super._animate()
		return
	if state == &"move" and not _perched():
		_show(&"fly")
		return
	super._animate()


## Run 35 C: the flight drawings are the two wing-spread ones (rows 4, drawings 0 and 1: wings up, wings down), flapped every 6 ticks; the wind-up holds wings up.
func _pose_override() -> Array:
	if not R35Combat.crow_on() or clip != &"fly":
		return []
	if state == &"tell":
		return [&"fly", 0]
	var beat: int = (clip_t / 6) % 2
	if beat == 0 and clip_t % 12 == 0:
		r35_flaps += 1
	return [&"fly", beat]


# ------------------------------------------------------------------ Run 35 C: the vulture
func _think_r35() -> void:
	var to_hero: Vector2 = hero.global_position + Vector2(0.0, -14.0) - global_position
	match r35_ph:
		0:  # perched until he comes near
			face_hero()
			r35_vel = Vector2.ZERO
			if state != &"idle":
				set_state(&"idle")
			if to_hero.length() <= R35Combat.crow_num("wake_px", 240.0):
				r35_ph = 1
				r35_t0 = tick
				set_state(&"move")
		1:  # takeoff: a climb on the wingbeat, drifting the way it faces
			if state != &"move":
				set_state(&"move")
			r35_vel = r35_vel.move_toward(Vector2(float(facing) * 0.7, -2.2), 0.22)
			if tick - r35_t0 >= R35_TAKEOFF_F:
				r35_ph = 2
				r35_side = 1 if global_position.x >= hero.global_position.x else -1
				r35_side_f = 0
		2:
			_fly_r35()
		3:  # a long way off: fly home and perch again
			if state != &"move":
				set_state(&"move")
			var to_home: Vector2 = home - global_position
			_steer(home, R35Combat.crow_num("speed", 2.6), R35Combat.crow_num("accel", 0.09))
			if to_home.length() <= 6.0:
				global_position = home
				r35_vel = Vector2.ZERO
				r35_ph = 0
			elif to_hero.length() <= R35Combat.crow_num("wake_px", 240.0) * 1.5:
				r35_ph = 2
	_face_flight()


## The flight: steer at a point beside and above him; cross over him in arcs; swoop when it is above him with the gap over.
func _fly_r35() -> void:
	if state != &"move":
		set_state(&"move")
	var vmax: float = R35Combat.crow_num("speed", 2.6)
	var acc: float = R35Combat.crow_num("accel", 0.09)
	r35_side_f += 1
	var bob: float = sin(float(tick) * TAU / maxf(R35Combat.crow_num("bob_period", 22.0), 4.0)) * 9.0
	# the target travels an ellipse round him (a full orbit takes 2 x side_ticks): faster than the crow can fly, so it lags and swings in arcs over him; it never has to turn on the spot
	var phase: float = float(r35_side_f + (0 if r35_side > 0 else 110)) * TAU / (R35Combat.crow_num("side_ticks", 110.0) * 2.0)
	var hov: float = R35Combat.crow_num("hover_dy", -84.0) * (float(data.get("r45_hover_k", 0.62)) if r45_on else 1.0)  # Run 45 M: the big raven's drawing stands 36 px over its position, so it hovers lower to stay on screen and in a jump's reach
	var target: Vector2 = hero.global_position + Vector2(cos(phase) * R35Combat.crow_num("hover_dx", 110.0), hov + sin(phase * 2.0) * 12.0 + bob * 0.7)
	_steer(target, vmax, acc)
	if hero_dist() > 720.0:
		r35_ph = 3
		return
	var above: bool = global_position.y <= hero.global_position.y - (30.0 if r45_on else 52.0)
	if cooldown_f <= 0 and r35_side_f > 20 and above and hero_dist() <= R35Combat.crow_num("swoop_range", 170.0):
		begin_attack(&"dive")


## Reynolds' seek, limited: the desired velocity is full speed at the target; the correction per tick is at most `acc`, so a pass over the target is an arc.
func _steer(target: Vector2, vmax: float, acc: float) -> void:
	var want: Vector2 = (target - global_position).normalized() * vmax
	r35_vel += (want - r35_vel).limit_length(acc)
	r35_vel = r35_vel.limit_length(vmax)
	if r35_vel.length() < R35_STALL_PX_F:  # a bird in flight does not hang: below its stall speed it keeps going the way it points
		r35_vel = (r35_vel.normalized() if r35_vel.length() > 0.01 else Vector2(float(facing), -0.3).normalized()) * R35_STALL_PX_F


func _face_flight() -> void:
	if absf(r35_vel.x) > 0.5:
		facing = 1 if r35_vel.x > 0.0 else -1


func _attack_tick_r35(f: int) -> void:
	var px: float = R35Combat.crow_num("swoop_px_f", 5.2)
	r35_vel = dive_dir * minf(px, 1.2 + 0.5 * float(f))  # it leaves with a ramp, not a snap
	if r45_on and f % 8 == 3:  # Run 45 M: the wind it drags (the same bark-coloured streak as the take-off, every 8 ticks along the line)
		R29Fx.spawn(get_tree(), &"r29f_crow_dive", global_position + Vector2(0.0, -34.0), facing)
	var passed: bool = (r35_goal - global_position).dot(dive_dir) < 0.0
	var over: bool = (f >= 12 and passed) or _hit_world() or f + 1 >= 44
	if over:
		hitbox.deactivate()
		r35_pull = Vector2(dive_dir.x * 0.9, -0.35 if r45_on else -0.85).normalized()  # Run 45 M: the big raven pulls up lower (it stays on screen)
		set_state(&"recover")
		_on_attack_end(atk_id)


func _move_body_r35() -> void:
	match state:
		&"recover":
			r35_vel = r35_vel.lerp(r35_pull * R35Combat.crow_num("speed", 2.6) * 1.2, 0.1)  # the arc up and away
		&"stagger":
			r35_vel = r35_vel * 0.86 + Vector2(0.0, 0.1)
		&"tell", &"attack", &"move", &"idle":
			pass
	if state == &"idle" and r35_ph == 0:
		velocity = Vector2.ZERO
		return
	if r45_on and hero != null and state != &"attack":  # Run 45 M: the big raven stands 100 px over its position: a soft ceiling keeps it on screen (it turns down over hero.y - r45_ceiling_px)
		var ceil_y: float = hero.global_position.y - float(data.get("r45_ceiling_px", 120.0))
		if global_position.y < ceil_y:
			r35_vel.y = maxf(r35_vel.y, 0.0) + 0.3
	velocity = r35_vel * 60.0
	move_and_slide()
	if state != &"attack" and get_slide_collision_count() > 0:
		r35_vel = r35_vel.bounce(get_slide_collision(0).get_normal()) * 0.35  # a wall or the floor turns it back into the air
	if state != &"attack":
		_face_flight()
