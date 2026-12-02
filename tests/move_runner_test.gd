extends GdUnitTestSuite
## MoveRunner + AttackData + Hitbox/Hurtbox tests (night 01 block C):
##  - interrupt on EVERY frame of EVERY attack: 0 lingering hitbox frames, no FX left running
##  - hit-stop pauses BOTH entities for the Demo 2 formula
##  - FX spawn within 2 px of the socket in both facings
##  - cancel windows, one hit per activation, the validator accepts every shipped AttackData

const ATTACK_DIR: String = "res://data/attacks/"


class StubActor extends Actor:
	var runner: MoveRunner

	func _tick() -> void:
		if runner != null:
			runner.tick()


var _effects: Node2D
var _drawings: Array[String] = []


func before_test() -> void:
	_effects = auto_free(Node2D.new())
	_effects.name = "Effects"
	_effects.add_to_group(FxSpawner.FX_GROUP)
	add_child(_effects)
	_drawings.clear()
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F: this suite pins Run 27's hits (F2 FEEL > R28 CRUNCH OFF); the crunch is tests/r28_f_crunch_test.gd


func after_test() -> void:
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the default (ON) for the suites after this one


func _attacks() -> Array[AttackData]:
	var out: Array[AttackData] = []
	for f: String in DirAccess.get_files_at(ATTACK_DIR):
		if f.get_extension() == "tres":
			var d: AttackData = load(ATTACK_DIR + f) as AttackData
			if d != null:
				out.append(d)
	return out


## A stub attacker with a hitbox and a runner wired like the hero's (socket = chest height in front).
func _rig(facing: int, at: Vector2 = Vector2(100, 200)) -> Dictionary:
	var actor: StubActor = auto_free(StubActor.new())
	actor.facing = facing
	actor.position = at
	add_child(actor)
	var hb: Hitbox = Hitbox.new()
	actor.add_child(hb)
	var runner: MoveRunner = MoveRunner.new()
	runner.actor = actor
	runner.hitbox = hb
	runner.tuning = TuningData.new()
	runner.socket_cb = func(n: StringName) -> Vector2:
		var off: Vector2 = Vector2(30.0, -34.0) if n == &"weapon_tip" else Vector2(8.0, -26.0)
		return actor.global_position + Vector2(off.x * float(actor.facing), off.y)
	runner.drawing_cb = func(anim: StringName, i: int) -> void: _drawings.append("%s:%d" % [anim, i])
	runner.release_cb = func() -> void: _drawings.append("release")
	runner.has_anim_cb = func(_a: StringName) -> bool: return false
	actor.runner = runner
	return {"actor": actor, "runner": runner, "hitbox": hb}


func _dummy(at: Vector2, hp_log: Array[int]) -> StubActor:
	var d: StubActor = auto_free(StubActor.new())
	d.position = at
	add_child(d)
	var hurt: Hurtbox = Hurtbox.new()
	hurt.team = &"enemy"
	hurt.rect = Rect2(-10, -40, 20, 40)
	hurt.actor = d
	hurt.on_hit = func(info: HitInfo) -> bool:
		hp_log.append(info.damage)
		return true
	d.add_child(hurt)
	return d


## Effects in the Effects layer that are still going to be drawn or heard (not freed, not queued to be), NOT counting
## looping ones: a looping effect is attached to its move (the bow's draw charge, the palm rune) and exit() always stops it.
func _alive_fx() -> int:
	var n: int = 0
	for c: Node in _effects.get_children():
		if c is AudioStreamPlayer:
			continue  # Run 05: the pooled sound players live under Effects too; a whoosh that already played is not an effect to cancel
		if not c.is_queued_for_deletion() and not _is_looping(c):
			n += 1
	return n


func _alive_loops() -> int:
	var n: int = 0
	for c: Node in _effects.get_children():
		if not c.is_queued_for_deletion() and _is_looping(c):
			n += 1
	return n


func _is_looping(c: Node) -> bool:
	var a: AnimatedSprite2D = c as AnimatedSprite2D
	return a != null and a.sprite_frames != null and a.sprite_frames.get_animation_loop(a.animation)


