class_name IchorThrall
extends IchorEnemy
## Run 15 lane D: the Ichor Thrall (data/enemies/ichor_thrall.json), the small enemy that TEACHES PARRY. One verb: it shuffles in and swings
## its censer. The wind-up is its body: the swing clip's frames 0-5 draw the arm back over the whole 26-tick tell, the censer glints
## GOLD (parryable); frames 6-7 are the blow, 8 the follow-through. No guard, no riposte, no second verb.
## The answer: PARRY (F). A parry drops it to its knees for parry_stagger_f ticks and every blow does x3 while it kneels.

var _parried_open: bool = false
var swings: int = 0  ## tests


## Build 3 critic: the family aura (a lime 1 px rim with green motes) read as debug on it. Its rim and motes are the palette's wine (#7a3f48,
## data "aura"); the motes take the same colour, not the computed lighter one.
func _setup() -> void:
	motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var engage: float = float(data.get("engage_px", 40))
	if cooldown_f <= 0 and hero_dist() <= engage + 6.0 and absf(hero.global_position.y - global_position.y) < 40.0:
		begin_attack(&"swing")
		return
	if hero_dist() > engage:
		walk_to_x(hero.global_position.x, engage)
	else:
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _on_tell_start(_id: StringName) -> void:
	velocity.x = 0.0


func _tell_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0  # it plants its feet: the arm does the telling
	face_hero()


func _on_attack_start(_id: StringName) -> void:
	swings += 1


func _attack_tick(_id: StringName, f: int) -> void:
	velocity.x = float(facing) * 60.0 if f < 3 else 0.0  # a half step into the swing


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


func _modify_damage(info: HitInfo) -> int:
	if state == &"stagger" and _parried_open:
		return roundi(float(info.damage) * float(data.get("parried_dmg_mult", 3.0)))
	return info.damage


func _on_parried() -> void:
	_parried_open = true
	stagger(int(data.get("parry_stagger_f", 100)))


func _end_stagger() -> void:
	_parried_open = false
	super._end_stagger()


## The swing clip spread over the tell and the blow: 0-5 the arm drawn back (the whole tell), 6-7 the blow, 8 the follow-through.
func _frame_index() -> int:
	if clip == &"swing":
		var tell_f: int = maxi(int(atk.get("tell_f", 26)), IchorEnemy.MIN_TELL_F)
		match state:
			&"tell":
				return mini(5, (state_f * 6) / tell_f)
			&"attack":
				return 6 + mini(1, (state_f * 2) / maxi(int(atk.get("active_f", 8)), 1))
			_:
				return 8
	return super._frame_index()
