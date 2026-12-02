class_name R58Flow
extends RefCounted
## Run 58 lane F (FEEL > R58 FLOW, asked through R58Scope.flow()): how fast the player is back in after a death (docs/goal58/FLOW.md).
##   restart_f(base)   a boss arena reloads this many ticks after the hero's death: RESTART_F with the row ON (the death drawing, 30 ticks, and
##                     the `death` beat's input hold, 56, both play out), the arena's own (110) with it OFF. Measured by tools/r58f/death_probe.py:
##                     lethal hit -> control 2.03-2.19 s at 110 (3.25-3.33 s at Rimefang, whose entrance replayed); the bar is 2.0 s.
##   retry_skips()     a boss's entrance after a death is landed at once (its last state, as a player's hold-skip lands it).
##   the hint plate    from the THIRD death on the same spot (a boss arena is one spot; elsewhere the scene and a SPOT_PX-wide stretch of it),
##                     when he is back (the reload or the respawn) a plate at the top of the screen offers the hint table's own caps for the
##                     moves he has: "[F] PARRY  [SHIFT] DASH" (data/ui/hints.json's words, the keys from the input map), for HINT_F ticks.
##   the last lantern  (AUDIT_FLOW defect 8) a Snow or Wasteland lantern lit in a BEGIN run is written to the chain's checkpoint
##                     (Chain.chain_path: user://chain.cfg, tests user://tests/); the title's CONTINUE then starts at that lantern in that
##                     place, with the kit, level, purse, name and class it had (was: the last chain room or story step, minutes back).
## OFF: every arena exactly as in Run 57; deaths are not counted, no plate; lanterns live in memory only.

const RESTART_F: int = 60  ## ticks from the death to the reload with the row ON (was 110 in every arena)


static func restart_f(base: int) -> int:
	return mini(base, RESTART_F) if R58Scope.flow() else base


static func retry_skips() -> bool:
	return R58Scope.flow()


## Kill to control (the brief: 6 s or less after the choice; the Forest boss took 18.5 s): after the choice the arena's steps follow the
## lines on screen, AFTER_GAP_F ticks after each is gone, the first AFTER_FIRST_F ticks after the choice.
const AFTER_FIRST_F: int = 12
const AFTER_GAP_F: int = 8


static func after_fight_on() -> bool:
	return R58Scope.flow()


const EXIT_AFTER_F: int = 30  ## Rimefang's way up opens this many ticks after her end with the row ON


static func exit_after_f(base: int) -> int:
	return mini(base, EXIT_AFTER_F) if R58Scope.flow() else base


const HINT_AT: int = 3  ## the death on the same spot that offers the plate (and every one after it)
const HINT_F: int = 300  ## 5 s on screen
const SPOT_PX: float = 256.0
const HINT_NAME: String = "R58FHintPlate"

static var deaths: Dictionary = {}  ## spot key -> deaths this run (tests read it)
static var log: Array[String] = []  ## tests: "death <key> <n>", "hint <key>"
static var _pending: String = ""
static var _watching: bool = false


## Beats (an autoload) calls this once at start.
static func watch(tree: SceneTree) -> void:
	if tree == null or _watching:
		return
	_watching = true
	Events.hero_died.connect(func(pos: Vector2) -> void: on_death(tree, pos))
	Events.hero_respawned.connect(func(_p: Vector2) -> void: on_back(tree))
	tree.scene_changed.connect(func() -> void: on_back(tree))


static func spot_key(scene_path: String, pos: Vector2) -> String:
	if scene_path.contains("/boss"):
		return scene_path  # an arena is one spot
	return "%s@%d" % [scene_path, int(floorf(pos.x / SPOT_PX))]


static func on_death(tree: SceneTree, pos: Vector2) -> void:
	if not R58Scope.flow() or tree == null or tree.current_scene == null:
		return
	var k: String = spot_key(tree.current_scene.scene_file_path, pos)
	deaths[k] = int(deaths.get(k, 0)) + 1
	log.append("death %s %d" % [k, int(deaths[k])])
	if int(deaths[k]) >= HINT_AT:
		_pending = k