func _clear_fx() -> void:
	for c: Node in _effects.get_children():
		c.free()


## NOTE on `lingering_frames`: exit() deactivates the hitbox BEFORE Hitbox.audit() ever runs again, so the
## lingering sum below is vacuous on its own. The direct `hb.active` checks (right after exit() and 4 ticks
## later) carry this test; the sum stays as a cheap second net for a runner that re-arms the box.
func test_interrupt_on_every_frame_of_every_attack_leaves_no_hitbox_and_no_uncontacted_fx() -> void:
	var checked: int = 0
	var lingering: int = 0
	var fx_cases: int = 0
	for d: AttackData in _attacks():
		for f: int in d.total_f():
			_clear_fx()
			var rig: Dictionary = _rig(1)
			var runner: MoveRunner = rig["runner"]
			var hb: Hitbox = rig["hitbox"]
			runner.start(d, 1)
			while runner.running and runner.frame < f:
				runner.tick()
			assert_bool(runner.running).override_failure_message("%s ended before frame %d" % [d.id, f]).is_true()
			var spawned: int = runner.fx_log.size()
			var alive_before: int = _alive_fx()
			runner.exit()
			assert_int(_alive_loops()).override_failure_message("%s: a looping effect kept playing after exit() at frame %d" % [d.id, f]).is_equal(0)
			# no effect of this move whose contact (the first active frame) has not come may keep playing
			if f < d.first_active_f():
				assert_int(_alive_fx()).override_failure_message("%s: %d effect(s) left playing after exit() at frame %d, before contact (frame %d)" % [d.id, _alive_fx(), f, d.first_active_f()]).is_equal(0)
				if spawned > 0:
					fx_cases += 1
			else:
				assert_int(_alive_fx()).override_failure_message("%s: effects that already made contact must play on (%d of %d)" % [d.id, _alive_fx(), alive_before]).is_equal(alive_before)
			assert_bool(hb.active).override_failure_message("%s: hitbox still on right after exit() at frame %d" % [d.id, f]).is_false()
			for k: int in 4:
				runner.tick()  # a dead runner must not wake the hitbox up again
			assert_bool(hb.active).override_failure_message("%s: hitbox came back after exit() at frame %d" % [d.id, f]).is_false()
			lingering += hb.lingering_frames
			assert_bool(runner.running).is_false()
			assert_that(_drawings.back()).is_equal("release")
			checked += 1
			(rig["actor"] as Node).queue_free()
	assert_int(checked).is_greater(100)
	assert_int(lingering).is_equal(0)
	assert_int(fx_cases).override_failure_message("the no-FX-left-running check never had an effect to stop").is_greater(10)


func test_hitbox_is_on_exactly_during_the_active_frames() -> void:
	for d: AttackData in _attacks():
		if d.hit_rects.is_empty():
			continue
		var rig: Dictionary = _rig(1)
		var runner: MoveRunner = rig["runner"]
		var hb: Hitbox = rig["hitbox"]
		runner.start(d, 1)
		var on_frames: Array[int] = []
		while runner.running:
			if hb.active:
				on_frames.append(runner.frame)
			runner.tick()
		var want: Array[int] = []
		for f: int in range(d.startup_f, d.startup_f + d.active_f):
			want.append(f)
		assert_array(on_frames).override_failure_message("%s: hitbox frames" % d.id).is_equal(want)
		assert_bool(hb.active).is_false()
		(rig["actor"] as Node).queue_free()


