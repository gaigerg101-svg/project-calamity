class_name R56Lessons
extends RefCounted
## Run 56 lane T (the lead's stub, lane T's from its first head). The starting tutorial's lesson format: one new input per screen,
## SHOW / TRY / TWICE / REST / USE / RECAP (docs/goal56/ANSWERS.md 3, docs/goal56/LESSONS.md), a cap for every step, the twice-gate, the safe
## return. R56Places.apply calls apply(room, place) for "home", "town" and "training" and apply_forest(level) for the Forest's main layout,
## ONLY while R56Scope.tutorial() acts. Rows OFF = this file is never called.
##   home      -> R56Home (game/world/r56/r56_home.gd): MOVE, then JUMP, then LOOK, no cap while a line is up
##   training  -> R56Yard (game/world/r56/r56_yard.gd) when the yard's space is training56 (the lesson screens)
##   forest    -> R56ForestLessons (game/world/r56/r56_forest_lessons.gd): the first meetings, from data/world_r56/forest_lessons.json
## The log (tests, probes, the walk): cap_log = [lesson, cap, physics frame] the first tick each cap shows; events = "success:Y1" ...

static var cap_log: Array[Array] = []
static var events: Array[String] = []
static var funnel: Dictionary = {}  ## the novice walk's meter (ANSWERS 7b) per lesson: cap, first_right, cap_to_right, fails, idle_max, lost, done_<n>
static var whitelist: Array[StringName] = []  ## the novice walk's keys: each cap's keys once it has stood 60 ticks (logged in the walk)
static var novice: bool = false  ## the walk's --novice=1 (ANSWERS 7b): the scenes' bots press only what a cap has shown for 60 ticks


const HOME_READY: bool = true  ## home's three lessons (MOVE, JUMP, LOOK: R56Home); false = home as Run 55 under the row


static func apply(room: Node2D, place: String) -> void:
	match place:
		"home":
			if HOME_READY and room.get_node_or_null(^"R56Home") == null:
				var h: R56Home = R56Home.new()
				h.name = "R56Home"
				h.room = room
				room.add_child(h)
		"training":
			var sp: Node = room.get(&"space") as Node
			if sp != null and String(sp.get(&"space_id")) == "training56" and room.get_node_or_null(^"R56Yard") == null:
				var y: R56Yard = R56Yard.new()
				y.name = "R56Yard"
				y.room = room as StorySpar
				room.add_child(y)


static func apply_forest(level: Node2D) -> void:
	if level.get_node_or_null(^"R56ForestLessons") == null:
		var f: R56ForestLessons = R56ForestLessons.new()
		f.name = "R56ForestLessons"
		f.level = level
		level.add_child(f)


static func note(what: String, id: String) -> void:
	if events.size() < 512:
		events.append("%s:%s" % [what, id])


static func cap_shown(id: String, cap: String) -> void:
	if cap_log.size() < 256:
		cap_log.append([id, cap, Engine.get_physics_frames()])


static func funnel_set(id: String, k: String, v: Variant) -> void:
	if not funnel.has(id):
		funnel[id] = {}
	(funnel[id] as Dictionary)[k] = v


static func funnel_add(id: String, k: String) -> void:
	funnel_set(id, k, int((funnel.get(id, {}) as Dictionary).get(k, 0)) + 1)


static func reset_for_test() -> void:
	cap_log.clear()
	events.clear()
	funnel.clear()
	whitelist.clear()
	novice = false
