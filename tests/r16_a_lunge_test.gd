extends GdUnitTestSuite
## Run 16 lane A: the bar move in the game (the Snatch, `lunge` in data/bosses/desire_moves.json) and the brain's structure round it: the
## contract's ticks are the game's ticks, the fairness rules that need the room (F8, F9, F10, F11), the signals of LANE_RULES, the retry.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale
var _moves: Array[StringName] = []
var _stages: Array[Array] = []
var _intros: Array[String] = []
var _punish: Array[bool] = []
var _retries: Array[Array] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	_moves.clear()
	_stages.clear()
	_intros.clear()
	_punish.clear()
	_retries.clear()
	Events.boss_move_started.connect(_on_move)
	Events.boss_stage_changed.connect(_on_stage)
	Events.boss_intro.connect(_on_intro)
	Events.boss_punish.connect(_on_punish)
	Events.finale_retry.connect(_on_retry)


func after_test() -> void:
	Events.boss_move_started.disconnect(_on_move)
	Events.boss_stage_changed.disconnect(_on_stage)
	Events.boss_intro.disconnect(_on_intro)
	Events.boss_punish.disconnect(_on_punish)
	Events.finale_retry.disconnect(_on_retry)
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _on_move(_b: Node, id: StringName) -> void:
	_moves.append(id)


func _on_stage(_b: Node, phase: StringName, n: int) -> void:
	_stages.append([phase, n])


func _on_intro(_b: Node, nm: String) -> void:
	_intros.append(nm)


func _on_punish(_b: Node, on: bool) -> void:
	_punish.append(on)


func _on_retry(phase: StringName, ready: bool) -> void:
	_retries.append([phase, ready])


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int = 1) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)


## The Snatch from 200 px on a hero who stands still: the tell is the contract's 44 ticks, gold shows only inside its window, the hitbox is on only
## on the hit ticks (F10), it lands past where he stood (F11: fixed at the lock), it hurts him, the hooks fire in order and the punish window opens.
func test_the_snatch_runs_on_the_contracts_ticks() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 200.0, FinaleRoom.FLOOR_Y)
	var hero_x: float = _hero.global_position.x
	var hp0: int = _hero.hp
	_d.forced_next = &"lunge"
	_d.gap_f = 0
	var mv: Dictionary = DesireMoves.resolve(&"lunge")
	var start_x: float = 0.0
	var began: bool = false
	var hit_ticks: Array[int] = []
	var gold_ticks: Array[int] = []
	var x_at_lock: float = 0.0
	var x_at_hit: float = 0.0
	var seen: Dictionary[int, bool] = {}
	for i: int in 260:
		await _wait(1)
		if _d.move_id != &"lunge":
			if began:
				break
			continue
		if not began:
			began = true
			start_x = _d.global_position.x
		var f: int = _d.runner.frame
		if seen.has(f):
			continue  # a hit-stop tick: the move did not advance
		seen[f] = true
		if _d.hitbox.active:
			hit_ticks.append(f)
		if _d.visual._tell == &"gold":
			gold_ticks.append(f)
		if f == int(mv["aim_lock"]):
			x_at_lock = _d.global_position.x
		if f == int(mv["hit_on"]) - 2:
			x_at_hit = _d.global_position.x  # the last still tick of the tell (its travel runs one tick ahead of the hit check)
	assert_bool(began).is_true()
	assert_array(_moves).contains([&"lunge"])
	# the tell: nothing can hurt before tick 44, and its body has not left its spot before the blow
	assert_int(hit_ticks.min() as int).override_failure_message("first hit tick %s" % str(hit_ticks.min())).is_greater_equal(44)
	assert_int(hit_ticks.max() as int).is_less(int(mv["hit_off"]) + 1)
	assert_float(absf(x_at_hit - x_at_lock)).override_failure_message("it moved %.0f px between the lock and the blow" % absf(x_at_hit - x_at_lock)).is_less(2.0)
	# F9: gold from tick 10 to the end of the hit, never after
	assert_int(gold_ticks.min() as int).is_greater_equal(int(mv["gold_from"]))
	assert_int(gold_ticks.max() as int).is_less_equal(int(mv["hit_off"]))
	# it lands past where he stood, having crossed the gap
	assert_float(_d.lunge_to).override_failure_message("lands at %.0f, he stood at %.0f" % [_d.lunge_to, hero_x]).is_less(hero_x)
	assert_float(start_x - _d.global_position.x).is_greater(150.0)
	assert_int(_hero.hp).override_failure_message("a hero who stands still must be hit").is_less(hp0)
	# the sound hooks (silent), in order; the punish window opened and closed
	var mine: Array[StringName] = []
	for h: StringName in _d.hooks:
		if String(h).begins_with("dsr_lunge"):
			mine.append(h)
	assert_array(mine).contains_exactly([&"dsr_lunge_windup", &"dsr_lunge_commit", &"dsr_lunge_hit", &"dsr_lunge_land"])
	assert_array(_punish).contains_exactly([true, false])
	assert_bool(_d.punish_on).is_false()


