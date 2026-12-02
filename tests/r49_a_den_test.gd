extends GdUnitTestSuite
## Run 49 lane A: the DEN (rooms/snow/boss49/arena49.gd + arena49.json, docs/goal49/ITER_A.md; GG 25 Nov: "new areana much bigger", fast = how HE moves).
##   * the data is built to the hero's numbers: 1920 x 1080, the wall zigzag shaft between two faces <= 144 px (measured in-engine: 112 climbs 60 px a kick every 26 ticks, 176 does not),
##     two free pillars, every ring of every phase joined west to east by hops <= the hook's reach (240 from the chest), the swing, one collapse per phase that OPENS a wing;
##   * the room: an Arena46 (the walk's hooks and F's fight read it), its own data and art folder, the entrance's own points;
##   * the seams: JUMP TO scene key boss49 and SnowPass.boss_scene() follow the R49 DEN row (OFF = the shaft / Run 45's hall exactly).

const SCENE: String = "res://rooms/snow/boss49/arena49.tscn"
const DATA: String = "res://rooms/snow/boss49/arena49.json"
const HOOK_PX: float = 240.0

var _room: Arena46 = null
var _bridge_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	Bridge.playing = false
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.set_value(&"r49_den", false)  # pins AFTER clear_for_test; each test sets what it needs
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Arena46.fresh_visit()
	Arena46.log.clear()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	HeroHud.enabled = true
	GameState.reset()
	Arena46.fresh_visit()
	Bridge.playing = _bridge_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open() -> Arena46:
	_room = (load(SCENE) as PackedScene).instantiate() as Arena46
	_room.name = "Arena49Test"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await _wait(4)
	return _room


func _data() -> Dictionary:
	return Arena46.load_data(DATA)


func _pts(d: Dictionary, phase: int) -> Dictionary:
	var out: Dictionary = {}
	var rs: Dictionary = d.get("rings", {}) as Dictionary
	for id: String in rs.keys():
		var r: Dictionary = rs[id] as Dictionary
		if int(r.get("from", 1)) <= phase:
			var a: Array = r["at"] as Array
			out[id] = Vector2(float(a[0]), float(a[1]))
	return out


## Every ring of the phase reachable from the first one by hops <= the hook's reach (the hook flies 240 from the chest; the hang is at the ring).
func _reach(pts: Dictionary, from: String) -> Dictionary:
	var seen: Dictionary = {from: true}
	var todo: Array[String] = [from]
	while not todo.is_empty():
		var c: String = todo.pop_front()
		for k: String in pts.keys():
			if not seen.has(k) and (pts[k] as Vector2).distance_to(pts[c] as Vector2) <= HOOK_PX:
				seen[k] = true
				todo.append(k)
	return seen


# ------------------------------------------------------------------ the data
func test_the_den_is_three_screens_by_three_and_not_a_box() -> void:
	var d: Dictionary = _data()
	var rr: Array = d["rect"] as Array
	assert_float(float(rr[2]) / 640.0).is_greater_equal(3.0)
	assert_float(float(rr[3]) / 360.0).is_greater_equal(3.0)
	assert_float(float(rr[2]) / 768.0).is_greater_equal(2.5)  # 2.5 x the shaft's width (the brief's "2.5 times"; its area is 1.5 x: 9 screens against 5.9)
	assert_float(float(rr[2]) * float(rr[3])).is_greater_equal(1.5 * 768.0 * 1776.0)
	assert_int((d["segments"] as Dictionary).size()).is_equal(3)
	assert_int((d["collapses"] as Dictionary).size()).is_equal(3)  # one per phase break: the gate (opens the east wing), the crown (opens the gallery, drops the middle floor); and the cage (phase 3's second half: the swing)


func test_the_wall_zigzag_shafts_are_a_kick_apart() -> void:
	var d: Dictionary = _data()
	var s: Dictionary = d["solids"] as Dictionary
	var wl: Array = s["wall_l"] as Array
	var pw: Array = s["pillar_w"] as Array
	var pe: Array = s["pillar_e"] as Array
	var wr: Array = s["wall_r"] as Array
	var gap_w: float = float(pw[0]) - (float(wl[0]) + float(wl[2]))
	var gap_e: float = float(wr[0]) - (float(pe[0]) + float(pe[2]))
	assert_float(gap_w).override_failure_message("west shaft %s" % gap_w).is_between(96.0, 144.0)
	assert_float(gap_e).override_failure_message("east shaft %s" % gap_e).is_between(96.0, 144.0)
	assert_float(float(pw[1])).is_equal(float(pe[1]))  # the two pillars rise to the same height


