class_name R64BossTitle
extends RefCounted
## Run 64 R (P4, GG 2 Dec 07:56: "just like new area the boss title should have something like that that shows first"; FEEL > R64 POLISH,
## R64Scope.polish()): the BOSS TITLE. The boss's name in the big area titles' own lettering (art/ui/r64/boss_titles/<id>.png, made by
## tools/r64r/boss_titles.py from tools/r62d/lettering.py: alagard capitals by Scale3x, 33 px caps), a rule under it in its AREA's colour
## (R63Beacons.colour: the area's own light, never gold), the same 4x4 dither in and out as R62Titles.Banner, 1.6 s in all, in the upper third.
## ONE place calls it: BossBar._physics_process (game/ui/boss_bar.gd, an # R64R hunk), so every arena that builds a bar has it and no arena
## file changes. When it shows (bar_tick):
##   * in the boss's ENTRANCE, before control: the hero's input is locked (every route entrance locks it), the boss has not started, and the
##     boss has stood on screen for ON_SCREEN_F ticks (the first look at it);
##   * otherwise on the fight's first tick (a start with no entrance: a JUMP TO, a lab door), as a fallback;
##   * once per boss per game: the seen list is saved in a story run (seen_path) and cleared by a new game (R62Titles.begin), so a retry (a
##     death's reload, with or without R58 FLOW's skipped entrance), a CONTINUE and a refight never show it again;
##   * never for a bar whose name is not in data/ui/r64_boss_titles.json: DESIRE (the last fight: Run 63's door shows no card, so neither
##     does this; the lead's choice "says what the door card says or is skipped": skipped), the lab's bosses;
##   * never on a re-entry after the fight (the boss's state is "done"), never while the death moment dims the screen; he is hurt: it leaves.
## Row OFF: nothing (the bar's own name and the beats' cards as in Run 63).

const DATA: String = "res://data/ui/r64_boss_titles.json"
const ART: String = "res://art/ui/r64/boss_titles/%s.png"
const CARD_NAME: String = "R64BossTitle"
const IN_F: int = 16  ## the dither in (as R62Titles.IN_F)
const HOLD_F: int = 64
const OUT_F: int = 16  ## 96 ticks = 1.6 s in all
const TOP_Y: int = 64  ## the area titles' line (R62Titles.TOP_Y): under the boss bar (y 10-31), upper third
const ON_SCREEN_F: int = 20  ## the boss on screen this long in its entrance before the title (the first look at it)
const SCREEN_MARGIN: float = 16.0

static var seen_path: String = "user://r64_boss_titles_seen.cfg"  ## tests point it at user://tests/
static var data_override: Dictionary = {}  ## tests
static var log: Array[String] = []  ## "<id> entrance" | "<id> fight": every title shown, in order (tests, walks)
static var last_card: Node = null  ## the card on screen (tests free it; the lead's stills read it)
static var _seen: Dictionary = {}
static var _loaded: bool = false
static var _data: Dictionary = {}


static func on() -> bool:
	return R64Scope.polish()


static func bosses() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		_data = ((v as Dictionary).get("bosses", {}) as Dictionary) if v is Dictionary else {}
	return _data


## {id, area} for a bar's name ({} when that bar shows no title).
static func spec_of(bar_title: String) -> Dictionary:
	return bosses().get(bar_title.strip_edges().to_upper(), {}) as Dictionary


static func art(id: String) -> Texture2D:
	var p: String = ART % id
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func seen(id: String) -> bool:
	_load()
	return _seen.has(id)


static func mark_seen(id: String) -> void:
	_load()
	_seen[id] = true
	if not Chain.active:
		return  # a JUMP TO / lab fight: this session only (a retry still never shows it)
	var c: ConfigFile = ConfigFile.new()
	for k: Variant in _seen.keys():
		c.set_value("seen", String(k), true)
	c.save(seen_path)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var c: ConfigFile = ConfigFile.new()
	if c.load(seen_path) == OK and c.has_section("seen"):
		for k: String in c.get_section_keys("seen"):
			_seen[k] = true


## A new game (R62Titles.begin: every new-game path): no boss seen.
static func new_game() -> void:
	_seen.clear()
	_loaded = true
	if FileAccess.file_exists(seen_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(seen_path))


static func reset_for_test() -> void:
	_seen.clear()
	_loaded = false
	_data = {}
	data_override = {}
	log.clear()


## The boss's position on the 640 x 360 screen.
static func on_screen(n: Node2D) -> bool:
	if n == null or not n.is_inside_tree():
		return false
	var p: Vector2 = n.get_global_transform_with_canvas().origin
	return Rect2(0.0, 0.0, 640.0, 360.0).grow(-SCREEN_MARGIN).has_point(p)


static func hero_locked(tree: SceneTree) -> bool:
	var h: Node = tree.get_first_node_in_group(&"hero")
	var inp: InputSampler = h.get(&"input") as InputSampler if h != null else null
	return inp != null and inp.is_locked()


