extends GdUnitTestSuite
## Run 25 lane C (C1): the rooms' props. Every Trials room carries a props manifest (art/arenas/trials/<id>/props.json, written by
## tools/r22/c_rooms.py through tools/r25/c_props.py) and passes the placement rules (the same rules as tools/r25/c_props_check.py, read here
## from the manifest, data/trials.json and the room's own pictures): grounded, no undeclared overlap, one piece never twice within 320 px,
## <= 6 props on any screen, nothing in the fighters' lane brighter than the calm band allows. F2 WORLD > R25 ROOM PROPS OFF shows the Run 24
## pictures (<layer>_r24.png); its manifest (props_r24.json) fails the rules in the Chapel (the before).

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const DIR: String = "res://art/arenas/trials/%s/%s"
const ROOMS: Array[String] = ["yard", "gallery", "cistern", "loft", "chapel", "processional"]
const GAP_MAX: int = 1
const SINK_MAX: int = 3
const REPEAT_PX: float = 320.0
const PER_SCREEN: int = 6
const LANE_H: int = 96
const LANE_P90: float = 0.36

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Trials.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _data(id: String) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trials.json"))
	for r: Variant in (d["rooms"] as Array):
		if String((r as Dictionary)["id"]) == id:
			return r
	return {}


func _rect(e: Dictionary) -> Rect2i:
	var a: Array = e["rect"]
	return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))


func _lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## The placement rules over one manifest: returns the failures (empty = PASS).
func _check(id: String, suffix: String) -> Array[String]:
	var fails: Array[String] = []
	var path: String = DIR % [id, "props%s.json" % suffix]
	if not FileAccess.file_exists(path):
		fails.append("%s: no %s" % [id, path])
		return fails
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var r: Dictionary = _data(id)
	var fy: int = int(r["floor_y"])
	var rw: int = int(r["width"])
	var items: Array = m["items"]
	var ids: Dictionary = {}
	for ev: Variant in items:
		ids[String((ev as Dictionary)["id"])] = true
	for ev: Variant in items:  # grounded
		var e: Dictionary = ev
		var s: Dictionary = e["surface"]
		var rc: Rect2i = _rect(e)
		var k: String = String(s["kind"])
		var sy: int = int(s["y"])
		if k in ["floor", "platform", "plinth"]:
			var gap: int = sy - rc.end.y
			if gap > GAP_MAX or -gap > SINK_MAX:
				fails.append("grounded: %s gap %d" % [e["id"], gap])
			if k == "floor" and String(e["layer"]) == "play":
				if sy != fy:
					fails.append("grounded: %s floor %d != %d" % [e["id"], sy, fy])
				for gv: Variant in (r.get("gaps", []) as Array):
					var g: Array = gv
					if rc.position.x < int(g[1]) and int(g[0]) < rc.end.x:
						fails.append("grounded: %s over the gap" % e["id"])
			elif k == "platform":
				var ok: bool = false
				for pv: Variant in (r.get("platforms", []) as Array):
					var p: Array = pv
					if int(p[1]) == sy and int(p[0]) <= rc.position.x + 2 and rc.end.x - 2 <= int(p[0]) + int(p[2]):
						ok = true
				if not ok:
					fails.append("grounded: %s on no ledge" % e["id"])
			elif k == "plinth" and not ids.has(String(e.get("on", ""))):
				fails.append("grounded: %s on an unknown plinth" % e["id"])
		elif k == "deck":
			if rc.position.y < fy - GAP_MAX or rc.end.y > fy + 48:
				fails.append("grounded: %s off the deck" % e["id"])
		elif k in ["ceiling", "beam", "chain"]:
			if absi(sy - rc.position.y) > GAP_MAX:
				fails.append("grounded: %s hangs %d px off" % [e["id"], rc.position.y - sy])
		elif k != "wall":
			fails.append("grounded: %s unknown surface %s" % [e["id"], k])
	for ev: Variant in items:  # a fallen column rests on the walk line (GG, 15 Nov: they floated on the wall band)
		var e: Dictionary = ev
		if String(e["piece"]) == "ledge:column" and _rect(e).end.y < fy - GAP_MAX:
			fails.append("grounded: %s (a fallen column) hangs %d px over the floor" % [e["id"], fy - _rect(e).end.y])
	for i: int in items.size():  # overlap
		for j: int in range(i + 1, items.size()):
			var a: Dictionary = items[i]
			var b: Dictionary = items[j]
			if a["layer"] != b["layer"] or (a["class"] == "structure" and b["class"] == "structure"):
				continue
			if a.get("on", "") == b["id"] or b.get("on", "") == a["id"] or a["rule"] == "window" or b["rule"] == "window":
				continue
			if _rect(a).intersects(_rect(b)):
				fails.append("overlap: %s meets %s" % [a["id"], b["id"]])
	var props: Array[Dictionary] = []
	for ev: Variant in items:
		if String((ev as Dictionary)["class"]) in ["prop", "light"]:
			props.append(ev as Dictionary)
	for i: int in props.size():  # repeat
		for j: int in range(i + 1, props.size()):
			if props[i]["layer"] == props[j]["layer"] and props[i]["piece"] == props[j]["piece"]:
				var d: float = absf(Rect2(_rect(props[i])).get_center().x - Rect2(_rect(props[j])).get_center().x)
				if d < REPEAT_PX:
					fails.append("repeat: %s twice %d px apart" % [props[i]["piece"], int(d)])
	var plates: Dictionary = m.get("plates", {})
	var span: float = maxf(1.0, float(rw - 640))
	for cam: int in range(0, rw - 640 + 1, 4):  # density
		var n: int = 0
		for e: Dictionary in props:
			var shift: float = 0.0
			if String(e["layer"]) != "play":
				shift = float(cam) * (1.0 - (float(plates.get(e["layer"], rw)) - 640.0) / span)
			var rc: Rect2i = _rect(e)
			var x0: float = float(rc.position.x) + shift
			if x0 + float(rc.size.x) > float(cam + 8) and x0 < float(cam + 640 - 8):
				n += 1
		if n > PER_SCREEN:
			fails.append("density: %d props at camera %d" % [n, cam])
			break
	var pics: Dictionary = {}
	for e: Dictionary in props:  # lane
		var lay: String = String(e["layer"])
		if lay == "far":
			continue
		if not pics.has(lay):
			pics[lay] = (load(DIR % [id, "%s%s.png" % [lay, suffix]]) as Texture2D).get_image()
		var img: Image = pics[lay]
		var rc: Rect2i = _rect(e)
		var y0: int = maxi(rc.position.y, fy - LANE_H)
		var y1: int = mini(rc.end.y, fy)
		var box: Rect2i = Rect2i()
		if e.has("light"):
			var bb: Array = (e["light"] as Dictionary)["box"]
			box = Rect2i(int(bb[0]) - 2, int(bb[1]) - 2, int(bb[2]) + 4, int(bb[3]) + 4)
		var ls: Array[float] = []
		for y: int in range(y0, y1):
			for x: int in range(maxi(0, rc.position.x), mini(img.get_width(), rc.end.x)):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and not box.has_point(Vector2i(x, y)):
					ls.append(_lum(c))
		if ls.size() < 8:
			continue
		ls.sort()
		var p90: float = ls[int(floor(0.9 * float(ls.size() - 1)))]
		if p90 > LANE_P90 + 0.004:
			fails.append("lane: %s p90 %.3f" % [e["id"], p90])
	return fails


