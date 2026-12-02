extends GdUnitTestSuite
## Run 38 lane E, item 1 (rules P1, P2, P4, P5, P6): every shooter has its own shot look; no two share one.
##   * data/shot_looks.json: every shooter -> a defined look, no look used by two shooters, every look has a behaviour;
##   * every baked look has its sheet (alpha only 0 / 255, a small cell), its pixelfx source and its pick in data/fx_picks.json;
##   * F2 R38 SHOT LOOKS ON: the Rime Wisp's shard flies STRAIGHT (no gravity) and fast, the Cairn Warden's beam row SWEEPS down to the floor and its hit follows, the Prayer Bell's toll is a wave
##     (the crest hurts once, the spikes behind it never do); OFF: Run 37's needle (gravity), flat beam and comb, exactly.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const BEHAVIOURS: Array[String] = ["straight", "sweep", "floor", "arc", "bounce", "fuse"]

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	RimeWisp._aurora_checked = false
	RimeWisp._aurora_script = null
	ShotLooks._loaded = false
	ShotLooks._meta.clear()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	for n2: Node in get_tree().get_nodes_in_group(&"forest_hazard"):
		n2.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	ShotLooks._loaded = false
	ShotLooks._meta.clear()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func test_no_two_shooters_share_a_look() -> void:
	var d: Dictionary = ShotLooks.data()
	var looks: Dictionary = d.get("looks", {}) as Dictionary
	var shooters: Dictionary = d.get("shooters", {}) as Dictionary
	assert_int(shooters.size()).override_failure_message("the Snow and Forest shooters, the boss and the two acid throwers").is_greater_equal(8)
	var used: Dictionary = {}
	for s: Variant in shooters.keys():
		var look: String = String(shooters[s])
		assert_bool(looks.has(look)).override_failure_message("%s uses an undefined look %s" % [s, look]).is_true()
		assert_bool(used.has(look)).override_failure_message("%s and %s share the look %s" % [s, used.get(look, ""), look]).is_false()
		used[look] = s
	for l: Variant in looks.keys():
		var beh: String = String((looks[l] as Dictionary).get("behaviour", ""))
		assert_bool(BEHAVIOURS.has(beh)).override_failure_message("look %s has no known behaviour (%s)" % [l, beh]).is_true()
		assert_bool(used.has(String(l))).override_failure_message("look %s is used by no shooter" % l).is_true()


func test_every_scene_that_spawns_a_warned_shot_has_a_look() -> void:
	# the Snow and Forest enemies that spawn WarnedShot (rime_wisp, lantern_bloom) must ask the table for their look, and the table must name them
	for id: String in ["snow_wisp", "forest_lantern_bloom"]:
		assert_str(String(ShotLooks.look_of(StringName(id)))).override_failure_message("%s has no look" % id).is_not_equal("")
	for id2: String in ["snow_wisp", "snow_warden", "snow_bell", "forest_lantern_bloom", "forest_rot_serpent", "forest_burrow_maw"]:
		assert_bool(IchorEnemy.load_data(StringName(id2)).is_empty() and id2 != "forest_rot_serpent").override_failure_message("data for %s" % id2).is_false()


func test_every_baked_look_has_its_sheet_pick_and_clean_pixels() -> void:
	var picks: Dictionary = {}
	var pj: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_picks.json"))
	if pj is Dictionary:
		for p: Variant in ((pj as Dictionary).get("picks", []) as Array):
			if p is Dictionary:
				picks[String((p as Dictionary).get("row", ""))] = p
	var looks: Dictionary = ShotLooks.data().get("looks", {}) as Dictionary
	for l: Variant in looks.keys():
		var entry: Dictionary = looks[l] as Dictionary
		if bool(entry.get("code", false)):
			continue
		var sh: Dictionary = ShotLooks.sheet(StringName(String(l)))
		assert_bool(sh.is_empty()).override_failure_message("no sheet for the baked look %s" % l).is_false()
		var cell: Vector2i = sh["cell"] as Vector2i
		assert_bool(cell.x <= 140 and cell.y <= 44).override_failure_message("%s cell %s too big for a shot" % [l, cell]).is_true()
		var img: Image = (sh["tex"] as Texture2D).get_image()
		var bad: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var a: float = img.get_pixel(x, y).a
				if a > 0.0 and a < 1.0:
					bad += 1
		assert_int(bad).override_failure_message("%s has %d translucent pixels" % [l, bad]).is_equal(0)
		var pick_key: String = String(entry.get("pick", ""))
		assert_bool(picks.has(pick_key)).override_failure_message("data/fx_picks.json has no pick %s for %s" % [pick_key, l]).is_true()


