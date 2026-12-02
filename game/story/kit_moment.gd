class_name KitMoment
extends StoryKeyPrompt
## Run 30 lane S (GG decision 2, note 11: "taught in a natural video-game way"): the teaching half of each unlock. When Kit earns a power
## that has a key, its drawn key cap (the opening's caps, no text box) stands over his head with one word until he uses it once (or
## MAX_F passes); the place that gave it (lane F's spot, Desire's line) does the rest. No toast, no menu, nothing over his face.
## Kit.unlock calls KitMoment.show_for(key) on the current scene; tests read `shown`. Parry and the dash have lane F's own caps at their
## spots (the Mawroot's held gold, the crossing): no second cap here.

const CAPS: Dictionary = {
	&"tab": [[&"skills"], "GRIMOIRE"],
	&"double_jump": [[&"jump", &"jump"], "JUMP TWICE"],
	&"weapon": [[&"attack_a"], "ATTACK"],  # Run 34 U: shown by the Forest's first screen (force), never by Kit.unlock during the awakening
}
## KitMoment key -> its cap id in data/ui/hints.json (R34 SHORT HINTS)
const TABLE_ID: Dictionary = {&"tab": "grimoire", &"double_jump": "double_jump", &"weapon": "attack"}
const MAX_F: int = 600  ## 10 s: shown long enough even if he never presses it
const LAYER: int = 50  ## Run 34 U: with the other forest caps (49 sat under the Forest's dark grade: the ATTACK cap read dim)

# R61B begin
const R61B_GRAPPLE_CAP: Array = [[&"grapple"], "HOOK"]  ## Run 61 B (N17, WORLD > R61 ROUTE): the grapple given at the Rot Serpent's death shows its key here


## The cap spec for `key` ([actions, word]; [] = none): CAPS, plus the grapple's with WORLD > R61 ROUTE ON (OFF: CAPS exactly, the shrine shows no cap).
static func caps_of(key: StringName) -> Array:
	if key == &"grapple" and R61Scope.route():
		return R61B_GRAPPLE_CAP
	return CAPS.get(key, []) as Array
# R61B end


static var shown: Array[StringName] = []  ## every key whose cap was shown (tests)
static var enabled: bool = DisplayServer.get_name() != "headless"  ## the unit tests opt in

var key: StringName = &""
var hero: Hero = null
var f: int = 0


## The cap for `key` over the current scene's hero (no hero, no key cap: nothing).
static func show_for(key: StringName, force: bool = false) -> KitMoment:
	if not enabled or caps_of(key).is_empty() or (key == &"weapon" and not force):  # R61B: caps_of (CAPS with the row OFF)
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var h: Hero = tree.get_first_node_in_group(&"hero") as Hero
	if h == null or h.get_parent() == null:
		return null
	var host: Node = h.get_parent()  # the room he stands in (it goes with the room)
	var old: Node = host.get_node_or_null(^"KitMomentLayer")
	if old != null:
		old.free()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "KitMomentLayer"
	layer.layer = LAYER
	var m: KitMoment = KitMoment.new()
	m.name = "KitMoment"
	m.key = key
	m.hero = h
	m.avoid = h
	layer.add_child(m)
	host.add_child(layer)
	m.show_key(key)
	shown.append(key)
	return m


func show_key(k: StringName) -> void:
	var spec: Array = caps_of(k)  # R61B: CAPS[k] with the row OFF
	var tid: String = String(TABLE_ID.get(k, k))
	if HintTable.on() and HintTable.has_cap(tid):  # Run 34 U: the hint table's, planted on the floor
		spec = [HintTable.cap_keys(tid), HintTable.cap_words(tid)]
	lesson_id = String(k)
	_plant = Vector2.INF
	_covered = false
	glyphs.clear()
	mouse_shown = false
	for a: Variant in spec[0] as Array:
		glyphs.append(glyph(a as StringName))
		if has_mouse(a as StringName):
			mouse_shown = true
	word = String(spec[1])
	_w = _measure()
	visible = true
	_place()
	queue_redraw()


## Used once (the first press of any of its actions), or shown long enough: gone.
func _physics_process(_d: float) -> void:
	f += 1
	if hero == null or not is_instance_valid(hero):
		_close()
		return
	var used: bool = false
	for a: Variant in caps_of(key)[0] as Array:  # R61B: CAPS[key] with the row OFF
		if f > 20 and hero.input.held(a as StringName):  # held, not "pressed": the move that uses the press consumes it first
			used = true
	if used or f >= MAX_F:
		_close()


func _close() -> void:
	var p: Node = get_parent()
	if p != null and p.name == "KitMomentLayer":
		p.queue_free()
	else:
		queue_free()
