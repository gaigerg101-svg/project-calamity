extends GdUnitTestSuite
## Rampart Sigil (night doc 9.1.1), measured on the real hero from Bridge tape logs. Every case has a control without the
## relic: the numbers prove the relic changes the dash, not that the arena is friendly. Row i = the hero after tick i;
## a dash pressed on frame 20 shows state "dash" on row 20.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Projectile.clear_pool()


func _arena(relics: Array = ["rampart"]) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	_hero.relics.set_from(relics)
	return _hero


func _play(length: int, holds: Dictionary, relics: Array = ["rampart"]) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds, {"relics": relics}))


func _dash_rows(rows: Array[Dictionary]) -> Array[int]:
	var out: Array[int] = []
	for i: int in rows.size():
		if rows[i]["state"] == "dash":
			out.append(i)
	return out


func _effects() -> Node:
	return _hero.get_parent().get_node("Effects")


## Counts the pixelfx sprites the Effects layer receives by name (they free themselves when their animation ends).
var _spawned: Dictionary[String, int] = {}


func _watch_fx() -> void:
	_spawned.clear()
	_effects().child_entered_tree.connect(func(c: Node) -> void:
		var key: String = c.name.rstrip("0123456789@")
		_spawned[key] = int(_spawned.get(key, 0)) + 1)


func _fx_named(id: String) -> int:
	return int(_spawned.get(id, 0))


# ------------------------------------------------------------------ the relic set and the tape header
func test_a_tape_sets_the_relics_and_the_log_header_names_them() -> void:
	var hero: Hero = _arena([])
	assert_array(hero.relics.ids_on()).is_empty()
	var rows: Array[Dictionary] = await _play(6, {}, ["rampart", "sigh"])
	assert_bool(hero.relics.has(&"rampart")).is_true()
	assert_bool(hero.has_double_jump).is_true()  # the old name still works: it reads the relic set
	assert_str(String(rows[3]["rel"])).is_equal("rampart,sigh")
	var bridge: Node = get_tree().root.get_node("Bridge")
	assert_array(bridge.call("active_relics") as Array).is_equal(["rampart", "sigh"])
	assert_array((bridge.call("header") as Dictionary)["relics"] as Array).is_equal(["rampart", "sigh"])
	await _play(4, {}, [])
	assert_array(hero.relics.ids_on()).is_empty()


# ------------------------------------------------------------------ invulnerable for the whole dash
func test_ram_is_invulnerable_for_the_whole_dash_the_control_only_4_frames() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(60, {"dash": [[20, 22]], "move_right": [[20, 60]]})
	var d: Array[int] = _dash_rows(rows)
	assert_int(d.size()).is_between(6, 10)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	for i: int in d:
		assert_bool(rows[i]["inv"]).override_failure_message("row %d (dash frame %d) not invulnerable" % [i, i - d[0]]).is_true()
	assert_bool(rows[d[-1] + 2]["inv"]).is_false()  # it ends with the dash
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_arena([])
	var ctl: Array[Dictionary] = await _play(60, {"dash": [[20, 22]], "move_right": [[20, 60]]}, [])
	var inv: int = 0
	for i: int in _dash_rows(ctl):
		if ctl[i]["inv"]:
			inv += 1
	assert_int(inv).is_equal(4)  # the base dash: 4 i-frames


## Request (d): every i-frame source is its own flag, so ending a dash can never clear another system's i-frames.
func test_leave_dash_does_not_clear_i_frames_another_system_set() -> void:
	var hero: Hero = _arena([])
	hero.invulnerable = true  # combat, the ceremony or a test: the "extra" source
	assert_bool(hero.extra_iframes).is_true()
	var rows: Array[Dictionary] = await _play(60, {"dash": [[20, 22]], "move_right": [[20, 60]]}, [])
	assert_bool(rows[_dash_rows(rows)[-1] + 3]["inv"]).is_true()  # the dash ended; the other system's flag is still up
	hero.invulnerable = false
	assert_bool(hero.invulnerable).is_false()
	assert_bool(hero.dash_iframes).is_false()
	assert_bool(hero.ram_iframes).is_false()


# ------------------------------------------------------------------ projectiles
func _shot(kind: StringName, hero: Hero, ahead_px: float) -> Projectile:
	return Projectile.spawn(get_tree(), kind, hero.global_position + Vector2(ahead_px, -26.0), Vector2(-2.0, 0.0), 1, null)


