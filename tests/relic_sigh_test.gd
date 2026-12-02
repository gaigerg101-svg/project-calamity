extends GdUnitTestSuite
## Bottled Sigh (night doc 9.1.2: the double jump) and the unlock ceremony (9.2), measured on the real hero from Bridge logs.
## Row i of a log is the hero after tick i; a jump pressed on tape frame i rises on row i (Crisp: no jump squat).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	R59Scope.register_f2()  # Run 60 step 0: this suite skips a card with jump (Run 58's keys): STORY > R59 TALK KEY pinned OFF (ON by default since Run 59: Q / Enter)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)


func after_test() -> void:
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, F2Tunables.R59_TALK_KEY_DEFAULT)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for a: StringName in [&"jump", &"attack_a", &"move_right"]:
		Input.action_release(a)


func _arena(relics: Array = ["sigh"], pos: Vector2 = Vector2(0, FLOOR_Y), ledge: bool = false) -> Hero:
	_hero = MoveKit.arena(get_tree(), pos, "crisp", ledge)
	_hero.relics.set_from(relics)
	return _hero


func _play(length: int, holds: Dictionary, relics: Array = ["sigh"]) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds, {"relics": relics}))


## The two-jump tape: a full hop (held past the apex), then a fresh press while falling = the double jump.
const TWO_JUMPS: Dictionary = {"jump": [[10, 34], [38, 80]]}


# ------------------------------------------------------------------ apex ratio
func test_second_jump_apex_is_80_percent_of_the_first_measured_from_the_log() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(120, TWO_JUMPS)
	var dj: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return int(r["dj"]) >= 1)
	assert_int(dj).override_failure_message("no double jump happened").is_greater(0)
	assert_int(dj).is_between(38, 40)  # fires on the press tick (buffered at most 1-2 f)
	# first hop: rise from the floor to the apex before the double jump
	var top1: float = FLOOR_Y
	for i: int in range(0, dj):
		top1 = minf(top1, float(rows[i]["y"]))
	var rise1: float = FLOOR_Y - top1
	# second hop: rise from where the press happened (row before) to the next apex
	var y_press: float = float(rows[dj - 1]["y"])
	var top2: float = y_press
	var i2: int = dj
	while i2 < rows.size() and not (bool(rows[i2]["floor"]) and i2 > dj + 5):
		top2 = minf(top2, float(rows[i2]["y"]))
		i2 += 1
	var rise2: float = y_press - top2
	var ratio: float = rise2 / rise1
	assert_float(rise1).override_failure_message("first apex %.2f px" % rise1).is_between(78.0, 82.0)  # 1.667 bodies
	assert_float(rise2).override_failure_message("second apex %.2f px" % rise2).is_between(62.0, 66.0)  # 80% of 80
	assert_float(ratio).override_failure_message("ratio %.3f" % ratio).is_between(0.77, 0.83)
	assert_float(hero.tuning.double_jump_frac).is_equal(0.8)  # the ported Demo 2 value, not changed


# ------------------------------------------------------------------ one per airtime, refreshed
func test_one_extra_jump_per_airtime_landing_refreshes_it() -> void:
	_arena()
	await get_tree().physics_frame
	# press 1 (hop), press 2 (the double jump), press 3 in the same airtime (nothing), land, hop + double jump again
	var rows: Array[Dictionary] = await _play(260, {"jump": [[10, 34], [38, 42], [46, 50], [160, 184], [188, 192]]})
	var first: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return int(r["dj"]) >= 1)
	assert_int(first).is_greater(0)
	var land: int = MoveKit.first(rows, first + 5, func(r: Dictionary) -> bool: return bool(r["floor"]))
	assert_int(land).is_greater(first)
	for i: int in range(first, land):
		assert_int(int(rows[i]["dj"])).override_failure_message("row %d: a second air jump in one airtime" % i).is_equal(1)
		if i >= first + 8:
			assert_int(int(rows[i]["adj"])).is_equal(0)  # used up
	assert_int(int(rows[land + 2]["adj"])).is_equal(1)  # refreshed on the floor
	assert_int(int(rows[rows.size() - 1]["dj"])).is_equal(2)  # the second airtime got its own