func test_hit_stop_pauses_attacker_and_victim() -> void:
	var dmg: Array[int] = []
	var rig: Dictionary = _rig(1, Vector2(100, 200))
	var actor: StubActor = rig["actor"]
	var runner: MoveRunner = rig["runner"]
	var victim: StubActor = _dummy(Vector2(124, 200), dmg)
	var d: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres") as AttackData
	var at_hit: Dictionary = {}
	runner.hit_landed.connect(func(_i: HitInfo, _v: Hurtbox, _p: Vector2) -> void:
		at_hit["a"] = actor.hitstop_f
		at_hit["v"] = victim.hitstop_f
		at_hit["a_tick"] = actor.tick
		at_hit["v_tick"] = victim.tick
		at_hit["frame"] = runner.frame)
	runner.start(d, 1)
	var guard: int = 0
	while at_hit.is_empty() and guard < 60:
		await get_tree().physics_frame
		guard += 1
	assert_int(dmg.size()).is_equal(1)
	# Run 04B B1: IMPACT TIERS (default ON) fill the freeze, both sides; with the switch off it is Run 03's formula scaled by weapon (F2 HITS)
	var want: int = Impact.hitstop(Impact.tier_of(d), d.type) if Impact.enabled() else HitFeel.hitstop(TuningData.new().hitstop_frames(float(d.damage), d.hitstop_tier), d.type)
	assert_int(int(at_hit["a"])).override_failure_message("attacker hit-stop").is_equal(want)
	assert_int(int(at_hit["v"])).override_failure_message("victim hit-stop").is_equal(want)
	# both stay frozen for the hit-stop, then both carry on (+-1 frame for where the awaited frame falls)
	var frozen: int = 0
	while actor.tick == int(at_hit["a_tick"]) and frozen < 60:
		await get_tree().physics_frame
		frozen += 1
	assert_int(frozen).override_failure_message("attacker frozen for %d frames, expected %d" % [frozen, want]).is_between(want, want + 1)
	assert_int(runner.frame).override_failure_message("the runner kept counting during hit-stop").is_equal(int(at_hit["frame"]) + (1 if actor.tick > int(at_hit["a_tick"]) else 0))
	while victim.tick == int(at_hit["v_tick"]) and frozen < 90:
		await get_tree().physics_frame
		frozen += 1
	assert_int(frozen).override_failure_message("the victim froze for %d frames, expected about %d" % [frozen, want]).is_between(want, want + 2)


func test_one_hit_per_activation() -> void:
	var dmg: Array[int] = []
	var rig: Dictionary = _rig(1)
	var runner: MoveRunner = rig["runner"]
	_dummy(Vector2(124, 200), dmg)
	var d: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres") as AttackData
	runner.start(d, 1)
	while runner.running:
		runner.tick()
	assert_int(dmg.size()).is_equal(1)
	assert_int(dmg[0]).is_equal(d.damage)


func test_nothing_hit_behind_the_hero_and_mirrored_when_facing_left() -> void:
	var front: Array[int] = []
	var back: Array[int] = []
	var rig: Dictionary = _rig(-1)
	var runner: MoveRunner = rig["runner"]
	_dummy(Vector2(76, 200), front)  # left of the hero (x 100): in front when facing left
	_dummy(Vector2(124, 200), back)  # right of the hero: behind
	runner.start(load(ATTACK_DIR + "ferrum_slash_1.tres") as AttackData, -1)
	while runner.running:
		runner.tick()
	assert_int(front.size()).is_equal(1)
	assert_int(back.size()).is_equal(0)


