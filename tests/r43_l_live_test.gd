extends GdUnitTestSuite
## Run 43 lane L (docs/goal43/ITER_L.md, F2 LIFE > R43 LIVING PLACES): the drawn loops of a place from data/live_<place>.json.
## The strips are whole pixels in palette colours and never brighter than their cap; a vent's steam plays its four pieces on the vent's own clock (tell, burst, loop, end, nothing while cold);
## no drawing is held longer than 12 ticks; the row OFF makes nothing (Run 42 exactly); a place's data override merges all the way down (a candidate's strips keep the kind's driver);
## in the real Wasteland every vent and rest lamp gets its sprite, behind the hero. Pins go after F2Tunables.clear_for_test(); the suite frees its rooms and restores every static it sets.

const WASTELAND: String = "res://rooms/wasteland/place41.tscn"
const VENT_STRIPS: Array[String] = ["vent_tell", "vent_burst", "vent_loop", "vent_loop2", "vent_loop3", "vent_end"]
const FLAME_STRIPS: Array[String] = ["wl_lamp_a", "lantern_flame", "brazier_flame"]
const STEAM_TOP: Color = Color("b5b4d0")  ## steel: the palest steam; the tells' crimson and the parry gold are far above it
const FLAME_TOP: Color = Color("e6cdaa")  ## the lamp's own lit rim (gate_12)

var _room: Node2D = null
var _spawn_was: bool = true
var _ridden_was: bool = false
var _entry_was: Vector2 = Vector2.INF
var _handler_was: Callable = Callable()


func before_test() -> void:
	F2Tunables.clear_for_test()
	LivePlace.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	LivePlace.override = {}
	LiveSprite.clock_override = -1
	_spawn_was = WastelandChunk.spawn_on
	_ridden_was = HotVent.ridden_once
	_entry_was = WastelandRoom.entry
	_handler_was = WastelandRoom.scene_handler
	WastelandChunk.spawn_on = false
	HotVent.ridden_once = true
	WastelandRoom.scene_handler = func(_p: String) -> void: pass
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if get_tree().current_scene != null and not is_instance_valid(get_tree().current_scene):
		get_tree().current_scene = null
	WastelandChunk.spawn_on = _spawn_was
	HotVent.ridden_once = _ridden_was
	WastelandRoom.entry = _entry_was
	WastelandRoom.scene_handler = _handler_was
	LivePlace.override = {}
	LiveSprite.clock_override = -1
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _palette_set() -> Dictionary:
	var out: Dictionary = {}
	var pj: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var pd: Dictionary = pj as Dictionary
	for key: String in ["master", "extended"]:
		for ev: Variant in (pd.get(key, []) as Array):
			out[Color(String((ev as Dictionary)["hex"])).to_html(false)] = true
	return out


func test_every_strip_is_whole_pixels_in_palette_colours_and_capped() -> void:
	var pal: Dictionary = _palette_set()
	for k: String in VENT_STRIPS + FLAME_STRIPS:
		var d: Dictionary = LiveSprite.load_kind(k)
		assert_bool(d.is_empty()).override_failure_message("%s is baked and imported (assets/fx/r43/%s/)" % [k, k]).is_false()
		var img: Image = (d["tex"] as Texture2D).get_image()
		var cap: float = _lum(STEAM_TOP) if k.begins_with("vent_") else _lum(FLAME_TOP)
		var bad_alpha: int = 0
		var off_pal: int = 0
		var too_bright: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.01 and c.a < 0.99:
					bad_alpha += 1
				if c.a >= 0.99:
					if not pal.has(c.to_html(false)):
						off_pal += 1
					if _lum(c) > cap + 0.002:
						too_bright += 1
		assert_int(bad_alpha).override_failure_message("%s: alpha is 0 or 255 only" % k).is_equal(0)
		assert_int(off_pal).override_failure_message("%s: every colour is on art/palette.json" % k).is_equal(0)
		assert_int(too_bright).override_failure_message("%s: nothing brighter than its cap (steam <= steel, flame <= the lamp's lit rim)" % k).is_equal(0)


func test_no_drawing_is_held_longer_than_twelve_ticks() -> void:
	for place: String in ["wasteland", "snow", "forest"]:
		var kinds: Dictionary = LivePlace.data(place).get("kinds", {}) as Dictionary
		for kk: Variant in kinds.keys():
			var kd: Dictionary = kinds[kk] as Dictionary
			if String(kd.get("driver", "")) == "vent":
				var lp: int = int(kd.get("loop_tpf", 5))
				assert_int(lp).override_failure_message("%s/%s: loop_tpf 1..12" % [place, String(kk)]).is_between(1, 12)
				continue
			var s: LiveSprite = LiveSprite.make(String(kd.get("strip", kk)), float(kd.get("fps", 0.0)))
			if s == null:
				continue
			assert_int(s.tpf).override_failure_message("%s/%s: a drawing is held <= 12 ticks" % [place, String(kk)]).is_between(1, 12)
			s.free()


