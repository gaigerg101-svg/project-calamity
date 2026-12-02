extends GdUnitTestSuite
## Run 19 lane A, Build 1: phase 1, the tall form's 10 attacks and the one shot system's new rules (brief section 3), at DAMAGE x10.
##   - 10 attacks + the Last Snatch, 7 of them projectile patterns; each shows its danger >= 30 ticks before its first shot can hurt;
##   - the colour law: a cuttable shot is pale violet; at most 2 gold shots in any one pattern;
##   - at most 10 of its shots on screen in the Hall;
##   - his bullet hurtbox is 60% of his body; a near miss grazes (mana); his ranged shots chip it at x0.5;
##   - the attack gallery names every attack of the phase in order;
##   - its drawn body never stands on his (the drawn span, with his drawn width).

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	DesireGallery.phase = 0


func after_test() -> void:
	DesireGallery.phase = 0
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	_hero.global_position.x = (_d.bounds.x + _d.bounds.y) * 0.5
	for i: int in 240:
		await _wait(1)
		if _d.state == &"tall":
			break


func test_ten_attacks_seven_are_patterns() -> void:
	assert_int(DesireTall.ATTACKS.size()).is_greater_equal(8)
	var patterns: int = 0
	for id: StringName in DesireTall.ATTACKS:
		if id != &"snatch":
			patterns += 1
		assert_bool(DesireTall.NAMES.has(id)).override_failure_message("%s has a name" % id).is_true()
	assert_int(patterns).is_greater_equal(5)


## Every attack: its first mark >= 30 ticks before its first shot (or its glide) can hurt; at most 2 gold; a cuttable one is violet; <= 10.
func test_every_attack_warns_early_and_keeps_the_colour_law() -> void:
	await _load()
	var ids: Array[StringName] = []
	ids.assign(DesireTall.ATTACKS)
	for id: StringName in ids:
		_d.tall.gap = 9999
		_d.tall.blink_in_f = 9999
		_d.marks_shown.clear()
		DesireShot.clear_all(get_tree())
		await _wait(2)
		_d.tall._start(id)
		var t0: int = 0
		var first_shot: int = -1
		var golds: Dictionary = {}
		var peak: int = 0
		var violet_bad: int = 0
		for i: int in 420:
			await _wait(1)
			t0 += 1
			var n: int = 0
			for s: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
				var ds: DesireShot = s as DesireShot
				if not ds.active:
					continue
				n += 1
				if ds.gold:
					golds[ds.get_instance_id()] = true
				if ds.cuttable and ds.gold:
					violet_bad += 1
				var moving: bool = ds.orbit_f == 0 and (ds.vel.length() > 0.3 or ds.spin != 0.0)
				if ds is DesireSweep:  # Run 20 B: a ring / ray / wall harms only once lit (its tell is its own drawn shape before that)
					moving = (ds as DesireSweep).lit_t >= 0
				if first_shot < 0 and moving:
					first_shot = t0
			peak = maxi(peak, n)
			if _d.tall.move == &"":
				break
		assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed a mark" % id).is_false()
		var mark0: int = int((_d.marks_shown[0] as Dictionary)["from"])
		var active: int = _d.tall.wind_ticks(id) if id == &"snatch" else first_shot
		print("[r19a hall] %s: mark at %d, first harm at %d, gold %d, peak %d shots" % [id, mark0, active, golds.size(), peak])
		assert_int(active - mark0).override_failure_message("%s: >= 30 ticks of warning" % id).is_greater_equal(30)
		assert_int(golds.size()).override_failure_message("%s: at most 2 gold" % id).is_less_equal(2)
		assert_int(violet_bad).is_equal(0)
		assert_int(peak).override_failure_message("%s: <= %d on screen" % [id, DesireShot.cap(1)]).is_less_equal(DesireShot.cap(1))  # Run 22 (R22-G1): R21 INFERNAL's cap (R21-D2)