func test_without_the_relic_there_is_no_air_jump() -> void:
	_arena([])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(120, TWO_JUMPS, [])
	assert_int(int(rows[rows.size() - 1]["dj"])).is_equal(0)
	var top: float = FLOOR_Y
	for r: Dictionary in rows:
		top = minf(top, float(r["y"]))
	assert_float(FLOOR_Y - top).is_between(78.0, 82.0)  # only the hop


func test_a_pogo_a_hit_and_respawn_give_the_air_jump_back() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	await _play(50, {"jump": [[10, 34], [38, 50]]})
	assert_int(hero.air_jumps_left).is_equal(0)
	hero.bounce(hero.tuning.pogo_speed)  # Hero.bounce: the pogo
	assert_int(hero.air_jumps_left).is_equal(1)
	hero.air_jumps_left = 0
	hero.refresh_air_dash()  # what HeroCombat calls when a blow lands
	assert_int(hero.air_jumps_left).is_equal(1)
	hero.air_jumps_left = 0
	hero.relics.set_on(&"sigh", false)
	hero.relics.set_on(&"sigh", true)  # picking the relic up gives the jump at once
	assert_int(hero.air_jumps_left).is_equal(1)


# ------------------------------------------------------------------ after a dash-jump and after coyote
func test_the_double_jump_works_after_a_dash_jump() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(110, {"move_right": [[5, 90]], "dash": [[6, 8]], "jump": [[10, 30], [40, 70]]})
	var dashjump: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return bool(r["carry"]))
	assert_int(dashjump).override_failure_message("no dash-jump happened").is_greater(0)
	var dj: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return int(r["dj"]) >= 1)
	assert_int(dj).override_failure_message("no double jump after the dash-jump").is_between(40, 42)
	assert_float(float(rows[dj]["vy"])).is_less(-300.0)  # rising fast
	assert_int(hero.double_jumps_total).is_equal(1)


func test_the_double_jump_works_after_a_coyote_jump() -> void:
	# 1) find the tick the hero leaves the ledge
	var probe: Hero = _arena(["sigh"], Vector2(150.0, FLOOR_Y), true)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[2, 60]]})
	var leave: int = MoveKit.first(rows, 2, func(r: Dictionary) -> bool: return not bool(r["floor"]))
	assert_int(leave).is_greater(2)
	assert_float(probe.global_position.x).is_greater(200.0)
	MoveKit.drop(_hero)
	# 2) the same run with a jump 3 ticks after the edge: a coyote jump (a full hop, the air jump still in the bank)
	var hero: Hero = _arena(["sigh"], Vector2(150.0, FLOOR_Y), true)
	await get_tree().physics_frame
	var jt: int = leave + 3
	var rows2: Array[Dictionary] = await _play(jt + 80, {"move_right": [[2, jt + 80]], "jump": [[jt, jt + 22], [jt + 26, jt + 50]]})
	assert_float(float(rows2[jt]["vy"])).override_failure_message("the coyote jump did not fire").is_less(-300.0)
	assert_int(int(rows2[jt]["dj"])).is_equal(0)  # it was the ground jump, not the air jump
	var dj: int = MoveKit.first(rows2, jt, func(r: Dictionary) -> bool: return int(r["dj"]) >= 1)
	assert_int(dj).override_failure_message("no air jump after the coyote jump").is_between(jt + 26, jt + 28)
	assert_int(hero.double_jumps_total).is_equal(1)


