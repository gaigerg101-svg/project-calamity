extends GdUnitTestSuite
## Run 09 (lead): lane A's two sound callers. bow_draw on the first tick of every bow draw; hit_crit where a crit lands. SoundCues.id_log
## records every play by id with its physics tick (a headless run plays nothing, the log still fills).

const LAB: String = "res://rooms/combat/combat_lab.tscn"

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	SoundCues.id_log.clear()  # Run 21 (test isolation): the log is capped (ID_LOG_MAX); full from earlier suites, a new play popped an old one and the count never grew


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(80.0, 320.0)
	await _wait(8)


func _ticks_of(id: String) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in SoundCues.id_log:
		if String(e["id"]) == id:
			out.append(int(e["tick"]))
	return out


func test_bow_draw_plays_on_the_first_tick_of_the_draw() -> void:
	await _setup()
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)
	var before: int = _ticks_of("bow_draw").size()
	Input.action_press(&"attack_a")
	var start: int = -1
	for t: int in 12:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if start < 0 and rn.running and rn.data.type == &"sagitta" and rn.data.is_hold():
			start = Engine.get_physics_frames()
	Input.action_release(&"attack_a")
	var ticks: Array[int] = _ticks_of("bow_draw")
	print("r9 sound bow_draw: draw began on frame %d, sound ticks %s" % [start, str(ticks.slice(before))])
	assert_int(ticks.size()).is_greater(before)
	assert_int(absi(ticks[before] - start)).is_less_equal(1)


func test_hit_crit_plays_where_a_crit_lands() -> void:
	await _setup()
	var n0: int = _hero.combat.crit_sounds
	var info: HitInfo = HitInfo.new()
	info.crit = true
	_hero.combat.call(&"_on_hit_landed", info, null, Vector2.ZERO)
	var f: int = Engine.get_physics_frames()
	var plain: HitInfo = HitInfo.new()
	_hero.combat.call(&"_on_shot_hit", plain, null, Vector2.ZERO)
	assert_int(_hero.combat.crit_sounds).is_equal(n0 + 1)
	var ticks: Array[int] = _ticks_of("hit_crit")
	ticks.append_array(_ticks_of(String(SwordSfx.event_for(&"hit_crit"))))  # Run 11 A5: a sword crit plays the new sword set's crit (F2 SOUND > SWORD SOUND NEW)
	assert_bool(ticks.has(f) or ticks.has(f - 1) or ticks.has(f + 1)).override_failure_message("hit_crit ticks %s, frame %d" % [str(ticks), f]).is_true()
	var crit3: AttackData = load("res://data/attacks/ferrum_slash_3_pl.tres") as AttackData
	assert_bool(crit3.crit).override_failure_message("hit 3 is the crit").is_true()
	assert_bool(HitInfo.from_attack(crit3, _hero, 1, Vector2.ZERO, 0, &"hero").crit).is_true()