func test_every_phase_is_crossed_west_to_east_on_hooks_alone() -> void:
	var d: Dictionary = _data()
	for ph: int in [1, 2, 3]:
		var pts: Dictionary = _pts(d, ph)
		var seen: Dictionary = _reach(pts, "f")
		assert_int(seen.size()).override_failure_message("phase %d: %d of %d rings joined to f" % [ph, seen.size(), pts.size()]).is_equal(pts.size())
		var east: float = 0.0
		for k: String in pts.keys():
			east = maxf(east, (pts[k] as Vector2).x)
		assert_float(east).override_failure_message("phase %d: the rings reach x %s" % [ph, east]).is_greater_equal([1100.0, 1500.0, 1600.0][ph - 1])


func test_no_plank_sits_in_a_hook_line_between_two_rings() -> void:
	# the probe caught three of my planks on hook lines (the hook latches the first thing its shape meets): from a hanging chest (= the ring) to a neighbouring ring within the reach,
	# nothing walkable may lie on the line, except what is meant to (the gate and the lid until they fall, the cage until it falls)
	var d: Dictionary = _data()
	var rings: Dictionary = {}
	var rs: Dictionary = d["rings"] as Dictionary
	for id: String in rs.keys():
		var at: Array = (rs[id] as Dictionary)["at"] as Array
		rings[id] = Vector2(float(at[0]), float(at[1]))
	var xr: Array = (((d["exit"] as Dictionary)["ring"] as Dictionary)["at"] as Array)
	rings["X"] = Vector2(float(xr[0]), float(xr[1]))
	var pieces: Dictionary = {}
	for id2: String in (d["oneway"] as Dictionary).keys():
		if id2 != "cage_c":
			pieces[id2] = (d["oneway"] as Dictionary)[id2]
	for id3: String in (d["solids"] as Dictionary).keys():
		if id3.begins_with("pillar"):
			pieces[id3] = (d["solids"] as Dictionary)[id3]
	var bad: Array[String] = []
	var ks: Array = rings.keys()
	for i: int in ks.size():
		for j: int in range(i + 1, ks.size()):
			var a: Vector2 = rings[ks[i]] as Vector2
			var b: Vector2 = rings[ks[j]] as Vector2
			if a.distance_to(b) > 232.0:
				continue
			for pk: String in pieces.keys():
				var r: Array = pieces[pk] as Array
				var rect: Rect2 = Rect2(float(r[0]) - 3.0, float(r[1]) - 3.0, float(r[2]) + 6.0, float(r[3]) + 6.0)
				for step: int in 101:
					if rect.has_point(a.lerp(b, float(step) / 100.0)):
						bad.append("%s-%s through %s" % [ks[i], ks[j], pk])
						break
	assert_array(bad).override_failure_message("planks on hook lines: %s" % str(bad)).is_empty()


func test_each_phase_adds_rings_and_a_wing() -> void:
	var d: Dictionary = _data()
	assert_int(_pts(d, 1).size()).is_less(_pts(d, 2).size())
	assert_int(_pts(d, 2).size()).is_less(_pts(d, 3).size())
	var perches: Dictionary = d["perches"] as Dictionary
	for ph: String in ["1", "2", "3"]:
		var kinds: Dictionary = {}
		for v: Variant in (perches[ph] as Array):
			kinds[String((v as Dictionary)["kind"])] = true
		assert_bool(kinds.has("floor") and kinds.has("wall_l") and kinds.has("wall_r") and kinds.has("ledge")).override_failure_message("phase %s kinds %s" % [ph, kinds.keys()]).is_true()
		assert_bool(kinds.has("pillar")).is_true()
	# F's pillar shape: pos (the middle), x0 / x1 = the two faces, y0 = the top, y1 = the bottom
	for v: Variant in (perches["2"] as Array):
		var p: Dictionary = v as Dictionary
		if p["kind"] == "pillar":
			assert_float(float(p["x1"]) - float(p["x0"])).is_equal(64.0)
			assert_float(float(p["y1"])).is_greater(float(p["y0"]))
			assert_float(float((p["pos"] as Array)[1])).is_equal((float(p["y0"]) + float(p["y1"])) * 0.5)
	# the gate is phase 1's east wall; the east wing is behind it
	var wr1: Dictionary = {}
	for v: Variant in (perches["1"] as Array):
		if (v as Dictionary)["kind"] == "wall_r":
			wr1 = v as Dictionary
	assert_float(float((wr1["pos"] as Array)[0])).is_equal(1248.0)
	assert_array(((d["collapses"] as Dictionary)["gate"] as Dictionary)["solids"] as Array).is_equal(["gate"])
	assert_bool((((d["collapses"] as Dictionary)["crown"] as Dictionary)["solids"] as Array).has("lid")).is_true()


