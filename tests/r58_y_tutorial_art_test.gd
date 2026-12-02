extends GdUnitTestSuite
## Run 58 lane Y: R58TutorialArt dresses lane T's grey rooms by the handshake only (groups + metas, docs/goal58/TUTORIAL_DESIGN.md 7):
## every ground rect gets its paving exactly over it (nothing floats, nothing overhangs), a gate gets its portcullis and one lamp per
## repetition (dark / lit by VALUE, following reps_done), the portcullis sinks into its own bottom line when the gate opens and is gone,
## plates and trainers are drawn, T's grey drawings are hidden, a second dress() never doubles anything, and the place's pictures obey the
## pixel rules (alpha 0 or 255, the RedBag the only crimson thing, the GoldPost's tell the only gold). It pins the row it reads on both sides
## (WORLD > R58 TUTORIAL), though the art itself never asks a row: it exists only inside T's scene.

const FakeGate: GDScript = preload("res://tools/r58y/fake_gate.gd")
const FakeTrainer: GDScript = preload("res://tools/r58y/fake_trainer.gd")
const GOLD: Color = Color("ffc934")
const DANGER: Array[String] = ["4e1030", "9a1d3c", "e0314a", "ff7a66"]

var room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	F2Tunables.set_value(&"r58_tutorial", true)
	R58TutorialArt.place_path = R58TutorialArt.PLACE_JSON
	R58TutorialArt.last = null


func after_test() -> void:
	if room != null and is_instance_valid(room):
		room.get_parent().remove_child(room)
		room.free()
	room = null
	R58TutorialArt.last = null
	F2Tunables.end_test()


func _rect_body(parent: Node2D, group: StringName, r: Rect2) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.add_to_group(group)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.position = r.get_center()
	b.add_child(cs)
	parent.add_child(b)
	return b


## One grey room like T's: a floor with a pit gap, a raised ledge, a one-way layer, a gate (3 lamps, 1 done), a plate, four trainers.
func _make_room() -> Node2D:
	room = Node2D.new()
	room.name = "R58YTestRoom"
	get_tree().root.add_child(room)
	var l: Node2D = Node2D.new()
	l.add_to_group(&"r58t_lesson")
	l.set_meta(&"index", 0)
	l.set_meta(&"x0", 0.0)
	l.set_meta(&"x1", 640.0)
	room.add_child(l)
	_rect_body(room, &"r58t_ground", Rect2(0, 320, 220, 40))
	_rect_body(room, &"r58t_ground", Rect2(420, 320, 220, 40))
	_rect_body(room, &"r58t_ground", Rect2(380, 256, 180, 16))
	_rect_body(room, &"r58t_oneway", Rect2(0, 192, 640, 8))
	var g: StaticBody2D = FakeGate.new() as StaticBody2D
	g.add_to_group(&"r58t_gate")
	g.set(&"reps_needed", 3)
	g.set(&"reps_done", 1)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = Vector2(24, 800)
	cs.shape = sh
	cs.position = Vector2(628, -80)
	g.add_child(cs)
	room.add_child(g)
	var p: Node2D = Node2D.new()
	p.add_to_group(&"r58t_plate")
	p.position = Vector2(120, 320)
	p.set_meta(&"cap", "jump")
	p.set_meta(&"picto", "jump")
	room.add_child(p)
	for k: String in ["target", "gold", "redbag", "iron", "no_such_kind"]:
		var t: Node2D = FakeTrainer.new() as Node2D
		t.add_to_group(&"r58t_trainer")
		t.add_to_group(&"r58t_grey")  # T's trainers draw themselves (in r58t_grey)
		t.set_meta(&"kind", k)
		t.position = Vector2(300, 320) if k != "redbag" else Vector2(320, 150)
		room.add_child(t)
	var grey: ColorRect = ColorRect.new()
	grey.add_to_group(&"r58t_grey")
	grey.size = Vector2(640, 360)
	room.add_child(grey)
	return room


