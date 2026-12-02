extends GdUnitTestSuite
## Run 12 C1 (contract 2; GG shot 1 "the beam is little pieces", shot 2 "a flat lilac slab"): every beam is ONE continuous line drawn in whole
## pixels. At 36 angles (every 10 degrees) and 3 lengths, the raster of the magic beam and of the bow lance is one 4-connected component, the
## core is never empty, and the core's centre moves at most 1 px from one pixel to the next along the beam (no steps wider than 1 px). In the
## lab, a real magic beam and a real bow laser draw through BeamLine (no segment sprites).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0


## {components, max_step, core_gaps, max_width_jump} of one raster.
static func measure(rects: Array[PackedInt32Array], p0: Vector2i, p1: Vector2i) -> Dictionary:
	var px: Dictionary = BeamLine.pixels(rects)
	# 4-connected components
	var seen: Dictionary = {}
	var comps: int = 0
	for k: Variant in px.keys():
		if seen.has(k):
			continue
		comps += 1
		var stack: Array[Vector2i] = [k as Vector2i]
		seen[k] = true
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			for n: Vector2i in [p + Vector2i.LEFT, p + Vector2i.RIGHT, p + Vector2i.UP, p + Vector2i.DOWN]:
				if px.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
	# the core's centre along the major axis
	var x_major: bool = absi(p1.x - p0.x) >= absi(p1.y - p0.y)
	var core_mid: Dictionary = {}  # major -> [lo, hi]
	var width: Dictionary = {}  # major -> pixels across
	for r: PackedInt32Array in rects:
		var major: int = r[0] if x_major else r[1]
		var lo: int = r[1] if x_major else r[0]
		var hi: int = lo + (r[3] if x_major else r[2]) - 1
		width[major] = int(width.get(major, 0)) + (hi - lo + 1)
		if r[4] == 0:
			core_mid[major] = [lo, hi]
	var majors: Array = core_mid.keys()
	majors.sort()
	var max_step: float = 0.0
	var gaps: int = 0
	var span: int = absi(p1.x - p0.x) if x_major else absi(p1.y - p0.y)
	gaps = span + 1 - majors.size()
	var max_wj: int = 0
	for i: int in range(1, majors.size()):
		var m0: Array = core_mid[majors[i - 1]]
		var m1: Array = core_mid[majors[i]]
		max_step = maxf(max_step, absf(float(int(m1[0]) + int(m1[1])) * 0.5 - float(int(m0[0]) + int(m0[1])) * 0.5))
		max_wj = maxi(max_wj, absi(int(width[majors[i]]) - int(width[majors[i - 1]])))
	return {"components": comps, "max_step": max_step, "core_gaps": gaps, "max_width_jump": max_wj, "pixels": px.size()}


func test_36_angles_one_connected_line_no_step_wider_than_1px() -> void:
	var worst_step: float = 0.0
	var worst_comp: int = 0
	var worst_wj: int = 0
	for halves: PackedFloat32Array in [BeamLine.HALVES_MAGIC, BeamLine.HALVES_LANCE]:
		for k: int in 36:
			for ln: float in [40.0, 180.0, 420.0]:
				var ang: float = deg_to_rad(float(k) * 10.0 + 3.0)  # +3: never exactly on an axis or a diagonal
				var p1: Vector2i = Vector2i(Vector2(cos(ang), sin(ang)) * ln)
				var m: Dictionary = measure(BeamLine.raster(Vector2i.ZERO, p1, halves), Vector2i.ZERO, p1)
				assert_int(int(m["components"])).override_failure_message("angle %d, len %d: %d pieces" % [k * 10 + 3, int(ln), int(m["components"])]).is_equal(1)
				assert_int(int(m["core_gaps"])).override_failure_message("angle %d: core gaps" % (k * 10 + 3)).is_equal(0)
				assert_float(float(m["max_step"])).override_failure_message("angle %d, len %d: a %.1f px step" % [k * 10 + 3, int(ln), float(m["max_step"])]).is_less_equal(1.0)
				worst_step = maxf(worst_step, float(m["max_step"]))
				worst_comp = maxi(worst_comp, int(m["components"]))
				worst_wj = maxi(worst_wj, int(m["max_width_jump"]))
	print("r12c beam line: 36 angles x 3 lengths x 2 looks: components max %d, core step max %.1f px, width change max %d px" % [worst_comp, worst_step, worst_wj])


## The old pieces for comparison: what the stepped beam was (proof for the report: the 40 px pieces at the nearest of 16 drawn aims).
func test_old_pieces_drift_off_the_true_line() -> void:
	var worst: float = 0.0
	for k: int in 36:
		var ang: float = float(k) * 10.0 + 3.0
		var row: float = roundf(ang / 22.5) * 22.5  # 16 drawn aims
		var drift: float = 400.0 * absf(sin(deg_to_rad(ang - row)))
		worst = maxf(worst, drift)
	print("r12c beam line: the old pieces at 16 drawn aims drifted up to %.0f px off a 400 px line" % worst)
	assert_float(worst).is_greater(1.0)


func test_real_beams_draw_through_beam_line() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	var hero: Hero = lab.get_node("Hero") as Hero
	(lab.get("turret") as TurretDummy).enabled = false
	lab.call("apply_tape", {"walker": false})
	hero.position = Vector2(200.0, FLOOR_Y)
	hero.facing = 1
	for w: StringName in [&"arcanum", &"sagitta"]:
		hero.combat.set_slot(&"a", w)
		Loadout._rmb[String(w)] = ""
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(120.0, -70.0)
		for i: int in 8:
			await get_tree().physics_frame
		Input.action_press(&"attack_b")
		for i: int in 50:
			await get_tree().physics_frame
			if is_instance_valid(hero.combat.last_beam_node) and hero.combat.last_beam_node.line != null:
				break
		Input.action_release(&"attack_b")
		var b: Beam = hero.combat.last_beam_node
		assert_bool(is_instance_valid(b)).override_failure_message("%s fired no beam" % w).is_true()
		if is_instance_valid(b):
			assert_object(b.line).is_not_null()
			var segs: int = 0
			for c: Node in b.get_children():
				if c is AnimatedSprite2D:
					segs += 1
			assert_int(segs).is_equal(0)
			assert_int(b._laid.size()).is_equal(0)
			print("r12c beam line: %s beam %.0f px, line %s -> %s, ramp %s" % [w, b.length, b.line.a, b.line.b, b.spec.line_ramp])
			b.end_now()
		for i: int in 30:
			await get_tree().physics_frame
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	lab.queue_free()
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()