func test_the_upper_band_has_places_and_the_floor_is_broken() -> void:
	# the lead (13:05): the top third had only rings; the floor was one flat line
	var d: Dictionary = _data()
	var ow: Dictionary = d["oneway"] as Dictionary
	var upper: int = 0
	var low_shelf: int = 0
	for id: String in ow.keys():
		var r: Array = ow[id] as Array
		if float(r[1]) < 360.0 and not id.begins_with("crown"):
			upper += 1  # something to land on in the upper third of the main hall (the crown gallery is the lid's)
		if float(r[1]) >= 930.0 and float(r[1]) <= 970.0:
			low_shelf += 1  # a raised step 30-70 px over the floor: hopped on or walked under, never a wall for the dash
	assert_int(upper).override_failure_message("upper-band landings: %d" % upper).is_greater_equal(2)
	assert_int(low_shelf).is_greater_equal(2)
	for id: String in (d["solids"] as Dictionary).keys():
		var r2: Array = (d["solids"] as Dictionary)[id] as Array
		assert_bool(float(r2[1]) <= 1000.0 or id.begins_with("floor") or id.begins_with("pillar") or id.begins_with("wall")).override_failure_message("a solid in the dash's way: %s" % id).is_true()


# ------------------------------------------------------------------ the room
func test_the_den_is_an_arena46_with_its_own_data_and_art() -> void:
	var a: Arena46 = await _open()
	assert_bool(a is Arena49 and a.has_method(&"is_den")).is_true()
	assert_str(a.data_path).is_equal(Arena49.DATA_DEN)
	assert_str(a.art_dir).is_equal(Arena49.ART_DEN)
	assert_vector(a.rect.size).is_equal(Vector2(1920, 1080))
	assert_bool(a.bodies.has("gate") and a.bodies.has("lid") and a.bodies.has("pillar_w") and a.bodies.has("floor_c")).is_true()
	assert_int(a.phase).is_equal(1)
	assert_vector(a.segment_rect(1).size).is_equal(Vector2(1280, 1080))
	assert_vector(a.segment_rect(2).size).is_equal(Vector2(1920, 1080))
	assert_vector(a.boss_spawn(1)).is_equal(Vector2(1100, 1000))
	# no spawn inside a solid (phase 3's was inside the east pillar: found by `den_layout.py lint`)
	for n2: int in [1, 2, 3]:
		var sp: Vector2 = a.boss_spawn(n2) + Vector2(0.0, -24.0)
		for sid: String in a.bodies.keys():
			var rr: Rect2 = a.bodies[sid].get_meta(&"rect") as Rect2
			if not (a.bodies[sid].is_in_group(&"oneway")):
				assert_bool(rr.has_point(sp)).override_failure_message("boss_spawn(%d) %s is inside %s" % [n2, sp, sid]).is_false()
	# the fight starts (and every respawn lands) on the open floor east of the west pillar, never inside the 112 px zigzag pocket (F's bot stood in it)
	var pw_rect: Array = ((a.d["solids"] as Dictionary)["pillar_w"] as Array)
	var east_face: float = float(pw_rect[0]) + float(pw_rect[2])
	assert_float(a.hero.global_position.x).is_greater(east_face + 40.0)
	for n: int in [1, 2, 3]:
		assert_float(a.checkpoint(n).x).is_greater(east_face + 40.0)
	# the shaft is untouched: its own data and art folder by default
	var shaft: Arena46 = Arena46.new()  # the bare script (the scene's hero would leave orphans without _ready)
	assert_str(shaft.data_path).is_equal(Arena46.DATA)
	assert_str(shaft.art_dir).is_equal("res://art/arenas/snow/boss46/")
	assert_bool(shaft.has_method(&"is_den")).is_false()
	shaft.free()