func test_ram_blocks_red_and_gold_shots_that_the_plain_dash_takes() -> void:
	for kind: StringName in [&"red", &"gold"]:
		var hero: Hero = _arena()
		await get_tree().physics_frame
		var shot: Projectile = _shot(kind, hero, 130.0)  # first touch about frame 8 of the dash: after the 4 i-frames
		_watch_fx()
		await _play(40, {"dash": [[4, 6]], "move_right": [[4, 40]]})
		assert_int(hero.hp).override_failure_message("%s: the ram let a shot through" % kind).is_equal(5)
		assert_bool(shot.active).is_false()
		assert_int(hero.rampart.blocked).is_equal(1)
		assert_int(_fx_named("relic_shield_block")).is_greater(0)  # the pixelfx shield-block at the block point
		MoveKit.drop(_hero)
		Projectile.clear_pool()
		await get_tree().physics_frame  # the old world is gone before the next one takes the name "World"
		await get_tree().physics_frame
		# control: no relic, the same shot, the same dash: it lands (i-frames are only 4 frames)
		var ctl: Hero = _arena([])
		await get_tree().physics_frame
		var shot2: Projectile = _shot(kind, ctl, 130.0)
		await _play(40, {"dash": [[4, 6]], "move_right": [[4, 40]]}, [])
		assert_int(ctl.hp).override_failure_message("%s control: expected the shot to land" % kind).is_equal(4)
		assert_bool(shot2.active).is_false()
		MoveKit.drop(_hero)
		Projectile.clear_pool()


func test_a_shot_that_is_not_in_the_way_is_not_blocked() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var behind: Projectile = _shot(&"red", hero, -400.0)  # flies away from the hero
	behind.vel = Vector2(-2.0, 0.0)
	await _play(30, {"dash": [[4, 6]], "move_right": [[4, 30]]})
	assert_int(hero.rampart.blocked).is_equal(0)
	assert_bool(behind.active).is_true()


## A projectile class with its own block(): the ram calls it instead of despawn().
class BlockableShot:
	extends Node2D
	var active: bool = true
	var half: float = 3.0
	var team: StringName = &"enemy"
	var blocked_by: Node = null

	func _ready() -> void:
		add_to_group(&"projectile")

	func block(by: Node) -> void:
		blocked_by = by
		active = false


func test_the_ram_calls_block_when_a_shot_has_it() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var s: BlockableShot = BlockableShot.new()
	hero.get_parent().add_child(s)
	s.global_position = hero.global_position + Vector2(80.0, -26.0)
	await _play(30, {"dash": [[4, 6]], "move_right": [[4, 30]]})
	assert_object(s.blocked_by).is_same(hero)
	assert_bool(s.active).is_false()


# ------------------------------------------------------------------ cracked walls
func _wall(hero: Hero, ahead_px: float) -> CrackedWall:
	var w: CrackedWall = CrackedWall.new()
	w.size_px = Vector2i(32, 96)
	w.position = Vector2(hero.global_position.x + ahead_px, FLOOR_Y)
	hero.get_parent().add_child(w)
	return w


func test_ram_breaks_a_cracked_wall_and_the_dash_does_not_stop() -> void:
	var hero: Hero = _arena()
	var wall: CrackedWall = _wall(hero, 90.0)
	await get_tree().physics_frame
	_watch_fx()
	var rows: Array[Dictionary] = await _play(60, {"dash": [[4, 6]], "move_right": [[4, 60]]})
	assert_bool(wall.is_broken).is_true()
	assert_int(hero.rampart.walls_broken).is_equal(1)
	assert_float(hero.global_position.x).is_greater(wall.position.x + 16.0 + 6.0)  # carried through to the other side
	var live: int = 0
	for i: int in _dash_rows(rows):
		if int(rows[i]["hitstop"]) == 0:
			live += 1
	assert_int(live).is_between(6, 10)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov); the whole dash ran (the 3 f crunch of hit-stop repeats a row), a wall did not end it
	assert_int(_fx_named("relic_wall_debris")).is_greater(0)  # the pixelfx debris burst
	var events: Array[Dictionary] = get_tree().root.get_node("Bridge").get("events")
	assert_int(events.filter(func(e: Dictionary) -> bool: return e["kind"] == "wall_broken").size()).is_equal(1)


func test_without_the_relic_the_same_dash_stops_at_the_wall() -> void:
	var hero: Hero = _arena([])
	var wall: CrackedWall = _wall(hero, 90.0)
	await get_tree().physics_frame
	await _play(60, {"dash": [[4, 6]], "move_right": [[4, 60]]}, [])
	assert_bool(wall.is_broken).is_false()
	assert_float(hero.global_position.x).is_less(wall.position.x - 16.0)  # solid: the dash ended at its face


