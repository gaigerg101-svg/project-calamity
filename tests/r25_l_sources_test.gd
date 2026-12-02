extends GdUnitTestSuite
## Run 25 lane L (L2, L3): the room's sources. Every manifest light kind gets its banded light (a window: a floor pool, never a disc; a door
## and a shrine dark until the room is clear, the door's light growing in three flat steps as it swings); no light colour is the parry's gold
## whatever colour the manifest samples; the emissive layer hangs under its picture, unlit, its pixels at full value with their own hue.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const MDIR: String = "user://tests/r25l_src_manifests/"

var _room: TrialsRoom
var _keep: Dictionary = {}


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
	HeroHud.enabled = false
	GameState.reset()
	_keep = {"path": Chain.chain_path, "dir": RoomLights.manifest_dir}
	Chain.chain_path = "user://tests/r25l_src_chain.cfg"
	Chain.active = true  # the reward altar waits only in the chain
	Chain.rewarded.clear()
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0
	RoomLights.override = {}
	RoomLights.manifest_dir = MDIR


func after_test() -> void:
	_free_room()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	Chain.chain_path = String(_keep["path"])
	Chain.active = false
	Chain.rewarded.clear()
	RoomLights.manifest_dir = String(_keep["dir"])
	HeroHud.enabled = true
	F2Tunables.end_test()


## Frees the room (and with it its rig and lights) at once, even when a test stopped on a failed assert.
func _free_room() -> void:
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null


