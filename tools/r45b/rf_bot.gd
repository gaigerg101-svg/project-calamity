extends "res://tools/r37/e_bot.gd"
## Run 45 lane B: the Run 37 human bot (reused BY PATH, never copied: its reaction time, its misreads, its hesitations) taught the two new moves of the new body, reading only what a player sees:
##   * ice_lances: the roar rises, then the crimson paths show; after the lock the bot steps 60 px along the floor away from where it stood at the lock (a person leaves the line), a dash if it
##     is still on the line late;
##   * ground_wave: the crest runs along the floor at 4.4 px a tick; the bot jumps it when the leading edge is 75 px off.
## Camping is not played (the bot never leaves the floor): the camp rule has its own test.

var _lock_x: float = -1.0


func _on_move(id: StringName) -> void:
	super._on_move(id)
	_lock_x = -1.0


func _answer(id: StringName, t: int) -> bool:
	var base: StringName = Rimefang.base_of(id)
	var hx: float = hero.global_position.x
	if base == &"claw_rake":
		return _rake(id, t)
	if base == &"ice_lances":
		var j: Dictionary = Rimefang.move(id)
		var lock_at: int = int(j.get("tell_f", 38)) - int(j.get("lock_f", 24)) + 4
		if t < lock_at:
			return false
		if _lock_x < 0.0:
			_lock_x = hx
		var off: float = hx - _lock_x
		if absf(off) < 60.0:
			var away: float = 1.0 if _lock_x >= boss.global_position.x else -1.0
			_walk_to(_lock_x + away * 64.0)
			if t > lock_at + 40 and _dash_cd == 0 and absf(off) < 30.0:
				_press(&"dash", 2)
				_dash_cd = 40
		return true
	return super._answer(id, t)


## The claw rake on the NEW reach (Run 37's bot knew the old 58 px): out of the first swipe's reach, back in for the gold one, the parry just before it lands.
func _rake(id: StringName, t: int) -> bool:
	var j: Dictionary = Rimefang.move(id)
	var s1: int = int(j["swipe1_f"])
	var s2: int = int(j["swipe2_f"])
	var reach: float = float(j.get("reach", 58)) + float(j.get("lunge", 0)) + 22.0
	var hx: float = hero.global_position.x
	var dist: float = absf(hx - boss.global_position.x)
	var away: float = 1.0 if hx >= boss.global_position.x else -1.0
	if t < s1 + 6:
		if dist < reach + 10.0:
			_walk_to(hx + away * 60.0)
		return true
	if t < s2 - 8:
		if dist > reach * 0.62:
			_walk_to(boss.global_position.x + away * reach * 0.55)
		return true
	if t >= s2 - 8 and t <= s2 - 4 and _parry_cd == 0 and dist < reach:
		_hold[&"attack_a"] = 0
		Input.action_release(&"attack_a")
		_press(&"parry", 3)
		_parry_cd = 40
		parries_tried += 1
	return true


## The crest first (jump it), a lance on its way second (step off its line: a person reads the crimson path), then the floor hazards of Run 37.
func _dodge_hazards() -> void:
	var hx: float = hero.global_position.x
	for n: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
		if n is RimefangHazards.Lance:
			var lc: RimefangHazards.Lance = n as RimefangHazards.Lance
			if absf(lc.vel.y) > 0.05 and lc.age > 6:
				var tt: float = (hero.global_position.y - 20.0 - lc._pos.y) / lc.vel.y
				if tt > 0.0 and tt < 70.0:
					var xa: float = lc._pos.x + lc.vel.x * tt
					if absf(xa - hx) < 46.0:
						_press(&"move_right" if hx >= xa else &"move_left", 6)
						return
		if n is RimefangHazards.Wave:
			var w: RimefangHazards.Wave = n as RimefangHazards.Wave
			var ahead: float = (hx - w.x) * w.dir  # > 0: he is in the way of its travel
			if ahead > -8.0 and ahead < 75.0 and hero.is_on_floor() and _jump_cd == 0:
				_press(&"jump", 16)
				_jump_cd = 30
				return
	super._dodge_hazards()


## Run 45 B: when the boss's body is solid to him (BossBodyBlock) a person fights from the drawn edge, not from 38 px inside her: `edge_stand` = the px from her middle to stand at (0 = the Run 37 bot as it was).
var edge_stand: float = 0.0


func _fight() -> void:
	if edge_stand <= 0.0:
		super._fight()
		return
	var target: Vector2 = boss.global_position + Vector2(0.0, -30.0)
	hero.input.mouse_override = target
	if boss.state == &"intro" or boss.state == &"ignite":
		return
	var dist: float = absf(hero.global_position.x - boss.global_position.x)
	if boss.state == &"attack":
		if dist < 150.0 + edge_stand and not boss.pose.begins_with("cling"):
			_walk_to(hero.global_position.x + (80.0 if hero.global_position.x >= boss.global_position.x else -80.0))
		return
	var stand: float = boss.global_position.x - edge_stand * signf(boss.global_position.x - hero.global_position.x + 0.01)
	if boss.pose.begins_with("cling"):
		stand = boss.global_position.x + float(-boss.wall_side) * 40.0
	_walk_to(stand)
	if dist < edge_stand + 34.0 and absf(hero.global_position.y - boss.global_position.y) < 120.0:
		if boss.global_position.y < hero.global_position.y - 50.0 and _jump_cd == 0 and hero.is_on_floor():
			_press(&"jump", 16)
			_jump_cd = 34
		_press(&"attack_a", 2)
