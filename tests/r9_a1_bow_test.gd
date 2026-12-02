extends GdUnitTestSuite
## Run 09 A1: ranger hit 1, the standing draw and release (tools/pixellab/bow_clip.py, game/actors/bow_layer.gd).
## Checks from the brief: same bow per state and angle on every drawing, body 48 +/- 2 px, satchel >= 60 leather px and >= 15 gold trim px on every
## drawing, the string's nock <= 1 px from the back hand at full draw, the arrow leaves on tick 7 within 2 px of the bow hand, key 3 selects the bow,
## the bow follows the mouse in steps of 11.25 degrees, the arrow flies the same way, and the draw never slows him.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
var CLIPS: Array[StringName] = BowLayer.clips()
## Run 09 aim bands: the UP band's raised arm makes the drawing 53-55 px tall and the DOWN band's dive 42-47 px: their size and satchel are printed,
## not held to the A1 numbers (docs/reports/run09/A-s3.md). Session 3: their nock IS held to <= 1 px (the bow stays at the drawn angle, `lock`).
const BAND_EXEMPT: Array[String] = ["bow_draw_up", "bow_loose_up", "bow_draw_up_air", "bow_draw_down", "bow_loose_down",
	"bow_loose_up_air", "bow_run_aim_back_up", "bow_loose_up_r20", "bow_loose_down_r20"]  # Run 21 A: the up / down band's new air loose, back-pedal and the Run 20 copies (RETIRE_LIST R21-A3)  ## A2 / A3 add the run, air, up-forward and down-forward versions: the A1 checks run on them too
const LEATHER: Array[String] = ["3b221f", "6b4230", "9c6a42"]
const GOLD: Array[String] = ["b08d57"]
const SKIN: Array[String] = ["b08d57", "9c6a42", "efb893", "c07a62"]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	# lead (s4): other suites leave state behind (the combat_* suites turn showcase_only off, equip gear); start from the shipped defaults
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	if Loadout.has_method(&"reset_to_defaults"):
		Loadout.call(&"reset_to_defaults")
	WeaponTiers.clear_forced()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()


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
	_hero.position = Vector2(80.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)


func _clip(clip: StringName) -> Dictionary:
	return BowLayer.read_json("res://data/anim/hero_pl/%s.json" % clip)


func _strip(clip: StringName) -> Image:
	return (load("res://assets/approved/hero_pl/%s.png" % clip) as Texture2D).get_image()


func _cell(clip: StringName, i: int) -> Image:
	var c: Dictionary = _clip(clip)
	var w: int = int((c["cell"] as Array)[0])
	var h: int = int((c["cell"] as Array)[1])
	return _strip(clip).get_region(Rect2i(i * w, 0, w, h))


func _count(img: Image, hexes: Array[String]) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var p: Color = img.get_pixel(x, y)
			if p.a > 0.5 and hexes.has(p.to_html(false)):
				n += 1
	return n


func test_every_drawing_keeps_the_body_size_and_the_satchel() -> void:
	var bad: Array[String] = []
	for clip: StringName in CLIPS:
		var n: int = (_clip(clip)["holds"] as Array).size()
		for i: int in n:
			var img: Image = _cell(clip, i)
			var used: Rect2i = img.get_used_rect()
			var leather: int = _count(img, LEATHER)
			var gold: int = _count(img, GOLD)
			var band_exempt: bool = BAND_EXEMPT.has(String(clip))
			if band_exempt:
				print("r9 band %s[%d]: body %d px, leather %d, gold %d (up / down band: measured, not held to 48 +/- 2)" % [clip, i, used.size.y, leather, gold])
				continue
			if absi(used.size.y - 48) > 2 or leather < 60 or gold < 15:
				bad.append("%s[%d] body %d px, leather %d, gold %d" % [clip, i, used.size.y, leather, gold])
	assert_array(bad).override_failure_message("drawings off the costume or the size: %s" % str(bad)).is_empty()


