extends GdUnitTestSuite
## Run 25 lane L (L1): the light rig in every Trials room (game/world/lighting/room_lights.gd). F2 LIGHT > R25 ROOM LIGHTS on: every chain room
## has one LightRig and one RoomLights, its pictures dimmed to its ambient, his rim aimed at the room's key, never more than 16 lights on screen in
## a 12-shard kill burst (room lights first, shots next, the shards dropped first); off: nothing is added (the Run 24 room). The mixed case:
## WORLD > R25 ROOM PROPS off + lights on reads props_r24.json.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const MDIR: String = "user://tests/r25l_manifests/"

var _room: TrialsRoom
var _keep: Dictionary = {}


class _Shot extends Node2D:
	var light_color: Color = Color("8f80f0")
	var light_energy: float = 0.6
	var light_radius_px: int = 16

	func _ready() -> void:
		add_to_group(&"light_sources")


func before_test() -> void:
	# Run 21 lesson: a test that reads a whole-tree group (the lights on screen, the room lights, the current camera) clears what an earlier
	# suite left in the tree first: the sharded gate's shard 3 ran this suite after a suite that left a Yard behind
	for n: Node in get_tree().root.get_children():
		if n is TrialsRoom:
			get_tree().root.remove_child(n)
			n.free()
	F2Tunables.clear_for_test()
	RoomLights.register_f2()
	F2Tunables.set_value(RoomLights.ROW, true)  # lead 11:45: the row defaults OFF until the look passes; these suites test it ON
	# Run 26 (L): this suite pins Run 25's light (its lanterns' halos and pools, its candles' ovals). The OFF side of the Run 26 rows kept by the
	# judge (R26 LOFT BELL LIGHT, R26 GALLERY DESK LIGHT, R26 SURFACE POOLS) IS that system; their ON side is tests/r26_l_*.
	F2Tunables.set_value(RoomLights.LOFT_ROW, false)
	F2Tunables.set_value(RoomLights.GALLERY_ROW, false)
	F2Tunables.set_value(RoomLights.SURFACE_ROW, false)
	HeroHud.enabled = false
	GameState.reset()
	_keep = {"path": Chain.chain_path, "dir": RoomLights.manifest_dir}
	Chain.chain_path = "user://tests/r25l_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0
	RoomLights.override = {}
	RoomLights.manifest_dir = MDIR
	for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
		n.remove_from_group(&"light_sources")


func after_test() -> void:
	_drop()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	Chain.active = false
	Chain.chain_path = String(_keep["path"])
	RoomLights.manifest_dir = String(_keep["dir"])
	RoomLights.override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop() -> void:  # at once (free, not queue_free): no room, rig or light outlives its test, even after a failed assert
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null


func _load_chain(id: String) -> void:
	_drop()
	Trials.active = true
	Trials.chain = true
	var i: int = -1
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			i = k
	assert_int(i).is_greater_equal(0)
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	_room.set(&"wave", 99)
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame
	await get_tree().physics_frame


func _chain_ids() -> Array[String]:
	Trials.active = true
	Trials.chain = true
	var out: Array[String] = []
	for k: int in Trials.room_count():
		out.append(String(Trials.room(k).get("id", "")))
	return out


## A manifest with `n` light anchors along the floor around x0 (play layer), written to the test folder.
func _write_manifest(id: String, file: String, n: int, x0: float) -> void:
	DirAccess.make_dir_recursive_absolute(MDIR + id)
	var props: Array = []
	for i: int in n:
		props.append({"piece": "candle_stand", "layer": "play", "rect": [x0 + i * 40.0, 280, 8, 40], "light": {"at": [x0 + 4.0 + i * 40.0, 282], "kind": "candle"}})
	var f: FileAccess = FileAccess.open(MDIR + id + "/" + file, FileAccess.WRITE)
	f.store_string(JSON.stringify({"props": props}))
	f.close()


func _remove_manifests(id: String) -> void:
	for file: String in ["props.json", "props_r24.json"]:
		if FileAccess.file_exists(MDIR + id + "/" + file):
			DirAccess.remove_absolute(MDIR + id + "/" + file)


