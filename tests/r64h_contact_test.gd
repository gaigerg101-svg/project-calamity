extends GdUnitTestSuite
## Run 64 lane H, P5 (GG 2 Dec 07:56 "all the bosses need contact damage like a terraria boss ... you still have invincibility frames"; 09:0x "a constant
## active hitbox make sure it works"): the Iron Procession's and the Headmaster's BODY through lane B's R64Contact (pinned by R64Contact.force; the row
## BOSSES > R64 CONTACT is read through R64Scope.contact() otherwise). A touch costs 1, then 60 ticks of grace: held inside the body he loses no more
## until the grace ends; the body touches during the boss's own hit-stop (it runs from _physics_process); OFF costs nothing; the Headmaster's blink-gone
## ticks are the one exemption; the Procession's body is its hull + its DRAWN legs (the belly between them is not body).
## Seen red: test_body_during_hitstop with the contact call inside _tick (Actor skips _tick while hit-stopped); test_a_touch_then_the_grace before the
## hull was grown 3 px is not the case it reads (a leg: not solid).

const P_SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
const H_SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var _p: R57Arena = null
var _h: R59Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	R59Scope.register_f2()
	R63Scope.register_f2()
	R64Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R55Scope.force = -1
	R57Scope.force_arena = 1
	WastelandRoom.entry = Vector2.INF
	R64Contact.force = 1


func after_test() -> void:
	if is_instance_valid(_p):
		_p.free()
	_p = null
	if is_instance_valid(_h):
		_h.free()
	_h = null
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R57Scope.force_arena = -1
	WastelandRoom.entry = Vector2.INF
	R64Contact.force = -1
	F2Tunables.end_test()


func _procession() -> R57Boss:
	R57Arena.skip_entrance = true
	R57Arena.hero_spawn = Vector2(600.0, 296.0)
	R57Arena.no_auto_reload = true
	_p = (load(P_SCENE) as PackedScene).instantiate() as R57Arena
	get_tree().root.add_child(_p)
	var b: R57Boss = _p.boss as R57Boss
	if not b.started:
		b.begin_fight()
	b.gap_f = 1000000  # the brain held: idle, no move
	return b


func _headmaster() -> R59Boss:
	R59Arena.skip_entrance = true
	R59Arena.hero_spawn = Vector2(1500.0, 296.0)
	R59Arena.no_auto_reload = true
	_h = (load(H_SCENE) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_h)
	var b: R59Boss = _h.boss
	if not b.started:
		b.begin_fight()
	b.gap_f = 1000000
	return b


## A spot inside the body as drawn: the widest part that reaches the floor, its middle, his feet on the floor.
func _inside(b: Node2D) -> Vector2:
	var best: Rect2 = Rect2()
	for v: Variant in (b.call(&"r64_body_parts") as Array):
		var r: Rect2 = v as Rect2
		if r.end.y > b.global_position.y - 30.0 and r.size.x > best.size.x:
			best = r
	assert_float(best.size.x).override_failure_message("no body part reaches the floor").is_greater(0.0)
	return Vector2(best.get_center().x, b.global_position.y)


func _put(hero: Hero, at: Vector2) -> void:
	hero.global_position = at
	hero.velocity = Vector2.ZERO


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_a_touch_then_the_grace() -> void:
	var b: R57Boss = _procession()
	var hero: Hero = _p.hero
	await _frames(3)
	hero.max_hp = 7
	hero.hp = 7
	var at: Vector2 = _inside(b)
	_put(hero, at)
	await _frames(2)
	assert_int(b.r64_contact.touches).is_equal(1)
	assert_int(hero.hp).is_equal(6)
	assert_bool(hero.invulnerable).is_true()
	var grace: int = int(R64Contact.cfg(&"iron_procession").get("iframes_f", 60))  # the shipped number (the brief's fallback: 90)
	assert_int(grace).is_greater_equal(60)
	for i: int in grace - 4:  # held inside the body through the grace: never a second cost
		_put(hero, _inside(b))
		await get_tree().physics_frame
	assert_int(b.r64_contact.touches).override_failure_message("a chain hit inside the grace").is_equal(1)
	assert_int(hero.hp).is_equal(6)
	for i: int in 28:  # the grace over (his ticks; his own hurt hit-stop holds his clock a few frames): the next tick inside costs one more
		_put(hero, _inside(b))
		await get_tree().physics_frame
	assert_int(b.r64_contact.touches).is_equal(2)
	assert_int(hero.hp).is_equal(5)


