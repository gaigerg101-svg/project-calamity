extends GdUnitTestSuite
## Run 54 lane E, part 2 (docs/goal54/ENEMY_ATTACKS.md "Part 2"; tools/r54e/cub54.py, ram54.py): the Ichor Cub's pounce and the Votive Ram's gallop redone on
## Run 52's rigs as NEW sheets (assets/enemies_r52/snow/<name>/<name>_r54.png + .json), loaded only with F2 WORLD > R54 ENEMY ATTACKS ON (EnemyArt key |r54).
##   * the contract: the redone clips fill the shipped ticks exactly (pounce tell 30 / strike 34; the gallop's 12-tick stride), no hold over 12 ticks, more drawings than Run 52;
##   * ON in the Snow the enemy plays the *_r54 twin in its tell / attack; the finale never; OFF = Run 53: no *_r54 clip in the art at all (the art's key has no |r54).

const FLOOR_Y: float = MoveKit.FLOOR_Y
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	R54Scope.force = -1
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R54Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _sum(a: Array) -> int:
	var s: int = 0
	for h: Variant in a:
		s += int(h)
	return s


func _max(a: Array) -> int:
	var m: int = 0
	for h: Variant in a:
		m = maxi(m, int(h))
	return m


func test_on_the_redone_clips_fill_the_shipped_ticks_with_more_drawings() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	var cub: EnemyArt = EnemyArt.get_for(&"snow_cub", Color("8a5a2a"))
	for c: Array in [[&"pounce_tell_r54", 30, 7, &"pounce_tell"], [&"pounce_strike_r54", 34, 9, &"pounce_strike"]]:
		assert_bool(cub.has_clip(c[0] as StringName)).override_failure_message("ON: the cub's art has %s" % c[0]).is_true()
		var cd: Dictionary = cub.clips[c[0]] as Dictionary
		assert_int(_sum(cd["holds"] as Array)).override_failure_message("%s fills the shipped %d ticks" % [c[0], c[1]]).is_equal(int(c[1]))
		assert_int(_max(cd["holds"] as Array)).override_failure_message("%s: no drawing held over 12" % c[0]).is_less_equal(12)
		assert_int(cub.frame_count(c[0] as StringName)).is_equal(int(c[2]))
		assert_int(cub.frame_count(c[0] as StringName)).override_failure_message("more drawings than Run 52's %s" % c[3]).is_greater(cub.frame_count(c[3] as StringName))
	var ram: EnemyArt = EnemyArt.get_for(&"snow_ram", Color("8a5a2a"))
	assert_bool(ram.has_clip(&"charge_strike_r54")).is_true()
	var rd: Dictionary = ram.clips[&"charge_strike_r54"] as Dictionary
	assert_int(_sum(rd["holds"] as Array)).override_failure_message("the gallop's stride: 12 ticks, as Run 52").is_equal(_sum((ram.clips[&"charge_strike"] as Dictionary)["holds"] as Array))
	assert_int(ram.frame_count(&"charge_strike_r54")).is_equal(6)
	assert_bool(bool(rd["loop"])).is_true()


func test_off_the_art_has_no_r54_clip() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, false)
	var cub: EnemyArt = EnemyArt.get_for(&"snow_cub", Color("8a5a2a"))
	var ram: EnemyArt = EnemyArt.get_for(&"snow_ram", Color("8a5a2a"))
	for a: EnemyArt in [cub, ram]:
		for c: Variant in a.clips.keys():
			assert_bool(String(c).ends_with("_r54")).override_failure_message("OFF = Run 53: no %s" % c).is_false()
	assert_str(EnemyArt.r54_extra_for(&"snow_cub", F2Tunables.r52_enemy_rows())).is_equal("")


## The cub in the Snow plays the twin in its tell and its attack; in the finale (place 4) the Run 52 clip.
func test_on_the_cub_plays_the_twin_in_the_snow_and_never_in_the_finale() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	R54Scope.force = 1
	var c: IchorEnemy = _place("res://game/enemies/snow/ichor_cub.tscn", 200.0)
	await _wait(3)
	c.cooldown_f = 100000
	c.begin_attack(&"pounce")
	await _wait(2)
	assert_str(String(c.clip)).override_failure_message("ON, the Snow: the tell plays the redone clip").is_equal("pounce_tell_r54")
	var seen_strike: bool = false
	for _i: int in 40:
		await _wait(1)
		if c.state == &"attack":
			seen_strike = String(c.clip) == "pounce_strike_r54"
			break
	assert_bool(seen_strike).override_failure_message("ON: the pounce plays pounce_strike_r54").is_true()
	c.interrupt()
	c.set_state(&"idle")
	R54Scope.force = 4
	c.begin_attack(&"pounce")
	await _wait(2)
	assert_str(String(c.clip)).override_failure_message("the finale never").is_equal("pounce_tell")


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_snow"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