func test_every_room_passes_the_props_rules() -> void:
	var passed: int = 0
	for id: String in ROOMS:
		var f: Array[String] = _check(id, "")
		print("R25C PROPS %s %s %s" % [id, "PASS" if f.is_empty() else "FAIL", str(f)])
		if f.is_empty():
			passed += 1
	assert_int(passed).override_failure_message("props rules: %d / 6 rooms pass" % passed).is_equal(6)


func test_the_run_24_chapel_fails_the_rules() -> void:
	# the before: the checker sees what GG saw (a pew and the altar under a tribune, the same pews 280 px apart, the altar too bright)
	var f: Array[String] = _check("chapel", "_r24")
	print("R25C PROPS chapel_r24 %s" % str(f))
	assert_bool(f.is_empty()).is_false()
	var joined: String = " ".join(f)
	assert_str(joined).contains("overlap")
	assert_str(joined).contains("repeat")


func test_every_light_has_its_anchor_on_its_piece() -> void:
	for id: String in ROOMS:
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR % [id, "props.json"]))
		for ev: Variant in (m["items"] as Array):
			var e: Dictionary = ev
			if not e.has("light"):
				continue
			var l: Dictionary = e["light"]
			var at: Array = l["at"]
			assert_int(int(at[0])).is_equal(int(l["x"]))
			if String(l["kind"]) in ["shrine", "shaft", "reward"]:
				continue  # the shrine's flame burns over its bowl; a shaft falls away from its grate; the reward floats over its altar
			assert_bool(_rect(e).grow(1).has_point(Vector2i(int(at[0]), int(at[1])))) \
				.override_failure_message("%s %s: light at %s outside its rect %s" % [id, e["id"], str(at), str(e["rect"])]).is_true()


func _load_chain(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame


func test_props_off_shows_the_run_24_pictures() -> void:
	TrialsRoom.register_f2()
	assert_bool(F2Tunables.has(TrialsRoom.PROPS_ROW)).is_true()
	assert_bool(TrialsRoom.props_on()).is_true()
	await _load_chain("chapel")
	var art: Sprite2D = _room.get_node_or_null("PlayArt") as Sprite2D
	if art == null:
		return  # ARENA ART off in this run: nothing drawn
	assert_str(art.texture.resource_path).ends_with("chapel/play.png")
	assert_str(TrialsRoom.props_path("chapel")).ends_with("chapel/props.json")
	_room.get_parent().remove_child(_room)
	_room.queue_free()
	F2Tunables.set_value(TrialsRoom.PROPS_ROW, false)
	await _load_chain("chapel")
	art = _room.get_node_or_null("PlayArt") as Sprite2D
	assert_str(art.texture.resource_path).ends_with("chapel/play_r24.png")
	assert_str(TrialsRoom.props_path("chapel")).is_equal("")
	var mid: IntroBackdrop = _room.get_node_or_null("Backdrop_mid") as IntroBackdrop
	if mid != null:
		assert_str(mid.texture.resource_path).ends_with("chapel/mid_r24.png")