func test_a_broken_wall_builds_itself_again_once_you_are_west_of_it() -> void:
	var hero: Hero = _arena()
	var wall: CrackedWall = _wall(hero, 90.0)
	await get_tree().physics_frame
	await _play(50, {"dash": [[4, 6]], "move_right": [[4, 50]]})
	assert_bool(wall.is_broken).is_true()
	wall.broken_f = CrackedWall.RESPAWN_F
	await get_tree().physics_frame
	assert_bool(wall.is_broken).is_true()  # the hero is east of it: it stays open (no trapping)
	hero.global_position = Vector2(wall.position.x - 120.0, FLOOR_Y)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(wall.is_broken).is_false()


# ------------------------------------------------------------------ bumping dummies
func test_ram_bumps_a_dummy_and_the_plain_dash_does_not() -> void:
	var hero: Hero = _arena()
	var dummy: RamDummy = RamDummy.new()
	dummy.position = Vector2(100.0, FLOOR_Y)
	hero.get_parent().add_child(dummy)
	await get_tree().physics_frame
	_watch_fx()
	await _play(50, {"dash": [[4, 6]], "move_right": [[4, 50]]})
	assert_int(dummy.rams).is_equal(1)  # one bump per dash, however many ticks overlap
	assert_float(dummy.position.x - 100.0).is_greater(15.0)  # shoved forward
	assert_int(hero.rampart.bumps).is_equal(1)
	assert_int(_fx_named("relic_ram_shock")).is_equal(1)  # the shockwave at the first contact, once per dash
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ctl: Hero = _arena([])
	var d2: RamDummy = RamDummy.new()
	d2.position = Vector2(100.0, FLOOR_Y)
	ctl.get_parent().add_child(d2)
	await get_tree().physics_frame
	await _play(50, {"dash": [[4, 6]], "move_right": [[4, 50]]}, [])
	assert_int(d2.rams).is_equal(0)
	assert_float(d2.position.x).is_equal(100.0)


# ------------------------------------------------------------------ no knockback during and 10 f after
func test_no_knockback_for_10_frames_after_the_ram_and_knockback_again_later() -> void:
	var hero: Hero = _arena()
	var rows: Array[Dictionary] = await _play(50, {"dash": [[4, 6]], "move_right": [[4, 50]]})
	var last: int = _dash_rows(rows)[-1]
	assert_bool(hero.rampart.grace_active()).is_false()  # 50 frames in: long over
	# replay a short tape and hit the hero inside the grace window
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var h2: Hero = _arena()
	await get_tree().physics_frame
	await _play(4 + 8 + 6, {"dash": [[4, 6]], "move_right": [[4, 60]]})  # dash ends at tick 4 + 8; 6 f later; Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	assert_bool(h2.rampart.grace_active()).is_true()
	var vx: float = h2.velocity.x
	var hp0: int = h2.hp
	assert_bool(h2.take_hit(1, h2.global_position + Vector2(30.0, 0.0), Vector2(160.0, -120.0))).is_true()  # damage lands
	assert_int(h2.hp).is_equal(hp0 - 1)
	assert_float(h2.velocity.x).is_equal(vx)  # but nothing pushes you
	assert_float(h2.velocity.y).is_greater_equal(-0.001)  # and no pop up
	assert_int(h2.rampart.unflinched).is_equal(1)
	assert_int(last).is_greater(0)
	# 12 f later the same hit knocks back as always
	for i: int in 40:
		await get_tree().physics_frame
	assert_bool(h2.rampart.grace_active()).is_false()
	h2.velocity = Vector2.ZERO
	await get_tree().physics_frame
	h2.hurt_iframes = false  # Run 20 A: this pins the push after the ram's grace, not the hurt grace (F2 FEEL > R20 HURT I-FRAMES)
	assert_bool(h2.take_hit(1, h2.global_position + Vector2(30.0, 0.0), Vector2(160.0, -120.0))).is_true()
	assert_float(h2.velocity.x).is_equal(-160.0)
	assert_float(h2.velocity.y).is_equal(-120.0)


func test_during_the_ram_a_hit_is_refused_no_damage() -> void:
	var hero: Hero = _arena()
	await _play(10, {"dash": [[4, 6]], "move_right": [[4, 60]]})  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov): mid-dash is tick 10, not 14
	assert_str(String(hero.state)).is_equal("dash")
	var hp0: int = hero.hp
	assert_bool(hero.take_hit(1, hero.global_position + Vector2(20.0, 0.0))).is_false()
	assert_int(hero.hp).is_equal(hp0)


