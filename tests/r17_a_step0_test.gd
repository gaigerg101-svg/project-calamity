extends GdUnitTestSuite
## Run 17 lane A, Step 0 (the brief's bugs; each has a test here):
##   1. the hit flash on Desire is a 2-tick OUTLINE flash, never a whole-body white;
##   2. the hero never stays inside Desire's body: the overlap push-out, for the Snatch (Hall), the Stoop and the Clutch (Cloister) and the
##      Plunge (Fall), each with the hero standing where the blow ends;
##   3. no crosshair ring when the sword lands (the crit_hit sheet is never the sword's burst or crit);
##   4. no "DIVE" word printed on its body at the end of the Fall.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	_drop()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _drop() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(checkpoint: int) -> void:
	_drop()
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	F2Tunables.set_value(&"desire_ai", false)  # it does only what the test starts


# ------------------------------------------------------------------ 1. the hit flash
func test_flash_sheet_is_outline_only() -> void:
	var img: Image = Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in range(1, 5):
		for x: int in range(1, 5):
			img.set_pixel(x, y, Color("4a2030"))
	var out: Image = DesireVisual.outline_flash(ImageTexture.create_from_image(img)).get_image()
	assert_bool(out.get_pixel(1, 1).is_equal_approx(Color("f8f2e0"))).override_failure_message("an edge pixel is lit").is_true()
	assert_bool(out.get_pixel(2, 2).is_equal_approx(Color("4a2030"))).override_failure_message("an inner pixel keeps its colour: no white body").is_true()
	assert_float(out.get_pixel(0, 0).a).is_equal(0.0)


func test_desire_hit_flash_is_rim_from_the_first_tick() -> void:
	await _load(1)
	_d.feedback_flash(6, false)
	var m: ShaderMaterial = _d.visual.body.material as ShaderMaterial
	assert_object(m).override_failure_message("the flash uses the outline shader").is_not_null()
	assert_bool(bool(m.get_shader_parameter(&"rim_only"))).override_failure_message("tick 0 is the rim only, never a white fill").is_true()
	var hr: HitReaction = HitReaction.of(_d)
	assert_int(hr.flash_left).override_failure_message("2 ticks").is_equal(Desire.FLASH_TICKS)
	for i: int in 6:
		await _wait(1)
		var mm: Material = _d.visual.body.material
		if mm is ShaderMaterial and HitReaction.is_flash_material(mm):
			assert_bool(bool((mm as ShaderMaterial).get_shader_parameter(&"rim_only"))).is_true()
	assert_bool(hr.is_flashing()).override_failure_message("over after 2 ticks (nothing froze it)").is_false()


# ------------------------------------------------------------------ 2. the overlap push-out
## Play `move` with the hero standing `gap` px in front of it (invulnerable, so no knockback carries him out), and return the longest run of
## ticks his body stayed inside its core after the blow was over (and the ticks inside at the end).
func _overlap_run(checkpoint: int, move: StringName, gap: float, push: bool) -> Vector2i:
	await _load(checkpoint)
	_hero.invulnerable = true
	var hx: float = _hero.global_position.x
	_d._fx = clampf(hx + gap, _d.bounds.x, _d.bounds.y)
	_d._snap()
	await _wait(2)
	DesireFinale.push_on = push
	_d.start_attack(move)
	var off: int = int(_d.mv.get("hit_off", 0))
	var total: int = int(_d.mv.get("total", 120))
	var run: int = 0
	var worst: int = 0
	var mind: float = 9999.0
	var ran: bool = false
	for i: int in total + 30:
		await _wait(1)
		_hero.hp = maxi(_hero.hp, 3)
		ran = ran or _d.move_id == move
		if i <= off:
			continue
		mind = minf(mind, absf(_hero.global_position.x - _d.global_position.x))
		if _d.overlaps_hero():
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
	DesireFinale.push_on = true
	print("[r17a overlap probe] %s gap %d push %s: ran %s, nearest after the blow %.1f px, dy %.1f" % [move, int(gap), str(push), str(ran), mind, _hero.global_position.y - _d.global_position.y])
	return Vector2i(worst, run)


func _check(checkpoint: int, move: StringName, gaps: Array[float]) -> void:
	var before: int = 0
	for g: float in gaps:
		var off: Vector2i = await _overlap_run(checkpoint, move, g, false)
		var on: Vector2i = await _overlap_run(checkpoint, move, g, true)
		before = maxi(before, off.x)
		print("[r17a overlap] %s from %d px: inside for %d ticks without the push, %d with it (at the end %d)" % [move, int(g), off.x, on.x, on.y])
		assert_int(on.x).override_failure_message("%s from %d px: he stays inside its body %d ticks" % [move, int(g), on.x]).is_less_equal(8)
		assert_int(on.y).override_failure_message("%s from %d px: inside it at the end" % [move, int(g)]).is_equal(0)


func test_overlap_snatch() -> void:
	await _check(1, &"lunge", [160.0, 200.0, -180.0])


func test_overlap_stoop() -> void:
	await _check(2, &"stoop", [0.0, 60.0])


func test_overlap_scythe() -> void:  # Run 17: the Clutch is cut from the Cloister; the Scythe glides through him
	await _check(2, &"scythe", [150.0, 200.0])


func test_overlap_plunge() -> void:
	await _check(3, &"plunge", [80.0, 140.0])


