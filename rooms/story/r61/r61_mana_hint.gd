extends CanvasLayer
## Run 61 O (N13, GG 1 Dec: "game also needs to subtle remind hints at top of screen or during maybe start of first boss fight to be more careful
## with using mana and be smart with it"). STORY > R61 YARD ON only. One small line at the top of the screen (the goal plate's place, under it
## when the goal plate stands), UI words, an opal rim (never gold), shown at most MAX_SHOWN times in a game, each moment once:
##   empty: the first time his mana runs out (a cast or held repeat refused for mana, or the bar emptied by a cast);
##   boss:  the first boss's start (its intro, before its first blow: a node of group "bosses" not yet `started`);
##   death: once more, after he died with an empty bar (shown when he is back on his feet).
## Never in a fight's middle: a moment that comes in a fight (a living enemy within FIGHT_PX, a boss fighting) waits until it is over; the boss
## moment is its intro (shown over the intro's line, which stands lower). Any other line of talk hides it; its 5 s run only while it is seen. A tree-level watcher (watch(tree): the yard and the road start it), freed when the route
## reaches the end of the chapter. `log` (moment names in the order shown) is what the test counts.

const SHOW_F: int = 300
const MAX_SHOWN: int = 3
const FIGHT_PX: float = 220.0
const EMPTY_AT: float = 1.0  ## a bar under this is empty
const LINES: Dictionary = {
	&"empty": "OUT OF MANA: HITS AND PARRIES REFILL IT",
	&"boss": "MANA IS SCARCE: SPEND IT ON OPENINGS",
	&"death": "SAVE MANA: HITS AND PARRIES REFILL IT",
}
# R62T begin
const R62_LINES: Dictionary = {  ## Run 62 F's D5 words (docs/goal62/WORDS.md), shown with R62 CONCISE ON
	&"empty": "HIT OR PARRY FOR MANA",
	&"boss": "SPEND MANA ON OPENINGS",
	&"death": "HIT OR PARRY FOR MANA",
}
# R62T end
const OPAL: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]
const BOARD: Color = Color("1c1a26")
const IVORY: Color = Color("f2ead8")
const SCRIPT_PATH: String = "res://rooms/story/r61/r61_mana_hint.gd"

static var watcher: CanvasLayer = null
static var shown: int = 0
static var said: Dictionary = {}  ## moment -> true (said or waiting)
static var log: Array[StringName] = []

var text: String = ""
var moment: StringName = &""  ## the moment the shown text belongs to
var left: int = 0
var pending: StringName = &""
var _font: Font = null
var _plate: Control = null
var _t: int = 0
var _mana_was: float = -1.0
var _died_empty: bool = false


## Starts the watcher once (STORY > R61 YARD ON). `fresh` = a new game's yard: the counts start again.
static func watch(tree: SceneTree, fresh: bool = false) -> void:
	if tree == null or not R61Scope.yard():
		return
	if fresh:
		reset()
	if watcher != null and is_instance_valid(watcher):
		return
	var w: CanvasLayer = (load(SCRIPT_PATH) as GDScript).new() as CanvasLayer
	w.name = "R61ManaHint"
	w.layer = 46
	watcher = w
	tree.root.add_child.call_deferred(w)


static func reset() -> void:
	shown = 0
	said.clear()
	log.clear()


func _ready() -> void:
	_font = DamageNumber.pixel_font()
	_plate = _Plate.new()
	_plate.name = "Plate"
	(_plate as _Plate).hint = self
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	add_to_group(&"r61o_mana_hint")
	visible = false
	Events.mana_refused.connect(_on_refused)
	Events.hero_died.connect(_on_died)


func _exit_tree() -> void:
	if Events.mana_refused.is_connected(_on_refused):
		Events.mana_refused.disconnect(_on_refused)
	if Events.hero_died.is_connected(_on_died):
		Events.hero_died.disconnect(_on_died)
	if watcher == self:
		watcher = null