func _load(id: String, items: Array) -> void:
	_free_room()  # one room at a time: a room left in the tree answers RoomLights.of() for the next (the sharded gate's failure)
	DirAccess.make_dir_recursive_absolute(MDIR + id)
	var f: FileAccess = FileAccess.open(MDIR + id + "/props.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	_room.set(&"wave", 99)
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame
	await get_tree().physics_frame


static func _parry_gold(c: Color) -> bool:
	return c.h * 360.0 >= 38.0 and c.h * 360.0 <= 62.0 and c.s >= 0.45 and c.v >= 0.7


func test_no_light_colour_is_parry_gold() -> void:
	var kinds: Dictionary = RoomLights.load_data().get("_kinds", {}) as Dictionary
	var samples: Array[String] = ["#ffc934", "#fff08a", "#e8b070", "#ff9a3c", "#cf9d68", "#9b4f17", "#a58983", "#465574", "#744933"]
	var bad: Array[String] = []
	for k: Variant in kinds.keys():
		var kd: Dictionary = kinds[k] as Dictionary
		var own: Color = RoomLights.light_colour({}, kd)
		if _parry_gold(own):
			bad.append("%s own %s" % [k, own.to_html(false)])
		for sc: String in samples:
			var c: Color = RoomLights.light_colour({"colour": sc}, kd)
			if _parry_gold(c):
				bad.append("%s %s -> %s" % [k, sc, c.to_html(false)])
	assert_array(bad).is_empty()


func test_door_and_shrine_wait_for_the_clear_room() -> void:
	await _load("chapel", [
		{"piece": "door", "layer": "play", "rect": [1454, 200, 60, 120], "light": {"kind": "door", "at": [1484, 280], "colour": "#e8b070"}},
		{"piece": "candle_stand", "layer": "play", "rect": [587, 180, 58, 141], "light": {"kind": "candelabrum", "at": [616, 202], "colour": "#a58983"}},
		{"piece": "window", "layer": "far", "rect": [42, 30, 96, 220], "light": {"kind": "window", "at": [92, 108], "colour": "#465574", "box": [63, 46, 74, 159]}},
		{"piece": "reward_altar", "layer": "play", "rect": [1330, 304, 20, 16], "light": {"kind": "reward", "at": [1340, 284]}}])
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	assert_int(rl.lights.size()).is_equal(6)  # a wall pool + a floor pool for the door, the stand and the altar; the window has no light
	assert_int(rl.pools.size()).is_equal(1)   # it has its floor pool
	assert_float(rl.pools[0].position.y).is_equal(float(_room.floor_y))
	var door: BandedLight = null
	for a: Dictionary in rl.anchors:
		if String(a["kind"]) == "door":
			door = a["light"] as BandedLight
	assert_object(door).is_not_null()
	assert_bool(door.enabled).is_false()
	var altar: BandedLight = (rl.anchors.filter(func(a: Dictionary) -> bool: return String(a["kind"]) == "reward")[0] as Dictionary)["light"] as BandedLight
	assert_bool(altar.enabled).is_false()
	assert_that(door.color).is_equal(Color("b5b4d0"))  # cool moonlight, never the sampled amber
	_room.exit_open = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	var e0: float = door.energy
	assert_bool(door.enabled).is_true()
	var alt: Node = _room.get(&"reward_node") as Node
	print("R25L ALTAR node=%s lit=%s" % [str(alt != null), str(alt.call(&"lit")) if alt != null else "-"])
	assert_bool(alt != null and bool(alt.call(&"lit"))).is_true()  # the chain is active (before_test): the item waits on the clear room
	if alt != null and bool(alt.call(&"lit")):
		assert_bool(altar.enabled).is_true()  # the item waits: its own colour lights the altar
		assert_that(altar.color).is_equal(BigMoment.ramp(StringName(str(alt.get(&"item"))))[3])
		alt.set(&"fired", true)  # taken
		await get_tree().physics_frame
		await get_tree().physics_frame
		assert_bool(altar.enabled).is_false()
	else:
		assert_bool(altar.enabled).is_false()  # no altar node (TRIALS) or nothing waiting: no light
	for i: int in 30:
		await get_tree().physics_frame
	assert_float(door.energy).is_greater(e0)
	assert_float(door.energy).is_equal_approx(door.base_energy, 0.001)


func test_emissive_hangs_under_its_picture_unlit() -> void:
	await _load("chapel", [
		{"piece": "candle_stand", "layer": "play", "rect": [587, 180, 58, 141], "light": {"kind": "candelabrum", "at": [616, 202], "box": [594, 183, 44, 27]}}])
	var rl: RoomLights = (_room.get_node_or_null(^"RoomLights") as RoomLights)
	if not ResourceLoader.exists("res://art/arenas/trials/chapel/play_emit.png"):
		return  # no mask for this room's pictures yet (tools/r25/l_emissive.py writes it with lane C's manifest)
	assert_int(rl.emissive.size()).is_greater_equal(1)
	for sp: Sprite2D in rl.emissive:
		assert_int(sp.light_mask).is_equal(0)
		var flames: bool = sp.get_parent().name == &"PlayArt"  # the play picture holds the flames; far holds windows (brightened, no bloom)
		assert_bool(sp.get_parent() is CanvasItem and sp.get_parent() != _room).is_true()
		var img: Image = sp.texture.get_image()
		img.convert(Image.FORMAT_RGBA8)
		var seen: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5:
					seen += 1
					if flames:
						assert_float(maxf(c.r, maxf(c.g, c.b))).is_greater(0.98)
					else:
						assert_float(maxf(c.r, maxf(c.g, c.b)) * RoomLights.EMIT_GAIN).is_less(1.0)
					assert_float(c.a).is_equal(1.0)
		assert_int(seen).is_greater(0)


## The shaped light pictures stay pixel art: a few flat levels (bands + black), alpha 255, the shape where it should be.
func test_shaped_light_pictures_are_banded() -> void:
	for shape: String in ["ellipse", "floor", "cone", "shaft", "band"]:
		var tex: Texture2D = BandedLight.shape_texture(shape, 20, 6 if shape == "floor" else 40, 3, 0.35 if shape == "shaft" else 0.0)
		var img: Image = tex.get_image()
		img.convert(Image.FORMAT_RGBA8)
		var levels: Dictionary = {}
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				assert_float(c.a).is_equal(1.0)
				levels[roundi(c.r * 255.0)] = true
		assert_int(levels.size()).override_failure_message("%s: %d levels" % [shape, levels.size()]).is_less_equal(4 + 1)
		assert_int(levels.size()).is_greater_equal(3)
	# a cone is lit at its apex (the top centre) and dark above it; a shaft's lit band is further right at its foot than at its top
	var cone: Image = BandedLight.shape_texture("cone", 20, 40, 3).get_image()
	var p: int = BandedLight.PAD
	assert_float(cone.get_pixel(p + 20, p + 1).r).is_greater(0.5)
	assert_float(cone.get_pixel(p + 20, p - 4).r).is_equal(0.0)
	var shaft: Image = BandedLight.shape_texture("shaft", 10, 100, 3, 0.35).get_image()
	var top_x: int = _brightest_x(shaft, p + 2)
	var foot_x: int = _brightest_x(shaft, p + 90)
	assert_int(foot_x - top_x).is_between(25, 38)


func _brightest_x(img: Image, y: int) -> int:
	var best: float = -1.0
	var bx: int = 0
	var first: int = -1
	var last: int = -1
	for x: int in img.get_width():
		var v: float = img.get_pixel(x, y).r
		if v > best + 0.001:
			best = v
			first = x
			last = x
		elif absf(v - best) <= 0.001:
			last = x
	bx = (first + last) / 2
	return bx


## The title's warm-up (RoomLights.warm_step, the Preloader) makes every shaped light picture the rooms ask for: a room then adds none.
func test_the_title_warm_up_makes_every_room_picture() -> void:
	RoomLights.manifest_dir = "res://art/arenas/trials/"
	RoomLights.warmed = false
	RoomLights._warm_room = 0
	RoomLights._warm_f = -1
	var host: Node = Node.new()
	get_tree().root.add_child(host)
	var steps: int = 0
	while RoomLights.warm_step(host) and steps < 200:
		steps += 1
		await get_tree().process_frame
	assert_bool(RoomLights.warmed).is_true()
	var made: int = BandedLight._shape_cache.size()
	for id: String in ["yard", "gallery", "cistern", "loft", "chapel", "processional"]:
		await _load(id, [])  # a manifest of its own would add none; the real room is what matters below
	RoomLights.manifest_dir = "res://art/arenas/trials/"
	for id: String in ["yard", "chapel", "loft", "cistern"]:
		_free_room()
		Trials.active = true
		Trials.chain = true
		for k: int in Trials.room_count():
			if String(Trials.room(k).get("id", "")) == id:
				Trials.room_index = k
		_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
		_room.name = "World"
		_room.set(&"wave", 99)
		get_tree().root.add_child(_room)
		await get_tree().physics_frame
	print("R25L WARM steps=%d shapes=%d after_rooms=%d" % [steps, made, BandedLight._shape_cache.size()])
	assert_int(BandedLight._shape_cache.size()).is_equal(made)
	host.queue_free()


## A room can keep a source's wall pool at its old size while its floor pool grows (the Chapel's stand, the lead's Build 2 follow-up).
func test_a_wall_pool_can_stay_small() -> void:
	var kd: Dictionary = {"radius": 62, "wall_radius": 44, "wall_e_k": 0.6}
	var src: Vector2 = Vector2(616, 202)
	var wall: Dictionary = RoomLights.part_args({}, {}, "candelabrum", kd, {"shape": "ellipse", "rx": 0.45, "ry": 0.9}, {"floor_y": 320}, src)
	var floor: Dictionary = RoomLights.part_args({}, {}, "candelabrum", kd, {"shape": "floor", "rx": 1.1, "ry": 6}, {"floor_y": 320}, src)
	assert_int(int(wall["rx"])).is_equal(roundi(0.45 * 44.0))
	assert_int(int(wall["ry"])).is_equal(roundi(0.9 * 44.0))
	assert_float(float(wall["e_k"])).is_equal(0.6)
	assert_int(int(floor["rx"])).is_equal(roundi(1.1 * 62.0))
	assert_float(float(floor["e_k"])).is_equal(1.0)