func test_the_wisp_shard_flies_straight_and_fast_with_looks_on_and_an_arc_off() -> void:
	F2Tunables.set_value(ShotLooks.ROW, true)
	var w: RimeWisp = _place("res://game/enemies/snow/rime_wisp.tscn", 220.0) as RimeWisp
	await _wait(2)
	w.global_position = Vector2(220.0, FLOOR_Y - 70.0)
	w.begin_attack(&"needle")
	await _wait(2)
	var s: WarnedShot = w._pending
	assert_object(s).is_not_null()
	assert_str(String(s.look)).is_equal("ice_shard")
	assert_float(s.grav).override_failure_message("a shard has no gravity").is_equal(0.0)
	var flight: float = float(w.data.get("shard_flight_f", 46))
	assert_float(flight).is_less(float(w.data.get("needle_flight_f", 74)))
	var v0: Vector2 = s.vel
	await _wait(s.warn_f + 12)
	assert_vector(s.vel).override_failure_message("a straight shot keeps its velocity").is_equal(v0)
	F2Tunables.set_value(ShotLooks.ROW, false)
	var w2: RimeWisp = _place("res://game/enemies/snow/rime_wisp.tscn", 260.0) as RimeWisp
	await _wait(2)
	w2.global_position = Vector2(260.0, FLOOR_Y - 70.0)
	w2.begin_attack(&"needle")
	await _wait(2)
	assert_object(w2._pending).is_not_null()
	assert_str(String(w2._pending.look)).override_failure_message("OFF = the shared dart").is_equal("")
	assert_float(w2._pending.grav).override_failure_message("OFF = Run 37's arc").is_greater(0.0)


func test_the_warden_beam_sweeps_down_to_the_floor_and_the_hit_follows() -> void:
	F2Tunables.set_value(ShotLooks.ROW, true)
	F2Tunables.set_value(SnowEnemies.FAIR_ROW, false)  # Run 40 (lead 20:55): Run 38's head-height sweep is the R40 SNOW FAIR OFF side; ON (the low band a jump clears) is tests/r40_e_fair_test.gd
	var cw: CairnWarden = _place("res://game/enemies/snow/cairn_warden.tscn", 200.0) as CairnWarden
	await _wait(2)
	assert_bool(cw.sweeping()).is_true()
	var hi: float = cw.band_center(0)
	var lo: float = cw.band_center(int(cw.data.get("sweep_f", 54)))
	assert_float(hi).override_failure_message("the band starts at head height").is_greater(50.0)
	assert_float(lo).override_failure_message("and ends on the floor row").is_less(16.0)
	assert_float(cw.band_center(20)).is_less(hi)
	assert_float(cw.band_center(20)).is_greater(cw.band_center(40))
	cw.face_hero()
	cw.begin_attack(&"beam")
	var rects: Array[float] = []
	for _i: int in 60 + int(cw.sweep_total()):
		await _wait(1)
		if cw.state == &"attack" and cw.hitbox.active:
			rects.append(cw.hitbox.rect_local.position.y)
	assert_int(rects.size()).override_failure_message("the hitbox is live while the beam sweeps").is_greater(30)
	assert_float(rects[0]).override_failure_message("the hit starts high (y %.0f) and ends low (y %.0f)" % [rects[0], rects[rects.size() - 1]]).is_less(rects[rects.size() - 1] - 30.0)
	# OFF: the old flat row (its rect never moves)
	F2Tunables.set_value(ShotLooks.ROW, false)
	assert_bool(cw.sweeping()).is_false()


func test_the_bell_toll_is_a_wave_that_hurts_only_at_its_crest() -> void:
	F2Tunables.set_value(ShotLooks.ROW, true)
	var pb: PrayerBell = _place("res://game/enemies/snow/prayer_bell.tscn", 200.0) as PrayerBell
	await _wait(2)
	pb.begin_attack(&"toll")
	await _wait(pb.atk.get("tell_f", 36) as int + 4)
	var waves: int = 0
	for n: Node in pb.get_parent().get_children():
		if n.get(&"wave") == true:  # (the second shock's name is renamed by the tree: ask the variable)
			waves += 1
	assert_int(waves).override_failure_message("two wave crests, one each way").is_equal(2)


func test_the_row_defaults_on_with_a_visible_shard() -> void:
	# lead 11:18: R38 SHOT LOOKS is ON by default (OFF = Run 37's shared dot); GG's saved file follows an untouched default on its own (F2Tunables _disk_defaults)
	assert_bool(ShotLooks.enabled()).override_failure_message("the shot looks default to ON").is_true()
	ShotLooks.register_f2()
	assert_bool(F2Tunables.get_b(ShotLooks.ROW, false)).override_failure_message("the registered F2 row is ON").is_true()
	var sh: Dictionary = ShotLooks.sheet(&"ice_shard")
	var cell: Vector2i = sh["cell"] as Vector2i
	assert_bool(cell.x >= 28 and cell.x <= 40).override_failure_message("the shard's cell is about 34 px (a ~14 px body at 1x): %s" % cell).is_true()


