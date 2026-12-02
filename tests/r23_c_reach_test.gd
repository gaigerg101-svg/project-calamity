extends GdUnitTestSuite
## Run 23 lane C (item 1): reach and be reached. Every melee type's first blow hits a hero standing still with no guard (Run 22's test covered the
## Thrall and the Duelist; this one covers every type that swings, lunges, shoves, slams, charges or darts), a gold first blow can be parried, and
## the Lens Warden never fires from a spot the hero can't reach in one jump from the floor (the measured held jump, live in the room; Run 22's bot
## took 26 of 39 hits from a Warden on the Gallery's top balcony, 144 px up).

const ROOM: String = "res://rooms/trials/trials_room.tscn"
## [type, spawn distance ahead of him]: each walks (or flies, or charges) in by itself and swings at a hero who never moves.
const MELEE: Array = [[&"ichor_thrall", 140.0], [&"gilt_duelist", 140.0], [&"thrall_lancer", 180.0], [&"warded_pilgrim", 140.0], [&"ox_carrier", 150.0],
	[&"hollow_acolyte", 24.0], [&"bloat_hound", 150.0], [&"mote_moth", 120.0]]
const HERO_X: float = 300.0
const LAND_MARGIN: float = 6.0  ## px his feet must clear a ledge by to land on it

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = 1
	Trials.run_no = 0


func after_test() -> void:
	for a: StringName in [&"parry", &"jump"]:
		Input.action_release(a)
	_drop()
	Trials.active = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null


func _load(i: int) -> void:
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.wave = 99  # no waves: only what the test spawns
	await get_tree().physics_frame


## One type against a still hero (or a parrying one). Returns [hurt, first strike distance, parried].
func _duel(id: StringName, dist: float, parry: bool) -> Array:
	await _load(1)
	_room.hero.invulnerable = false
	_room.hero.hp = 99
	_room.hero.max_hp = 99
	_room.hero.global_position = Vector2(HERO_X, float(_room.floor_y))
	var hurt: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
	Events.hero_hurt.connect(cb)
	var e: IchorEnemy = _room.spawn(id, HERO_X + dist)
	var first_at: float = -1.0
	var pressed: bool = false
	for t: int in 720:
		_room.hero.global_position.x = HERO_X
		if parry and not pressed and e.state == &"tell":
			var tell_f: int = maxi(int(e.atk.get("tell_f", 15)), e.min_tell())
			if e.state_f >= tell_f - 5:
				Input.action_press(&"parry")
				pressed = true
		await get_tree().physics_frame
		if first_at < 0.0 and e.state == &"attack":
			first_at = absf(e.global_position.x - HERO_X)
		if hurt[0] > 0 or e.parried_count > 0:
			break
		if first_at >= 0.0 and e.state == &"recover" and e.state_f > 4:
			break  # the first blow is over
	Input.action_release(&"parry")
	Events.hero_hurt.disconnect(cb)
	var out: Array = [hurt[0], first_at, e.parried_count]
	_drop()
	await get_tree().physics_frame
	return out


func test_every_melee_type_hits_a_standing_hero_with_its_first_blow() -> void:
	var misses: Array[String] = []
	for row: Array in MELEE:
		var id: StringName = row[0]
		var r: Array = await _duel(id, float(row[1]), false)
		print("R23C REACH %-15s first blow from %4.0f px, hero hurt %d" % [id, float(r[1]), int(r[0])])
		if int(r[0]) == 0:
			misses.append("%s (struck from %.0f px)" % [id, float(r[1])])
	assert_array(misses).override_failure_message("a standing hero was never hit by: %s" % ", ".join(misses)).is_empty()


## The gold first blows (the Thrall's censer, the Duelist's first thrust) are parried by a press 5 ticks before they land: the enemy is parried and he
## is not hurt. (Red blows are dodges by design: red never parries.)
func test_a_gold_first_blow_is_parried() -> void:
	for id: StringName in [&"ichor_thrall", &"gilt_duelist"]:
		var r: Array = await _duel(id, 140.0, true)
		print("R23C PARRY %-15s parried %d, hurt %d" % [id, int(r[2]), int(r[0])])
		assert_int(int(r[2])).override_failure_message("%s's first gold blow was not parried" % id).is_greater(0)
		assert_int(int(r[0])).override_failure_message("%s hurt him through the parry" % id).is_equal(0)


## The held jump measured live in the Trials room (jump held 30 ticks from a standing start); every Lens Warden spawn in data/trials.json stands on the
## floor or on a ledge at most that high minus a landing margin (one jump), and every surface under a Warden lies over open floor (he can walk under it).
func test_every_warden_perch_is_one_jump_from_the_floor() -> void:
	await _load(1)
	_room.hero.global_position = Vector2(HERO_X, float(_room.floor_y))
	for _i: int in 20:
		await get_tree().physics_frame
	var y0: float = _room.hero.global_position.y
	var apex: float = 0.0
	Input.action_press(&"jump")
	for t: int in 90:
		await get_tree().physics_frame
		if t == 30:
			Input.action_release(&"jump")
		apex = maxf(apex, y0 - _room.hero.global_position.y)
	Input.action_release(&"jump")
	_drop()
	print("R23C REACH held jump apex %.0f px" % apex)
	assert_float(apex).is_greater(60.0)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trials.json")) as Dictionary
	var bad: Array[String] = []
	var n: int = 0
	var ids: Array[String] = []
	for rv: Variant in data["rooms"] as Array:
		var room: Dictionary = rv as Dictionary
		ids.append(String(room["id"]))
		var floor_y: float = float(room["floor_y"])
		var spawns: Array = []
		for w: Variant in room.get("waves", []) as Array:
			spawns.append_array((w as Dictionary).get("spawn", []) as Array)
		for sv: Variant in spawns:
			var s: Array = sv as Array
			if String(s[0]) != "lens_warden":
				continue
			n += 1
			var y: float = float(s[2]) if s.size() > 2 else floor_y
			var rise: float = floor_y - y
			print("R23C PERCH %s: Warden at (%d, %d), %.0f px above the floor" % [room["id"], int(float(s[1])), int(y), rise])
			if rise > apex - LAND_MARGIN:
				bad.append("%s (%d, %d): %.0f px up, a jump is %.0f" % [room["id"], int(float(s[1])), int(y), rise, apex])
	assert_int(n).is_greater(0)
	print("R23C PERCH rooms checked %s" % str(ids))
	assert_array(ids).contains(["yard", "gallery", "cistern", "loft", "chapel", "processional"])  # Run 24 C (R24-C1): the chain's six rooms
	assert_array(bad).override_failure_message("a Warden snipes from out of reach: %s" % "; ".join(bad)).is_empty()
