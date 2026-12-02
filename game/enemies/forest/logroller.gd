class_name Logroller
extends IchorEnemy
## Run 28 lane F, the Forest's enemy #2 (game/enemies/forest/forest_logroller.json; forest_enemies.md rank 2): the JUMP / DASH teacher.
## With his log: walks in, and from min_throw_px..engage_px HEAVES (38-tick red tell) and the log rolls along the floor (RollingLog).
## Without it: every blow does x2 (empty_dmg_mult) while he walks back to it and picks it up; close in, he swats (30-tick red tell).
## A finisher-class blow during the heave drops the log on him: a drop_stagger_f stagger and the log rests at his feet.
## Clips (assets/enemies/forest/logroller/): idle_log, walk_log, heave, throw (the log in his hands), idle, walk, swat (empty), hurt, death.

var has_log: bool = true
var log_ref: RollingLog = null
var throws: int = 0  ## tests
var drops: int = 0  ## tests


func _setup() -> void:
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	if log_ref != null and not is_instance_valid(log_ref):
		log_ref = null
		has_log = true  # the log was freed (the room changed): he has another
	face_hero()
	var d: float = hero_dist()
	var level: bool = absf(hero.global_position.y - global_position.y) < 60.0
	if has_log:
		if cooldown_f <= 0 and level and d >= float(data.get("min_throw_px", 48)) and d <= float(data.get("engage_px", 220)):
			begin_attack(&"heave")
			return
		if cooldown_f <= 0 and level and d < float(data.get("swat_px", 46)):
			begin_attack(&"swat")
			return
		if d > float(data.get("engage_px", 220)) - 20.0:
			walk_to_x(hero.global_position.x, float(data.get("engage_px", 220)) - 40.0)
		else:
			velocity.x = 0.0
	else:
		if cooldown_f <= 0 and level and d < float(data.get("swat_px", 46)):
			begin_attack(&"swat")
			return
		if log_ref != null and log_ref.resting:
			if absf(log_ref.global_position.x - global_position.x) <= 8.0:
				_pick_up()
				velocity.x = 0.0
			else:
				var fx: int = facing
				walk_to_x(log_ref.global_position.x, 2.0)
				facing = fx if absf(velocity.x) < 1.0 else (1 if velocity.x > 0.0 else -1)
		else:
			velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _pick_up() -> void:
	if is_instance_valid(log_ref):
		log_ref.queue_free()
	log_ref = null
	has_log = true
	cooldown_f = maxi(cooldown_f, 40)


func _on_tell_start(_id: StringName) -> void:
	velocity.x = 0.0


func _tell_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0


func _on_attack_start(id: StringName) -> void:
	if id == &"heave" and has_log:
		throws += 1
		has_log = false
		log_ref = RollingLog.spawn(get_tree(), self, global_position + Vector2(float(facing) * 26.0, 0.0), facing)


func _attack_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0


## Empty-handed he takes x2; a heavy blow during the heave drops the log on him.
func _modify_damage(info: HitInfo) -> int:
	var heavy: bool = info.tier == Impact.FINISHER or info.tier == Impact.SPECIAL or (info.data != null and info.data.id == &"unarmed_kick")
	if state == &"tell" and atk_id == &"heave" and has_log and heavy:
		drops += 1
		has_log = false
		log_ref = RollingLog.spawn(get_tree(), self, global_position + Vector2(float(facing) * 14.0, 0.0), facing, true)
		interrupt()
		stagger(int(data.get("drop_stagger_f", 70)))
	if not has_log:
		return roundi(float(info.damage) * float(data.get("empty_dmg_mult", 2.0)))
	return info.damage


func _animate() -> void:
	if has_log and state in [&"idle", &"move", &"spawn"] and flinch_f <= 0:
		_show(&"walk_log" if absf(velocity.x) > 1.0 else &"idle_log")
		return
	super._animate()
