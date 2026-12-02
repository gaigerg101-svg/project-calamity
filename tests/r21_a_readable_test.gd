extends GdUnitTestSuite
## Run 21 lane A (P1, readable on every background): the lit-side rim (game/hero/read_rim.gd, F2 FEEL > R21 READABLE RIM) and the probe's
## numbers (tools/r21/a_readable.py: Run 20 = proofs/r21/a_readable/r20.json, the rim ON = r21_on.json; the probe needs a window, so the
## test reads its saved results and checks the logic headless).

const R20: String = "res://proofs/r21/a_readable/r20.json"
const R21: String = "res://proofs/r21/a_readable/r21_on.json"
const PLACES: Array[String] = ["sky_drift", "sky_attack", "sky_parry", "landing", "hall", "cloister", "fall", "ride"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	HeroHud.enabled = true
	F2Tunables.end_test()


func _json(p: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary


## A 6x6 block: the rim takes its top row and the key side's upper column only; never the bottom row, never the far side (no outline).
func test_rim_is_on_the_lit_side_only() -> void:
	var img: Image = Image.create(10, 10, false, Image.FORMAT_RGBA8)
	for y: int in range(2, 8):
		for x: int in range(2, 8):
			img.set_pixel(x, y, Color("2e2742"))
	var r: Image = ReadRim.bake(img, 1, Color("b5b4d0"), 0.75)
	assert_object(r).is_not_null()
	for x: int in range(2, 8):
		assert_float(r.get_pixel(x, 2).a).is_equal(1.0)  # the top edge
		assert_float(r.get_pixel(x, 7).a).is_equal(0.0)  # never the bottom
	assert_float(r.get_pixel(7, 4).a).is_equal(1.0)  # the key side's upper part
	for y: int in range(3, 8):
		assert_float(r.get_pixel(2, y).a).is_equal(0.0)  # never the far side
	assert_float(r.get_pixel(4, 4).a).is_equal(0.0)  # never inside: no fill, no glow
	assert_bool(r.get_pixel(4, 2).get_luminance() > Color("2e2742").get_luminance()).is_true()


## A rim only ever lifts: an edge that is already brighter than the rim colour is left as drawn.
func test_rim_never_darkens() -> void:
	var img: Image = Image.create(6, 6, false, Image.FORMAT_RGBA8)
	for y: int in range(1, 5):
		for x: int in range(1, 5):
			img.set_pixel(x, y, Color("f8f2e0"))
	assert_object(ReadRim.bake(img, 0, Color("b5b4d0"), 0.75)).is_null()


## The hero carries the rim layer in front of his body drawing; OFF (Run 20) hides it.
func test_hero_rim_layer_on_and_off() -> void:
	var h: Hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	add_child(h)
	await get_tree().process_frame
	await get_tree().process_frame
	var rr: ReadRim = h.get_node_or_null(^"ReadRim") as ReadRim
	assert_object(rr).is_not_null()
	rr.refresh()
	var ov: Sprite2D = h.find_child("ReadRim_Sprite", true, false) as Sprite2D
	assert_object(ov).is_not_null()
	assert_bool(ov.visible).is_true()
	var body: AnimatedSprite2D = h.get_node(^"Sprite") as AnimatedSprite2D
	assert_int(ov.get_index()).is_equal(body.get_index() + 1)
	assert_bool(ov.flip_h == body.flip_h).is_true()
	var par: Node = body.get_parent()
	par.move_child(ov, body.get_index() + 2)  # the visual moving the sword right after the body pushes the rim one up
	rr.refresh()
	assert_int(ov.get_index()).override_failure_message("the rim must sit right on the body, under the sword").is_equal(body.get_index() + 1)
	h.queue_free()


## The acceptance (measured by the probe): every place at or above the Hall's Run 20 score, and no place below its own Run 20 score.
func test_every_place_reads_at_or_above_the_hall_bar() -> void:
	var a: Dictionary = _json(R20)
	var b: Dictionary = _json(R21)
	var bar: float = float((a["hall"] as Dictionary)["score"])
	for p: String in PLACES:
		var s0: float = float((a[p] as Dictionary)["score"])
		var s1: float = float((b[p] as Dictionary)["score"])
		print("R21A readable %-10s %5.1f -> %5.1f (bar %.1f)" % [p, s0, s1, bar])
		assert_float(s1).is_greater_equal(bar)
		assert_float(s1).is_greater_equal(s0)
