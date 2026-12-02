extends GdUnitTestSuite
## Run 39 lane U (item 2; GG 20 Nov: "a unique ... not just same looking"): every one of the ten bought nodes has its REPLAY clip, no two clips are the same recipe, and no two clips are the same pictures.
## data/tree_clips_r39.json holds each node's recipe (stage, weapon, owned nodes, key presses, window); the Run 38 five are 'frozen' (flat lab, 80 px), the other five are recorded on the ledge stage
## (tools/r39u/ledge_stage.tscn, ONE ledge + ONE ring) by tools/r39u/u_clip.gd. Seen red first: HEART had no clip and PULL's recipe was REACH's.

const RECIPES: String = "res://data/tree_clips_r39.json"
const NEW_FIVE: Array[String] = ["ledge", "pull", "well", "magnet", "heart"]


func before_test() -> void:
	R38Nodes.reset_for_test()


func after_test() -> void:
	R38Nodes.reset_for_test()


func _recipes() -> Dictionary:
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	assert_bool(js is Dictionary).is_true()
	return (js as Dictionary)["clips"] as Dictionary


## What makes a clip the same clip: where it is shot, with which weapon and owned nodes, and what the hero does (key presses, aim, mana, buys, spawned Ichor); the window is not part of it.
static func signature(rc: Dictionary) -> String:
	var keep: Dictionary = {}
	for k: String in ["stage", "w", "tier", "nodes", "start", "acts", "aim", "mana"]:
		if rc.has(k):
			keep[k] = rc[k]
	return JSON.stringify(keep, "", true)


func test_a_every_node_has_a_clip_and_a_recipe() -> void:
	var recipes: Dictionary = _recipes()
	for n: Dictionary in R38Nodes.all():
		var id: String = String(n["id"])
		assert_bool(recipes.has(id)).override_failure_message("%s has no recipe in data/tree_clips_r39.json" % id).is_true()
		assert_bool(R38Nodes.clip_info(n["id"]).is_empty()).override_failure_message("%s has no clip in data/tree_clips_r38.json" % id).is_false()
		assert_bool(FileAccess.file_exists(R38Nodes.clip_path(n["id"]))).override_failure_message("%s: no strip file" % id).is_true()
	assert_int(recipes.size()).override_failure_message("a recipe for a node that does not exist").is_equal(R38Nodes.all().size())


func test_b_no_two_clips_share_a_recipe() -> void:
	var seen: Dictionary = {}
	var recipes: Dictionary = _recipes()
	for id: String in recipes:
		var sig: String = signature(recipes[id] as Dictionary)
		assert_bool(seen.has(sig)).override_failure_message("%s and %s share one recipe" % [id, seen.get(sig, "")]).is_false()
		seen[sig] = id


func test_c_no_two_strips_are_the_same_pictures() -> void:
	var seen: Dictionary = {}
	for n: Dictionary in R38Nodes.all():
		var tex: Texture2D = load(R38Nodes.clip_path(n["id"])) as Texture2D
		assert_object(tex).is_not_null()
		var img: Image = tex.get_image()
		var h: int = hash(img.get_data())
		assert_bool(seen.has(h)).override_failure_message("%s and %s are the same strip" % [n["id"], seen.get(h, "")]).is_false()
		seen[h] = String(n["id"])


func test_d_the_new_five_are_not_shot_in_the_flat_lab() -> void:
	var recipes: Dictionary = _recipes()
	for id: String in NEW_FIVE:
		var rc: Dictionary = recipes[id] as Dictionary
		assert_str(String(rc["stage"])).override_failure_message("%s is not recorded on the ledge stage" % id).is_equal("ledge")
		assert_bool(bool(rc.get("frozen", false))).is_false()
	assert_bool(ResourceLoader.exists("res://tools/r39u/ledge_stage.tscn")).is_true()
	assert_float(float(R38Nodes.clip_info(&"heart")["w"])).override_failure_message("the HUD clip is wider than the 80 px lab window").is_greater(80.0)