func test_every_chain_room_has_one_rig() -> void:
	for id: String in _chain_ids():
		await _load_chain(id)
		var rigs: int = 0
		for n: Node in get_tree().get_nodes_in_group(&"light_rig"):
			if _room.is_ancestor_of(n):
				rigs += 1
		print("R25L RIG %s rigs=%d room_lights=%s ambient=%s" % [id, rigs, str((_room.get_node_or_null(^"RoomLights") as RoomLights) != null), str((_room.get_node_or_null(^"RoomLights") as RoomLights).ambient if (_room.get_node_or_null(^"RoomLights") as RoomLights) != null else Color.WHITE)])
		assert_int(rigs).override_failure_message("%s: %d rigs" % [id, rigs]).is_equal(1)
		var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
		assert_object(rl).is_not_null()
		var play: CanvasItem = _room.get_node_or_null(^"PlayArt") as CanvasItem
		if play != null:
			assert_that(play.self_modulate).is_equal(Color.WHITE)  # the ambient is a tone on the darks (lit_surface), not a multiply
			assert_int(play.light_mask & RoomLights.ROOM_MASK).is_equal(RoomLights.ROOM_MASK)
		# the actors are never dimmed: no CanvasModulate darker than white
		for cm: Node in _room.find_children("*", "CanvasModulate", true, false):
			assert_that((cm as CanvasModulate).color).is_equal(Color.WHITE)


func test_off_is_the_run_24_room() -> void:
	RoomLights.register_f2()
	F2Tunables.set_value(RoomLights.ROW, false)
	for id: String in ["chapel", "yard"]:
		await _load_chain(id)
		assert_object(_room.get_node_or_null(^"Lighting")).is_null()
		assert_object(_room.get_node_or_null(^"RoomLights")).is_null()
		assert_object(_room.get_node_or_null(^"PostGrade")).is_null()
		var extra: Array[String] = []
		for l: Node in _room.find_children("*", "Light2D", true, false):
			if not _room.hero.is_ancestor_of(l):  # the hero's own HeroLight is Run 24's
				extra.append(str(_room.get_path_to(l)))
		assert_array(extra).is_empty()
		assert_int(_room.find_children("*", "CanvasModulate", true, false).size()).is_equal(0)
		for n: String in ["Backdrop_far", "Backdrop_mid", "PlayArt"]:
			var ci: CanvasItem = _room.get_node_or_null(NodePath(n)) as CanvasItem
			if ci != null:
				assert_that(ci.self_modulate).is_equal(Color.WHITE)
				assert_int(ci.light_mask).is_equal(1)