## A moment came: it waits in `pending` until it may show (one at a time; each moment once; MAX_SHOWN in all).
func want(moment: StringName) -> void:
	if said.has(moment) or shown + (1 if pending != &"" else 0) >= MAX_SHOWN or not LINES.has(moment):
		return
	said[moment] = true
	if pending == &"" or moment == &"boss":
		pending = moment


func _on_refused(_pos: Vector2) -> void:
	want(&"empty")


func _on_died(_pos: Vector2) -> void:
	var h: Hero = _hero()
	_died_empty = h != null and h.combat != null and h.combat.mana < EMPTY_AT


func _hero() -> Hero:
	return get_tree().get_first_node_in_group(&"hero") as Hero


func _physics_process(_d: float) -> void:
	_t += 1
	var scene: Node = get_tree().current_scene
	if scene != null and scene.scene_file_path.begins_with("res://rooms/finale/"):
		queue_free()  # the chapter is over (the Hall and the finale never see it)
		return
	var h: Hero = _hero()
	if h != null and h.combat != null:
		var m: float = h.combat.mana
		if _mana_was >= EMPTY_AT and m < EMPTY_AT and ManaMomentum.scarce():
			want(&"empty")
		_mana_was = m
		if _died_empty and h.hp > 0:
			_died_empty = false
			want(&"death")
	var boss: Node = get_tree().get_first_node_in_group(&"bosses")
	if boss != null and boss.get(&"started") != true and not said.has(&"boss"):
		want(&"boss")
	if left <= 0 and pending != &"" and _may_show(h, boss, pending):
		text = String(LINES[pending])
		# R62T begin
		if R62Scope.concise():
			text = String(R62_LINES.get(pending, text))  # Run 62 T for F (D5, UI > R62 CONCISE): F's words, 5 at most (the goal plate + the hint <= 8)
		# R62T end
		moment = pending
		log.append(pending)
		shown += 1
		pending = &""
		left = SHOW_F
	# a line of talk hides it (the boss's own intro line does not: the plate sits over it, at the top), and its time runs only while it is seen
	var on: bool = text != "" and (moment == &"boss" or not StoryLines.busy())
	if on and left > 0:
		left -= 1
		if left == 0:
			text = ""
			on = false
	visible = on
	_plate.visible = on
	if on:
		_plate.queue_redraw()


## Not in a fight's middle: no living enemy near him, no boss in its fight (its intro is fine). Not during a line of talk.
func _may_show(h: Hero, boss: Node, what: StringName = &"") -> bool:
	if h == null or (StoryLines.busy() and what != &"boss"):
		return false
	if boss != null and boss.get(&"started") == true and boss.get(&"dead") != true:
		return false  # a boss in its fight: the moment waits (its intro is before `started`)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e is Node2D and e.get(&"dead") != true and (e as Node2D).global_position.distance_to(h.global_position) < FIGHT_PX:
			return false
	return true


## The plate's place: the goal plate's (y 40), or just under it while the goal plate stands.
func plate_y() -> int:
	for g: Node in get_tree().get_nodes_in_group(&"r60o_goal"):
		if g is CanvasLayer and (g as CanvasLayer).visible:
			return 58
	return 40


class _Plate extends Control:
	var hint: CanvasLayer = null

	func _draw() -> void:
		if hint == null:
			return
		var t: String = String(hint.get(&"text"))
		var font: Font = hint.get(&"_font") as Font
		if t == "" or font == null:
			return
		var fs: int = OpeningKeyPrompt.FONT_SIZE
		var tw: int = int(font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var w: int = tw + 16
		var h: int = 15
		var x0: int = 320 - w / 2
		var y0: int = int(hint.call(&"plate_y"))
		var rim: Color = OPAL[(int(hint.get(&"_t")) / 24) % OPAL.size()]
		draw_rect(Rect2(x0 - 1, y0 - 1, w + 2, h + 2), rim)
		draw_rect(Rect2(x0, y0, w, h), BOARD)
		draw_string(font, Vector2(x0 + 8, y0 + 11), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, IVORY)
