class_name HangingHusk
extends IchorEnemy
## Run 28 lane F, the Forest's enemy #4 (game/enemies/forest/forest_hanging_husk.json; forest_enemies.md rank 4). A sac on a root over the
## path: its position is the sac's bottom, hanging (no gravity). The hero within trigger_px under it: it sways and swells (tell, 36 ticks,
## the crimson drip from drip_from_f), the root snaps, it FALLS; the landing tick hits land_rect for 2 damage; then it lies burst for the
## recovery (60 ticks, x2 damage); then it is pulp that crawls slowly toward him (harmless) until killed.
## Clips (assets/enemies/forest/hanging_husk/): idle (hanging), tell, fall, burst, crawl, hurt, death.

var hanging: bool = true
var drops: int = 0  ## tests
var landings: int = 0  ## tests


func _setup() -> void:
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	if hanging:
		velocity = Vector2.ZERO
		if cooldown_f <= 0 and absf(hero.global_position.x - global_position.x) <= float(data.get("trigger_px", 30)) and hero.global_position.y > global_position.y:
			begin_attack(&"drop")
			return
		if state != &"idle":
			set_state(&"idle")
		return
	face_hero()  # pulp: it crawls a little toward him
	if hero_dist() > 12.0:
		walk_to_x(hero.global_position.x, 12.0)
	else:
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _on_tell_start(_id: StringName) -> void:
	if tell_mark != null:
		tell_mark.visible = false


func _tell_tick(_id: StringName, f: int) -> void:
	if tell_mark != null:
		tell_mark.visible = f >= int(data.get("drip_from_f", 24))


func _on_attack_start(_id: StringName) -> void:
	drops += 1
	hanging = false


func _attack_tick(_id: StringName, _f: int) -> void:
	if is_on_floor():
		landings += 1
		R29Fx.spawn(get_tree(), &"r29f_husk_burst", global_position, facing)  # Run 29 F: the burst on landing (nature/acid-splash, crimson)
		var r: Array = atk.get("land_rect", [-13, -16, 26, 16])
		hitbox.activate(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), facing)
		_scan_hitbox()  # the landing tick: it hits what it lands on
		hitbox.deactivate()
		set_state(&"recover")
		_on_attack_end(atk_id)


func _move_body() -> void:
	if hanging:
		velocity = Vector2.ZERO
		return
	super._move_body()


func _modify_damage(info: HitInfo) -> int:
	if state == &"recover":
		return roundi(float(info.damage) * float(data.get("burst_dmg_mult", 2.0)))
	return info.damage


func tell_kind_now() -> StringName:
	if state == &"tell" and state_f < int(data.get("drip_from_f", 24)):
		return &""
	return super.tell_kind_now()


func _animate() -> void:
	if not hanging and state in [&"idle", &"move"]:
		_show(&"crawl")
		return
	super._animate()
