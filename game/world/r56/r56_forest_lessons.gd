class_name R56ForestLessons
extends Node
## Run 56 lane T (row r56_tutorial; docs/goal56/LESSONS.md F1-F4; ANSWERS 6: measured first, changed only where the probe or a reader showed a
## miss), from data/world_r56/forest_lessons.json. R56Lessons.apply_forest adds it to the ForestLevel (the Forest's main layout only).
##   F3 the shrine: the TOUCH cap (Q + TOUCH, hints.json "r56_touch") stands at the shrine as he ARRIVES (within touch_arrive_px), with Ichor
##      and no Tab yet, never under words; it goes when the shrine is touched (Tab is his). Today's cap shows only after he walked 50 px past
##      the shrine (forest_level.gd _shrine_cap_tick): while that one is up, this one hides (never two caps on one thing).
##   F1 / F2: lane A's first-meeting fields (Mawroot.first_meet_wait_px, GoldBloom.first_meet_cap_at), set only when the data says (0 / "" =
##      today: the probe showed no miss there).

const DATA_PATH: String = "res://data/world_r56/forest_lessons.json"

var level: Node2D = null
var data: Dictionary = {}
var touch: R56Lesson = null
var layer: CanvasLayer = null
var dash_cap: R56Cap = null  ## F4: the level's DASH cap re-shown on a backing plate, beside the pit's lip, never under him (19:47)


func _ready() -> void:
	if FileAccess.file_exists(DATA_PATH):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if j is Dictionary:
			data = j as Dictionary
	layer = CanvasLayer.new()
	layer.name = "R56Caps"
	layer.layer = 50
	add_child(layer)
	touch = R56Lesson.new("F3", "r56_touch", Vector2(ForestLevel.SHRINE_X, 320.0), 1)
	var wait_px: float = float(data.get("mawroot_first_meet_wait_px", 0.0))
	var cap_at: String = String(data.get("bloom_first_meet_cap_at", ""))
	if wait_px > 0.0 or cap_at != "":
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			if wait_px > 0.0 and n is Mawroot and &"first_meet_wait_px" in n:
				n.set(&"first_meet_wait_px", wait_px)
			if cap_at != "" and n is GoldBloom and &"first_meet_cap_at" in n:
				n.set(&"first_meet_cap_at", cap_at)


func _physics_process(_d: float) -> void:
	var hero: Hero = level.get(&"hero") as Hero if level != null else null
	if hero == null or not is_instance_valid(hero):
		return
	_dash_tick(hero)
	if touch.passed:
		return
	if Kit.has(&"tab"):
		if touch.successes < 1:
			touch.success()
		touch.pass_on()
		return
	var p: Vector2 = hero.global_position
	var lines: Variant = level.get(&"_lines")
	var line_up: bool = int(level.get(&"_line_f")) != 0 or (lines is Array and not (lines as Array).is_empty()) or StoryLines.busy()
	var theirs: bool = level.get(&"_shrine_keys") != null
	var near: bool = Kit.has(&"ichor") and absf(p.x - ForestLevel.SHRINE_X) <= float(data.get("touch_arrive_px", 170.0)) and absf(p.y - 320.0) < 80.0
	touch.tick(layer, hero, line_up, near and not theirs)


## F4 (re-measured 19:45: with the dash taken at DASH_SPOT the level's DASH cap is up at the pit for 350 ticks, but it is a bare plate on the
## dark floor, planted ahead of him, and hidden while his body covers it: the probe's stills show none). While the level's own DASH cap is up,
## this one stands instead: the same key and word on a backing plate, beside the pit's lip (bottom y 290), stepping aside from his body; it
## goes when the level clears its own (his dash, or its time).
func _dash_tick(hero: Hero) -> void:
	var lk: OpeningKeyPrompt = level.get(&"_keys") as OpeningKeyPrompt
	var theirs: bool = lk != null and is_instance_valid(lk) and lk.lesson_id == "dash" and (lk.visible or (dash_cap != null and is_instance_valid(dash_cap)))
	if theirs:
		lk.visible = false
		if dash_cap == null or not is_instance_valid(dash_cap):
			dash_cap = R56Cap.new()
			dash_cap.name = "Cap_F4"
			dash_cap.avoid = hero
			dash_cap.plant_at = Vector2(ForestLevel.PIT_X0 - 20.0, 290.0)
			layer.add_child(dash_cap)
			dash_cap.show_lesson("dash")
			R56Lessons.cap_shown("F4", "dash")
	elif dash_cap != null and is_instance_valid(dash_cap):
		dash_cap.queue_free()
		dash_cap = null