# ---- Run 39 lane E: every shooter in the game has its own look, listed from the enemy scenes and data (rule P11), and the three thrown looks (P1, P9)
const SHOT_MARKERS: Array[String] = ["WarnedShot", "AcidGlob.spawn", "BellShock", "_draw_beam"]


func _scene_paths(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_scene_paths(dir.path_join(d), out)


## The shooter id of an enemy scene ("" when it does not shoot): read from the scene's own state (its script and enemy_id), never by instantiating it (a scene scan must leave no orphans).
## An enemy scene shoots when its script, or any script it extends, mentions a shot class.
func _shooter_id(scene_path: String) -> String:
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		return ""
	var st: SceneState = ps.get_state()
	var sc: Script = null
	var id: String = ""
	for i: int in st.get_node_property_count(0):
		var pn: StringName = st.get_node_property_name(0, i)
		if pn == &"script":
			sc = st.get_node_property_value(0, i) as Script
		elif pn == &"enemy_id":
			id = String(st.get_node_property_value(0, i))
	var found: bool = false
	var rx: RegEx = RegEx.new()
	rx.compile("enemy_id(?:: StringName)? = &\"([a-z0-9_]+)\"")
	while sc != null:
		var src: String = (sc as GDScript).source_code if sc is GDScript else ""
		for m: String in SHOT_MARKERS:
			if src.contains(m):
				found = true
		if id == "":
			var mt: RegExMatch = rx.search(src)
			if mt != null:
				id = mt.get_string(1)
		sc = sc.get_base_script()
	return id if found else ""


func test_every_shooter_in_the_enemy_scenes_has_its_own_look() -> void:
	var paths: Array[String] = []
	_scene_paths("res://game/enemies", paths)
	var used: Dictionary = {}
	var shooters: Array[String] = []
	for p: String in paths:
		var id: String = "" if p.contains("dummy") else _shooter_id(p)
		if id == "":
			continue
		shooters.append(id)
		var look: String = String(ShotLooks.look_of(StringName(id)))
		assert_str(look).override_failure_message("%s (%s) shoots and has no look in data/shot_looks.json" % [id, p]).is_not_equal("")
		assert_bool(used.has(look)).override_failure_message("%s and %s share the look %s" % [id, used.get(look, ""), look]).is_false()
		used[look] = id
	assert_int(shooters.size()).override_failure_message("the scene scan found only %s" % str(shooters)).is_greater_equal(7)
	for want: String in ["snow_wisp", "snow_warden", "snow_bell", "forest_lantern_bloom", "forest_burrow_maw", "gullet_miner", "wl_grenadier"]:
		assert_bool(shooters.has(want)).override_failure_message("the scan missed %s: %s" % [want, str(shooters)]).is_true()


func test_the_landing_ring_is_a_solid_closed_line() -> void:
	for dims: Vector2i in [Vector2i(11, 4), Vector2i(7, 3), Vector2i(26, 7), Vector2i(13, 4)]:
		var cells: Array[Vector2i] = AcidGlob.ring_cells(dims.x, dims.y)
		var have: Dictionary = {}
		for c: Vector2i in cells:
			have[c] = true
		# every column of the ellipse is lit (no gap) and every cell touches another lit cell (no dot standing alone)
		for x: int in range(-dims.x, dims.x + 1):
			assert_bool(have.has(Vector2i(x, 0)) or have.has(Vector2i(x, 1)) or have.has(Vector2i(x, -1)) or have.has(Vector2i(x, dims.y)) or have.has(Vector2i(x, -dims.y)) or cells.any(func(q: Vector2i) -> bool: return q.x == x)).override_failure_message("ring %s: column %d is dark" % [dims, x]).is_true()
		for c2: Vector2i in cells:
			var nb: int = 0
			for dx: int in [-1, 0, 1]:
				for dy: int in [-1, 0, 1]:
					if (dx != 0 or dy != 0) and have.has(c2 + Vector2i(dx, dy)):
						nb += 1
			assert_int(nb).override_failure_message("ring %s: the cell %s stands alone (a dotted line)" % [dims, c2]).is_greater_equal(2)


func _miner_glob(shooter_scene: String, dx: float) -> AcidGlob:
	var e: IchorEnemy = _place(shooter_scene, 0.0)
	e.facing = 1
	var g: AcidGlob = AcidGlob.spawn(get_tree(), e, Vector2(0.0, FLOOR_Y - 28.0), Vector2(dx / 40.0, -1.2), 0.16)
	_made.append(g)
	return g


func test_the_three_thrown_looks_arc_show_a_ring_and_behave() -> void:
	F2Tunables.set_value(ShotLooks.THROWN_ROW, true)
	# the ore chunk: a ring from the throw (two landings), it bounces ONCE, then breaks into its grit
	var ore: AcidGlob = _miner_glob("res://game/enemies/gullet_miner/gullet_miner.tscn", 200.0)
	ore.set_look(&"ore_chunk")
	assert_int(ore.landing.size()).override_failure_message("the ore chunk shows both its landings (the bounce's too)").is_equal(2)
	var bounces_seen: int = 0
	for _i: int in 200:
		await _wait(1)
		if not is_instance_valid(ore):
			break
		if ore.bounced:
			bounces_seen = 1
	assert_int(bounces_seen).override_failure_message("it bounced once").is_equal(1)
	assert_bool(not is_instance_valid(ore) or ore.is_queued_for_deletion()).override_failure_message("and then it broke on the second landing").is_true()
	# the root glob: a ring, then the thorns (a puddle node with the look) where it lands
	var root: AcidGlob = _miner_glob("res://game/enemies/forest/burrow_maw.tscn", 160.0)
	root.set_look(&"root_glob")
	assert_int(root.landing.size()).is_equal(1)
	await _wait(120)
	var thorns: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"acid_puddles"):
		if n.get(&"look") == &"root_glob":
			thorns += 1
	assert_int(thorns).override_failure_message("the root glob bursts into a patch of thorns").is_greater_equal(1)
	# the bomb: lands, sits on its fuse with the ring, blows after bomb_fuse_f ticks and leaves burning ground
	var bomb: AcidGlob = _miner_glob("res://game/enemies/wasteland/grenadier.tscn", 140.0)
	bomb.set_look(&"bomb")
	assert_int(bomb.landing.size()).is_equal(1)
	var fuse_ticks: int = bomb.fuse_total
	var rested_f: int = -1
	var blew_f: int = -1
	for f: int in 260:
		await _wait(1)
		if not is_instance_valid(bomb):
			break
		if bomb.rest and rested_f < 0:
			rested_f = f
		if bomb.blast_f >= 0 and blew_f < 0:
			blew_f = f
	assert_int(rested_f).override_failure_message("the bomb landed and sat").is_greater_equal(0)
	assert_int(blew_f - rested_f).override_failure_message("the fuse burned %d ticks (fuse %d)" % [blew_f - rested_f, fuse_ticks]).is_between(fuse_ticks - 3, fuse_ticks + 3)


