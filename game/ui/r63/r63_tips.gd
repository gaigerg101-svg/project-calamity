class_name R63Tips
extends Control
## Run 63 lane K (C6; GG 1 Dec: "game needs to remind to use tab to upgrade things ... more general tips shown duing the game"): the ONE tip line.
## Words and rules: data/ui/r63_tips.json (a tip is at most 6 words; at most max_shows times per profile, counted in user://r63_tips.cfg; show_f ticks).
## Where: the Tab cue's box (top centre, y 29); the goal plate gives way while a tip is up (R60Goal asks up(): one plate at a time).
## Never over an area title (R62Titles.up()), the Tab cue, a line or a cutscene, and never in a fight's first second (first_fight_f ticks after a foe
## first comes near, or a boss's intro). HeroHud adds this node with FEEL > R63 COMBAT or SKILLS > R63 THREE WEAPONS ON (OFF: no node).
## Built-in triggers: tab (he can buy a node and has not bought for tab_idle_s out of a fight), switch (THREE WEAPONS: a foe a different weapon fits
## better is near, data "switch_fits"), parry_gold (a foe's gold beat starts near him). Other lanes: R63Tips.request(&"<id>") (procession_parry,
## special, where ...).

const DATA_PATH: String = "res://data/ui/r63_tips.json"
const NEAR_PX: float = 260.0
const CHECK_EVERY_F: int = 10

static var tips_path: String = "user://r63_tips.cfg"  ## tests point it at user://tests/
static var _data: Dictionary = {}
static var _counts: Dictionary = {}
static var _loaded: bool = false
static var _queue: Array[StringName] = []
static var _up: bool = false
static var shown_log: Array[StringName] = []  ## tests, walks: every tip shown, in order
static var switch_kind: String = ""  ## the foe that asked for the SWITCH tip last (the walk's log)
static var _last_f: Dictionary = {}  ## tip id -> the physics frame it last showed

var hero: Hero = null
var show_id: StringName = &""
var show_f: int = 0
var _t: int = 0
var _hold_f: int = 0
var _near_before: bool = false
var _idle_buy_f: int = 0
var _purse_last: int = -1
var _gold_seen: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func on() -> bool:
	return R63Scope.combat() or R63Scope.three_weapons()


## A tip is on screen (the goal plate gives it its place).
static func up() -> bool:
	return _up


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_counts.clear()
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(tips_path) == OK and cf.has_section("shown"):
		for k: String in cf.get_section_keys("shown"):
			_counts[StringName(k)] = int(cf.get_value("shown", k, 0))


static func _save() -> void:
	var cf: ConfigFile = ConfigFile.new()
	for k: Variant in _counts.keys():
		cf.set_value("shown", String(k), int(_counts[k]))
	DirAccess.make_dir_recursive_absolute(tips_path.get_base_dir())
	cf.save(tips_path)


## Tests: forget the counts and the queue (the file is the test's own).
static func reset_for_test() -> void:
	_loaded = false
	_counts.clear()
	_queue.clear()
	_up = false
	shown_log.clear()
	_last_f.clear()
	_data = {}


static func count(id: StringName) -> int:
	_load()
	return int(_counts.get(id, 0))


static func can_show(id: StringName) -> bool:
	return (data().get("tips", {}) as Dictionary).has(String(id)) and count(id) < int(data().get("max_shows", 3))


## Ask for a tip (any lane). It waits for a free moment; a tip already shown max_shows times, already waiting, or shown less than again_after_s ago
## (the walk's Snow: SWITCH fired three times in one stretch of wisps, using all three shows on one fight) is dropped.
static func request(id: StringName) -> void:
	if not on() or not can_show(id) or _queue.has(id):
		return
	if _last_f.has(id) and Engine.get_physics_frames() - int(_last_f[id]) < int(float(data().get("again_after_s", 45)) * 60.0):
		return
	_queue.append(id)


## The words of a tip with {KEY:<action>} replaced by the bound key's name.
static func words(id: StringName) -> String:
	var s: String = String((data().get("tips", {}) as Dictionary).get(String(id), ""))
	while s.find("{KEY:") >= 0:
		var a: int = s.find("{KEY:")
		var b: int = s.find("}", a)
		if b < 0:
			break
		var act: String = s.substr(a + 5, b - a - 5)
		s = s.substr(0, a) + HeroHud.binding(StringName(act)) + s.substr(b + 1)
	return s


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640.0, 360.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Events.boss_intro.connect(_on_boss_intro)


func _exit_tree() -> void:
	_up = false  # a scene change never leaves the goal plate hidden