func test_the_ring_burst_spawns_under_the_feet() -> void:
	var hero: Hero = _arena()
	F2Tunables.set_value(LocoFx.DJ_BURST_ROW, false)  # Run 18 B: the gold ring is the OFF row now (gold means parry); the air burst: tests/r18b_step0_test.gd
	await get_tree().physics_frame
	var seen: Array[String] = []
	var rings: Array[Node2D] = []
	var hero_y_at_spawn: Array[float] = []
	var fx: Node = hero.get_parent().get_node("Effects")
	fx.child_entered_tree.connect(func(c: Node) -> void:
		seen.append(c.name.rstrip("0123456789@"))
		if c.name.begins_with("relic_sigh_ring"):
			rings.append(c as Node2D)
			hero_y_at_spawn.append(hero.global_position.y))  # the ring is placed right after this, from this very position
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", MoveKit.tape(60, TWO_JUMPS, {"relics": ["sigh"]}))
	var ring_y: float = INF
	while bridge.get("playing"):
		await get_tree().physics_frame
		for r: Node2D in rings:
			if is_instance_valid(r) and r.global_position != Vector2.ZERO and ring_y == INF:
				ring_y = r.global_position.y
	assert_int(seen.count("relic_sigh_ring")).is_equal(1)  # one ring per air jump
	assert_float(ring_y).override_failure_message("the ring was never positioned").is_less(INF)
	assert_float(ring_y - hero_y_at_spawn[0]).is_between(1.5, 3.0)  # 2 px under the feet (whole pixel)


# ------------------------------------------------------------------ the unlock ceremony
func _ceremony_setup() -> Dictionary:
	var hero: Hero = _arena([])
	var world: Node = hero.get_parent()
	var shrine: Shrine = Shrine.new()
	shrine.position = Vector2(70.0, FLOOR_Y)
	world.add_child(shrine)
	var cer: UnlockCeremony = UnlockCeremony.new()
	world.add_child(cer)
	cer.setup(hero, shrine, world)
	return {"hero": hero, "shrine": shrine, "cer": cer}


func _beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in (get_tree().root.get_node("Bridge").get("events") as Array[Dictionary]):
		if e["kind"] == "ceremony":
			out.append(e)
	return out


