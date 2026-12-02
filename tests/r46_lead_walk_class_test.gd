extends GdUnitTestSuite
## Run 46 lead (Run 45 LEARNED 2): the walk's weapon class is sword unless --class= says otherwise; the clock rotation is opt-in (--class=rotate).

const WALK: String = "res://tools/bots/walkthrough.gd"


func test_default_is_sword() -> void:
	var s: GDScript = load(WALK) as GDScript
	assert_str(String(s.call("resolve_class", &""))).is_equal("sword")


func test_named_class_kept() -> void:
	var s: GDScript = load(WALK) as GDScript
	assert_str(String(s.call("resolve_class", &"bow"))).is_equal("bow")
	assert_str(String(s.call("resolve_class", &"magic"))).is_equal("magic")


func test_rotate_is_one_of_three() -> void:
	var s: GDScript = load(WALK) as GDScript
	var c: String = String(s.call("resolve_class", &"rotate"))
	assert_bool(c in ["sword", "magic", "bow"]).is_true()