func test_the_rim_faces_the_key() -> void:
	await _load_chain("chapel")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	_room.hero.global_position = Vector2(rl.key_pos.x - 300.0, 320.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var d: Vector2 = rl.rig.hero_mat.get_shader_parameter(&"key_dir") as Vector2
	assert_float(d.x).is_greater(0.0)
	_room.hero.global_position = Vector2(rl.key_pos.x + 300.0, 320.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	d = rl.rig.hero_mat.get_shader_parameter(&"key_dir") as Vector2
	assert_float(d.x).is_less(0.0)
	assert_that(rl.rig.hero_mat.get_shader_parameter(&"rim_color")).is_equal(rl.key_color)


func test_a_kill_burst_never_passes_16_lights() -> void:
	_write_manifest("chapel", "props.json", 5, 140.0)  # 5 candle stands = 10 room lights (a wall pool + a floor pool each)
	await _load_chain("chapel")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	_room.hero.global_position = Vector2(320.0, 320.0)
	_room.cam.reset()
	await get_tree().physics_frame
	assert_int(rl.lights.size()).is_equal(10)
	var per: int = rl.shape_parts("candle").size()
	assert_int(per).is_equal(2)
	var shots: Array[_Shot] = []
	for i: int in 3:
		var s: _Shot = _Shot.new()
		s.position = Vector2(420.0 + 30.0 * i, 200.0)
		_room.add_child(s)
		shots.append(s)
	for i: int in 12:
		IchorDrop.spawn(get_tree(), Vector2(240.0 + 12.0 * i, 290.0), 1)
	var worst: int = 0
	for f: int in 20:
		await get_tree().physics_frame
		worst = maxi(worst, RoomLights.lights_on_screen(get_tree()))
	print("R25L BURST room_on_screen=%d rig_used=%d worst_on_screen=%d" % [rl.on_screen, rl.rig.used, worst])
	assert_int(rl.on_screen).is_equal(10)
	assert_int(worst).is_less_equal(RoomLights.CAP)
	# the shots kept their lights; the shards were dropped first (6 left for 3 shots + 3 shards)
	assert_int(rl.rig.used).is_equal(RoomLights.CAP - 10)
	var shot_lit: int = 0
	for i: int in rl.rig.used:
		for s: _Shot in shots:
			if rl.rig.lights[i].global_position == s.global_position.round():
				shot_lit += 1
	assert_int(shot_lit).is_equal(3)
	for s: _Shot in shots:
		s.queue_free()
	_remove_manifests("chapel")


func test_props_off_reads_the_run_24_anchors() -> void:
	_write_manifest("loft", "props.json", 6, 100.0)
	_write_manifest("loft", "props_r24.json", 4, 600.0)
	F2Tunables.add_toggle("WORLD", RoomLights.PROPS_ROW, "R25 ROOM PROPS", "test row", true)
	await _load_chain("loft")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	assert_str(rl.manifest_path).ends_with("loft/props.json")
	assert_int(rl.lights.size()).is_equal(12)
	F2Tunables.set_value(RoomLights.PROPS_ROW, false)
	await _load_chain("loft")
	rl = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	print("R25L MIXED props_off manifest=%s lights=%d" % [rl.manifest_path, rl.lights.size()])
	assert_str(rl.manifest_path).ends_with("loft/props_r24.json")
	assert_int(rl.lights.size()).is_equal(8)
	assert_float(rl.lights[0].global_position.x).is_equal(604.0)
	_remove_manifests("loft")


func test_room_lights_reach_only_the_pictures() -> void:
	_write_manifest("yard", "props.json", 3, 200.0)
	await _load_chain("yard")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	for l: BandedLight in rl.lights:
		assert_int(l.range_item_cull_mask).is_equal(RoomLights.ROOM_MASK)
		assert_float(l.global_position.x).is_equal(roundf(l.global_position.x))
		assert_float(l.global_position.y).is_equal(roundf(l.global_position.y))
	assert_int(_room.hero.light_mask & RoomLights.ROOM_MASK).is_equal(0)
	# the pictures carry the lit surface with the room's cap (a light never lifts a pixel past it); the labs' surface keeps cap 1 (off)
	var play: CanvasItem = _room.get_node(^"PlayArt") as CanvasItem
	assert_object((play.material as ShaderMaterial).shader).is_same(rl.surface.shader)  # the Yard's play picture: its own copy (the moon rim)
	assert_float(float(rl.surface.get_shader_parameter(&"cap"))).is_equal_approx(RoomLights.LIGHT_CAP, 0.0001)
	var lab: ShaderMaterial = ShaderMaterial.new()
	lab.shader = load(LightRig.SURFACE_SHADER) as Shader
	assert_float(float(lab.get_shader_parameter(&"cap") if lab.get_shader_parameter(&"cap") != null else 1.0)).is_equal(1.0)
	_remove_manifests("yard")


func test_a_big_moment_dims_the_pictures_then_returns() -> void:
	await _load_chain("gallery")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	var play: CanvasItem = _room.get_node(^"PlayArt") as CanvasItem
	assert_bool(RoomLights.dim(get_tree(), 0.5, 4)).is_true()
	await get_tree().physics_frame
	assert_float(play.self_modulate.r).is_less(1.0)
	# the return is stepped: never more than +25 % within 3 ticks (lane A's flash probe), and it ends at the ambient
	var hist: Array[float] = [play.self_modulate.r]
	for f: int in 60:
		await get_tree().physics_frame
		hist.append(play.self_modulate.r)
	for i: int in range(3, hist.size()):  # luminance (the modulate in linear light, ^2.2): lane A's flash probe bar
		assert_float(pow(hist[i] / maxf(hist[i - 3], 0.001), 2.2)).is_less_equal(1.25)
	assert_that(play.self_modulate).is_equal(Color.WHITE)
	# ticks = 0 ends a hold early through the same steps (a skipped moment), never a snap
	RoomLights.dim(get_tree(), 0.5, 200)
	await get_tree().physics_frame
	RoomLights.dim(get_tree(), 0.5, 0)
	await get_tree().physics_frame
	var a: float = play.self_modulate.r
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(play.self_modulate.r / a).is_less_equal(1.25)
	assert_float(play.self_modulate.r).is_greater(a)


func test_the_processional_warms_towards_the_gate() -> void:
	_write_manifest("processional", "props.json", 2, 140.0)  # a steady source: the room takes its ambient
	RoomLights.override = {"ambient_ramp": [[320, "#a8acc8"], [840, "#d6cac4"]]}
	await _load_chain("processional")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	var play: CanvasItem = _room.get_node(^"PlayArt") as CanvasItem
	_room.hero.global_position = Vector2(80.0, 320.0)
	_room.cam.reset()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mat: ShaderMaterial = play.material as ShaderMaterial
	var start: Color = _tone(mat)
	assert_that(start).is_equal(Color("a8acc8"))
	_room.hero.global_position = Vector2(_room.room_w - 40.0, 320.0)
	_room.cam.reset()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var end: Color = _tone(mat)
	print("R25L RAMP start=%s end=%s" % [start.to_html(false), end.to_html(false)])
	assert_float(end.r).is_greater(start.r)  # warmer and brighter at the gate
	assert_float(end.r - end.b).is_greater(start.r - start.b)
	# flat steps: every value it shows is one of RAMP_STEPS + 1 levels
	var seen: Dictionary = {}
	for x: int in range(0, int(_room.room_w), 16):
		_room.hero.global_position = Vector2(float(x), 320.0)
		_room.cam.reset()
		await get_tree().physics_frame
		seen[_tone(mat).to_html()] = true
	assert_int(seen.size()).is_less_equal(RoomLights.RAMP_STEPS + 1)
	_remove_manifests("processional")


func _tone(m: ShaderMaterial) -> Color:
	var v: Vector3 = m.get_shader_parameter(&"tone_dark") as Vector3
	return Color(v.x, v.y, v.z)


func test_the_tone_keeps_the_painted_lights() -> void:
	_write_manifest("cistern", "props.json", 2, 140.0)
	await _load_chain("cistern")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	var mat: ShaderMaterial = (_room.get_node(^"PlayArt") as CanvasItem).material as ShaderMaterial
	assert_bool(bool(mat.get_shader_parameter(&"tone_on"))).is_true()
	var dark: Color = _tone(mat)
	var mid: Vector3 = mat.get_shader_parameter(&"tone_mid") as Vector3
	assert_that(dark).is_equal(rl.ambient)
	assert_float(mid.x).is_between(dark.r, 1.0)  # the middles half way, the lights untouched (the shader's third step is x 1)
	_remove_manifests("cistern")


func test_too_many_room_lights_keep_the_cap() -> void:
	_write_manifest("chapel", "props.json", 12, 140.0)  # 24 room lights, all on one screen
	await _load_chain("chapel")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	_room.hero.global_position = Vector2(320.0, 320.0)
	_room.cam.reset()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(rl.on_screen).is_equal(RoomLights.CAP)
	assert_int(RoomLights.lights_on_screen(get_tree())).is_less_equal(RoomLights.CAP)
	_remove_manifests("chapel")


func test_the_processional_rains_towards_the_gate() -> void:
	await _load_chain("processional")
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	assert_int(rl.rain_tiles.size()).is_greater_equal(2)
	var far: Node = _room.get_node(^"Backdrop_far")
	var f0: Array[int] = []
	for sp: AnimatedSprite2D in rl.rain_tiles:
		assert_object(sp.get_parent()).is_same(far)  # behind the play picture and every actor
		assert_float(sp.position.x).is_greater_equal(400.0)  # only at the gate end of the far plate
		f0.append(sp.frame)
	for i: int in 4:
		await get_tree().physics_frame
	var moved: int = 0
	for i: int in rl.rain_tiles.size():
		if rl.rain_tiles[i].frame != f0[i]:
			moved += 1
	assert_int(moved).is_equal(rl.rain_tiles.size())


func test_the_yard_moon_lands_on_the_top_rows_only() -> void:
	RoomLights.override = {"moon_rim": {"colour": "#a8b8f0", "k": 0.3}}  # lead 13:00: the Yard's data has it off (read as frost); the mechanism stays tested
	await _load_chain("yard")
	RoomLights.override = {}
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	var play: ShaderMaterial = (_room.get_node(^"PlayArt") as CanvasItem).material as ShaderMaterial
	var far: ShaderMaterial = (_room.get_node(^"Backdrop_far") as CanvasItem).material as ShaderMaterial
	var rim: Vector3 = play.get_shader_parameter(&"top_rim") as Vector3
	assert_float(rim.z).is_greater(rim.x)  # cool
	assert_float(rim.length()).is_greater(0.05)
	assert_object(far).is_same(rl.surface)  # the far plate keeps the shared surface: no rim there
	var off: Variant = rl.surface.get_shader_parameter(&"top_rim")
	assert_bool(off == null or (off as Vector3) == Vector3.ZERO).is_true()
