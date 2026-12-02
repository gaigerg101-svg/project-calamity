class_name ThrallLancer
extends IchorEnemy
## Run 16 lane D: the Thrall Lancer (data/enemies/thrall_lancer.json), the small enemy that TEACHES DODGING, next to the Thrall that teaches parry.
## One verb: it stops about 100 px away, COILS with its whole body for 36 ticks (a half step back, a crouch, the cape flaring, the blade levelled
## at the hip: the sheet's `coil` row), then LUNGES about 100 px in 10 ticks. The tell is RED: it cannot be parried (HitInfo.parryable is false).
## The ways out: jump (the blade is low: y -34..-22 from the floor), or dash through or away; its aim locks aim_lock_f ticks before it goes, so a
## dash past it in that window leaves it lunging at nothing. Then it stands in the deep lunge for the whole recovery (54 ticks): hit it there.
## It never lunges off a ledge. No guard, no riposte, no second verb, no gold.

var lunges: int = 0  ## tests
var lunge_from_x: float = 0.0  ## tests: where the last lunge started
var _aim: int = 1


func _setup() -> void:
	motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var engage: float = float(data.get("engage_px", 100))
	if cooldown_f <= 0 and hero_dist() <= engage + 6.0 and absf(hero.global_position.y - global_position.y) < 48.0:
		begin_attack(&"lunge")
		return
	if hero_dist() > engage:
		walk_to_x(hero.global_position.x, engage)
		if not _floor_ahead(signf(velocity.x)):
			velocity.x = 0.0
	else:
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _on_tell_start(_id: StringName) -> void:
	_aim = facing


## The coil: a half step back while it sinks (the body draws back, like the blade), then it holds; it follows the hero with its eyes until the
## aim locks.
func _tell_tick(_id: StringName, f: int) -> void:
	var tell_f: int = maxi(int(atk.get("tell_f", 36)), min_tell())
	if f < tell_f - int(data.get("aim_lock_f", 12)):
		face_hero()
		_aim = facing
	else:
		facing = _aim
	var back: bool = f < int(data.get("back_step_f", 12)) and _floor_ahead(-float(facing))
	velocity.x = -float(facing) * float(data.get("back_step_px_s", 30)) if back else 0.0


func _on_attack_start(_id: StringName) -> void:
	lunges += 1
	lunge_from_x = global_position.x
	facing = _aim


func _attack_tick(_id: StringName, f: int) -> void:
	var go: bool = f < int(data.get("lunge_f", 10)) and _floor_ahead(float(facing))
	velocity.x = float(facing) * float(data.get("lunge_px_s", 600)) if go else 0.0


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


func _on_interrupted(_id: StringName) -> void:
	velocity.x = 0.0


## Is there floor one step ahead on that side? (It never walks, steps back or lunges off a ledge.)
func _floor_ahead(dir: float) -> bool:
	if not is_on_floor() or dir == 0.0:
		return true
	var from: Vector2 = global_position + Vector2(dir * 14.0, -4.0)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 14.0), Actor.L_WORLD | Actor.L_ONEWAY)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## The coil row over the whole tell (0 the blade up, 1-3 sinking, then 3 and 4 trading places: a 1 px tremble before it goes); the lunge clip's
## drawings 5-8 over the blow; the deep lunge held through the first lunge_hold_f ticks of the recovery, then back to guard.
func _frame_index() -> int:
	if clip == &"coil":
		var tell_f: int = maxi(int(atk.get("tell_f", 36)), min_tell())
		if state_f < 16:
			return mini(3, state_f / 4)
		return 3 if state_f < tell_f - 15 or (state_f / 3) % 2 == 0 else 4  # i23c: the coiled drawing held 15 ticks (tell_f - 12); now <= 12
	if clip == &"lunge":
		match state:
			&"attack":
				return 5 + mini(3, (state_f * 4) / maxi(int(atk.get("lunge_f", data.get("lunge_f", 10))), 1))
			&"recover":
				if state_f < int(data.get("lunge_hold_f", 34)):
					if (state_f / 6) % 2 == 1:
						return 7  # Run 21 B: the held lunge strains (8 / 7 every 6 ticks) instead of one drawing for 34+ ticks
					return 8
				return 6 if state_f < int(data.get("lunge_hold_f", 34)) + 8 else 0
			_:
				return 0
	return super._frame_index()