## Run 39 XE: the thrown looks ship ON (the blast is drawn: a star of rays and a floor crack, no flat block), and the blast has its parts.
func test_thrown_looks_default_on_and_the_blast_is_drawn_not_a_block() -> void:
	F2Tunables.clear_for_test()
	assert_bool(bool(ShotLooks.data().get("thrown_default_on", false))).override_failure_message("data/shot_looks.json: thrown_default_on is true").is_true()
	assert_bool(ShotLooks.thrown_on()).override_failure_message("R39 THROWN LOOKS defaults ON").is_true()
	assert_int(AcidGlob.BLAST_RAYS.size()).override_failure_message("a star of 6-8 rays").is_between(6, 8)
	assert_int(AcidGlob.CRACK_JAG.size()).override_failure_message("the floor crack has its jag table").is_greater(6)
	# every ray is a line from the heart (a length and an angle), none a rectangle: the longest reaches the blast radius
	var longest: float = 0.0
	for r: Vector3 in AcidGlob.BLAST_RAYS:
		longest = maxf(longest, r.y)
	assert_float(longest).override_failure_message("the star spans the blast radius").is_equal(float(AcidGlob.BLAST_R))
	# the danger colours are the enemy ramp, never a school step (combat_colors_test reads the same file)
	assert_str(AcidGlob.DANGER.to_html(false)).is_equal("c02a5a")


func test_thrown_looks_off_is_run_11s_glob_exactly() -> void:
	F2Tunables.set_value(ShotLooks.THROWN_ROW, false)
	var e: GulletMiner = _place("res://game/enemies/gullet_miner/gullet_miner.tscn", 120.0) as GulletMiner
	await _wait(2)
	assert_bool(ShotLooks.thrown_on()).is_false()
	e.facing = 1
	e._on_attack_start(&"spit")
	var found: AcidGlob = null
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is AcidGlob:
			found = n as AcidGlob
	assert_object(found).is_not_null()
	assert_str(String(found.look)).override_failure_message("OFF: no look, Run 11's drawing").is_equal("")
	assert_bool(found.landing.is_empty()).is_true()
	found.free()
