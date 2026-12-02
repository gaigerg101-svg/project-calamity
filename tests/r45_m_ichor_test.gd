extends GdUnitTestSuite
## Run 45 lane M (item 6; GG 22 Nov: "the ichor icon needs to look better and some enemies need to drop it and have an animation when you pick it up"):
##   * NO kind drops more Ichor than Run 44 and the Forest / Snow / all-kind sums do not rise (data/ichor_baseline_r44.json): the new icon, the burst and the named drops change the LOOK, not the amount;
##   * F2 WORLD > R45 ICHOR OFF: a dying enemy drops its small shards (EnemyIchor), the HUD icon is the old one (IchorIcon.draw_hud returns false);
##   * ON: a named enemy (data ichor_burst) bursts into an IchorPickup spray that pays EXACTLY its ichor_drop on the counter, the shard / HUD drawings are the new 7 x 9 / 9 x 11 crystal.

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	IchorIcon.register_f2()
	Loadout.xp_in_headless = true
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	IchorPickup.reset_for_test()
	EnemyIchor.paid_total = 0


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.xp_in_headless = false
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	IchorPickup.reset_for_test()
	F2Tunables.end_test()


func _tick(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _kinds() -> Dictionary:
	var out: Dictionary = {}
	var dirs: Array[String] = ["res://game/enemies/forest/", "res://data/enemies/"]
	for d: String in dirs:
		for f: String in DirAccess.get_files_at(d):
			if not f.ends_with(".json"):
				continue
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(d + f))
			if v is Dictionary and (v as Dictionary).has("id") and (v as Dictionary).has("ichor_drop"):
				out[String((v as Dictionary)["id"])] = v
	return out


func test_no_kind_drops_more_than_run_44_and_the_area_sums_do_not_rise() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ichor_baseline_r44.json")) as Dictionary
	var base: Dictionary = meta["kinds"] as Dictionary
	var kinds: Dictionary = _kinds()
	var sum_all: int = 0
	var sum_forest: int = 0
	var sum_snow: int = 0
	for id: String in kinds.keys():
		var now: int = int((kinds[id] as Dictionary)["ichor_drop"])
		assert_bool(base.has(id)).override_failure_message("%s has no Run 44 baseline in data/ichor_baseline_r44.json" % id).is_true()
		assert_int(now).override_failure_message("%s drops %d, Run 44 dropped %d" % [id, now, int(base.get(id, 0))]).is_less_equal(int(base.get(id, 0)))
		sum_all += now
		if id.begins_with("forest_"):
			sum_forest += now
		if id.begins_with("snow_"):
			sum_snow += now
	assert_int(sum_forest).is_less_equal(int(meta["forest"]))
	assert_int(sum_snow).is_less_equal(int(meta["snow"]))
	assert_int(sum_all).is_less_equal(int(meta["sum_all"]))


func test_the_icon_is_the_picked_design_9_by_11_and_7_by_9_and_off_draws_nothing() -> void:
	assert_int(IchorIcon.ICON_ROWS.size()).is_equal(IchorIcon.SIZE.y)
	for r: String in IchorIcon.ICON_ROWS:
		assert_int(r.length()).is_equal(IchorIcon.SIZE.x)
	assert_int(IchorIcon.SHARD_ROWS.size()).is_equal(IchorIcon.SHARD_SIZE.y)
	for r: String in IchorIcon.SHARD_ROWS:
		assert_int(r.length()).is_equal(IchorIcon.SHARD_SIZE.x)
	for r: String in IchorIcon.ICON_ROWS + IchorIcon.SHARD_ROWS:
		for i: int in r.length():
			var ch: String = r.substr(i, 1)
			assert_bool(ch == "." or IchorIcon.COLS.has(ch)).override_failure_message("unknown icon char %s" % ch).is_true()
	var probe: Control = Control.new()
	_made.append(probe)
	F2Tunables.set_value(IchorIcon.ROW, false)  # Run 45: ON by default now; this pins the OFF side
	assert_bool(IchorIcon.draw_hud(probe, Vector2.ZERO, 0)).override_failure_message("OFF: the HUD draws its old icon").is_false()
	F2Tunables.set_value(IchorIcon.ROW, true)
	assert_bool(IchorIcon.on()).is_true()


func _place(path: String, dx: float) -> IchorEnemy:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _pickup_nodes() -> int:
	var c: int = 0
	for n: Node in IchorDrop.layer(get_tree()).get_children():
		if n is IchorPickup:
			c += 1
	return c


func test_off_a_dying_enemy_drops_the_small_shards() -> void:
	F2Tunables.set_value(IchorIcon.ROW, false)  # Run 45: ON by default now; this pins the OFF side
	var e: IchorEnemy = _place("res://game/enemies/forest/mawroot.tscn", 120.0)
	await _tick(3)
	Loadout.ichor = 5
	var drop: int = int(e.ichor_drop)
	e.die()
	await _tick(2)
	assert_int(_pickup_nodes()).override_failure_message("OFF: no burst").is_equal(0)
	await _tick(90)
	assert_int(Inventory.ichor()).override_failure_message("Run 44 pays its drop").is_equal(5 + drop)


func test_on_a_named_enemy_bursts_into_crystals_and_pays_exactly_its_drop() -> void:
	F2Tunables.set_value(IchorIcon.ROW, true)
	var e: IchorEnemy = _place("res://game/enemies/forest/mawroot.tscn", 120.0)
	await _tick(3)
	Loadout.ichor = 5
	var drop: int = int(e.ichor_drop)
	e.die()
	await _tick(2)
	assert_int(_pickup_nodes()).override_failure_message("ON: a named enemy bursts into IchorPickup crystals").is_greater(0)
	await _tick(120)
	assert_int(Inventory.ichor()).override_failure_message("the burst pays exactly the enemy's ichor_drop").is_equal(5 + drop)
	assert_int(IchorPickup.paid_total).is_equal(drop)