## The punish window is real: in it, his hits do the punish share, and its halo light is off (the "it's open" read; never a disc).
func test_the_punish_window_pays() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 320.0, FinaleRoom.FLOOR_Y - 120.0)  # out of its line: the blow misses
	_d.start_attack(&"lunge")
	var mv: Dictionary = DesireMoves.resolve(&"lunge")
	for i: int in 200:
		await _wait(1)
		if _d.punish_on:
			break
	assert_bool(_d.punish_on).is_true()
	assert_int(_d.runner.frame).is_greater_equal(int(mv["punish_from"]))
	assert_int(int(mv["punish_to"]) - int(mv["punish_from"])).is_greater_equal(36)
	var hp: int = _d.health.hp
	var info: HitInfo = HitInfo.new()
	info.damage = 8
	info.attacker = _hero
	_d._on_hit(info)
	assert_int(hp - _d.health.hp).is_equal(12)
	await _wait(2)
	assert_float(_d.halo_light.energy).is_equal(0.0)
	assert_bool(_d.hitbox.active).is_false()


## Gold means parry: a parried Snatch reels it open (the Run 15 reward, kept).
func test_a_parried_snatch_opens_it() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 200.0, FinaleRoom.FLOOR_Y)
	_d.start_attack(&"lunge")
	await _wait(46)
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, true)
	assert_str(String(_d.state)).is_equal("open")
	assert_bool(_d.hitbox.active).is_false()
	assert_str(String(_d.move_id)).is_equal("")
	assert_float(_d.brain.aggr).is_greater(_d.brain.base())


## F8: a tell never starts off-frame. With the frame pulled in to 200 px it must close the gap (stalk or veil) before the Snatch may start.
func test_f8_a_tell_never_starts_off_frame() -> void:
	await _load(1)
	F2Tunables.set_value(&"brain_frame_px", 200.0)
	_hero.global_position = Vector2(_d.global_position.x - 420.0, FinaleRoom.FLOOR_Y)
	_d.forced_next = &"lunge"
	_d.gap_f = 0
	assert_bool(_d.in_frame()).is_false()
	var started_at: int = -1
	for i: int in 400:
		await _wait(1)
		if _d.move_id == &"lunge":
			started_at = i
			break
	assert_int(started_at).override_failure_message("the Snatch never started").is_greater(0)
	for t: Dictionary in _d.tell_log:
		if StringName(String(t["move"])) == &"veil":
			continue  # the Veil is how it comes back into the frame
		assert_bool(bool(t["framed"])).override_failure_message("%s started off-frame at %.0f px" % [t["move"], float(t["dx"])]).is_true()
		assert_float(float(t["dx"])).is_less_equal(200.0)


