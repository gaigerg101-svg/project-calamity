extends GdUnitTestSuite
## Run 64 W (P2, plain, no row; GG 2 Dec 07:56: "quickly remove statue from tutorial that random tree at the start and anything else that contrast
## too heavy"): the yard's landmarks whose darkest or palest tones lie outside their own room's back walls are un-placed in place63.json (the
## dead tree, the hooded statue, the bell shrine, the crates, the thicket + fence, the two lanterns; measured by tools/r64w/yard_tones.py), the
## files stay on disk, and every room keeps its own painted skyline. With R63 YARD ON (the default) the dressed rooms draw none of them.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const GONE: Dictionary = {"move": ["lm_tree"], "jump": ["lm_hooded"], "drop": ["lm_belltower"], "attack": ["lm_crates"], "dash": ["lm_gate"],
	"spar": ["lm_lantern_l", "lm_lantern_r"]}
const KEPT: Dictionary = {"air_attack": "lm_spears", "parry": "lm_statue", "weapon": "lm_banner"}

var _room: Node2D = null


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	F2Tunables.clear_for_test()


func _pieces(place: Dictionary, rid: String) -> Array[String]:
	var out: Array[String] = []
	for p: Variant in R63Yard.room_cfg(place, rid).get("pieces", []) as Array:
		out.append(String((p as Dictionary).get("name", "")))
	return out


func test_the_seven_landmarks_are_unplaced_and_kept_on_record() -> void:
	var place: Dictionary = R63Yard.read_place()
	var un: Dictionary = place.get("_r64w_unplaced", {}) as Dictionary
	for rid: String in GONE:
		for n: String in GONE[rid] as Array:
			assert_array(_pieces(place, rid)).override_failure_message("%s still places %s" % [rid, n]).not_contains([n])
			var rec: Array[String] = []
			for p: Variant in un.get(rid, []) as Array:
				rec.append(String((p as Dictionary).get("name", "")))
			assert_array(rec).override_failure_message("%s: %s not on record" % [rid, n]).contains([n])
	for rid: String in KEPT:
		assert_array(_pieces(place, rid)).contains([String(KEPT[rid])])


func test_the_files_stay_and_every_room_keeps_its_skyline() -> void:
	var place: Dictionary = R63Yard.read_place()
	for rid: String in (place.get("_r64w_unplaced", {}) as Dictionary):
		for p: Variant in (place["_r64w_unplaced"] as Dictionary)[rid] as Array:
			var f: String = String((p as Dictionary).get("png", ""))
			assert_bool(ResourceLoader.exists(f if f.begins_with("res://") else R58TutorialArt.KIT_DIR + f)).override_failure_message("file gone: %s" % f).is_true()
	for rid: String in ["move", "jump", "drop", "attack", "air_attack", "dash", "parry", "spar", "weapon"]:
		var rc: Dictionary = R63Yard.room_cfg(place, rid)
		var sets: Dictionary = place.get("sets", {}) as Dictionary
		var st: Dictionary = sets.get(String(rc.get("set", "")), {}) as Dictionary
		var bands: Array = (rc.get("bands", st.get("bands", [])) as Array)
		assert_int(bands.size()).override_failure_message("%s lost its skyline" % rid).is_greater_equal(1)