## He is back (a reload's new scene, or the respawn): the plate, once per offered death.
static func on_back(tree: SceneTree) -> void:
	if _pending == "" or not R58Scope.flow() or tree == null:
		return
	var pairs: Array = hint_pairs()
	var k: String = _pending
	_pending = ""
	if pairs.is_empty():
		return
	log.append("hint %s" % k)
	var old: Node = tree.root.get_node_or_null(NodePath(HINT_NAME))
	if old != null:
		old.queue_free()
	var plate: _HintPlate = _HintPlate.new()
	plate.name = HINT_NAME
	plate.pairs = pairs
	tree.root.add_child.call_deferred(plate)


## The hint table's caps for the moves he has (PARRY, DASH), each key named as the HUD's keys card names it (HeroHud.binding).
static func hint_pairs() -> Array:
	var out: Array = []
	for pr: Array in [[&"parry", "PARRY"], [&"dash", "DASH"]]:
		if Kit.has(pr[0] as StringName):
			out.append([HeroHud.binding(pr[0] as StringName, false, KEY_SHIFT if pr[0] == &"dash" else 0), String(pr[1])])  # the keys card's names (SHIFT for the dash)
	return out


static func reset_for_test() -> void:
	deaths.clear()
	log.clear()
	_pending = ""


## The plate: the UiStyle key line on a plate, top centre, whole pixels; gone after HINT_F ticks or at the next scene.
class _HintPlate extends CanvasLayer:
	var pairs: Array = []
	var _f: int = 0
	var _c: Control = null
	var _scene: int = 0

	func _ready() -> void:
		layer = 90
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.draw.connect(_draw_plate)
		add_child(_c)
		var sc: Node = get_tree().current_scene
		_scene = sc.get_instance_id() if sc != null else 0

	func _physics_process(_d: float) -> void:
		_f += 1
		var sc: Node = get_tree().current_scene
		if _f >= R58Flow.HINT_F or (sc != null and sc.get_instance_id() != _scene):
			queue_free()

	func _draw_plate() -> void:
		var w: int = 0
		for pr: Variant in pairs:
			w += UiStyle.width(String((pr as Array)[0])) + 4 + 3 + UiStyle.width(String((pr as Array)[1])) + 10
		var x0: int = 320 - w / 2
		UiStyle.plate(_c, Rect2(float(x0 - 6), 34.0, float(w + 6), 15.0))
		UiStyle.key_line(_c, Vector2(float(x0), 37.0), pairs)



const LANTERN_STEP: String = "lantern"


## A lantern was lit (SnowRoom / WastelandRoom.set_checkpoint): the chain's checkpoint is this lantern (a BEGIN run only).
static func note_lantern(room: Node, at: Vector2, id: String) -> void:
	if not R58Scope.flow() or not Chain.active or room == null or room.scene_file_path == "":
		return
	var extra: Dictionary = Kit.to_checkpoint()
	extra["step"] = LANTERN_STEP
	extra["lantern_scene"] = room.scene_file_path
	extra["lantern_x"] = at.x
	extra["lantern_y"] = at.y
	extra["lantern_id"] = id
	extra["lantern_area"] = "snow" if room.scene_file_path.begins_with("res://rooms/snow/") else "wasteland"
	Chain.save_checkpoint(extra)
	log.append("lantern %s %s" % [room.scene_file_path.get_file(), id])


## CONTINUE from a lantern checkpoint: the place, the spot; false when `cp` is not one (Chain.continue_run goes on as before).
static func continue_from_lantern(tree: SceneTree, cp: Dictionary) -> bool:
	if String(cp.get("step", "")) != LANTERN_STEP:
		return false
	var path: String = String(cp.get("lantern_scene", ""))
	if path == "" or not ResourceLoader.exists(path):
		return false
	var at: Vector2 = Vector2(float(cp.get("lantern_x", 0.0)), float(cp.get("lantern_y", 0.0)))
	if String(cp.get("lantern_area", "")) == "snow":
		SnowRoom.entry = at
		SnowRoom.killed.clear()
	else:
		WastelandRoom.entry = at
	Chain.where = &"forest"
	if (cp.get("kit", []) as Array).has("grapple"):
		Chain.grant(&"grapple")  # as SnowJump does: the S2 shrine's step, or every hook fails
	log.append("continue lantern %s" % path.get_file())
	Chain._go(tree, path)
	return true