func _on_boss_intro(_b: Node, _n: String) -> void:
	_hold_f = maxi(_hold_f, int(data().get("first_fight_f", 60)))


## Something else owns the top of the screen now.
func busy() -> bool:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return true
	if R62Titles.up() or R60Upgrades.cue_up():
		return true
	if StoryLines.current != null or Beats.scene_playing():
		return true
	return _hold_f > 0


func _physics_process(_d: float) -> void:
	_t += 1
	if _hold_f > 0:
		_hold_f -= 1
	if hero == null or not is_instance_valid(hero):
		_up = false
		return
	var near: Array[IchorEnemy] = _near_foes()
	if not near.is_empty() and not _near_before:
		_hold_f = maxi(_hold_f, int(data().get("first_fight_f", 60)))  # a fight's first second
	_near_before = not near.is_empty()
	if _t % CHECK_EVERY_F == 0:
		_triggers(near)
	if show_f > 0:
		if R60Upgrades.cue_up() or R62Titles.up():  # the Tab cue (or an area title) started while the tip was up: it wins; the tip waits (requeued, uncounted)
			_counts[show_id] = maxi(0, count(show_id) - 1)
			_queue.push_front(show_id)
			show_f = 0
			show_id = &""
			_up = false
			queue_redraw()
			return
		show_f -= 1
		_up = show_f > 0 and is_visible_in_tree()
		if show_f == 0:
			show_id = &""
		queue_redraw()
		return
	_up = false
	if not _queue.is_empty() and not busy():
		var id: StringName = _queue.pop_front()
		if can_show(id):
			show_id = id
			show_f = int(data().get("show_f", 180))
			_counts[id] = count(id) + 1
			_save()
			shown_log.append(id)
			_last_f[id] = Engine.get_physics_frames()
			var sc: Node = hero.get_tree().current_scene
			print("R63K TIP %s scene=%s at=(%d,%d) weapon=%s%s" % [String(id), sc.scene_file_path.get_file() if sc != null else "?", int(hero.global_position.x),
				int(hero.global_position.y), String(hero.combat.weapon) if hero.combat != null else "?", (" foe=" + switch_kind) if id == &"switch" else ""])  # the walk's stdout names where each tip fires
			_up = true
			queue_redraw()


func _near_foes() -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for n: Node in hero.get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and not e.dead and e.is_inside_tree() and e.global_position.distance_to(hero.global_position) < NEAR_PX:
			out.append(e)
	return out


func _triggers(near: Array[IchorEnemy]) -> void:
	if R63Scope.combat():
		_tab_trigger(near)
		for e: IchorEnemy in near:
			if R54EnemyGold.gold_now(e) and not _gold_seen.has(e.get_instance_id()):
				_gold_seen[e.get_instance_id()] = true
				request(&"parry_gold")
	if R63Scope.three_weapons() and hero.combat != null and R63Hud.owned().size() >= 2:
		var fits: Dictionary = data().get("switch_fits", {}) as Dictionary
		for e: IchorEnemy in near:
			var want: String = String(fits.get(String(e.enemy_id), ""))
			if want != "" and StringName(want) != hero.combat.weapon and Progression.unlocked(StringName(want)):
				if not _queue.has(&"switch"):
					switch_kind = "%s (fits %s)" % [String(e.enemy_id), want]
				request(&"switch")
				break


## TAB: he can buy a node, has not bought one (the purse did not drop) for tab_idle_s, and no foe is near.
func _tab_trigger(near: Array[IchorEnemy]) -> void:
	var purse: int = Inventory.ichor()
	if _purse_last >= 0 and purse < _purse_last:
		_idle_buy_f = 0  # he spent: a purchase
	_purse_last = purse
	if not R60Upgrades.applies() or R60Upgrades.affordable().is_empty():
		_idle_buy_f = 0
		return
	_idle_buy_f += CHECK_EVERY_F
	if _idle_buy_f >= int(data().get("tab_idle_s", 60)) * 60 and near.is_empty():
		_idle_buy_f = 0
		request(&"tab")


func _draw() -> void:
	if show_f <= 0 or show_id == &"" or R60Upgrades.cue_up():  # never under / over the Tab cue in its box (readers round 2: "SWITCH: 1 2 3 ...DY")
		return
	var s: String = words(show_id)
	var w: int = UiStyle.width(s) + 12
	var x0: int = 320 - w / 2
	var r: Rect2 = Rect2(Vector2(float(x0), 29.0), Vector2(float(w), 17.0))
	draw_rect(r, UiStyle.NIGHT)
	draw_rect(r, UiStyle.SOFT, false)
	UiStyle.text(self, Vector2(float(x0 + 6), 34.0), s, UiStyle.CREAM, false)
