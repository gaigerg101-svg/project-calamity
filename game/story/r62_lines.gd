class_name R62Lines
extends RefCounted
## Run 62 T (D1, GG 1 Dec ~16:00: "no dialogue in this game ... just the screen will instruct you"): THE LINE DETECTOR. Counts every line of
## talk that is DRAWN on screen (not merely asked for): a character's line, his thought, Desire's voice, a partner hook's words (all through
## StoryLines' own _draw), and the talk prompt (the interact cap over a resident or a lore spot: Talk's cap shown). No node, group or meta is
## added: static counters only, so a room is node for node the same with it. Each drawn line prints ONE stdout line
##   R62_LINE <n> <kind> <id> <scene>
## (n = the running total), so a walk's walk_stdout.txt counts them (`python tools/r62t/lines_in_log.py <walk dir>`); the walk's own summary
## may print R62Lines.count(). Story.begin() arms it (prints "R62_LINES ARMED") so a log with no R62_LINE after ARMED reads 0, not "not run".
##   R62Lines.saw(kind, id)  R62Lines.count()  R62Lines.kinds()  R62Lines.reset()

static var log: Array[String] = []  ## "<kind>:<id>@<scene>" per drawn line, in order (tests, the walk)
static var armed: bool = false
static var held: Array[String] = []  ## NO DIALOGUE: every line id the route asked for and did not draw, in order (tests, the walk)


## STORY > R62 NO DIALOGUE (R62Scope.no_dialogue()), never in the finale (frozen). Every R62T hunk asks this one function.
static func no_dialogue() -> bool:
	# R63Z begin
	return R62Scope.no_dialogue() and (not R57Scope.finale() or R63ZLast.lines_off())  # Z1 (row ON): the last fight is on his route: no line there either
	# R63Z end


## A line of talk of `kind` ("line", "mono", "desire", "hook", "talk_cap", "lore_cap") and id `id` was drawn this frame for the first time.
static func saw(kind: String, id: String) -> void:
	var sc: String = _scene()
	log.append("%s:%s@%s" % [kind, id, sc])
	print("R62_LINE %d %s %s %s" % [log.size(), kind, id, sc])


static func count() -> int:
	return log.size()


## kind -> count (tests, a summary).
static func kinds() -> Dictionary:
	var out: Dictionary = {}
	for e: String in log:
		var k: String = e.get_slice(":", 0)
		out[k] = int(out.get(k, 0)) + 1
	return out


## A new BEGIN (Story.begin) or a test.
static func reset() -> void:
	log.clear()
	held.clear()
	if not armed:
		print("R62_LINES ARMED")
	armed = true


static func _scene() -> String:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).current_scene != null:
		var p: String = (ml as SceneTree).current_scene.scene_file_path
		return p.get_file().get_basename() if p != "" else String((ml as SceneTree).current_scene.name)
	return "?"