# ------------------------------------------------------------------ the gold trail
func test_the_ram_trail_is_not_gold_either() -> void:
	# Run 04B A5 (GG: "remove the gold thing on the dash"): the Rampart dash trail uses the weapon's colour, never the Ichor ramp
	var hero: Hero = _arena([])
	await get_tree().physics_frame
	hero.relics.set_on(&"rampart", true)
	for c: Color in hero.trail.shades_now():
		assert_bool(c.is_equal_approx(Color("e08a14")) or c.is_equal_approx(Color("ffc934")) or c.is_equal_approx(Color("fff08a"))).is_false()
	assert_bool(Rampart.DASH_START_FLASH).is_false()


# ------------------------------------------------------------------ the effects
func test_every_relic_effect_is_in_the_relic_catalog_as_a_one_shot() -> void:
	for id: StringName in [&"relic_ram_flash", &"relic_shield_block", &"relic_ram_shock", &"relic_wall_debris", &"relic_unlock_burst", &"relic_sigh_ring"]:
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(e.is_empty()).override_failure_message("%s missing from data/fx_catalog_relics.json" % id).is_false()
		assert_bool(bool(e["loop"])).override_failure_message("%s loops: it would never free itself" % id).is_false()
		assert_str(String(e["palette_ramp"])).is_equal("ichor")
		var frames: SpriteFrames = load(String(e["sprite_frames"])) as SpriteFrames
		assert_bool(frames.get_animation_loop(&"a000")).is_false()
		assert_int(frames.get_frame_count(&"a000")).is_equal(int(e["frames"]))


# ------------------------------------------------------------------ the effects read apart and stay small (review round 2)
func _content_rect(id: StringName) -> Rect2i:
	var e: Dictionary = FxSpawner.fx_entry(id)
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()  # the imported texture, not the raw file
	var size: Array = e["size"]
	var cw: int = int(size[0])
	var union: Rect2i = Rect2i()
	var first: bool = true
	for f: int in int(e["frames"]):
		var r: Rect2i = img.get_region(Rect2i(f * cw, 0, cw, int(size[1]))).get_used_rect()
		if r.size == Vector2i.ZERO:
			continue
		union = r if first else union.merge(r)
		first = false
	return union


## The opaque pixels of one frame, keyed by their offset from the pivot (so two effects spawned at one point can be compared).
func _frame_mask(id: StringName, frame: int) -> Dictionary:
	var e: Dictionary = FxSpawner.fx_entry(id)
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()  # the imported texture, not the raw file
	var size: Array = e["size"]
	var pv: Array = e["pivot"]
	var cell: Image = img.get_region(Rect2i(frame * int(size[0]), 0, int(size[0]), int(size[1])))
	var mask: Dictionary = {}
	for y: int in cell.get_height():
		for x: int in cell.get_width():
			if cell.get_pixel(x, y).a > 0.0:
				mask[Vector2i(x - int(pv[0]), y - int(pv[1]))] = true
	return mask


func test_the_shield_block_and_the_dash_start_flash_are_different_pixelfx_with_different_shapes() -> void:
	var flash: Dictionary = FxSpawner.fx_entry(&"relic_ram_flash")
	var block: Dictionary = FxSpawner.fx_entry(&"relic_shield_block")
	assert_str(String(block["pixelfx_id"])).is_not_equal(String(flash["pixelfx_id"]))
	for f: int in 4:  # the four frames of the block, against the same frame of the flash
		var a: Dictionary = _frame_mask(&"relic_ram_flash", f)
		var b: Dictionary = _frame_mask(&"relic_shield_block", f)
		var both: int = 0
		for k: Variant in a:
			if b.has(k):
				both += 1
		var iou: float = float(both) / float(a.size() + b.size() - both)
		assert_float(iou).override_failure_message("frame %d: block and flash share %.0f%% of their pixels" % [f, iou * 100.0]).is_less(0.2)  # measured 0.07 to 0.15; the old dome-on-dome block was 0.28


func test_contact_impacts_stay_inside_the_48_px_budget() -> void:
	for id: StringName in [&"relic_shield_block", &"relic_ram_shock", &"relic_sigh_ring"]:
		var r: Rect2i = _content_rect(id)
		assert_int(r.size.x).override_failure_message("%s content is %d px wide" % [id, r.size.x]).is_between(1, 48)
		assert_int(r.size.y).override_failure_message("%s content is %d px high" % [id, r.size.y]).is_between(1, 48)
		assert_str(String(FxSpawner.fx_entry(id)["kind"])).is_equal("impact")