func test_fx_spawns_within_2px_of_the_socket_in_both_facings() -> void:
	for facing: int in [1, -1]:
		for d: AttackData in _attacks():
			# Run 05: a move with an arc sheet (F2 ARCS ON) draws that instead of its old slash sheet, at arc_frame()
			var fid: StringName = d.arc_fx if (d.arc_fx != &"" and FxSpawner.has_fx(d.arc_fx)) else d.fx_id
			var spawn_f: int = d.arc_frame() if fid == d.arc_fx else d.fx_spawn_frame()
			if fid == &"" or not FxSpawner.has_fx(fid):
				continue
			_clear_fx()
			var rig: Dictionary = _rig(facing)
			var runner: MoveRunner = rig["runner"]
			var actor: Actor = rig["actor"]
			runner.start(d, facing)
			while runner.running:
				runner.tick()
			var logged: Array[Dictionary] = runner.fx_log.filter(func(e: Dictionary) -> bool: return e["id"] == fid)
			assert_int(logged.size()).override_failure_message("%s spawned its fx %d times" % [d.id, logged.size()]).is_equal(1)
			var e: Dictionary = logged[0]
			var sock: Vector2 = actor.global_position + Vector2((8.0 if d.fx_socket != &"weapon_tip" else 30.0) * float(facing), -26.0 if d.fx_socket != &"weapon_tip" else -34.0)
			sock += Vector2(d.fx_offset.x * float(facing), d.fx_offset.y)
			assert_float((e["pos"] as Vector2).distance_to(sock)).override_failure_message("%s facing %d: fx %.1f px from the socket" % [d.id, facing, (e["pos"] as Vector2).distance_to(sock)]).is_less_equal(2.0)
			assert_int(int(e["frame"])).is_equal(spawn_f)
			# the REAL sprite in the Effects layer: where its pivot pixel really is on screen (flip_h mirrors the
			# pivot column, so the on-screen pivot sits 1 px left of global_position when mirrored: that is the
			# "about 1 px" the zero-mixel offset trick costs and it stays inside the 2 px budget)
			var sprite: AnimatedSprite2D = null
			for c: Node in _effects.get_children():
				if c is AnimatedSprite2D and String(c.name).begins_with(String(fid)):
					sprite = c as AnimatedSprite2D
			assert_object(sprite).override_failure_message("%s: no '%s' sprite in the Effects layer" % [d.id, fid]).is_not_null()
			var entry: Dictionary = FxSpawner.fx_entry(fid)
			var piv: Array = entry["pivot"]
			var size: Array = entry["size"]
			var pivot_col: float = float(int(size[0]) - 1 - int(piv[0])) if sprite.flip_h else float(int(piv[0]))
			var seen: Vector2 = sprite.global_position + sprite.offset + Vector2(pivot_col, float(int(piv[1])))
			assert_float(seen.distance_to(sock)).override_failure_message("%s facing %d: the sprite's pivot pixel is %.1f px from the socket" % [d.id, facing, seen.distance_to(sock)]).is_less_equal(2.0)
			assert_vector(sprite.scale).is_equal(Vector2.ONE)
			assert_float(sprite.rotation).is_equal(0.0)
			(rig["actor"] as Node).queue_free()
	# and the sprites really landed in /World/Effects (the fx layer), at scale 1, never rotated
	var nodes: Array[Node] = _effects.get_children().filter(func(n: Node) -> bool: return n is AnimatedSprite2D)
	assert_int(nodes.size()).is_greater(0)
	for n: Node in nodes:
		var s: AnimatedSprite2D = n as AnimatedSprite2D
		assert_vector(s.scale).is_equal(Vector2.ONE)
		assert_float(s.rotation).is_equal(0.0)


func test_parry_success_is_driven_by_attack_data() -> void:
	var d: AttackData = load(ATTACK_DIR + "ferrum_parry.tres") as AttackData
	assert_bool(d.is_parry()).is_true()
	var rig: Dictionary = _rig(1)
	var actor: StubActor = rig["actor"]
	var runner: MoveRunner = rig["runner"]
	var shooter: StubActor = auto_free(StubActor.new())
	add_child(shooter)
	var info: HitInfo = HitInfo.new()
	info.attacker = shooter
	info.contact = Vector2(130, 174)
	runner.start(d, 1)
	runner.parry_success(info, actor.global_position)
	assert_int(actor.hitstop_f).override_failure_message("the parrier's hit-stop is AttackData.parry_hitstop_f").is_equal(d.parry_hitstop_f)
	assert_int(shooter.hitstop_f).is_equal(d.parry_hitstop_f)
	var flash: Node = null
	for c: Node in _effects.get_children():
		if String(c.name).begins_with(String(d.parry_fx_id)):
			flash = c
	assert_object(flash).override_failure_message("parry_fx_id '%s' did not spawn" % d.parry_fx_id).is_not_null()
	assert_vector((flash as Node2D).global_position).is_equal(info.contact.round())


