extends GdUnitTestSuite
## Run 27 lane S: the class pick (data/story/classes.json, game/story/class_pick.gd) and the spar (rooms/story/street.tscn).
## Per class: the pick is the starting weapon (it replaces ferrum in the chain's start), the shrines give the other two (STORY_SLICE.md:
## sword: gallery arcanum, cistern sagitta; magic: gallery sagitta, cistern ferrum; bow: gallery arcanum, cistern ferrum), the chain's
## checkpoint keeps it (CONTINUE), and the weapon not yet given is locked in the chain. The room: the pick ends the spar with spar_done(key);
## Seren never takes him under 1 HP; with no input the spar still reaches the pick (it never blocks).

const ROOM: String = "res://rooms/story/street.tscn"
const BASE_START: Array = ["ferrum", "jump", "dash", "parry", "double_jump", "float"]
const BASE_GRANTS: Dictionary = {"yard": "grapple", "gallery": "arcanum", "cistern": "sagitta"}

var _room: StorySpar = null
var _done: Array[StringName] = []
var _weapon0: StringName = &"ferrum"


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	ClassPick.reset()
	_weapon0 = Loadout.weapon
	_done.clear()
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.free()


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a", &"parry", &"weapon_1", &"weapon_2", &"weapon_3"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	ClassPick.reset()
	Loadout.set_value("weapon", _weapon0)
	Engine.time_scale = 1.0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as StorySpar
	_room.name = "World"
	_room.spar_done.connect(func(k: StringName) -> void: _done.append(k))
	get_tree().root.add_child(_room)
	await _wait(2)


func _check_class(key: StringName, weapon: String, gallery: String, cistern: String) -> void:
	assert_bool(ClassPick.pick(key)).is_true()
	assert_str(String(Loadout.weapon)).is_equal(weapon)
	var start: Array = ClassPick.start_set(BASE_START)
	assert_bool(start.has(weapon)).override_failure_message("%s: start %s lacks %s" % [key, start, weapon]).is_true()
	for w: String in ["ferrum", "arcanum", "sagitta"]:
		if w != weapon:
			assert_bool(start.has(w)).override_failure_message("%s: start %s has %s" % [key, start, w]).is_false()
	assert_str(ClassPick.grant_of("yard", BASE_GRANTS)).is_equal("grapple")
	assert_str(ClassPick.grant_of("gallery", BASE_GRANTS)).is_equal(gallery)
	assert_str(ClassPick.grant_of("cistern", BASE_GRANTS)).is_equal(cistern)
	# the three weapons: exactly one owned at the start, the two others given by the two shrines
	var given: Array = [weapon, gallery, cistern]
	given.sort()
	assert_array(given).is_equal(["arcanum", "ferrum", "sagitta"])
	# CONTINUE: the checkpoint brings the pick back
	var cp: Dictionary = ClassPick.to_checkpoint()
	ClassPick.reset()
	assert_str(String(ClassPick.current())).is_equal("sword")
	ClassPick.from_checkpoint(cp)
	assert_str(String(ClassPick.current())).is_equal(String(key))
	assert_bool(ClassPick.gated_in_chain(&"ferrum")).is_true()


func test_sword_class() -> void:
	_check_class(&"sword", "ferrum", "arcanum", "sagitta")


func test_magic_class() -> void:
	_check_class(&"magic", "arcanum", "sagitta", "ferrum")


func test_bow_class() -> void:
	_check_class(&"bow", "sagitta", "arcanum", "ferrum")


func test_no_pick_plays_as_sword_and_an_unknown_key_is_refused() -> void:
	assert_str(String(ClassPick.current())).is_equal("sword")
	assert_bool(ClassPick.pick(&"dagger")).is_false()
	assert_array(ClassPick.start_set(BASE_START)).is_equal(BASE_START)
	ClassPick.from_checkpoint({"class": "nonsense"})
	assert_str(String(ClassPick.picked)).is_equal("")