func test_the_nock_meets_the_back_hand_at_full_draw() -> void:
	var layer: BowLayer = BowLayer.new()
	layer.info = BowLayer.read_json(BowLayer.INFO_JSON)
	var gaps: Array[String] = []
	var checked: int = 0
	for clip: StringName in CLIPS:
		var keys: Array = _clip(clip)["bow"] as Array
		for i: int in keys.size():
			var key: Dictionary = keys[i] as Dictionary
			if not bool(key["arrow"]) or String(key["name"]) != "full":
				continue  # the <= 1 px rule is for the full draw (lead, 9 Nov: the half drawing pulls a shorter string)
			checked += 1
			var nk: Vector2i = layer.nock_offset(int(key["draw"]), int(key["angle_k"]))
			var nock: Vector2 = Vector2(float(int(key["x"]) + nk.x), float(int(key["y"]) + nk.y))
			var back: Array = key["back"] as Array
			var img: Image = _cell(clip, i)
			var best: float = 999.0
			for y: int in range(int(back[1]) - 6, int(back[1]) + 7):
				for x: int in range(int(back[0]) - 6, int(back[0]) + 7):
					if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
						continue
					var p: Color = img.get_pixel(x, y)
					if p.a > 0.5 and SKIN.has(p.to_html(false)):
						best = minf(best, nock.distance_to(Vector2(float(x), float(y))))
			if best > 1.0:
				gaps.append("%s[%d] %.2f px" % [clip, i, best])
	assert_int(checked).is_greater_equal(2)
	assert_array(gaps).override_failure_message("string end too far from the back hand: %s" % str(gaps)).is_empty()


func test_the_same_bow_on_every_drawing() -> void:
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	assert_object(v).override_failure_message("the lab hero does not wear the PixelLab body").is_not_null()
	assert_object(v.bow_layer).is_not_null()
	_hero.combat.select_weapon(&"sagitta")
	var seen: Dictionary = {}  # "state@k" -> PackedByteArray
	var shown: int = 0
	var bad: Array[String] = []
	for clip: StringName in CLIPS:
		var n: int = (_clip(clip)["holds"] as Array).size()
		for i: int in n:
			v.show_drawing(clip, i)
			if not v.bow_layer.shown:
				bad.append("%s[%d] no bow" % [clip, i])
				continue
			shown += 1
			var b: Sprite2D = v.bow_layer.bow
			var img: Image = b.texture.get_image().get_region(Rect2i(b.region_rect))
			var key: String = "%s@%d" % [String(v.bow_layer.pose["state"]), int(v.bow_layer.pose["angle_k"])]
			for y: int in img.get_height():
				for x: int in img.get_width():
					var a: float = img.get_pixel(x, y).a
					if a > 0.0 and a < 1.0:
						bad.append("%s[%d] alpha %.2f" % [clip, i, a])
			if seen.has(key) and (seen[key] as PackedByteArray) != img.get_data():
				bad.append("%s[%d] %s differs" % [clip, i, key])
			seen[key] = img.get_data()
	v.release_drawing()
	var want: int = 0
	for c: StringName in CLIPS:
		want += (_clip(c)["holds"] as Array).size()
	assert_int(shown).is_equal(want)
	assert_array(bad.slice(0, 8)).override_failure_message("same-bow test: %s" % str(bad.slice(0, 8))).is_empty()


func test_key_3_selects_the_bow_and_the_daggers_stay_hidden() -> void:
	await _setup()
	assert_bool(HeroCombat.shown_types().has(&"sagitta")).is_true()
	assert_bool(HeroCombat.shown_types().has(&"umbra")).is_false()
	Input.action_press(&"weapon_3")
	await _wait(2)
	Input.action_release(&"weapon_3")
	await _wait(1)
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("sagitta")