func test_cancel_windows_follow_attack_data() -> void:
	var d: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres") as AttackData
	var rig: Dictionary = _rig(1)
	var runner: MoveRunner = rig["runner"]
	runner.start(d, 1)
	var chain_from: int = -1
	var dash_from: int = -1
	while runner.running:
		if chain_from < 0 and runner.can_chain():
			chain_from = runner.frame
		if dash_from < 0 and runner.can_dash_cancel():
			dash_from = runner.frame
		runner.tick()
	assert_int(chain_from).is_equal(d.cancel_from_f)
	assert_int(dash_from).is_equal(d.dash_cancel_from_f)


func test_every_attack_passes_the_validator() -> void:
	for d: AttackData in _attacks():
		var problems: Array[String] = AttackValidator.validate(d)
		assert_array(problems).override_failure_message("%s: %s" % [d.id, "; ".join(problems)]).is_empty()


func test_validator_catches_bad_data() -> void:
	var d: AttackData = AttackData.new()
	d.id = &"bad"
	d.startup_f = 5
	d.active_f = 2
	d.recovery_f = 5
	d.hit_rects = [Rect2(0, -40, 30, 30), Rect2(0, -40, 30, 30), Rect2(0, -40, 30, 30)]  # 3 rects for 2 active frames
	d.fx_id = &"no_such_effect"
	d.fx_socket = &"nowhere"
	d.cancel_from_f = 99
	d.next_id = &"missing_move"
	var problems: String = " | ".join(AttackValidator.validate(d))
	assert_str(problems).contains("hit_rects")
	assert_str(problems).contains("no_such_effect")
	assert_str(problems).contains("nowhere")
	assert_str(problems).contains("cancel_from_f")
	assert_str(problems).contains("missing_move")


func test_validator_enforces_colour_meaning_and_offset_notes() -> void:
	var d: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres").duplicate() as AttackData
	d.type = &"sagitta"  # a Sagitta move that still shows Ferrum crimson
	d.impact_fx_id = &""  # sagitta's own impact is fine, the Ferrum arc is not
	var problems: String = " | ".join(AttackValidator.validate(d, false))
	assert_str(problems).contains("ferrum-coloured")
	var e: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres").duplicate() as AttackData
	e.fx_offset = Vector2(9, 0)
	e.fx_offset_note = ""
	assert_str(" | ".join(AttackValidator.validate(e, false))).contains("fx_offset")
	e.fx_offset = Vector2(20, 0)
	e.fx_offset_note = "because"
	assert_str(" | ".join(AttackValidator.validate(e, false))).contains("over 16 px")


## The locked Ferrum table (Day 01, V3_DAY_01.md 2: 20 / 22 / 28 f, a 3 f wind-up, the blade live 9-10 f; the air, up and
## parry moves keep their Night 01 numbers). A data edit in make_attacks.py that changes any of these fails here.
func test_ferrum_data_matches_the_locked_kickoff_table() -> void:
	var table: Dictionary = {
		"ferrum_slash_1": [3, 9, 8],
		"ferrum_slash_2": [3, 10, 9],
		"ferrum_slash_3": [3, 10, 15],
		"ferrum_air_slash": [5, 3, 12],
		"ferrum_up_slash": [6, 4, 14],
		"ferrum_parry": [0, 14, 14],  # Night 02 A3: 6 perfect + 8 late frames, then the 14 f whiff recovery
	}
	for id: String in table.keys():
		var d: AttackData = load(ATTACK_DIR + id + ".tres") as AttackData
		assert_object(d).override_failure_message("missing data/attacks/%s.tres" % id).is_not_null()
		var want: Array = table[id] as Array
		var got: Array = [d.startup_f, d.active_f, d.recovery_f]
		assert_array(got).override_failure_message("%s startup/active/recovery is %s, locked table says %s" % [id, got, want]).is_equal(want)
	# the sword never moves the hero: no lunge, no carried speed, on every Ferrum slash
	for id: String in ["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3", "ferrum_air_slash", "ferrum_up_slash", "ferrum_pogo"]:
		var m: AttackData = load(ATTACK_DIR + id + ".tres") as AttackData
		assert_str(String(m.move_mode)).override_failure_message("%s move_mode %s" % [id, m.move_mode]).is_equal("free")
		assert_float(m.move_speed_px_s).is_equal(0.0)
	# slash 1 and 2 chain on their last frame (a held button: the next swing shows on the next frame), slash 3 repeats on its last
	for id: String in ["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3"]:
		var c: AttackData = load(ATTACK_DIR + id + ".tres") as AttackData
		assert_int(c.repeat_frame()).override_failure_message("%s repeats on frame %d" % [id, c.repeat_frame()]).is_equal(c.total_f() - 1)
		# Run 05 B2: a rect per active frame that follows the arc sheet's own pixels (up to one per sheet frame, a sheet frame lasts 2 ticks); the blade is live 9-10 frames
		var distinct: Array[Rect2] = []
		for r: Rect2 in c.hit_rects:
			if not distinct.has(r):
				distinct.append(r)
		assert_int(distinct.size()).is_between(3, c.active_f)
		assert_int(c.active_f).is_between(9, 10)
	# the up slash and the pogo are base moves with their own inputs
	assert_str(String((load(ATTACK_DIR + "ferrum_up_slash.tres") as AttackData).input_kind)).is_equal("up_attack")
	assert_bool((load(ATTACK_DIR + "ferrum_pogo.tres") as AttackData).pogo).is_true()