func test_body_during_hitstop() -> void:
	var b: R57Boss = _procession()
	var hero: Hero = _p.hero
	await _frames(3)
	hero.hp = 7
	b.add_hitstop(30)  # his blow froze it: Actor skips _tick, the body must still hurt
	_put(hero, _inside(b))
	await _frames(2)
	assert_int(b.hitstop_f).is_greater(0)
	assert_int(b.r64_contact.touches).is_equal(1)


func test_off_costs_nothing() -> void:
	R64Contact.force = 0
	var b: R57Boss = _procession()
	var hero: Hero = _p.hero
	await _frames(3)
	hero.hp = 7
	R64Contact.force = 1
	var at: Vector2 = _inside(b)
	R64Contact.force = 0
	for i: int in 30:
		_put(hero, at)
		await get_tree().physics_frame
	assert_int(b.r64_contact.touches).is_equal(0)
	assert_int(hero.hp).is_equal(7)


func test_the_legs_are_drawn_and_the_belly_is_not_body() -> void:
	var b: R57Boss = _procession()
	await _frames(3)
	var back: Node = b.art.get_node("Back")
	var drawn: Rect2 = DrawnOverlap.drawn_rect(back)
	var legs: Array[Rect2] = []
	for v: Variant in (b.r64_body_parts() as Array):
		var r: Rect2 = v as Rect2
		if r.end.y > b.global_position.y - 30.0:
			legs.append(r)
	assert_int(legs.size()).is_greater_equal(2)
	for r: Rect2 in legs:
		assert_bool(drawn.grow(1.0).encloses(r)).override_failure_message("a leg part %s outside the drawing %s" % [str(r), str(drawn)]).is_true()
	var belly: Rect2 = Rect2(b.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))  # standing under the middle of the belly
	for r: Rect2 in legs:
		assert_bool(r.grow(-2.0).intersects(belly)).override_failure_message("the belly is read as body: %s" % str(r)).is_false()


func test_headmaster_touch_and_the_blink_gone_ticks() -> void:
	var b: R59Boss = _headmaster()
	var hero: Hero = _h.hero
	_put(hero, b.global_position + Vector2(-200.0, 0.0))  # out of his body first (the spawn can stand in it)
	await _frames(80)
	var n0: int = b.r64_contact.touches
	hero.hp = 7
	_put(hero, _inside(b))
	await _frames(2)
	assert_int(b.r64_contact.touches).is_equal(n0 + 1)
	assert_int(hero.hp).is_equal(6)
	_put(hero, b.global_position + Vector2(-200.0, 0.0))
	await _frames(80)
	var at: Vector2 = _inside(b)
	b._gone = true  # the blink's gone ticks: nothing of him is drawn (the one exemption)
	for i: int in 10:
		_put(hero, at)
		await get_tree().physics_frame
	assert_int(b.r64_contact.touches).is_equal(n0 + 1)
	b._gone = false
	await get_tree().physics_frame
	_put(hero, _inside(b))
	await _frames(2)
	assert_int(b.r64_contact.touches).is_equal(n0 + 2)


func test_headmaster_body_is_inside_his_drawing() -> void:
	var b: R59Boss = _headmaster()
	await _frames(3)
	var drawn: Rect2 = DrawnOverlap.drawn_rect(b.art)
	var box: Rect2 = b.art.body_rect()
	var parts: Array = b.r64_body_parts() as Array
	assert_int(parts.size()).is_greater(0)
	for v: Variant in parts:
		var r: Rect2 = v as Rect2
		assert_bool(drawn.grow(1.0).encloses(r) and box.grow(1.0).encloses(r)).override_failure_message("%s outside the drawing %s / box %s" % [str(r), str(drawn), str(box)]).is_true()
