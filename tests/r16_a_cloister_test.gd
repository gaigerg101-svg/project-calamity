extends GdUnitTestSuite
## Run 16 lane A, Build 3: the Cloister (the finale's `ledge` phase) on the brain: the Stoop, the Scythe and its Return Cut, the Harrying string,
## the Shedding Rain, the Clutch, the Shed, the Tempest at 50% and the Falling Star at 20%, with no Run 15 attack left
## (docs/design/DESIRE_FIGHT.md 3.2; game/bosses/desire_cloister.gd).

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]
const OLD: Array[StringName] = [&"dive_bomb", &"columns", &"sunburst", &"fan", &"wing_sweep", &"gale", &"pillars", &"tele"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale
var _moves: Array[StringName] = []
var _punish: Array[bool] = []
var _gales: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true
	_moves.clear()
	_punish.clear()
	_gales = 0
	Events.boss_move_started.connect(_on_move)
	Events.boss_punish.connect(_on_punish)


func after_test() -> void:
	Events.boss_move_started.disconnect(_on_move)
	Events.boss_punish.disconnect(_on_punish)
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


func _on_punish(_b: Node, on: bool) -> void:
	_punish.append(on)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The Cloister, started from its checkpoint; the hero made sturdy and put on the middle of the deck, it 200 px to his right.
func _load(ai: bool) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	_d.gale.connect(func(_dir: int, _f: int) -> void: _gales += 1)
	await _wait(4)
	_hero.max_hp = 999
	_hero.hp = 999
	if not ai:
		F2Tunables.set_value(&"desire_ai", false)
	var mid: float = (_d.bounds.x + _d.bounds.y) * 0.5
	_hero.global_position = Vector2(mid - 100.0, _d.floor_y)
	_d._fx = mid + 100.0
	_d._snap()
	await _wait(3)


func _run(move: StringName, max_ticks: int = 400) -> void:
	_d.start_attack(move)
	for i: int in max_ticks:
		await _wait(1)
		if _d.move_id == &"" and _d.state != &"attack":
			break


## The same rule as the Hall: nothing from Run 15 is left on the Cloister. Its table holds contract moves only and a soak across its health
## starts none of the old ones and every one of the new.
func test_the_cloister_has_no_run_15_attacks_left() -> void:
	await _load(true)
	assert_str(String(_d.stage)).is_equal("ledge")
	assert_bool(_d.brain.table().is_empty()).is_false()
	for e: Variant in _d.brain.table():
		var id: StringName = StringName(String((e as Dictionary)["id"]))
		assert_bool(DesireMoves.has_move(id) and DesireMoves.built(id)).override_failure_message("%s is not a contract move" % id).is_true()
	for share: float in [1.0, 0.75, 0.6, 0.45, 0.3, 0.15]:
		_d.health.hp = maxi(1, int(float(_d.health.max_hp) * share))
		await _wait(900 if share < 0.35 and share > 0.2 else 600)
		_hero.hp = 999
	var seen: Dictionary[StringName, bool] = {}
	for id: StringName in _moves:
		seen[id] = true
		if DesireMoves.has_move(id):
			seen[DesireMoves.base_of(id)] = true
		assert_bool(OLD.has(id)).override_failure_message("a Run 15 attack started: %s" % id).is_false()
		assert_bool(DesireMoves.has_move(id)).override_failure_message("%s is not in the contract" % id).is_true()
	for want: StringName in [&"stoop", &"scythe", &"rain"]:  # Run 17 A: the Cloister is these three
		assert_bool(seen.has(want)).override_failure_message("%s never started in the soak: %s" % [want, str(seen.keys())]).is_true()


## The Stoop: a floor mark shows where it will land 26 ticks before the dive; nothing can hurt (or be hurt) while it hangs; it lands on him if he
## stands, sticks in the deck, and that is the punish window.
func test_the_stoop_marks_then_dives_and_sticks() -> void:
	await _load(false)
	var hx: float = _hero.global_position.x
	var hp0: int = _hero.hp
	_d.start_attack(&"stoop")
	var mark_tick: int = -1
	var first_hit_tick: int = -1
	var off_seen: bool = false
	var stuck_y: float = 0.0
	for i: int in 160:
		await _wait(1)
		if _d.move_id != &"stoop":
			break
		var f: int = _d.runner.frame
		if mark_tick < 0 and _d.cloister_marks > 0:
			mark_tick = f
		if first_hit_tick < 0 and _d.hitbox.active:
			first_hit_tick = f
		if not _d.hurtbox.enabled:
			off_seen = true
		if f == int(_d.mv["hit_on"]) + 20:
			stuck_y = _d.global_position.y
	assert_int(mark_tick).override_failure_message("the mark showed on tick %d" % mark_tick).is_between(19, 22)
	assert_int(first_hit_tick).is_greater_equal(46)
	assert_int(first_hit_tick - mark_tick).override_failure_message("%d ticks from the mark to the dive" % (first_hit_tick - mark_tick)).is_greater_equal(24)
	assert_bool(off_seen).is_true()
	assert_float(stuck_y).is_equal(_d.floor_y)
	assert_float(absf(_d.global_position.x - hx)).override_failure_message("it landed %.0f px from where he stood" % absf(_d.global_position.x - hx)).is_less(62.0)  # it lands on him, then slides off to its gap
	assert_int(_hero.hp).override_failure_message("a hero who stands on the mark must be hit").is_less(hp0)
	assert_array(_punish).contains([true])
	assert_bool(_d.hurtbox.enabled).is_true()


## It dives where he is GOING: a hero who keeps running is led (the mark is ahead of him), on deck that is there.
func test_the_stoop_leads_a_runner() -> void:
	await _load(false)
	await _wait(30)
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_right")
	await _wait(20)
	assert_float(_hero.global_position.x - x0).override_failure_message("he did not run: moved %.0f px, input enabled %s" % [_hero.global_position.x - x0, str(_hero.input.enabled)]).is_greater(30.0)
	_hero.global_position.x = x0  # back to the middle of the deck, still running
	_d.start_attack(&"stoop")
	var x_at_lock: float = 0.0
	var to_x: float = 0.0
	for i: int in 60:
		await _wait(1)
		if _d.mv.has("to") and to_x == 0.0:
			to_x = (_d.mv["to"] as Vector2).x
			x_at_lock = _hero.global_position.x
			break
	Input.action_release(&"move_right")
	assert_float(to_x - x_at_lock).override_failure_message("the mark is %.0f px ahead of him" % (to_x - x_at_lock)).is_between(20.0, 60.0)
	assert_bool(absf(_room.nearest_floor_x(to_x) - to_x) <= 26.0).is_true()


## The Scythe: at the lock its feet are level with his; the wing's blow is on ticks 40-54 only; it glides through a hero who stands.
func test_the_scythe_cuts_at_his_height() -> void:
	await _load(false)
	var hp0: int = _hero.hp
	var x0: float = _d.global_position.x
	_d.start_attack(&"scythe")
	var hit_ticks: Array[int] = []
	var y_at_lock: float = 0.0
	var seen: Dictionary[int, bool] = {}
	for i: int in 140:
		await _wait(1)
		if _d.move_id != &"scythe":
			break
		var f: int = _d.runner.frame
		if seen.has(f):
			continue
		seen[f] = true
		if _d.hitbox.active:
			hit_ticks.append(f)
		if f == int(_d.mv["aim_lock"]) + 2:
			y_at_lock = _d.global_position.y
	assert_float(absf(y_at_lock - _hero.global_position.y)).override_failure_message("its feet are %.0f px off his level" % absf(y_at_lock - _hero.global_position.y)).is_less(6.0)
	assert_int(hit_ticks.min() as int).is_greater_equal(40)
	assert_int(hit_ticks.max() as int).is_less_equal(54)
	assert_float(absf(_d.global_position.x - x0)).is_greater(200.0)
	assert_int(_hero.hp).is_less(hp0)
	assert_bool(_d.runner.data.parryable).is_false()


## The Shedding Rain: five marks, then five feathers, one a wing beat, none before tick 40; gold.
func test_the_rain_marks_five_and_drops_five() -> void:
	await _load(false)
	_d.start_attack(&"rain")
	var first: int = -1
	for i: int in 160:
		await _wait(1)
		if _d.move_id != &"rain":
			break
		if first < 0 and _d.rain_feathers > 0:
			first = _d.runner.frame
	assert_int(_d.cloister_marks).override_failure_message("%d marks" % _d.cloister_marks).is_between(3, 5)  # one for each spot that still has deck under it
	assert_int(_d.rain_feathers).is_equal(_d.cloister_marks)
	assert_int(first).is_between(40, 42)
	assert_bool(DesireMoves.build_move(DesireMoves.resolve(&"rain")).parryable).is_true()