## The Veil: a pose sequence, never a blow; nothing can hurt it while it is thin; it unwraps inside the arena, facing him, never on top of him.
func test_the_veil_moves_it_and_never_hurts() -> void:
	await _load(1)
	_hero.global_position = Vector2(120.0, FinaleRoom.FLOOR_Y)
	_d._veil_x = 300.0
	var hp0: int = _hero.hp
	_d.start_attack(&"veil")
	var off_seen: bool = false
	for i: int in 60:
		await _wait(1)
		assert_bool(_d.hitbox.active).is_false()
		if not _d.hurtbox.enabled:
			off_seen = true
		if _d.move_id == &"":
			break
	assert_bool(off_seen).is_true()
	assert_bool(_d.hurtbox.enabled).is_true()
	assert_bool(_d.visual.visible).is_true()
	assert_float(_d.global_position.x).is_equal(300.0)
	assert_int(_d.facing).is_equal(-1)
	assert_int(_hero.hp).is_equal(hp0)
	assert_int(_d.veils).is_equal(1)


## The brain runs the Chamber: left alone it starts the Snatch from inside its band, never the same move three times running, and it breathes.
func test_the_brain_runs_the_chamber() -> void:
	await _load(1)
	_hero.max_hp = 99
	_hero.hp = 99
	_hero.global_position = Vector2(140.0, FinaleRoom.FLOOR_Y)
	await _wait(1500)
	assert_bool(_moves.has(&"lunge")).override_failure_message("moves: %s" % str(_moves)).is_true()
	assert_bool(_moves.has(&"reach")).is_false()  # the Palm Reach is replaced
	var row: int = 0
	var last: StringName = &""
	for id: StringName in _moves:
		if id == &"veil":
			continue
		var base: StringName = DesireMoves.base_of(id) if DesireMoves.has_move(id) else id
		row = row + 1 if base == last else 1
		last = base
		assert_int(row).override_failure_message("%s three times running: %s" % [base, str(_moves)]).is_less_equal(2)
	for t: Dictionary in _d.tell_log:
		if StringName(String(t["move"])) == &"lunge":
			assert_float(float(t["dx"])).override_failure_message("the Snatch began at %.0f px" % float(t["dx"])).is_between(100.0, 340.0)
	assert_int(_d.brain.breaths).is_greater(0)
	assert_int(_d.stops_done).is_equal(0)  # no time stop in the new fight


## LANE_RULES contracts: the intro, the stage lines (desire.json > stage_lines) and the retry signals.
func test_the_run_16_signals() -> void:
	await _load(1)
	await _wait(4)
	assert_array(_intros).contains(["DESIRE"])
	assert_array(_stages).contains([[&"chamber", 0]])
	_d.health.hp = int(float(_d.health.max_hp) * 0.6)
	await _wait(2)
	assert_array(_stages).contains([[&"chamber", 1]])
	_d.health.hp = int(float(_d.health.max_hp) * 0.2)
	await _wait(2)
	assert_array(_stages).contains([[&"chamber", 2]])
	_room._on_hero_died(_hero.global_position)
	assert_array(_retries).contains([[&"chamber", false]])
	assert_int(FinaleRoom.RESTART_F).override_failure_message("the retry takes %d ticks" % FinaleRoom.RESTART_F).is_less_equal(120)


## F6 with lane B's pixels: once the strike clip is drawn, the hitbox sits inside the contact drawing's opaque box.
func test_f6_the_hitbox_is_inside_the_drawn_strike() -> void:
	await _load(1)
	if not _d.visual.has_anim(&"lunge_strike"):
		return  # not drawn yet: the draw_box rule (r16_a_fair_test) stands in
	var m: PackedInt32Array = _d.visual.tickmap(&"lunge_strike")
	var idx: int = m[mini(4, m.size() - 1)]  # the FLIGHT drawing
	var cell: Vector2i = _d.visual.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var img: Image = (load(DesireVisual.dir() + "desire.png") as Texture2D).get_image()
	var used: Rect2i = img.get_region(Rect2i((idx % cols) * cell.x, (idx / cols) * cell.y, cell.x, cell.y)).get_used_rect()
	var an: Vector2i = _d.visual.anchor()
	var drawn: Rect2 = Rect2(float(used.position.x - an.x), float(used.position.y - an.y), float(used.size.x), float(used.size.y)).grow(2.0)
	var hit: Rect2 = (DesireMoves.resolve(&"lunge")["rects"] as Array)[0]["rect"]
	assert_bool(drawn.encloses(hit)).override_failure_message("hitbox %s, drawing %s" % [hit, drawn]).is_true()
