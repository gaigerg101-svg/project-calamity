class_name BloatHound
extends IchorEnemy
## ENEMIES.md row 2, the Bloat Hound (animal, a dog swollen with Ichor). One verb: it locks on and CHARGES, then BURSTS.
##   * sniff: it pads back and forth until the hero is within sight_px on its floor;
##   * lock-on: a RED tell for 30 ticks (it barks, its sac swells), then it charges along the floor at charge_px_s toward where the
##     hero stood, and on past him by overshoot_px;
##   * the last gold_last_f ticks before it reaches him its head shines GOLD: a parry in that window sends it flying back the way it
##     came, and it bursts there (it hurts other enemies, not him);
##   * if it touches him it bursts on him; if he dodged (dash through, jump over) it bursts behind him, out of reach;
##   * killed in melee range it also bursts on him: kill it from range, or dodge and let it pop.

var _target_x: float = 0.0
var _dir: int = 1
var _flying: bool = false  ## parried: flying back, then it bursts
var _fly_f: int = 0
var _patrol_home: float = 0.0
var _patrol_dir: int = 1
var bursts_on_hero: int = 0  ## tests
var blasts: int = 0
var _hit_hero: bool = false


func _setup() -> void:
	_patrol_home = global_position.x
	light_radius_px = 16


func _think() -> void:
	if hero == null:
		return
	var dx: float = hero_dx()
	var same_floor: bool = absf(hero.global_position.y - global_position.y) < 40.0
	if cooldown_f <= 0 and absf(dx) < float(data.get("sight_px", 190)) and same_floor and is_on_floor():
		face_hero()
		begin_attack(&"charge")
		return
	# sniffing patrol, 48 px each way
	if global_position.x > _patrol_home + 48.0:
		_patrol_dir = -1
	elif global_position.x < _patrol_home - 48.0:
		_patrol_dir = 1
	facing = _patrol_dir
	velocity.x = float(_patrol_dir) * speed()
	if state != &"move":
		set_state(&"move")


func _tell_tick(_id: StringName, _f: int) -> void:
	face_hero()  # it tracks him while it locks on


func _on_attack_start(_id: StringName) -> void:
	_dir = facing
	_target_x = (hero.global_position.x if hero != null else global_position.x + 100.0 * float(facing)) + float(_dir) * float(data.get("overshoot_px", 60))


func _attack_tick(_id: StringName, f: int) -> void:
	if _flying:
		_fly_f += 1
		velocity.x = -float(_dir) * float(data.get("parry_fly_px_s", 260))
		if _fly_f >= int(data.get("parry_fuse_f", 24)) or is_on_wall():
			die()
		return
	var sp: float = float(data.get("charge_px_s", 210)) * (0.5 if slow_f > 0 else 1.0)
	velocity.x = float(_dir) * sp
	# the gold window: the last gold_last_f ticks before it reaches him
	if hero != null and not tell_mark.is_up():
		var gap: float = (hero.global_position.x - global_position.x) * float(_dir) - 14.0
		if gap > 0.0 and gap <= sp / 60.0 * float(data.get("gold_last_f", 12)):
			var ta: Array = atk.get("tell_at", [14, -20])
			tell_mark.show_tell(&"gold", Vector2(float(ta[0]), float(ta[1])), int(data.get("gold_last_f", 12)))
	if (global_position.x - _target_x) * float(_dir) >= 0.0 or is_on_wall() or f >= int(atk.get("active_f", 120)) - 2:
		die()  # ran past him (he dodged) or hit a wall: it bursts here


## The charge's blow is a GOLD lunge (parryable); landing it pops the hound on him.
func _scan_hitbox() -> void:
	if not hitbox.active or _flying:
		return
	for hb: Hurtbox in hitbox.scan():
		hitbox.mark_hit(hb)
		var landed: bool = strike(hb, int(data.get("blast_dmg", 2)), &"gold", hitbox.contact_point(hb))
		if _flying:
			return  # parried inside receive(): on_parried turned it around
		if landed:
			_hit_hero = true  # the lunge was the blast: it does not hit him twice
			bursts_on_hero += 1
			die()
			return


func _on_parried() -> void:
	_flying = true
	_fly_f = 0
	tell_mark.hide_tell()
	hitbox.deactivate()
	velocity.y = -160.0
	if state != &"attack":
		set_state(&"attack")


## The parry interrupts: keep the attack state so the flight runs in _attack_tick (the base interrupt clears atk).
func on_parried(by: Node) -> void:
	parried_count += 1
	tell_mark.hide_tell()
	hitbox.deactivate()
	_on_parried()


## The burst: everything within blast_px takes it (the hero 2, other enemies 6), whether it was killed, touched him or ran past.
func _on_died() -> void:
	blasts += 1
	visual.visible = false  # it pops: no body left standing
	var r: float = float(data.get("blast_px", 44))
	var c: Vector2 = global_position + Vector2(0.0, -12.0)
	IchorBurst.spawn(get_tree(), c.round(), Color("ff3b2f"), 2.4)  # the blast you dodge: red (pick 47 in the dodge ramp)
	Events.camera_shake.emit(2, 8)
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or hb == hurtbox or not hb.enabled or not hb.is_inside_tree():
			continue
		var gr: Rect2 = hb.global_rect()
		var nearest: Vector2 = Vector2(clampf(c.x, gr.position.x, gr.end.x), clampf(c.y, gr.position.y, gr.end.y))
		if nearest.distance_to(c) > r:
			continue
		if hb.team == &"hero":
			if _flying or _hit_hero:
				continue  # a parried hound never hurts him; a lunge that landed already was the blast
			atk = {"knock": [220, -160]}
			if strike(hb, int(data.get("blast_dmg", 2)), &"red", nearest.round()):
				bursts_on_hero += 1
		else:
			var info: HitInfo = HitInfo.new()
			info.attacker = self
			info.team = &"hero"
			info.kind = &"blast"
			info.damage = int(data.get("blast_enemy_dmg", 6))
			info.source_pos = c
			info.contact = nearest.round()
			info.knockback = Vector2(signf(nearest.x - c.x) * 200.0, -120.0)
			hb.receive(info)


## Its blast is its death burst (no second, gold one on top).
func _death_burst(_at: Vector2) -> void:
	pass


func _animate() -> void:
	if state == &"attack":
		_show(&"run")
		return
	super._animate()
