extends GdUnitTestSuite
## Run 57 lane W: the new Wasteland boss's grey box (docs/goal57/BOSS_DESIGN.md sections 2, 3, 6, 8). The arena is a WastelandRoom (R55Scope.where() = 2 in it); the boss
## takes EVERY blow on its bar (a part's blow lowers the part AND the bar: no shield); a part at 0 breaks and its moves go; the 60 % line breaks the part he hit LAST;
## 1 HP is the plea; a blow then kills (BossDeath -> fight_ended killed); holding INTERACT near it spares it; the stage's statics bring up a fresh fight twice in a row.
## Pins: R57 WASTELAND BOSS (r57_boss) ON and R45 BOSS DEATH as its default, both written in before_test after F2Tunables.clear_for_test().
## Seen red: test_a_part_blow_also_lowers_the_bar with the part branch returning before health.take (a shield); test_where_is_the_wasteland before the arena joined
## the wasteland_room group (a plain Node2D root).

const SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	HeroHud.enabled = false
	GameState.reset()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R55Scope.force = -1
	R57Scope.force_arena = 1
	WastelandRoom.entry = Vector2.INF
	for n: Node in get_tree().root.get_children():
		if n is R57Arena:
			n.free()
	_r61_pin_rows()  # Run 61 flip proof
	_r62_pin_rows()  # Run 62 flip proof
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	_r62_unpin_rows()  # Run 62 flip proof
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is R57Arena:
			n.free()
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	WastelandRoom.entry = Vector2.INF
	for a: StringName in [&"interact", &"attack_a", &"move_left", &"move_right"]:
		Input.action_release(a)
	F2Tunables.end_test()


func _make(skip: bool = true) -> R57Arena:
	R57Arena.skip_entrance = skip
	R57Arena.hero_spawn = Vector2(600.0, 296.0) if skip else Vector2.INF
	R57Arena.no_auto_reload = true
	_room = (load(SCENE) as PackedScene).instantiate() as R57Arena
	get_tree().root.add_child(_room)
	return _room


func _blow(hb: Hurtbox, dmg: int = 3) -> bool:
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.damage = dmg
	info.attacker = _room.hero
	info.hitstop_f = 0
	return hb.receive(info)


func test_where_is_the_wasteland_and_the_root_is_a_wasteland_room() -> void:
	_make()
	await get_tree().physics_frame
	assert_bool(_room is WastelandRoom).is_true()
	assert_bool(_room.is_in_group(&"wasteland_room")).is_true()
	assert_int(R55Scope.where()).is_equal(2)
	assert_int(R57Scope.where()).is_equal(2)


func test_the_stage_statics_start_the_fight_on_the_first_tick() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_object(_room.boss).is_not_null()
	assert_bool(_room.boss.started).is_true()
	assert_str(String(_room.boss.state)).is_equal("idle")
	assert_float(_room.hero.global_position.x).is_equal_approx(600.0, 2.0)
	assert_bool(_room.west_up).is_true()


func test_a_part_blow_also_lowers_the_bar() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	var hp0: int = b.health.hp
	assert_bool(_blow(b.hull_box)).is_true()
	assert_int(b.health.hp).is_equal(hp0 - 3)
	assert_bool(_blow(b.turret_box)).is_true()
	assert_int(b.health.hp).is_equal(hp0 - 6)
	assert_int(b.part_hp(&"turret")).is_equal(int(((R57Boss.data()["parts"] as Dictionary)["turret"] as Dictionary)["hp"]) - 3)


func test_a_broken_part_takes_its_moves() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	assert_bool(b.available_moves().has(&"sweep")).is_true()
	for i: int in 200:
		if b.broken_parts().has(&"turret"):
			break
		_blow(b.turret_box)
	assert_bool(b.broken_parts().has(&"turret")).is_true()
	assert_bool(b.available_moves().has(&"sweep")).is_false()
	assert_bool(b.available_moves().has(&"mortar")).is_true()
	assert_bool(b.turret_box.enabled).is_false()


func test_the_60_line_breaks_the_part_hit_last_and_25_sheds() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	_blow(b.turret_box)
	_blow(b.pod_box)
	while b.phase == 1:
		_blow(b.hull_box)
	assert_int(b.phase).is_equal(2)
	assert_array(b.broken_parts()).contains([&"pod"])
	assert_bool(b.broken_parts().has(&"turret")).is_false()
	while b.phase == 2:
		_blow(b.hull_box)
	assert_int(b.phase).is_equal(3)
	assert_array(b.broken_parts()).contains([&"armour"])