func test_dress_covers_every_piece_once() -> void:
	_make_room()
	var art: R58TutorialArt = R58TutorialArt.dress(room)
	art.dress_all()
	assert_object(art).is_not_null()
	assert_int(int(art.built.get("ground", 0))).override_failure_message("one paving sprite per ground rect").is_equal(3)
	assert_int(int(art.built.get("oneway", 0))).is_equal(1)
	assert_int(int(art.built.get("gate", 0))).is_equal(1)
	assert_int(int(art.built.get("plate", 0))).is_equal(1)
	for k: String in ["trainer_target", "trainer_gold", "trainer_redbag", "trainer_iron"]:
		assert_int(int(art.built.get(k, 0))).override_failure_message("%s drawn" % k).is_equal(1)
	assert_int(int(art.built.get("band", 0))).override_failure_message("the far and the mid").is_equal(2)
	assert_int(art.grey_hidden).override_failure_message("the grey rect and the four drawn trainers' own drawings").is_equal(5)
	for c: Node in room.get_children():
		if c.is_in_group(&"r58t_trainer") and String(c.get_meta(&"kind")) == "no_such_kind":
			assert_float((c as CanvasItem).self_modulate.a).override_failure_message("a kind with no drawing keeps T's own").is_equal(1.0)
	assert_bool((room.get_children().filter(func(n: Node) -> bool: return n is ColorRect)[0] as ColorRect).visible).is_false()
	assert_int(art.get_children().filter(func(n: Node) -> bool: return n is R58TutorialArt.TrainerArt).size()).override_failure_message("a kind with no drawing makes no TrainerArt (the trial walk's 180,000 errors)").is_equal(4)
	for _i: int in 10:
		await get_tree().physics_frame  # the drawn ones run frames; nothing half-made runs
	var again: R58TutorialArt = R58TutorialArt.dress(room)
	assert_object(again).is_same(art)
	assert_int(room.get_children().filter(func(n: Node) -> bool: return n is R58TutorialArt).size()).is_equal(1)


func test_paving_lies_exactly_on_each_rect() -> void:
	_make_room()
	var art: R58TutorialArt = R58TutorialArt.dress(room)
	art.dress_all()
	var rects: Array[Rect2] = [Rect2(0, 320, 220, 40), Rect2(420, 320, 220, 40), Rect2(380, 256, 180, 16)]
	var found: int = 0
	for c: Node in art.get_children():
		var g: Node2D = c as Node2D
		if g == null or not String(g.name).begins_with("Ground_"):
			continue
		var cover: Rect2 = Rect2()
		for s: Node in g.get_children():
			var sp: Sprite2D = s as Sprite2D
			var rr: Rect2 = Rect2(g.position + sp.position, sp.region_rect.size)
			cover = rr if cover.size == Vector2.ZERO else cover.merge(rr)
		var want: Rect2 = Rect2()
		for r: Rect2 in rects:
			if r.position == g.position:
				want = Rect2(r.position, Vector2(r.size.x, minf(r.size.y, 360.0 - r.position.y)))
		assert_bool(cover == want).override_failure_message("paving %s is not its ground rect %s (floats or overhangs)" % [cover, want]).is_true()
		found += 1
	assert_int(found).is_equal(3)


func test_gate_lamps_follow_reps_and_the_portcullis_sinks_away() -> void:
	_make_room()
	var art: R58TutorialArt = R58TutorialArt.dress(room)
	art.dress_all()
	var ga: R58TutorialArt.GateArt = art._gates[0]
	assert_int(ga.lamps.size()).is_equal(3)
	ga._place()
	assert_object(ga.lamps[0].texture).is_same(ga.lamp_lit)
	assert_object(ga.lamps[1].texture).override_failure_message("the NEXT lamp's housing dimly warm").is_same(ga.lamp_next)
	assert_object(ga.lamps[2].texture).is_same(ga.lamp_dark)
	var gate: Node2D = ga.gate
	gate.set(&"reps_done", 3)
	ga._place()
	for s: Sprite2D in ga.lamps:
		assert_object(s.texture).is_same(ga.lamp_lit)
	# lit vs dark differ in VALUE (the lead's note 4), not only in hue
	var lit: Image = ga.lamp_lit.get_image()
	var dark: Image = ga.lamp_dark.get_image()
	assert_float(_max_lum(lit) - _max_lum(dark)).override_failure_message("lit lamp brighter by value").is_greater(0.35)
	# lamps at his eye level on the arch's left jamb, three countable in a row (>= 12 px apart, each >= 12 x 12)
	for s: Sprite2D in ga.lamps:
		assert_float(s.position.y).is_between(200.0, 300.0)
		assert_int(s.texture.get_width()).is_greater_equal(12)
	assert_float(ga.lamps[1].position.y - ga.lamps[0].position.y).is_greater_equal(14.0)
	# opening: the bars RISE into the arch over 20 ticks and are gone; they never draw above the opening's top or below the gate's bottom
	gate.set(&"state", 1)
	var bottom: float = ga.rect.end.y
	for _i: int in R58TutorialArt.GateArt.RISE_TICKS:
		ga._physics_process(1.0 / 60.0)
		assert_float(ga.body.position.y).is_greater_equal(ga.open_top)
		assert_float(ga.body.position.y + ga.body.region_rect.size.y).is_less_equal(bottom)
	assert_bool(ga.body.visible).override_failure_message("the open gate's bars are up").is_false()
	assert_object(ga.arch).override_failure_message("the arch stays: he walks through it").is_not_null()