const MIRROR_LOG: String = "res://proofs/n1/motion_check/mirror_log.json"


## Runs `d` once facing `facing` and returns what tools/motion_check.py needs to judge the mirror: the effect's on-screen
## pivot pixel centre (relative to the actor) and the world hit rect of every active frame (relative to the actor).
func _mirror_sample(d: AttackData, facing: int) -> Dictionary:
	_clear_fx()
	var rig: Dictionary = _rig(facing)
	var runner: MoveRunner = rig["runner"]
	var actor: Actor = rig["actor"]
	var hb: Hitbox = rig["hitbox"]
	runner.start(d, facing)
	var rects: Array = []
	while runner.running:
		runner.tick()
		if hb.active:
			var gr: Rect2 = hb.global_rect()
			rects.append([gr.position.x - actor.global_position.x, gr.position.y - actor.global_position.y, gr.size.x, gr.size.y])
	var out: Dictionary = {"rects": rects, "fx": null}
	if d.fx_id != &"" and FxSpawner.has_fx(d.fx_id):
		for c: Node in _effects.get_children():
			if c is AnimatedSprite2D and String(c.name).begins_with(String(d.fx_id)):
				var sprite: AnimatedSprite2D = c as AnimatedSprite2D
				var entry: Dictionary = FxSpawner.fx_entry(d.fx_id)
				var piv: Array = entry["pivot"]
				var size: Array = entry["size"]
				var col: float = float(int(size[0]) - 1 - int(piv[0])) if sprite.flip_h else float(int(piv[0]))
				var seen: Vector2 = sprite.global_position + sprite.offset + Vector2(col, float(int(piv[1]))) + Vector2(0.5, 0.5)
				out["fx"] = {"pivot": [seen.x - actor.global_position.x, seen.y - actor.global_position.y], "flip": sprite.flip_h}
				break
	(rig["actor"] as Node).queue_free()
	return out