func _names(beats: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in beats:
		out.append(String(b["beat"]))
	return out


func test_ceremony_beats_in_order_hitstop_input_lock_and_total_under_4_s() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var cer: UnlockCeremony = s["cer"]
	var bridge: Node = get_tree().root.get_node("Bridge")
	await get_tree().physics_frame
	bridge.call("play", MoveKit.tape(260, {"move_right": [[2, 40]]}, {"relics": []}))
	var locked: Array[bool] = []
	var card: Array[bool] = []
	var max_hitstop: int = 0
	var relic_before_unlock: bool = false
	var fx_layer: Node = hero.get_parent().get_node("Effects")
	var burst_pos: Vector2 = Vector2.INF
	var burst_parent: String = ""
	var sting_heard: bool = false
	while bridge.get("playing"):
		await get_tree().physics_frame
		if burst_pos == Vector2.INF:
			for c: Node in fx_layer.get_children():
				if c.name.begins_with("relic_unlock_burst"):
					burst_pos = (c as Node2D).global_position
					burst_parent = String(c.get_parent().get_path())
		sting_heard = sting_heard or cer._player.playing
		locked.append(not hero.input.enabled)
		card.append(cer.card_visible)
		max_hitstop = maxi(max_hitstop, hero.hitstop_f)
		if not cer.beats_seen.has(&"unlock") and hero.relics.has(&"sigh"):
			relic_before_unlock = true
	var beats: Array[Dictionary] = _beats()
	assert_array(_names(beats)).is_equal(["touch", "hitstop", "burst", "sting", "card", "card_text", "unlock", "proving"])
	var cf: Dictionary = {}
	for b: Dictionary in beats:
		cf[String(b["beat"])] = int(b["cf"])
	assert_int(int(cf["touch"])).is_equal(0)
	assert_int(int(cf["burst"])).is_equal(UnlockCeremony.BURST_F)
	assert_int(int(cf["sting"])).is_equal(UnlockCeremony.STING_F)
	assert_int(int(cf["card"])).is_equal(UnlockCeremony.CARD_AT_F)
	assert_int(int(cf["unlock"])).is_equal(UnlockCeremony.CARD_AT_F + UnlockCeremony.CARD_F)
	assert_int(UnlockCeremony.total_frames()).is_less(240)  # under 4 s
	assert_int(max_hitstop).is_greater_equal(UnlockCeremony.HITSTOP_F - 1)  # the hero froze (never Engine.time_scale)
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_bool(relic_before_unlock).is_false()
	assert_bool(hero.relics.has(&"sigh")).is_true()  # on after the card
	assert_bool(hero.input.enabled).is_true()
	# input is locked only while the card is up (a frame of slack at each edge)
	var locked_frames: int = 0
	for i: int in locked.size():
		if locked[i]:
			locked_frames += 1
			assert_bool(card[i] or (i > 0 and card[i - 1])).override_failure_message("input locked with no card at frame %d" % i).is_true()
	assert_int(locked_frames).is_between(UnlockCeremony.CARD_F - 2, UnlockCeremony.CARD_F + 3)
	var text: String = ""
	for b: Dictionary in beats:
		if b["beat"] == "card_text":
			text = String(b["text"])
	assert_str(text).is_equal("BOTTLED SIGH: jump again in the air")
	assert_bool(s["shrine"].spent).is_true()
	# the burst is a real pixelfx sprite in /World/Effects at the relic on the shrine, never under the hero
	var shrine: Shrine = s["shrine"]
	assert_bool(burst_pos != Vector2.INF).override_failure_message("no relic_unlock_burst sprite was spawned").is_true()
	assert_vector(burst_pos).is_equal(shrine.relic_world_pos().round())
	assert_str(burst_parent).is_equal("/root/World/Effects")
	assert_float(absf(burst_pos.x - hero.global_position.x)).is_greater(8.0)
	# the sting player has its stream and play() ran exactly once
	assert_object(cer._player.stream).is_not_null()
	assert_int(cer.sting_plays).is_equal(1)
	assert_bool(sting_heard).is_true()
	# the log header is what the tape STARTED with (no relics) even though the ceremony switched Bottled Sigh on
	assert_array((bridge.call("header") as Dictionary)["relics"] as Array).is_empty()
	var last: Dictionary = (bridge.get("log_rows") as Array[Dictionary])[-1]["Hero"]
	assert_str(String(last["rel"])).is_equal("sigh")  # the per-row state is live
	assert_array(bridge.call("active_relics") as Array).is_equal(["sigh"])


func test_the_card_can_be_skipped_with_jump_only_after_one_second() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var cer: UnlockCeremony = s["cer"]
	var bridge: Node = get_tree().root.get_node("Bridge")
	await get_tree().physics_frame
	bridge.call("play", MoveKit.tape(260, {"move_right": [[2, 40]]}, {"relics": []}))
	var pressed_early: bool = false
	var released_early: bool = false
	var pressed_late: bool = false
	var up_at_early: bool = false
	while bridge.get("playing"):
		await get_tree().physics_frame
		var up_for: int = cer.frame - UnlockCeremony.CARD_AT_F
		if cer.card_visible and up_for >= 30 and not pressed_early:
			Input.action_press(&"jump")  # 0.5 s into the card: too early
			pressed_early = true
		elif pressed_early and not released_early and up_for >= 33:
			up_at_early = cer.card_visible
			Input.action_release(&"jump")
			released_early = true
		elif released_early and not pressed_late and up_for >= UnlockCeremony.SKIP_AFTER_F + 2:
			assert_bool(cer.card_visible).override_failure_message("the early press closed the card").is_true()
			Input.action_press(&"jump")  # past 1 s: closes it
			pressed_late = true
		elif pressed_late and Input.is_action_pressed(&"jump") and up_for >= UnlockCeremony.SKIP_AFTER_F + 6:
			Input.action_release(&"jump")
	assert_bool(up_at_early).is_true()  # still up after the early press
	var unlock: int = -1
	for b: Dictionary in _beats():
		if b["beat"] == "unlock":
			unlock = int(b["cf"])
	assert_int(unlock).override_failure_message("never unlocked").is_greater(0)
	assert_int(unlock).is_between(UnlockCeremony.CARD_AT_F + UnlockCeremony.SKIP_AFTER_F, UnlockCeremony.CARD_AT_F + UnlockCeremony.SKIP_AFTER_F + 6)
	assert_bool(hero.relics.has(&"sigh")).is_true()
	await get_tree().physics_frame
	assert_bool(cer.done or cer.running).is_true()


func test_after_the_ceremony_the_hero_can_double_jump_where_it_could_not() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var bridge: Node = get_tree().root.get_node("Bridge")
	await get_tree().physics_frame
	bridge.call("play", MoveKit.tape(260, {}, {"relics": []}))
	hero.global_position.x = 60.0  # touch the shrine at once
	while bridge.get("playing"):
		await get_tree().physics_frame
	assert_bool(hero.relics.has(&"sigh")).is_true()
	assert_int(hero.air_jumps_left).is_equal(1)
	# a 9-tile ledge (144 px) is out of reach of a hop (80 px) plus a mantle (about 46 px): the double jump gets there
	var rows: Array[Dictionary] = await _play(130, {"jump": [[10, 34], [38, 90]]}, ["sigh"])
	var top: float = FLOOR_Y
	for r: Dictionary in rows:
		top = minf(top, float(r["y"]))
	assert_float(FLOOR_Y - top).override_failure_message("apex %.1f px" % (FLOOR_Y - top)).is_greater(132.0)


func test_the_shrine_works_again_after_the_relic_is_switched_off_and_you_step_away() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var shrine: Shrine = s["shrine"]
	var cer: UnlockCeremony = s["cer"]
	await get_tree().physics_frame
	hero.global_position.x = 60.0
	for i: int in 200:
		await get_tree().physics_frame
	assert_bool(hero.relics.has(&"sigh")).is_true()
	assert_bool(shrine.spent).is_true()
	hero.relics.set_on(&"sigh", false)  # the F2 menu
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(shrine.spent).is_true()  # still standing on it: no instant re-trigger
	hero.global_position.x = -200.0
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(shrine.spent).is_false()
	hero.global_position.x = 60.0
	for i: int in 200:
		await get_tree().physics_frame
	assert_bool(hero.relics.has(&"sigh")).is_true()  # the ceremony ran a second time
	assert_bool(cer.done).is_true()


# ------------------------------------------------------------------ the double jump has a sound (review round 1)
func test_each_air_jump_asks_for_its_sound_once() -> void:
	_arena()
	await get_tree().physics_frame
	var before: int = BottledSigh.plays
	await _play(120, TWO_JUMPS)
	assert_int(BottledSigh.plays - before).is_equal(1)
	assert_str(MoveRunner.sfx_path(BottledSigh.SFX_JUMP)).is_not_empty()


# ------------------------------------------------------------------ one owner per input lock (review round 1)
func _menu_for(hero: Hero) -> LabMenu:
	var menu: LabMenu = LabMenu.new()
	menu.hero = hero
	hero.get_parent().add_child(menu)
	return menu


func test_closing_f2_while_the_name_card_is_up_keeps_the_input_off_until_the_card_closes() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var cer: UnlockCeremony = s["cer"]
	var menu: LabMenu = _menu_for(hero)
	var bridge: Node = get_tree().root.get_node("Bridge")
	await get_tree().physics_frame
	bridge.call("play", MoveKit.tape(260, {"move_right": [[2, 40]]}, {"relics": []}))
	var toggled: bool = false
	var leaked: int = 0
	while bridge.get("playing"):
		await get_tree().physics_frame
		if cer.card_visible and not toggled and cer.frame - UnlockCeremony.CARD_AT_F >= 20:
			menu.set_open(true)
			menu.set_open(false)  # F2 open, F2 close, both while the card is up
			toggled = true
		if cer.card_visible and hero.input.enabled:
			leaked += 1
	assert_bool(toggled).is_true()
	assert_int(leaked).override_failure_message("input was on %d frames while the card was up" % leaked).is_equal(0)
	assert_bool(hero.input.enabled).is_true()  # the card closed: input is back
	assert_bool(hero.input.is_locked()).is_false()
	menu.queue_free()


func test_a_card_that_closes_while_f2_is_open_leaves_the_input_off_until_f2_closes() -> void:
	var s: Dictionary = _ceremony_setup()
	var hero: Hero = s["hero"]
	var cer: UnlockCeremony = s["cer"]
	var menu: LabMenu = _menu_for(hero)
	var bridge: Node = get_tree().root.get_node("Bridge")
	await get_tree().physics_frame
	bridge.call("play", MoveKit.tape(260, {"move_right": [[2, 40]]}, {"relics": []}))
	var opened: bool = false
	var guard: int = 0  # a frame guard: a paused tree stops the tape, and this loop must never spin forever (Day 02: it did)
	while bridge.get("playing") and guard < 600:
		guard += 1
		await get_tree().physics_frame
		if cer.card_visible and not opened and cer.frame - UnlockCeremony.CARD_AT_F >= 20:
			menu.set_open(true)
			get_tree().paused = false  # since Day 01 the playtest menu pauses the game; this test is about the LOCKS, so the card keeps running behind it
			opened = true
	assert_int(guard).override_failure_message("the tape never finished (the tree stayed paused?)").is_less(600)
	assert_bool(cer.done).is_true()  # the card closed and the relic is on ...
	assert_bool(hero.relics.has(&"sigh")).is_true()
	assert_bool(hero.input.enabled).override_failure_message("the card closing switched on the input under an open menu").is_false()
	assert_bool(hero.input.is_locked(&"menu")).is_true()
	menu.set_open(false)
	assert_bool(hero.input.enabled).is_true()
	menu.queue_free()


# ------------------------------------------------------------------ Day 01: the proving slab on Classic
## Day 01: the Classic jump (98.8 px) plus a mantle reached the old 9-tile slab without the double jump (mantle at f32), so the slab
## went up one tile (160 px, tools/make_lab_map.py). Same keys in the real lab on Classic: with the Bottled Sigh the hero stands on the
## slab (y 288), without it he never mantles and ends on the floor.
func _lab_run(tape_name: String) -> Array[Dictionary]:
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", Bridge.load_tape("res://tests/tapes/relic/%s.json" % tape_name))
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	while bridge.get("playing"):
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		rows.append(r["Hero"] as Dictionary)
	get_tree().root.remove_child(lab)
	lab.queue_free()
	return rows


func test_on_classic_only_the_double_jump_reaches_the_slab() -> void:
	var rows: Array[Dictionary] = await _lab_run("relic_sigh_classic")
	var last: Dictionary = rows[rows.size() - 1]
	assert_str(String(last["preset"])).is_equal("classic")
	assert_int(int(last["dj"])).is_equal(1)
	assert_float(float(last["y"])).override_failure_message("ended at y %.1f" % float(last["y"])).is_equal_approx(288.0, 1.0)
	assert_bool(bool(last["floor"])).is_true()
	var control: Array[Dictionary] = await _lab_run("relic_sigh_classic_control")
	assert_int(MoveKit.count_state(control, "mantle")).is_equal(0)
	assert_float(float(control[control.size() - 1]["y"])).is_equal_approx(FLOOR_Y, 1.0)