func test_plate_stands_on_the_floor_and_trainers_follow_their_nodes() -> void:
	_make_room()
	var art: R58TutorialArt = R58TutorialArt.dress(room)
	art.dress_all()
	var pa: R58PlateArt = null
	for c: Node in art.get_children():
		if c is R58PlateArt:
			pa = c as R58PlateArt
	assert_object(pa).is_not_null()
	assert_float(pa.position.y + float(pa.board.get_height())).override_failure_message("the board's posts stand on the floor line").is_equal(320.0)
	assert_array(pa.glyphs).is_not_empty()
	for ta: R58TutorialArt.TrainerArt in art._trainers:
		if ta.kind == "target":
			ta._place()
			var foot: float = ta.position.y + ta.sp.position.y + float(ta.sp.texture.get_height())
			assert_float(foot).override_failure_message("the target stands on its node's foot").is_equal(320.0)
			ta.node.position.x += 37.0
			ta._place()
			assert_float(ta.position.x).is_equal(337.0)


func test_pictures_keep_the_pixel_rules_and_the_colour_meanings() -> void:
	var dir: String = R58TutorialArt.KIT_DIR
	var gold_in: Array[String] = []
	var red_in: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".png"):
			continue
		var t: Texture2D = load(dir + f) as Texture2D
		assert_object(t).override_failure_message("%s imports" % f).is_not_null()
		var im: Image = t.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var has_gold: bool = false
		var has_red: bool = false
		var bad_alpha: int = 0  # Run 62 gate: counted, asserted once a picture (one assert a pixel held ~7 GB until the case ended)
		var first_bad: String = ""
		for y: int in range(0, im.get_height()):
			for x: int in range(0, im.get_width()):
				var c: Color = im.get_pixel(x, y)
				if not (c.a8 == 0 or c.a8 == 255):
					if bad_alpha == 0:
						first_bad = "%s alpha %d at %d,%d" % [f, c.a8, x, y]
					bad_alpha += 1
				if c.a8 == 255 and c.to_html(false) == GOLD.to_html(false):
					has_gold = true
				if c.a8 == 255 and DANGER.has(c.to_html(false)):
					has_red = true
		assert_int(bad_alpha).override_failure_message(first_bad + " (%d such pixels)" % bad_alpha).is_equal(0)
		if has_gold:
			gold_in.append(f)
		if has_red:
			red_in.append(f)
	for f: String in gold_in:
		assert_bool(f == "gold_tell.png").override_failure_message("parry gold outside the GoldPost's tell: %s" % f).is_true()
	for f: String in red_in:
		assert_bool(f.begins_with("redbag")).override_failure_message("danger crimson outside the RedBag: %s" % f).is_true()


func _max_lum(im: Image) -> float:
	if im.is_compressed():
		im.decompress()
	var m: float = 0.0
	for y: int in im.get_height():
		for x: int in im.get_width():
			var c: Color = im.get_pixel(x, y)
			if c.a > 0.5:
				m = maxf(m, 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	return m


func test_states_follow_t_by_property_or_meta() -> void:
	_make_room()
	var lip: Node2D = FakeTrainer.new() as Node2D
	lip.add_to_group(&"r58t_trainer")
	lip.set_meta(&"kind", "lip")
	lip.set_meta(&"w", 32.0)
	lip.position = Vector2(200, 320)
	room.add_child(lip)
	var tg: Node2D = Node2D.new()  # a piece with no `down` property: T's target carries `down` as a meta only
	tg.add_to_group(&"r58t_trainer")
	tg.set_meta(&"kind", "target")
	tg.position = Vector2(500, 320)
	room.add_child(tg)
	var art: R58TutorialArt = R58TutorialArt.dress(room)
	art.dress_all()
	var by: Dictionary = {}
	for ta: R58TutorialArt.TrainerArt in art._trainers:
		by[ta.node] = ta
	var la: R58TutorialArt.TrainerArt = by[lip] as R58TutorialArt.TrainerArt
	var ga: R58TutorialArt.TrainerArt = by[tg] as R58TutorialArt.TrainerArt
	assert_str(la._state()).is_equal("idle")
	lip.set(&"lit", true)
	la._place()
	assert_str(la._state()).override_failure_message("a lip mark lights (not only kind mark)").is_equal("lit")
	assert_int(la.sp.texture.get_width()).override_failure_message("the 32 px mark for w 32").is_equal(32)
	lip.set(&"done", true)
	assert_str(la._state()).is_equal("done")
	assert_str(ga._state()).is_equal("idle")
	tg.set_meta(&"down", true)
	ga._place()
	assert_str(ga._state()).override_failure_message("a tipped target by its meta").is_equal("down")
	assert_object(ga.sp.texture).is_same(ga.frames["down"])