func test_the_den_is_painted_one_picture_with_a_hole_onto_the_deep_band() -> void:
	var a: Arena46 = await _open()
	assert_bool(a.has_art("mid")).is_true()
	assert_bool((a as Arena49).has_deep()).is_true()
	var img: Image = (load(Arena49.ART_DEN + "mid.png") as Texture2D).get_image()
	assert_vector(Vector2(img.get_size())).is_equal(Vector2(1920, 1080))
	assert_float(img.get_pixel(1056, 200).a).override_failure_message("the arch's sky must be a hole (alpha 0) onto the deep band").is_equal(0.0)
	assert_float(img.get_pixel(1056, 520).a).is_equal(1.0)
	var odd: int = 0
	for y: int in range(0, 1080, 7):
		for x: int in range(0, 1920, 7):
			var al: float = img.get_pixel(x, y).a
			if al != 0.0 and al != 1.0:
				odd += 1  # zero-mixel rule 3: alpha is 0 or 255
	assert_int(odd).is_equal(0)
	var deep: Image = (load(Arena49.ART_DEN + "deep.png") as Texture2D).get_image()
	assert_vector(Vector2(deep.get_size())).is_equal(Vector2(688, 384))


func test_the_play_layer_is_the_painted_walls_stone_not_a_brighter_pasted_one() -> void:
	# the lead (13:35): the kit brick glowed beside the painted wall. Kit49's stone is darker than Kit46's, the gate is ice, alpha stays 0 / 255 (zero-mixel rule 3).
	var d: Dictionary = _data()
	var lum_new: float = 0.0
	var lum_old: float = 0.0
	for id: String in ["floor_w", "pillar_w", "gate", "lid", "pl_1", "beam_a", "wall_l", "ceiling_a"]:
		var src: Array = ((d["solids"] as Dictionary).get(id, (d["oneway"] as Dictionary).get(id, [])) as Array)
		var r: Rect2 = Rect2(float(src[0]), float(src[1]), minf(float(src[2]), 96.0), minf(float(src[3]), 96.0))
		var baked: Dictionary = Kit49.bake(Arena49.kit_kind(id), r, 77)
		var img: Image = (baked["texture"] as Texture2D).get_image()
		for y: int in range(0, img.get_height(), 3):
			for x: int in range(0, img.get_width(), 3):
				var a: float = img.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).override_failure_message("%s: alpha %s at %d,%d" % [id, a, x, y]).is_true()
	assert_str(Arena49.kit_kind("gate")).is_equal("ice")
	assert_str(Arena49.kit_kind("pillar_w")).is_equal("rib")
	assert_str(Arena49.kit_kind("beam_a")).is_equal("plank")
	for c: Color in Kit49.BLOCKS:
		lum_new += c.get_luminance()
	for c2: Color in Kit46.BLOCKS:
		lum_old += c2.get_luminance()
	assert_float(lum_new).override_failure_message("Kit49's stone must be darker than Kit46's (%s vs %s)" % [lum_new, lum_old]).is_less(lum_old * 0.7)


func test_the_entrance_frames_the_dens_own_points() -> void:
	var a: Arena46 = await _open()
	var ctx: Dictionary = a.entrance_ctx()
	assert_float((ctx["top"] as Vector2).x).is_equal(1500.0)
	assert_float(float(ctx["fog_w"])).is_equal(1920.0)
	var walk: float = float(ctx["sil_x1"]) - float(ctx["sil_x0"])
	assert_float(walk).is_between(500.0, 800.0)  # the shape walks the gallery over the span in 170 ticks at ~4 px a tick (the shaft's walk), inside the cut's 640 px view
	assert_vector(a.checkpoint(4)).is_equal(Vector2(1500, -16))  # the way out: over the exit ring under the roof's crack (out_y 0: two jumps from the ring clear it, -48 needed the 45 s fallback)