## BossBar._physics_process, every tick, with the row ON. The bar keeps its own state in two metas (done, the on-screen count).
static func bar_tick(bar: BossBar) -> void:
	if bar == null or bool(bar.get_meta(&"r64_bt_done", false)) or not bar.is_inside_tree():
		return
	var spec: Dictionary = spec_of(bar.title)
	var id: String = String(spec.get("id", ""))
	if id == "" or seen(id):
		bar.set_meta(&"r64_bt_done", true)
		return
	var boss: Node = bar.boss
	if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree():
		return
	if boss.get(&"state") == &"done":
		bar.set_meta(&"r64_bt_done", true)  # the arena's re-entry after the fight
		return
	if HeroHud.death_active or bar.get_tree().paused:
		return
	var started: bool = bool(boss.get(&"started"))
	var how: String = ""
	if started:
		how = "fight"
	elif hero_locked(bar.get_tree()) and boss is Node2D and on_screen(boss as Node2D):
		var n: int = int(bar.get_meta(&"r64_bt_f", 0)) + 1
		bar.set_meta(&"r64_bt_f", n)
		if n >= ON_SCREEN_F:
			how = "entrance"
	if how == "":
		return
	bar.set_meta(&"r64_bt_done", true)
	show(bar.get_tree(), bar.title, how)


## The card itself (the bar's tick, tests, the lead's stills): on the current scene, so it dies with its room.
static func show(tree: SceneTree, bar_title: String, how: String = "fight") -> Card:
	var spec: Dictionary = spec_of(bar_title)
	var id: String = String(spec.get("id", ""))
	if id == "" or tree == null:
		return null
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root  # the room (dies with it); the root in a headless test
	mark_seen(id)
	log.append("%s %s" % [id, how])
	var c: Card = Card.new()
	c.name = CARD_NAME
	c.text = bar_title.to_upper()
	c.tex = art(id)
	c.rule = R63Beacons.colour(String(spec.get("area", "")))
	print("R64_BOSS_TITLE %s shown (%s, %s)" % [id, how, "art" if c.tex != null else "font"])
	host.add_child(c)
	last_card = c
	return c


## The boss title: the lettering (or the body font when its file is missing) and a 2 px rule in the area's colour over an ink line.
## In: the rule draws outward from the centre while the letters come in by the 4x4 ordered dither in three steps; hold; out backwards.
class Card extends CanvasLayer:
	const RULE_F: int = 8
	const STEP_F: int = 4
	var text: String = ""
	var tex: Texture2D = null
	var rule: Color = Color("cfe6ff")
	var t: int = 0
	var _c: Control = null
	var _steps: Array[Texture2D] = []

	func _ready() -> void:
		layer = 56  # as the area titles: over a drawn shot (51) and the beat bars (55)
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_c.draw.connect(_draw_card)
		add_child(_c)
		if tex != null:
			_steps = R62Titles.Banner.dither_steps(tex)
		if Events.has_signal(&"hero_hurt"):
			Events.hero_hurt.connect(_on_hurt)

	func _exit_tree() -> void:
		if Events.has_signal(&"hero_hurt") and Events.hero_hurt.is_connected(_on_hurt):
			Events.hero_hurt.disconnect(_on_hurt)

	func _on_hurt(_a: Variant = null, _b: Variant = null) -> void:
		t = maxi(t, R64BossTitle.IN_F + R64BossTitle.HOLD_F)  # hurt: the way out starts at once

	func total_f() -> int:
		return R64BossTitle.IN_F + R64BossTitle.HOLD_F + R64BossTitle.OUT_F

	func _phase() -> int:
		var out_at: int = R64BossTitle.IN_F + R64BossTitle.HOLD_F
		if t < R64BossTitle.IN_F:
			return t
		if t < out_at:
			return R64BossTitle.IN_F
		return maxi(0, total_f() - 1 - t)

	func rule_k() -> float:
		return clampf(float(_phase() + 1) / float(RULE_F), 0.0, 1.0)

	func letters_step() -> int:
		return clampi(_phase() / STEP_F, 0, 3)

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= total_f():
			queue_free()
			return
		_c.queue_redraw()

	func _draw_card() -> void:
		var w: int = tex.get_width() if tex != null else UiStyle.width(text, UiStyle.body(), UiStyle.TITLE_SIZE)
		var h: int = tex.get_height() if tex != null else 12
		var x0: int = 320 - w / 2
		var y0: int = R64BossTitle.TOP_Y
		var st: int = letters_step()
		if st > 0:
			if tex != null and _steps.size() == 3:
				_c.draw_texture(_steps[st - 1], Vector2(x0, y0))
			elif st >= 2:
				UiStyle.text(_c, Vector2(x0, y0), text, UiStyle.CREAM, true, UiStyle.body(), UiStyle.TITLE_SIZE)
		var rw: int = w + 24
		var half: int = roundi(float(rw) * 0.5 * rule_k())
		if half <= 0:
			return
		var ry: int = y0 + (16 if tex == null else h + 1)  # under the lettering's shadow, as the BIG area titles' rule
		_c.draw_rect(Rect2(320 - half, ry - 1, half * 2, 1), UiStyle.INK)
		_c.draw_rect(Rect2(320 - half, ry, half * 2, 2), rule)
		_c.draw_rect(Rect2(320 - half, ry + 2, half * 2, 1), UiStyle.INK)