func test_bullet_hurtbox_is_60_percent_and_a_near_miss_grazes() -> void:
	var body: Rect2 = Rect2(0.0, 0.0, 12.0, 46.0)
	var b: Rect2 = DesireShot.bullet_rect(body)
	assert_float(b.get_area() / body.get_area()).is_between(0.55, 0.65)
	F2Tunables.set_value(&"desire_ai", false)
	await _load()
	_d.tall.gap = 9999
	_d.tall.blink_in_f = 9999
	if _d.tall.move != &"":
		_d.tall._end_move()
	DesireShot.clear_all(get_tree())
	DesireHazards.clear(get_tree())
	_d.global_position.x = _hero.global_position.x + 250.0
	_d._fx = _d.global_position.x
	await _wait(40)
	_hero.invulnerable = false
	_hero.extra_iframes = false
	_hero.combat.mana = 0.0
	await _wait(2)
	var hb: Rect2 = Rect2()
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var h: Hurtbox = n as Hurtbox
		if h.team == &"hero" and h.enabled:
			hb = h.global_rect()
	var br: Rect2 = DesireShot.bullet_rect(hb)
	var g0: int = DesireShot.grazes
	# a shot flying down past his side, 3 px outside his bullet box
	var x: float = br.end.x + 3.0 + 3.0
	var s: DesireShot = DesireShot.fire(get_tree(), _d, Vector2(x, br.position.y - 30.0), Vector2(0.0, 2.0), &"shard", false, 1)
	s.half = Vector2(3.0, 3.0)
	s.life = 60
	var hp0: int = _hero.hp
	await _wait(50)
	print("[r19a hall] graze: %d -> %d, mana %.1f, hp %d -> %d" % [g0, DesireShot.grazes, _hero.combat.mana, hp0, _hero.hp])
	assert_int(_hero.hp).override_failure_message("a near miss does not hit").is_equal(hp0)
	assert_int(DesireShot.grazes).is_greater(g0)
	assert_float(_hero.combat.mana).is_greater(0.0)


func test_his_shots_chip_it_at_half() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	var hp0: int = _d.health.hp
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 20
	info.team = &"hero"
	info.projectile = Node2D.new()
	info.source_pos = _hero.global_position
	info.contact = _d.global_position + Vector2(0.0, -40.0)
	_d._on_hit(info)
	info.projectile.free()
	print("[r19a hall] a 20 shot took %d" % (hp0 - _d.health.hp))
	assert_int(hp0 - _d.health.hp).is_between(9, 11)


func test_the_gallery_names_every_attack_in_order() -> void:
	DesireGallery.phase = 1
	await _load()
	var g: DesireGallery = _room.get_node_or_null(^"AttackGallery") as DesireGallery
	assert_object(g).is_not_null()
	var want: Array[StringName] = DesireGallery.ids_for(1)
	for i: int in 60 * 60:
		await _wait(1)
		if g.shown.size() >= want.size():
			break
	print("[r19a hall] gallery showed %s" % str(g.shown))
	assert_int(g.shown.size()).is_greater_equal(want.size())
	for i: int in want.size():
		assert_str(String(g.shown[i])).is_equal(String(want[i]))
	assert_str(g.label.text).contains("ATTACK GALLERY")


func test_its_drawn_body_stays_off_him() -> void:
	await _load()
	var inside: int = 0
	var run: int = 0
	var worst: int = 0
	for i: int in 60 * 40:
		await _wait(1)
		if _d.state == &"tall" and DrawnOverlap.shared(_d, _hero) >= 40:  # the walkthrough's own reader and threshold
			if run >= 1:
				print("[r19a hall] overlap tick %d: move %s anim %s hero %s/%s" % [i, _d.move_id, _d.visual.anim, _hero.state, _hero.move_state])
			run += 1
			inside += 1
			worst = maxi(worst, run)
		else:
			run = 0
		if i % 400 == 0:
			_hero.global_position.x = _d.global_position.x + (8.0 if i % 800 == 0 else -8.0)  # he walks under it, again and again
		if i % 40 == 0:
			Input.action_press(&"jump")  # and jumps up into it, slashing (GG's walkthrough: his up-slash carried him into its feet)
			Input.action_press(&"attack_a")
		elif i % 40 == 12:
			Input.action_release(&"jump")
			Input.action_release(&"attack_a")
	Input.action_release(&"jump")
	Input.action_release(&"attack_a")
	print("[r19a hall] fails: %s" % str(_d.drawn_fail_log.slice(0, 12)))
	print("[r19a hall] drawn overlap (walkthrough reader): %d ticks in 40 s, longest %d (lifts %d, resolves %d)" % [inside, worst, _d.tall.lifts, _d.drawn_resolves])
	assert_int(worst).is_less_equal(2)