func test_phase_two_opens_the_east_wing_by_breaking_the_gate() -> void:
	var a: Arena46 = await _open()
	var broke: Array[StringName] = []
	a.collapsed.connect(func(id: StringName) -> void: broke.append(id))
	var gate_cs: CollisionShape2D = a.bodies["gate"].get_child(0) as CollisionShape2D
	assert_bool(gate_cs.disabled).is_false()
	a.set_phase(2)
	a.collapse("gate")
	await _wait(60)
	assert_array(broke).is_empty()  # >= 60 ticks of warning
	await _wait(50)
	assert_array(broke).is_equal([&"gate"] as Array[StringName])
	assert_bool(gate_cs.disabled).is_true()
	var east: bool = false
	for p: Dictionary in a.perches(2):
		if p["kind"] == &"floor" or String(p["kind"]) == "floor":
			east = east or float(p["x1"]) >= 1888.0
	assert_bool(east).is_true()


func test_the_crown_drops_the_middle_floor_and_the_lid_and_the_swing_starts() -> void:
	var a: Arena46 = await _open()
	a.set_phase(3)
	a.collapse("crown")
	await _wait(100)
	assert_bool(a.broken.has("crown")).is_true()
	assert_bool((a.bodies["lid"].get_child(0) as CollisionShape2D).disabled).is_true()
	assert_bool((a.bodies["floor_c"].get_child(0) as CollisionShape2D).disabled).is_true()
	assert_bool(a.swinging).override_failure_message("the swing belongs to the cage, not the crown").is_false()
	for p: Dictionary in a.perches(3):
		if String(p["kind"]) == "floor":
			assert_bool(float(p["x1"]) <= 640.0 or float(p["x0"]) >= 1248.0).override_failure_message("a floor perch over the pit: %s" % str(p)).is_true()


func test_the_third_collapse_drops_the_cage_and_starts_the_swing_in_phase_three() -> void:
	var a: Arena46 = await _open()
	a.set_phase(3)
	assert_bool(a.broken.has("cage")).is_false()
	var cage_cs: CollisionShape2D = a.bodies["cage_c"].get_child(0) as CollisionShape2D
	assert_bool(cage_cs.disabled).is_false()
	var cage_perches: int = 0
	for p: Dictionary in a.perches(3):
		if p["pos"] == Vector2(960, 400):
			cage_perches += 1
	assert_int(cage_perches).is_equal(1)
	a.collapse("cage")
	await _wait(120)
	assert_bool(a.broken.has("cage")).is_true()
	assert_bool(cage_cs.disabled).is_true()
	assert_bool(a.swinging).is_true()  # J and K hang from the snapped chain's pivot
	for p2: Dictionary in a.perches(3):
		assert_bool(p2["pos"] != Vector2(960, 400)).override_failure_message("the cage's perch is gone with it").is_true()
	# it fires by itself in phase 3's second half (auto_f 720), well after the crown (auto_f 120)
	var cs: Dictionary = (_data()["collapses"] as Dictionary)
	assert_int(int((cs["cage"] as Dictionary)["auto_phase"])).is_equal(3)
	assert_int(int((cs["cage"] as Dictionary)["auto_f"])).is_greater(int((cs["crown"] as Dictionary)["auto_f"]) + 300)


# ------------------------------------------------------------------ the seams
func test_jump_to_has_the_den_and_its_scene_key() -> void:
	assert_bool(JumpTo.ids().has("snow_boss49")).is_true()
	var b: Dictionary = JumpTo.beat("snow_boss49")
	assert_str(String(b["scene"])).is_equal("boss49")
	assert_str(String(b["label"])).is_equal("R49 BIG DEN")
	assert_str(SnowJump.scene_for(b)).is_equal(SCENE)
	assert_bool(ResourceLoader.exists(SCENE)).is_true()


func test_the_route_follows_the_den_row_and_off_is_the_shaft() -> void:
	Arena46.register_f2()
	F2Tunables.set_value(&"r46f_new_fight", true)
	F2Tunables.set_value(&"r49_den", false)
	assert_str(SnowPass.boss_scene()).is_equal(Arena46.SCENE)
	assert_bool(Arena49.row_on()).is_false()
	F2Tunables.set_value(&"r49_den", true)
	assert_str(SnowPass.boss_scene()).is_equal(SCENE)
	assert_bool(Arena49.row_on()).is_true()
	F2Tunables.set_value(&"r46f_new_fight", false)  # the fight row OFF: Run 45's hall wins over the den (the den needs F's fight)
	assert_str(SnowPass.boss_scene()).is_equal(SnowPass.BOSS)