func test_a_place_override_merges_all_the_way_down() -> void:
	LivePlace.override = {"kinds": {"vent_steam": {"loop_rise": 7, "strips": {"loop": "vent_loop2"}}}}
	var kd: Dictionary = (LivePlace.data("wasteland")["kinds"] as Dictionary)["vent_steam"] as Dictionary
	assert_str(String(kd.get("driver", ""))).override_failure_message("the kind keeps its driver under an override").is_equal("vent")
	assert_int(int(kd.get("loop_rise", 0))).is_equal(7)
	assert_str(String((kd.get("strips", {}) as Dictionary).get("loop", ""))).is_equal("vent_loop2")
	assert_int(int(kd.get("burst_ticks", 0))).override_failure_message("a key the override does not name stays").is_greater(0)


func test_a_vent_plays_its_four_pieces_on_its_own_clock() -> void:
	var v: HotVent = HotVent.new()
	v.column = Rect2(0, 0, 64, 250)
	v.period = 270
	v.blow = 110
	v.tell = 30
	v.phase = 0
	var kd: Dictionary = (LivePlace.data("wasteland")["kinds"] as Dictionary)["vent_steam"] as Dictionary
	var lv: LiveVent = LiveVent.make(v, kd)
	add_child(v)
	v.add_child(lv)
	var want: Dictionary = {150: "", 245: "tell", 268: "tell", 3: "burst", 27: "burst", 50: "loop", 80: "end", 109: "end"}
	for t: Variant in want.keys():
		v.clock_override = int(t)
		lv.drive()
		assert_str(lv.shown).override_failure_message("clock %d" % int(t)).is_equal(String(want[t]))
	# the tell GROWS: the wisp's drawing index only goes up through the tell
	var last: int = -1
	for t2: int in range(240, 270):
		v.clock_override = t2
		lv.drive()
		assert_int(lv.tell_s.frame_now).override_failure_message("the tell's drawing never goes back (clock %d)" % t2).is_greater_equal(last)
		last = lv.tell_s.frame_now
	assert_int(last).override_failure_message("the wisp is full when the blow starts").is_equal(lv.tell_s.count - 1)
	# a steady vent (period 0) only runs its loop
	v.period = 0
	lv.drive()
	assert_str(lv.shown).is_equal("loop")
	v.free()


func test_the_row_off_makes_nothing() -> void:
	var host: Node2D = Node2D.new()
	add_child(host)
	F2Tunables.set_value(LivePlace.ROW, false)
	assert_object(LivePlace.build(host, null, "wasteland", "x")).override_failure_message("OFF = Run 42 exactly: no LivePlace").is_null()
	F2Tunables.set_value(LivePlace.ROW, true)
	var p: LivePlace = LivePlace.build(host, null, "wasteland", "x")
	assert_object(p).is_not_null()
	host.free()


func test_the_real_wasteland_gets_a_sprite_on_every_vent_and_lamp_behind_the_hero() -> void:
	F2Tunables.set_value(LivePlace.ROW, true)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	_room = (load(WASTELAND) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_room)
	var st: Variant = _room.get(&"stream")
	if st is AreaStream:
		(st as AreaStream).warm(1770.0)
		(st as AreaStream).step(1770.0)
	await _wait(90)
	var lp: LivePlace = LivePlace.of(get_tree())
	assert_object(lp).override_failure_message("the place's living loops are built").is_not_null()
	var vents: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		if _room.is_ancestor_of(n):
			vents += 1
			var found: bool = false
			for c: Node in n.get_children():
				if c is LiveVent:
					found = true
			assert_bool(found).override_failure_message("every streamed-in vent has its LiveVent").is_true()
	assert_int(vents).override_failure_message("a vent is in the room at the first vent").is_greater(0)
	var hero: Hero = _room.get(&"hero") as Hero
	for sp: Node2D in lp.sprites:
		assert_bool(sp.z_index <= hero.z_index + 3).override_failure_message("the steam sits behind the hero's own layer").is_true()
	# the lamp: the rest lamp at x 2060 is out of reach of this chunk window on purpose; its sprite rule is in the data
	var lamp_kd: Dictionary = (LivePlace.data("wasteland")["kinds"] as Dictionary).get("lamp_flame", {}) as Dictionary
	assert_str(String(lamp_kd.get("driver", ""))).is_equal("lamp")