## Each class picked in the room by its key (1/2/3): spar_done(key), the weapon in hand.
func test_the_room_picks_each_class_by_key() -> void:
	var by_key: Dictionary = {&"sword": [&"weapon_1", "ferrum"], &"magic": [&"weapon_2", "arcanum"], &"bow": [&"weapon_3", "sagitta"]}
	for key: StringName in [&"sword", &"magic", &"bow"]:
		ClassPick.reset()
		_done.clear()
		await _load()
		_room._awaken()
		for i: int in 400:
			await _wait(1)
			if _room.stage == &"pick" and _room.stage_f > 60:
				break
		assert_str(String(_room.stage)).override_failure_message("%s: never reached the pick (%s)" % [key, _room.stage]).is_equal("pick")
		assert_bool(_room.awake).is_true()
		assert_array(_room.awaken_marks).contains([&"hush", &"ignite", &"release"])
		var act: StringName = (by_key[key] as Array)[0] as StringName
		Input.action_press(act)
		await _wait(2)
		Input.action_release(act)
		await _wait(60)
		assert_array(_done).override_failure_message("%s: spar_done %s" % [key, _done]).is_equal([key])
		assert_str(String(Loadout.weapon)).is_equal(String((by_key[key] as Array)[1]))
		assert_str(String(StorySpar.last_pick)).is_equal(String(key))
		_room.get_parent().remove_child(_room)
		_room.free()
		_room = null


## With no input at all: the lessons time out, Seren spars, he never drops under 1 HP, and the pick opens.
func test_with_no_input_she_never_kills_and_the_pick_opens() -> void:
	await _load()
	_room.data["lesson_max_f"] = 30
	# Run 33 P: 1500 = the game's own cap (data/story/spar.json). 900 assumed she closed in while saying spar_start; since Run 32 she
	# stands while she talks (928db97d4), reaches him ~330 frames into the lesson, and 900 ran out at 2 HP (3 strikes) before the stop.
	_room.data["parry_max_f"] = 1500
	var hp_min: int = 99
	for i: int in 2400:
		await _wait(1)
		hp_min = mini(hp_min, _room.hero.hp)
		if _room.stage == &"pick":
			break
	assert_str(String(_room.stage)).override_failure_message("stuck at lesson %d stage %s" % [_room.lesson, _room.stage]).is_equal("pick")
	assert_int(hp_min).is_greater_equal(1)
	assert_int(_room.seren.strikes_landed).is_greater(0)
	assert_bool(_room.stopped).is_true()
	assert_array(_room.lines_said).contains(["spar_start", "spar_stop", "awaken_1"])


## Through BEGIN's chain (lane T reads ClassPick by path): a magic pick owns the magic, not the sword, until the Cistern's shrine gives it;
## the Gallery's shrine gives the bow. A bow pick: the Gallery gives magic, the Cistern the sword.
func test_the_chain_reads_the_pick() -> void:
	Chain.chain_path = "user://tests/r27_s_class_chain.cfg"
	DirAccess.remove_absolute(Chain.chain_path)
	var h: Callable = func(_p: String) -> void: pass
	Chain.scene_handler = h
	Showcase.scene_handler = h
	Trials.scene_handler = h
	Showcase.start_chain(get_tree())
	assert_bool(Chain.active).is_true()
	ClassPick.pick(&"magic")
	assert_bool(Progression.unlocked(&"arcanum")).override_failure_message("magic pick: no magic").is_true()
	assert_bool(Progression.unlocked(&"ferrum")).override_failure_message("magic pick: the sword is owned before its shrine").is_false()
	assert_bool(Progression.unlocked(&"sagitta")).is_false()
	Trials.active = true  # the rooms as the chain plays them (Trials' own list drops the Cistern when its row is off)
	Trials.chain = true
	var gi: int = Chain.room_index_of("gallery", -1)
	var ci: int = Chain.room_index_of("cistern", -1)
	assert_str(String(Chain.grant_of(gi))).is_equal("sagitta")
	assert_str(String(Chain.grant_of(ci))).is_equal("ferrum")
	Progression.grant(&"ferrum")  # the Cistern's shrine
	assert_bool(Progression.unlocked(&"ferrum")).override_failure_message("the shrine's sword did not take").is_true()
	ClassPick.pick(&"bow")
	assert_str(String(Chain.grant_of(gi))).is_equal("arcanum")
	assert_str(String(Chain.grant_of(ci))).is_equal("ferrum")
	Trials.active = false
	Trials.chain = false
	Chain.leave()
	Chain.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Trials.scene_handler = Callable()
	Showcase.begin_run = false
	Chain.chain_path = "user://chain.cfg"
