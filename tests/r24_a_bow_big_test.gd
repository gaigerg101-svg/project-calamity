extends GdUnitTestSuite
## Run 24 lane A, item 4: the bow's big hit is its OWN shape (Run 23's honest list: the puncture was the bow's 3rd look made bigger). The new
## sheet (hit_r24a_sagitta_big, calamity/pierce-through) shares little of the 3rd look's silhouette, its pixels lie along the shot (a shaft
## through, not a cone back at the shooter), 0 gold, alpha 0/255 (the 1-2 px specks that read as dots are dropped at the build: tools/r24/a_bow_cands.py).

const BIG: StringName = &"hit_r24a_sagitta_big"
const THIRD: StringName = &"hit_r22a_sagitta_c"


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


## The forward (aim 0) row's union of every frame, as a set of "x,y" relative to the pivot.
static func _shape(id: StringName) -> Dictionary:
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_catalog_r22a.json")) as Dictionary
	var e: Dictionary = cat[String(id)] as Dictionary
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(e["json"]))) as Dictionary
	var px: Dictionary = (meta["meta"] as Dictionary)["pixelfx"] as Dictionary
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var cw: int = int((px["frameSize"] as Array)[0])
	var ch: int = int((px["frameSize"] as Array)[1])
	var pv: Array = px["pivot"] as Array
	var row: int = 0
	for i: int in (px["angles"] as Array).size():
		if absf(float((px["angles"] as Array)[i])) < 0.5:
			row = i  # the forward row (JSON numbers are floats: find(0) misses them)
	var out: Dictionary = {}
	for f: int in int(px["frames"]):
		for y: int in ch:
			for x: int in cw:
				if img.get_pixel(f * cw + x, row * ch + y).a > 0.5:
					out["%d,%d" % [x - int(pv[0]), y - int(pv[1])]] = true
	return out


func test_its_own_shape_not_the_third_look() -> void:
	assert_str(String(HitVariety.BIG_R23[&"sagitta"])).is_equal(String(BIG))
	var a: Dictionary = _shape(BIG)
	var b: Dictionary = _shape(THIRD)
	var both: int = 0
	for k: Variant in a.keys():
		if b.has(k):
			both += 1
	var iou: float = float(both) / float(maxi(1, a.size() + b.size() - both))
	var ahead: int = 0
	var behind: int = 0
	for k: Variant in a.keys():
		var x: int = int(String(k).get_slice(",", 0))
		ahead += int(x > 4)
		behind += int(x < -4)
	print("R24A bow big: %d px vs the 3rd look %d px, overlap IoU %.2f, ahead of the hit %d, behind %d" % [a.size(), b.size(), iou, ahead, behind])
	assert_float(iou).override_failure_message("the same silhouette as the 3rd look").is_less(0.35)
	assert_int(ahead).override_failure_message("it does not go through").is_greater(behind)


func test_no_gold_and_whole_pixels() -> void:
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_catalog_r22a.json")) as Dictionary
	var e: Dictionary = cat[String(BIG)] as Dictionary
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var gold: int = 0
	var half: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				half += 1
			if c.a > 0.5 and c.r > 0.55 and c.g > 0.35 and c.b < c.g * 0.75 and c.r - c.b > 0.3 and absf(c.h * 360.0 - 42.0) < 22.0:
				gold += 1
	print("R24A bow big: gold %d, half-alpha %d" % [gold, half])
	assert_int(gold).is_equal(0)
	assert_int(half).is_equal(0)
