extends GdUnitTestSuite
## Run 09 A2: the running and air bow shots. Running into the shot plays bow_draw_run / bow_loose_run (full-body drawings, legs in stride),
## in the air bow_draw_air / bow_loose_air. Full run speed on every tick (no slow, no plant); the planted boot's slide is measured the r7_a2
## way (only tick pairs whose lowest boot is the same boot, moved < 7 px, count as slide; the mean must stay <= 1.5 px per tick).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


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
	_hero.position = Vector2(60.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func test_running_shots_play_the_run_version_at_full_speed_with_little_foot_slide() -> void:
	await _setup()
	var run: float = _hero.tuning.run_speed_px_s
	Input.action_press(&"move_right")
	for f: int in 90:
		await _wait(1)
		if _hero.velocity.x >= run - 0.5:
			break
	Input.action_press(&"attack_a")
	var clips: Dictionary = {}
	var slow: Array[String] = []
	var same_boot: Array[float] = []
	var switches: int = 0
	var prev: float = NAN
	var prev_anim: StringName = &""
	for t: int in 50:
		await _wait(1)
		if _hero.velocity.x < run - 0.5:
			slow.append("t%d vx %.1f" % [t, _hero.velocity.x])
		var spr: AnimatedSprite2D = _pl().sprite
		if not String(spr.animation).begins_with("bow_"):
			prev = NAN
			continue
		clips[String(spr.animation)] = true
		var c: Dictionary = BowLayer.read_json("res://data/anim/hero_pl/%s.json" % spr.animation)
		var cw: float = float((c["cell"] as Array)[0])
		var bx: float = _pl()._plant_boot_x(spr.animation, spr.frame)
		var wx: float = spr.global_position.x + spr.offset.x - cw * 0.5 + bx
		if not is_nan(prev) and spr.animation == prev_anim:
			var dx: float = absf(wx - prev)
			if dx < 7.0:
				same_boot.append(dx)
			else:
				switches += 1
		prev = wx
		prev_anim = spr.animation
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	var mean: float = 0.0
	var worst: float = 0.0
	for s: float in same_boot:
		mean += s
		worst = maxf(worst, s)
	mean /= maxf(1.0, float(same_boot.size()))
	print("r9_a2 run: clips %s, shots %d, slow ticks %d, same-boot slide mean %.2f worst %.2f px/tick over %d pairs, %d boot switches" % [str(clips.keys()), _hero.combat.shots, slow.size(), mean, worst, same_boot.size(), switches])
	assert_bool(clips.has("bow_run_aim_fwd")).override_failure_message("clips seen: %s (Run 12: the legs run under the aim)" % str(clips.keys())).is_true()
	assert_int(_hero.combat.shots).is_greater(0)
	assert_array(slow).override_failure_message("the running shot slowed him: %s" % str(slow.slice(0, 6))).is_empty()
	assert_float(mean).override_failure_message("foot slide mean %.2f px/tick" % mean).is_less_equal(1.5)


func test_air_shots_play_the_air_version() -> void:
	await _setup()
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_press(&"attack_a")
	var clips: Dictionary = {}
	for t: int in 24:
		await _wait(1)
		var a: String = String(_pl().sprite.animation)
		if a.begins_with("bow_"):
			clips[a] = true
	Input.action_release(&"attack_a")
	Input.action_release(&"jump")
	print("r9_a2 air: clips %s, shots %d" % [str(clips.keys()), _hero.combat.shots])
	assert_bool(clips.has("bow_draw_air")).override_failure_message("clips seen: %s" % str(clips.keys())).is_true()
	assert_int(_hero.combat.shots).is_greater(0)