# ------------------------------------------------------------------ a dash slash is still a ram (review round 1)
func _slash_tape(extra: Dictionary = {}) -> Dictionary:
	return MoveKit.tape(60, {"dash": [[4, 6]], "attack_a": [[6, 9]], "move_right": [[4, 60]]}, extra)


func test_a_dash_slash_breaks_a_cracked_wall_too_and_without_the_relic_it_stays_solid() -> void:
	var hero: Hero = _arena()
	var wall: CrackedWall = _wall(hero, 90.0)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), _slash_tape({"relics": ["rampart"]}))
	var broke_f: int = -1
	for e: Dictionary in (get_tree().root.get_node("Bridge").get("events") as Array[Dictionary]):
		if e["kind"] == "wall_broken":
			broke_f = int(e["f"])
	assert_int(broke_f).override_failure_message("the dash slash never broke the wall").is_greater(0)
	assert_str(String(rows[broke_f]["state"])).override_failure_message("the wall broke in state %s, not in the slash" % rows[broke_f]["state"]).is_equal("attack")
	assert_bool(wall.is_broken).is_true()
	assert_float(hero.global_position.x).is_greater(wall.position.x + 16.0)  # carried on to the far side
	# control: the same tape without the relic stops dead against the wall
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ctl: Hero = _arena([])
	var wall2: CrackedWall = _wall(ctl, 90.0)
	await get_tree().physics_frame
	await MoveKit.play(get_tree(), _slash_tape({"relics": []}))
	assert_bool(wall2.is_broken).is_false()
	assert_float(ctl.global_position.x).is_less(wall2.position.x - 16.0)


# ------------------------------------------------------------------ hit-stop and a sound at every ram contact
func _max_hitstop(rows: Array[Dictionary]) -> int:
	var m: int = 0
	for r: Dictionary in rows:
		m = maxi(m, int(r["hitstop"]))
	return m


func test_every_ram_contact_has_a_hero_hitstop_and_a_sound_and_the_files_exist() -> void:
	for sfx: StringName in [Rampart.SFX_BLOCK, Rampart.SFX_BUMP, Rampart.SFX_WALL, BottledSigh.SFX_JUMP]:
		assert_str(MoveRunner.sfx_path(sfx)).override_failure_message("%s is not in audio/sfx/" % sfx).is_not_empty()
	# a blocked shot
	var hero: Hero = _arena()
	await get_tree().physics_frame
	_shot(&"gold", hero, 130.0)
	var rows: Array[Dictionary] = await _play(40, {"dash": [[4, 6]], "move_right": [[4, 40]]})
	assert_int(hero.rampart.blocked).is_equal(1)
	assert_array(hero.rampart.sfx_log).is_equal([Rampart.SFX_BLOCK])
	assert_int(_max_hitstop(rows)).is_greater_equal(Rampart.HITSTOP_BLOCK_F - 1)
	MoveKit.drop(_hero)
	Projectile.clear_pool()
	await get_tree().physics_frame
	await get_tree().physics_frame
	# a bumped dummy
	var h2: Hero = _arena()
	var dummy: RamDummy = RamDummy.new()
	dummy.position = Vector2(100.0, FLOOR_Y)
	h2.get_parent().add_child(dummy)
	await get_tree().physics_frame
	var rows2: Array[Dictionary] = await _play(50, {"dash": [[4, 6]], "move_right": [[4, 50]]})
	assert_array(h2.rampart.sfx_log).is_equal([Rampart.SFX_BUMP])
	assert_int(_max_hitstop(rows2)).is_greater_equal(Rampart.HITSTOP_BUMP_F - 1)
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# a wall
	var h3: Hero = _arena()
	_wall(h3, 90.0)
	await get_tree().physics_frame
	var rows3: Array[Dictionary] = await _play(60, {"dash": [[4, 6]], "move_right": [[4, 60]]})
	assert_array(h3.rampart.sfx_log).is_equal([Rampart.SFX_WALL])
	assert_int(_max_hitstop(rows3)).is_greater_equal(Rampart.HITSTOP_WALL_F - 1)
	# with the relic off nothing of this happens
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var h4: Hero = _arena([])
	await get_tree().physics_frame
	var rows4: Array[Dictionary] = await _play(30, {"dash": [[4, 6]], "move_right": [[4, 30]]}, [])
	assert_array(h4.rampart.sfx_log).is_empty()
	assert_int(_max_hitstop(rows4)).is_equal(0)