func test_one_hp_is_the_plea_and_a_blow_kills() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	var ended: Array[StringName] = []
	b.fight_ended.connect(func(r: StringName) -> void: ended.append(r))
	b.health.hp = 4
	_blow(b.hull_box)
	assert_str(String(b.state)).is_equal("plea")
	assert_int(b.health.hp).is_equal(1)
	_blow(b.hull_box)
	assert_str(String(b.state)).is_equal("kill")
	for i: int in 600:
		await get_tree().physics_frame
		if not ended.is_empty():
			break
	assert_array(ended).is_equal([&"killed"])
	assert_bool(_room.east_open).is_true()


func test_holding_interact_near_the_plea_spares_it() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	var ended: Array[StringName] = []
	b.fight_ended.connect(func(r: StringName) -> void: ended.append(r))
	b.health.hp = 2
	_blow(b.hull_box)
	assert_str(String(b.state)).is_equal("plea")
	_room.hero.global_position = b.plea_pos() + Vector2(-40.0, 40.0)
	Input.action_press(&"interact")
	for i: int in 400:
		await get_tree().physics_frame
		_room.hero.global_position.x = b.plea_pos().x - 40.0
		if not ended.is_empty():
			break
	Input.action_release(&"interact")
	assert_array(ended).is_equal([&"spared"])


func test_two_fresh_arenas_in_a_row_start_clean() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_room.boss.health.hp = 2
	_blow(_room.boss.hull_box)
	_blow(_room.boss.hull_box)
	_room.free()
	_room = null
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(_room.boss.health.hp).is_equal(_room.boss.health.max_hp)
	assert_str(String(_room.boss.state)).is_equal("idle")
	assert_bool(_room.east_open).is_false()


## The lead's 01:07 finding: the probe's hero sat at the plea for 200 s. A blow from EITHER side within reach must kill (the hull is solid now: the shove must
## not keep his blade off the kneeling machine).
func _plea_blow(side: float) -> String:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.health.hp = 2
	_blow(b.hull_box)
	assert_str(String(b.state)).is_equal("plea")
	var h: Hero = _room.hero
	h.global_position = Vector2(b.global_position.x + side * 70.0, 296.0)
	h.velocity = Vector2.ZERO
	for t: int in 90:
		h.input.mouse_override = b.plea_pos()
		if t % 20 == 2:
			Input.action_press(&"attack_a")
		elif t % 20 == 6:
			Input.action_release(&"attack_a")
		await get_tree().physics_frame
		if b.state != &"plea":
			break
	Input.action_release(&"attack_a")
	return String(b.state)


func test_at_the_plea_a_blow_from_the_front_kills() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	var st: String = await _plea_blow(-1.0)
	Kit.force_active = -1
	Kit.reset_story()
	assert_bool(st in ["kill", "done"]).override_failure_message("state " + st).is_true()


func test_at_the_plea_a_blow_from_behind_kills() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	var st: String = await _plea_blow(1.0)
	Kit.force_active = -1
	Kit.reset_story()
	assert_bool(st in ["kill", "done"]).override_failure_message("state " + st).is_true()



## The lead's 01:44 finding: he could ride the roof through the ram's hop. In EVERY pose a hero dropped on the roof is on the floor within 30 ticks (no perch on it).
func test_a_hero_on_the_roof_is_on_the_floor_within_30_ticks_in_every_pose() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	for pose: StringName in [&"stand", &"walk", &"brace", &"aim", &"stomp", &"kneel", &"coil"]:
		b.gap_f = 9999
		b.set_state(&"idle")
		b.pose_id = pose
		b.pose_t = 0
		var roof: Rect2 = b.hull_rect_world()
		_room.hero.global_position = Vector2(roof.get_center().x + 6.0, roof.position.y - 1.0)
		_room.hero.velocity = Vector2.ZERO
		var down: int = -1
		for t: int in 30:
			await get_tree().physics_frame
			b.pose_id = pose
			b.gap_f = 9999
			if _room.hero.is_on_floor() and _room.hero.global_position.y >= roof.position.y + 30.0:  # on the floor (or a pile), off the machine
				down = t
				break
		assert_int(down).override_failure_message("pose %s: still up after 30 ticks at %s" % [String(pose), str(_room.hero.global_position)]).is_greater_equal(0)


