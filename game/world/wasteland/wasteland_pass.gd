class_name WastelandPass
extends RefCounted
## Run 41 B: the Wasteland in BEGIN's route (F2 WORLD > R41 WASTELAND PASS, OFF by default; the lead flips it): after the Snow's Rib Gate, before the Cairnspire card:
##   ... the Rib Gate -> [R41 WASTELAND PASS ON: the Wasteland (rooms/wasteland/place41.tscn, W1..W4)] -> the Cairnspire card -> the Hall.
## OFF = Run 40's route exactly. One hook, in lane A's file: the first line of SnowPass.done() calls take(); the Wasteland's far edge calls done(), which gives the route back
## (SnowPass.passed, then ShowcaseRoute.join_done). Every scene change goes through ForestRoute.go (the seam tests catch with scene_handler).

const ROW: StringName = &"r41b_wasteland_pass"

static var passed: bool = false  ## the Wasteland was walked this run
static var log: Array[String] = []  ## tests: "enter", "done"


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R41 WASTELAND PASS", "ON (Run 41 B): BEGIN goes from the Rib Gate through the Wasteland (the ash line, the wire field, the bleeding pipe, the trench: the updraft taught, ramped, combined with the hook and the dash) before the Cairnspire card. ON since Run 42 (the lead 12:30: E's W4 measured 1.67 on the final layout). OFF: the Rib Gate goes straight to the card", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true) and ResourceLoader.exists(WastelandRoom.PLACE_SCENE)


## The Rib Gate's far edge (SnowPass.done's first line): true when the Wasteland took the route; false once he has been through (or with the row OFF).
static func take(tree: SceneTree) -> bool:
	if passed:
		passed = false
		return false
	if not on():
		return false
	passed = true
	log.append("enter")
	WastelandRoom.entry = Vector2.INF
	WastelandRoom.killed.clear()
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, WastelandRoom.place_scene())
	else:
		StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, WastelandRoom.place_scene()), 30)
	return true


## The Wasteland's far edge: the route goes on as it did before (the card).
static func done(tree: SceneTree) -> void:
	if EyeArena.take(tree):  # Run 42 A: with the Eye in the route (lane E's row ON) the Wasteland's far edge goes to the arena first; the arena's far edge comes back here
		return
	log.append("done")
	passed = true
	SnowPass.passed = true  # SnowPass.take (join_done's first line) then lets the original body run
	ShowcaseRoute.join_done(tree)


static func reset_for_test() -> void:
	passed = false
	log.clear()