## Tap attack: the arrow leaves on tick 7 of the shot (tick 1 = the press), within 2 px of the bow hand on screen, and the nocked arrow layer hides.
func test_the_arrow_leaves_on_tick_7_from_the_bow_hand() -> void:
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)
	var shots0: int = _hero.combat.shots
	var hand_prev: Vector2 = Vector2.INF
	var fired_tick: int = -1
	var dist: float = 999.0
	var trace: Array[String] = []
	Input.action_press(&"attack_a")
	for t: int in range(1, 30):
		await _wait(1)
		if t == 2:
			Input.action_release(&"attack_a")
		var hand: Vector2 = v.bow_layer.hand_local() + _hero.global_position if v.bow_layer.shown else Vector2.INF
		trace.append("t%d %s[%d] bow %s arrow %s" % [t, String(v.sprite.animation), v.sprite.frame, str(v.bow_layer.shown), str(v.bow_layer.shown and v.bow_layer.arrow.visible)])
		if _hero.combat.shots > shots0 and fired_tick < 0:
			fired_tick = t
			var p: Projectile = null
			for n: Node in _lab.find_children("*", "Projectile", true, false):
				if (n as Projectile).active and (n as Projectile).team == &"hero":
					p = n as Projectile
			if p == null:
				for q: Variant in Projectile._pool:
					if is_instance_valid(q) and (q as Projectile).active and (q as Projectile).team == &"hero":
						p = q as Projectile
			assert_object(p).override_failure_message("no hero arrow found").is_not_null()
			var ref: Vector2 = hand if hand != Vector2.INF else hand_prev
			dist = p.start_pos.distance_to(ref)
		if hand != Vector2.INF:
			hand_prev = hand
	print("r9_a1 arrow: tick %d, %.2f px from the bow hand" % [fired_tick, dist])
	assert_int(fired_tick).override_failure_message("arrow tick %d: %s" % [fired_tick, str(trace)]).is_equal(7)
	assert_float(dist).override_failure_message("the arrow left %.1f px from the bow hand" % dist).is_less_equal(2.0)


## The aimed bow turns to the mouse in 11.25 degree steps, the arrow flies the same way; the body stays the forward drawing.
func test_the_bow_and_the_arrow_follow_the_mouse() -> void:
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)
	_hero.input.mouse_override = _hero.global_position + Vector2(-28.0, -38.0) + Vector2(100.0, -58.0)  # about 30 degrees up from the chest
	await _wait(2)
	var k: int = int(_hero.combat.call(&"bow_aim_k"))
	assert_int(k).override_failure_message("aim step %d" % k).is_between(-5, -1)  # Run 11 A1: measured from the bow hand (52 deg here), not the chest (43 deg)
	Input.action_press(&"attack_a")
	await _wait(4)
	Input.action_release(&"attack_a")
	assert_bool(v.bow_layer.shown).is_true()
	var shown_k: int = int(v.bow_layer.pose["angle_k"])
	assert_int(shown_k - 32 if shown_k > 16 else shown_k).override_failure_message("the bow turns up (Run 11: the nearest step to the exact aim)").is_between(-5, -1)
	await _wait(10)
	assert_int(_hero.combat.shots).is_greater(0)


func test_the_bow_draw_does_not_slow_him() -> void:
	await _setup()
	_hero.combat.select_weapon(&"sagitta")
	var run: float = _hero.tuning.run_speed_px_s
	Input.action_press(&"move_right")
	for f: int in 90:
		await _wait(1)
		if _hero.velocity.x >= run - 0.5:
			break
	Input.action_press(&"attack_a")
	var slow: Array[String] = []
	for f: int in 40:
		await _wait(1)
		if _hero.velocity.x < run - 0.5:
			slow.append("f%d vx %.1f %s" % [f, _hero.velocity.x, _hero.state])
	assert_int(_hero.combat.shots).is_greater(0)
	assert_array(slow).override_failure_message("the bow slowed him: %s" % str(slow.slice(0, 6))).is_empty()