## S's hook for the partner's words: the entrance fires `hook_r57boss_entrance` once (a no-op line key until words exist; tests/r57_s_hooks_test.gd's pattern).
func test_the_entrance_fires_its_story_hook() -> void:
	StoryHook.reset()
	_make(false)
	await get_tree().physics_frame
	_room.hero.global_position = Vector2(300.0, 296.0)
	for t: int in 6:
		await get_tree().physics_frame
	assert_bool(StoryHook.log.has("hook_r57boss_entrance")).is_true()
	StoryHook.reset()



## The lead's 03:45 finding (3 hits labelled "idle", 1 with no live mark): a move keeps its id and its last live marks for TAIL_F ticks after its last live tick.
func test_a_move_holds_its_id_and_live_marks_two_ticks_past_its_end() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"mortar", 700.0, 200.0, 1)
	var b: R57Boss = _room.boss
	var last_live_t: int = -1
	var after: Array[String] = []
	for t: int in 90:
		await get_tree().physics_frame
		if b.state != &"move":
			b.gap_f = 9999
			break
		var live: bool = false
		for m: Dictionary in b.danger_marks():
			if m["stage"] == &"live" and m["shape"] == &"rings":
				live = true
		if live:
			last_live_t = t
		elif last_live_t >= 0 and b.move_id == &"mortar":
			after.append("t%d" % t)
	assert_int(last_live_t).is_greater(0)
	var tail_gaps: Array[String] = []
	for e: String in after:
		if int(e.substr(1)) > last_live_t:
			tail_gaps.append(e)  # only the ticks after its LAST live tick (between the three landings the next rings' warn marks are up)
	assert_int(tail_gaps.size()).override_failure_message("ticks with the move's id and no live mark after its last live tick: %s" % str(tail_gaps)).is_equal(0)


## The roof's throw never lands him on a pile (the lead's 03:45 note: it put him on pile C, in the sweep's reach): the boss's nearer side over pile B.
func test_the_roof_throw_never_lands_him_on_a_pile() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.global_position.x = 860.0 + 32.0 + 90.0  # pile B (860..924) lies under the hull's left (nearer) edge
	b.gap_f = 9999
	await get_tree().physics_frame
	var roof: Rect2 = b.hull_rect_world()
	_room.hero.global_position = Vector2(roof.position.x + 10.0, roof.position.y - 1.0)
	_room.hero.velocity = Vector2.ZERO
	for t: int in 40:
		await get_tree().physics_frame
		b.gap_f = 9999
		b.global_position.x = 982.0
		if _room.hero.is_on_floor() and _room.hero.global_position.y > roof.position.y + 30.0:
			break
	var x: float = _room.hero.global_position.x
	assert_bool(x >= 860.0 - 6.0 and x <= 924.0 + 6.0).override_failure_message("landed on pile B at %s" % str(_room.hero.global_position)).is_false()
	assert_bool(_room.hero.is_on_floor()).is_true()  # thrown off the far side (here onto the tower's low plank, a perch the beast reaches), never onto the pile


## D's retry film (05:15): after a death the reload skips the entrance and the fight begins on its first tick; the glow warm-up's fifth tick then turned the lamp
## and cab slit OFF for the whole retry. The eye is lit (amber) on a retry and on a skipped entrance. Seen red: `eye off` from tick 5 on before the fix.
func test_a_retry_fights_with_its_lamp_lit() -> void:
	for retry: bool in [true, false]:
		R57Arena.from_death = retry
		_make(not retry)
		await get_tree().physics_frame
		for t: int in 30:
			await get_tree().physics_frame
		var b: R57Boss = _room.boss
		assert_bool(b.started).is_true()
		var g: Variant = b.art.get(&"glow") if b.art.get(&"glow") != null else b.art.get(&"glows")
		assert_str(String((g as Dictionary)[&"eye"])).override_failure_message("eye %s on a %s" % [str((g as Dictionary)[&"eye"]), "retry" if retry else "skipped entrance"]).is_equal("amber")
		_room.free()
		_room = null
		R57Arena.reset_for_test()
		R57Boss.reset_for_test()


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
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


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_boss_wh"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	R63Scope.register_f2()  # K's finding: the rows exist first, or a later register sets the flipped default over the pin
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