## Facing left must mirror the effect's pivot and every hit rect of facing right (night doc 12.1: facing left mirrors
## every socket, hitbox and effect). The numbers are written to MIRROR_LOG: tools/motion_check.py reads them, and
## without them its mirror column stays grey instead of green.
func test_facing_left_mirrors_the_effect_and_every_hit_rect_and_writes_the_motion_check_log() -> void:
	var mlog: Dictionary = {"schema": 1, "attacks": {}}
	var measured: int = 0
	for d: AttackData in _attacks():
		var r: Dictionary = _mirror_sample(d, 1)
		var l: Dictionary = _mirror_sample(d, -1)
		var rr: Array = r["rects"] as Array
		var lr: Array = l["rects"] as Array
		assert_int(lr.size()).override_failure_message("%s: %d active rects facing right, %d facing left" % [d.id, rr.size(), lr.size()]).is_equal(rr.size())
		for k: int in rr.size():
			var a: Array = rr[k] as Array
			var b: Array = lr[k] as Array
			var want_x: float = -(float(a[0]) + float(a[2]))
			assert_float(absf(float(b[0]) - want_x)).override_failure_message("%s rect %d: facing left x %.1f, mirror of facing right is %.1f" % [d.id, k, float(b[0]), want_x]).is_less_equal(1.0)
			assert_float(absf(float(b[1]) - float(a[1]))).is_less_equal(1.0)
			assert_float(absf(float(b[2]) - float(a[2]))).is_less_equal(1.0)
			assert_float(absf(float(b[3]) - float(a[3]))).is_less_equal(1.0)
		var rf: Variant = r["fx"]
		var lf: Variant = l["fx"]
		assert_bool((rf == null) == (lf == null)).override_failure_message("%s: effect present for one facing only" % d.id).is_true()
		if rf != null:
			var pr: Array = (rf as Dictionary)["pivot"] as Array
			var pl: Array = (lf as Dictionary)["pivot"] as Array
			assert_float(absf(float(pl[0]) + float(pr[0]))).override_failure_message("%s: effect pivot x %.1f facing right, %.1f facing left (should be opposite)" % [d.id, float(pr[0]), float(pl[0])]).is_less_equal(1.0)
			assert_float(absf(float(pl[1]) - float(pr[1]))).is_less_equal(1.0)
			measured += 1
		(mlog["attacks"] as Dictionary)[String(d.id)] = {"right": r, "left": l}
	assert_int(measured).is_greater(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MIRROR_LOG.get_base_dir()))  # Run 54 lead (seed 10): a sparse worktree has no proofs/: the log's folder is made, so the suite runs in a lane's worktree too
	var f: FileAccess = FileAccess.open(MIRROR_LOG, FileAccess.WRITE)
	assert_object(f).is_not_null()
	f.store_string(JSON.stringify(mlog, "\t", true) + "\n")
	f.close()


## fx_lead_f: a moving move's effect spawns where the hero will be (review round 2, item 2). Day 01: no shipped Ferrum move
## carries speed any more (the dash slash adds none), so the mechanism is pinned on a synthetic keep move at 840 px/s.
func test_fx_lead_puts_a_moving_moves_effect_ahead_by_the_predicted_travel() -> void:
	var shipped: AttackData = load(ATTACK_DIR + "ferrum_dash_slash.tres") as AttackData
	assert_int(shipped.fx_lead_f).override_failure_message("the dash slash adds no speed, so it needs no lead").is_equal(0)
	assert_str(String(shipped.move_mode)).is_equal("free")
	var d: AttackData = shipped.duplicate() as AttackData
	d.move_mode = &"keep"
	d.move_from_f = 0
	d.move_to_f = 8
	d.fx_lead_f = 5
	assert_float(d.fx_lead_px(840.0, 0)).is_equal_approx(70.0, 0.01)
	assert_float(d.fx_lead_px(0.0, 0)).is_equal_approx(0.0, 0.01)
	for facing: int in [1, -1]:
		_clear_fx()
		var rig: Dictionary = _rig(facing)
		var runner: MoveRunner = rig["runner"]
		var actor: Actor = rig["actor"]
		actor.velocity.x = 840.0 * float(facing)
		runner.start(d, facing)
		while runner.running:
			runner.tick()
		var logged: Array[Dictionary] = runner.fx_log.filter(func(e: Dictionary) -> bool: return e["id"] == d.fx_id)
		assert_int(logged.size()).is_equal(1)
		var sock: Vector2 = actor.global_position + Vector2((8.0 + d.fx_offset.x + 70.0) * float(facing), -26.0 + d.fx_offset.y)
		var got: Vector2 = logged[0]["pos"] as Vector2
		assert_float(got.distance_to(sock)).override_failure_message("facing %d: effect at %s, expected %s (socket + 70 px lead)" % [facing, got, sock]).is_less_equal(1.0)