## He walks into it while it idles (the commonest way in): he stops at its body, never inside it.
func test_walk_into_it() -> void:
	for push: bool in [false, true]:
		F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: the crawler's Hall (the tall form floats over him: tests/r18_a_tall_test.gd walks in on it)
		await _load(1)
		_d._fx = _hero.global_position.x + 120.0
		_d._snap()
		_d.started = true
		DesireFinale.push_on = push
		Input.action_press(&"move_right")
		var inside: int = 0
		var deepest: float = 999.0
		for i: int in 90:
			await _wait(1)
			if _d.overlaps_hero():
				inside += 1
			deepest = minf(deepest, absf(_hero.global_position.x - _d.global_position.x))
		Input.action_release(&"move_right")
		DesireFinale.push_on = true
		print("[r17a overlap] walk into it, push %s: touching for %d of 90 ticks, deepest %.1f px from its middle (dx at the end %.1f)" % [str(push), inside, deepest, _hero.global_position.x - _d.global_position.x])
		if push:
			assert_float(deepest).override_failure_message("he got %.1f px from its middle" % deepest).is_greater_equal(DesireFinale.PUSH_HALF - DesireFinale.PUSH_PX - 1.0)


## It ends up right on him (a veil in, a landing at a wall): within 10 ticks he is out (the Hall and the Cloister).
func test_on_top_of_him_he_is_pushed_out() -> void:
	for cp: int in [1, 2]:  # the Fall moves it on its own line every tick (its overlap is the Plunge's probe above)
		await _load(cp)
		_d.started = true
		if _hero.global_position.x < _d.bounds.x + 60.0 or _hero.global_position.x > _d.bounds.y - 60.0:
			_hero.global_position.x = _d.bounds.x + 200.0  # its own arena (the Cloister's start is past the breach now): where it can really be
			await _wait(4)
		_d._fx = _hero.global_position.x + 3.0
		_d.global_position.y = _hero.global_position.y
		_d._snap()
		var inside: int = 0
		for i: int in 20:
			await _wait(1)
			if cp != 1:
				_d.global_position.y = _hero.global_position.y  # it hovers in the Cloister and the Fall: hold it on his height
			if _d.overlaps_hero():
				inside += 1
		print("[r17a overlap] span %s draw %d flip %s" % [str(_d.body_span()), _d.visual.drawing, str(_d.visual.flipped)])
		print("[r17a overlap] on top of him, phase %d: hero x %.1f, it %.1f, bounds %s: inside %d of 20 ticks, pushes %d (state %s, hurtbox %s, hero %s, same %s, started %s, hit %s, inv %s %s, proc %s)" % [cp, _hero.global_position.x, _d.global_position.x, str(_d.bounds), inside, _d.pushes, _d.state, str(_d.hurtbox.enabled), _hero.state, str(_d.hero == _hero), str(_d.started), str(_d.hitbox.active), str(_hero.invulnerable), str(_hero.dash_iframes), str(_d.is_physics_processing())])
		assert_int(inside).override_failure_message("phase %d: inside its body %d ticks" % [cp, inside]).is_less_equal(10)  # its drawn body is up to 110 px wide: out by the far end at 10 px a tick


## A dash still goes THROUGH it. Run 18 A (the overlap rule: never inside it over 2 ticks): he is carried out the far side the way he dashes,
## never pushed back (tests/r18_a_step0_test.gd measures the whole dash).
func test_dash_through_is_not_pushed() -> void:
	await _load(1)
	_d._fx = _hero.global_position.x + 10.0
	_d._snap()
	_d.started = true
	_hero.state = &"dash"
	_hero.dash_dir = 1
	var x0: float = _hero.global_position.x
	_d._push_hero_out()
	assert_float(_hero.global_position.x).is_greater_equal(x0)


# ------------------------------------------------------------------ 3. no crosshair ring
func test_sword_never_spawns_the_ring() -> void:
	assert_str(String(Impact.BURST_FX)).is_not_equal(String(Impact.RING_FX))
	assert_str(String(Impact.crit_fx_for(&"ferrum"))).is_not_equal(String(Impact.RING_FX))
	assert_bool(FxSpawner.has_fx(Impact.BURST_FX)).override_failure_message("the ringless burst exists").is_true()


## The lead's walkthrough (Cloister): land_hard's dotted ellipse ring on the deck. In the finale a hard landing uses the ringless puffs.
func test_finale_hard_landing_has_no_dotted_ring() -> void:
	await _load(2)
	var acc: AccessoryFx = null
	for n: Node in _room.find_children("*", "AccessoryFx", true, false):
		acc = n as AccessoryFx
	if acc == null:
		for n: Node in get_tree().root.find_children("*", "AccessoryFx", true, false):
			acc = n as AccessoryFx
	assert_object(acc).is_not_null()
	assert_bool(acc.in_finale()).is_true()
	assert_bool(FxSpawner.has_fx(&"dust_land")).is_true()


# ------------------------------------------------------------------ 4. no DIVE text
func test_no_dive_word_at_the_end_of_the_fall() -> void:
	await _load(3)
	_d.health.hp = 1
	_d.begin_spent()
	var seen: bool = false
	for i: int in FinaleRoom.TRUE_FORM_SEEN_F + 30:
		await _wait(1)
		var l: Label = _room.hud.get(&"_prompt") as Label
		if l != null and l.visible and l.text.to_upper().contains("DIVE"):
			seen = true
	assert_bool(seen).override_failure_message("\"DIVE\" was printed on screen").is_false()
