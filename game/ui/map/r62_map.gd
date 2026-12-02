class_name R62Map
extends CanvasLayer
## Run 62 lane M (D3; GG 1 Dec ~16:00: "a cool map graphic that shows the map of the game and all the bosses you need to defeat, what you need before
## you can fight that boss ... accessed by pressing "M" button or esc ... a boss icon for each of the main areas ... linear ... show where you are"):
## THE MAP, behind UI > R62 MAP (`r62_map`, asked through `on()`, never the row). One illustrated screen (D's picture + emblems, data/map/route.json):
## the six areas left to right, a boss icon on each area that has one, YOU ARE HERE (opal) on the current area, beaten bosses dimmed and crossed,
## the next goal's icon ringed, and the selected area's three lines (BOSS, NEED with a tick for what he has, GIVES). A picture and a guide, never
## fast travel. M opens it anywhere outside a fight (no talk scene, no menu open); Esc > MAP (lane F) calls `open_from(tree)`. It pauses the world
## and closes on M / Esc / the pad's B. One node per hero (HeroHud.setup's # R62M hunk); with the row OFF no node exists. Design: docs/goal62/MAP_DESIGN.md.

const DATA_PATH: String = "res://data/map/route.json"
const LAYER_NUMBER: int = 62  ## over the Tab book (60): only one is open at a time (M is refused while the tree is paused)
const LOCK_REASON: StringName = &"map"
const W: float = 640.0
const H: float = 360.0
const PANEL: Rect2 = Rect2(8.0, 298.0, 624.0, 56.0)
const OPAL: Array[Color] = [Color("e8ecf4"), Color("8ef0f0"), Color("b48cff"), Color("ff9ec4")]  ## the eye's opal: silver, cyan, violet, rose (never gold)
const LIT: Color = Color("cfeaff")  ## the next goal's ring (silver-cyan, never gold)
const BONE: Color = Color("f8f2e0")
const FIGHT_PX: float = 260.0  ## an awake enemy this near (x) ...
const FIGHT_DY: float = 150.0  ## ... and this near (y) is a fight (the R61 danger song's own numbers)
const BOSS_PX: float = 420.0  ## a living boss this near is a fight
const HURT_F: int = 120  ## hurt in the last 2 s is a fight

static var path: String = DATA_PATH  ## tests point this at their own file
static var force_on: int = -1  ## tests and probes: 1 / 0 overrides on() (-1 = the row)
static var scene_override: String = ""  ## tests: the scene path that means "here" (empty = the tree's current scene)
static var fight_override: int = -1  ## tests: 1 / 0 overrides in_fight()
static var last_open_us: int = -1  ## the last open: from the key to the screen built (microseconds)
static var opens: int = 0
static var closes: int = 0
static var refused: Array[String] = []  ## why M was refused ("fight", "paused", "scene", "talk"), newest last
static var _data: Dictionary = {}
static var _tex: Dictionary = {}  ## path -> Texture2D or null (looked up once)

var hero: Node2D = null
var is_open: bool = false
var selected: int = 0
var here: int = -1
var _was_paused: bool = false
var _face: _Face = null
var _open_ms: int = 0  ## Time.get_ticks_msec() at open (the reveal's clock: runs while the tree is paused)
var _hurt_f: int = -100000
var _frame: int = 0
var _player: AudioStreamPlayer = null
var hover: int = -1  ## the area whose boss icon the mouse rests on (its name plate shows), -1 = none
var _stick_out: bool = false  ## the left stick is past the select line (a select needs it back under the rest line first: drift-safe)
const STICK_GO: float = 0.75
const STICK_REST: float = 0.35
static var sounds_played: Array[String] = []  ## tests and probes: the stems asked for, newest last


# ------------------------------------------------------------------ the row, the data
## The row (STORY > R62 MAP) through the lead's scope, never the row itself.
static func on() -> bool:
	if force_on >= 0:
		return force_on == 1
	return R62Scope.map()


static func data() -> Dictionary:
	if _data.is_empty():
		if FileAccess.file_exists(path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary:
				_data = v as Dictionary
	return _data


static func reload() -> void:
	_data = {}
	_tex.clear()


static func areas() -> Array:
	return data().get("areas", []) as Array


static func tex(p: String) -> Texture2D:
	if p == "":
		return null
	if not _tex.has(p):
		_tex[p] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[p] as Texture2D


static func at_of(i: int) -> Vector2:
	var a: Array = (areas()[i] as Dictionary).get("at", [0, 0]) as Array
	return Vector2(float(a[0]), float(a[1]))


static func when_true(w: String) -> bool:
	match w:
		"":
			return true
		"serpent":
			return RotSerpent.on()
		"r57":
			return R57Scope.boss_on()
		"final_boss":
			return R59Scope.final_boss()
		"route":
			return R61Scope.route()
	return false


## The area's boss entry with its shown name ({ids, icon, name}), or {} when the area has no boss on this build.
static func boss_of(i: int) -> Dictionary:
	var b: Dictionary = (areas()[i] as Dictionary).get("boss", {}) as Dictionary
	if b.is_empty():
		return {}
	for f: Variant in b.get("files", []) as Array:
		var fd: Dictionary = f as Dictionary
		if when_true(String(fd.get("when", ""))):
			return {"ids": b.get("ids", []), "icon": String(b.get("icon", "")), "name": PathPanel.boss_name(String(fd.get("file", "")), String(fd.get("fallback", "")))}
	return {}


# ------------------------------------------------------------------ where he is, what is beaten, what is next
## The area index of a scene path (the longest prefix in any area's "scenes"), -1 = no area (the title, the lab, the Hall, the finale: no map).
static func area_of_scene(scene: String) -> int:
	var best: int = -1
	var best_len: int = 0
	var list: Array = areas()
	for i: int in list.size():
		for p: Variant in (list[i] as Dictionary).get("scenes", []) as Array:
			var s: String = String(p)
			if s != "" and scene.begins_with(s) and s.length() > best_len:
				best = i
				best_len = s.length()
	return best


## Lane T's area titles read the same table (one owner: route.json): the area id of a scene path ("" = no area) and an area's entry ({} = none).
static func area_id_of(scene: String) -> String:
	var i: int = area_of_scene(scene)
	return String((areas()[i] as Dictionary).get("id", "")) if i >= 0 else ""


static func area(id: String) -> Dictionary:
	for a: Variant in areas():
		if String((a as Dictionary).get("id", "")) == id:
			return a as Dictionary
	return {}


## The lit road into area i (from area i - 1): the area before's centre, the painted road's waypoints (route.json "road"), area i's centre;
## both ends trimmed 22 px so the line starts and stops at the emblems' plates. No waypoints = one straight piece.
static func road_points(i: int) -> Array[Vector2]:
	var pts: Array[Vector2] = [at_of(i - 1)]
	for p: Variant in (areas()[i] as Dictionary).get("road", []) as Array:
		pts.append(Vector2(float((p as Array)[0]), float((p as Array)[1])))
	pts.append(at_of(i))
	if pts.size() >= 2:
		pts[0] = pts[0] + (pts[1] - pts[0]).normalized() * 22.0
		var n: int = pts.size() - 1
		pts[n] = pts[n] + (pts[n - 1] - pts[n]).normalized() * 22.0
	return pts


static func current_scene_path(tree: SceneTree) -> String:
	if scene_override != "":
		return scene_override
	if tree == null or tree.current_scene == null:
		return ""
	return tree.current_scene.scene_file_path


## Beaten: the boss's id is in GameState.boss_results (killed, spared or skipped), or he stands in a later area (the route is linear: a CONTINUE
## or a JUMP TO past a boss counts it).
static func beaten(i: int, here_i: int) -> bool:
	var b: Dictionary = boss_of(i)
	if b.is_empty():
		return here_i > i
	for id: Variant in b.get("ids", []) as Array:
		if GameState.boss_results.has(StringName(String(id))):
			return true
	return here_i > i


## The next goal: the first area (from here on) whose boss is not beaten; areas().size() = all beaten (the line's end: END OF CHAPTER 1).
static func next_goal(here_i: int) -> int:
	var list: Array = areas()
	for i: int in list.size():
		if not boss_of(i).is_empty() and not beaten(i, here_i):
			return i
	return list.size()


## "YOU ARE HERE" / "BEATEN" / "NEXT" / "AHEAD" / "" (an area behind him with no boss).
static func status_of(i: int, here_i: int) -> String:
	if i == here_i:
		return "YOU ARE HERE"
	if not boss_of(i).is_empty():
		if beaten(i, here_i):
			return "BEATEN"
		return "NEXT" if i == next_goal(here_i) else "AHEAD"
	return "" if i < here_i else "AHEAD"


## The rows of area i's panel as data: [[label, [[word, key, has (1 / 0 / -1 = no tick)], ...]], ...] (tests read the words; the face draws
## them). Readers' round 1 (18:50): an area with no boss shows ONE row (its route.json "gives_label", YOU GET); a beaten boss shows BOSS <name>
## (tick) BEATEN and GIVES, no NEED; an unbeaten boss shows BOSS, NEED (a tick when he has it, a hollow box when not; the level as LEVEL 7
## (YOU ARE 5) until he has it), GIVES.
static func lines_of(i: int, here_i: int = -1) -> Array:
	var a: Dictionary = areas()[i] as Dictionary
	var out: Array = []
	var gives: Array = []
	for g: Variant in a.get("gives", []) as Array:
		var gd: Dictionary = g as Dictionary
		if when_true(String(gd.get("when", ""))):
			gives.append([String(gd.get("word", "")), _glyph(String(gd.get("action", ""))), -1])
	var b: Dictionary = boss_of(i)
	if b.is_empty():
		out.append([String(a.get("gives_label", "YOU GET")), gives])
		return out
	if beaten(i, here_i):
		out.append(["BOSS", [[String(b.get("name", "")), "", -1], ["BEATEN", "", 1]]])
		out.append(["GIVES", gives])
		return out
	out.append(["BOSS", [[String(b.get("name", "")), "", -1]]])
	var needs: Array = []
	for n: Variant in a.get("needs", []) as Array:
		var nd: Dictionary = n as Dictionary
		if not when_true(String(nd.get("when", ""))):
			continue
		if nd.has("level"):
			var lv: int = int(nd["level"])
			var has_lv: bool = _level() >= lv
			needs.append(["%s %d" % [String(nd.get("word", "LEVEL")), lv], "" if has_lv else "(YOU ARE %d)" % _level(), 1 if has_lv else 0])
			continue
		var kit: String = String(nd.get("kit", ""))
		needs.append([String(nd.get("word", "")), _glyph(String(nd.get("action", ""))), (1 if Kit.has(StringName(kit)) else 0) if kit != "" else -1])
	if not needs.is_empty():
		if needs.any(func(n: Variant) -> bool: return int((n as Array)[2]) == 0):
			needs.append(["NOT YET", "", -2])  # readers' round 2: a hollow box alone did not say "you don't have it"
		out.append(["NEED", needs])
	out.append(["GIVES", gives])
	return out


## The always-visible NEXT line: "NEXT  <boss>  <area>", or the line's end with every boss beaten.
static func next_line(here_i: int) -> String:
	var n: int = next_goal(here_i)
	if n >= areas().size():
		return String(data().get("end_words", "END OF CHAPTER 1"))
	return "NEXT  %s  %s" % [String(boss_of(n).get("name", "")), String((areas()[n] as Dictionary).get("name", ""))]


## The area the map opens on: here, unless here has no boss left to beat: then the next goal's area (what he asked: the boss, what he needs).
static func open_selection(here_i: int) -> int:
	if here_i < 0:
		return 0
	if not boss_of(here_i).is_empty() and not beaten(here_i, here_i):
		return here_i
	var n: int = next_goal(here_i)
	return n if n < areas().size() else here_i


static func _level() -> int:
	return Loadout.level()


static func _glyph(action: String) -> String:
	if action == "":
		return ""
	return SimpleTab.glyph(StringName(action))


# ------------------------------------------------------------------ entry points
## HeroHud.setup's # R62M hunk: the hero's map node (one per hero). Returns the node.
static func attach(h: Node2D) -> R62Map:
	for c: Node in h.get_children():
		if c is R62Map:
			return c as R62Map
	var m: R62Map = R62Map.new()
	m.name = "R62Map"
	m.hero = h
	h.add_child(m)
	return m


## Lane F's Esc > MAP row shows only when this is true: the row is on, a hero stands in an area of the route.
static func available(tree: SceneTree) -> bool:
	if not on() or tree == null:
		return false
	if tree.get_first_node_in_group(&"hero") == null:
		return false
	return area_of_scene(current_scene_path(tree)) >= 0


## Lane F's Esc > MAP: opens the map (the world is already paused under F's menu; the map keeps it paused and gives the pause back on close).
## True when it opened. Unlike M, a fight does not refuse it (the game is already stopped).
static func open_from(tree: SceneTree) -> bool:
	if not available(tree):
		return false
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	var m: R62Map = attach(h)
	return m.open(true)


# ------------------------------------------------------------------ the node
func _ready() -> void:
	layer = LAYER_NUMBER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_face = _Face.new()
	_face.name = "Face"
	_face.map = self
	_face.size = Vector2(W, H)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_face)
	if not Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.connect(_on_hurt)


func _exit_tree() -> void:
	if is_open:
		is_open = false
		if is_inside_tree():
			get_tree().paused = _was_paused


func _physics_process(_delta: float) -> void:
	_frame += 1
	if is_open:
		_face.queue_redraw()


func _on_hurt(_pos: Vector2, _damage: int) -> void:
	_hurt_f = _frame


## A fight: a living boss near him, an awake enemy near him, or a hit in the last 2 s.
func in_fight() -> bool:
	if fight_override >= 0:
		return fight_override == 1
	if _frame - _hurt_f < HURT_F:
		return true
	var tree: SceneTree = get_tree()
	if tree == null or hero == null or not is_instance_valid(hero):
		return false
	var hp: Vector2 = hero.global_position
	var here_i: int = area_of_scene(current_scene_path(tree))
	var area_beaten: bool = here_i >= 0 and not boss_of(here_i).is_empty() and beaten(here_i, here_i)
	for n: Node in tree.get_nodes_in_group(&"bosses"):
		var b: Node2D = n as Node2D
		if area_beaten or b == null or not b.is_inside_tree() or not b.is_visible_in_tree():
			continue  # this place's boss is recorded beaten: its body may stay (the Headmaster ends at his plea floor, never "dead")
		var h: Variant = b.get(&"health")
		if h is Health and ((h as Health).is_dead() or (h as Health).hp <= (h as Health).floor_hp):
			continue
		if StringName(str(b.get(&"state"))) in [&"plea", &"kill", &"spare", &"done", &"dead"]:
			continue
		if absf(b.global_position.x - hp.x) <= BOSS_PX and absf(b.global_position.y - hp.y) <= BOSS_PX:
			return true
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not e.is_inside_tree() or not e.is_visible_in_tree() or e.get(&"dead") == true:
			continue
		var wake: Variant = e.get(&"wake_px")
		if wake is float and float(wake) > 0.0:
			continue  # asleep (a waiting exam member, a sleeper)
		var dv: Vector2 = e.global_position - hp
		if absf(dv.x) <= FIGHT_PX and absf(dv.y) <= FIGHT_DY:
			return true
	return false


## Why M can't open now ("" = it can): the row, the scene, a paused tree (a menu, Tab, the death screen), a talk scene, a fight.
func refuse_reason() -> String:
	if not on():
		return "row"
	var tree: SceneTree = get_tree()
	if tree == null:
		return "tree"
	if area_of_scene(current_scene_path(tree)) < 0:
		return "scene"
	if tree.paused:
		return "paused"
	if Beats.scene_playing():
		return "talk"
	if in_fight():
		return "fight"
	return ""


func open(from_menu: bool = false) -> bool:
	if is_open:
		return true
	var t0: int = Time.get_ticks_usec()
	if not from_menu:
		var why: String = refuse_reason()
		if why != "":
			refused.append(why)
			if refused.size() > 20:
				refused.pop_front()
			if why == "fight":
				Events.hud_toast.emit("NO MAP IN A FIGHT", &"warn")
			return false
	var tree: SceneTree = get_tree()
	here = area_of_scene(current_scene_path(tree))
	if here < 0:
		return false
	selected = open_selection(here)
	hover = -1
	_stick_out = true  # a stick already held when the map opens selects nothing until it comes back
	is_open = true
	opens += 1
	_was_paused = tree.paused
	tree.paused = true
	if hero != null and is_instance_valid(hero) and hero.get(&"input") != null:
		(hero.get(&"input") as InputSampler).set_lock(LOCK_REASON, true)
	visible = true
	_open_ms = Time.get_ticks_msec()
	_face.warm()
	_face.queue_redraw()
	_sound("open")
	last_open_us = Time.get_ticks_usec() - t0
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	closes += 1
	visible = false
	if hero != null and is_instance_valid(hero) and hero.get(&"input") != null:
		(hero.get(&"input") as InputSampler).set_lock(LOCK_REASON, false)
	if is_inside_tree():
		get_tree().paused = _was_paused
	_sound("close")


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func select(i: int) -> void:
	var n: int = areas().size()
	if n == 0:
		return
	var c: int = clampi(i, 0, n - 1)
	if c != selected:
		selected = c
		_sound("select")
	_open_ms = mini(_open_ms, Time.get_ticks_msec() - 10000)  # any choice ends the reveal at once
	_face.queue_redraw()


## The seconds since open (the reveal's clock, real time: the tree is paused).
func shown_s() -> float:
	return float(Time.get_ticks_msec() - _open_ms) / 1000.0


## The open / select / close sound: an existing UI file (route.json "sounds": one line each), on the map's own player (the pool's players sit
## under the paused world and would wait for the close).
func _sound(which: String) -> void:
	var stem: String = String((data().get("sounds", {}) as Dictionary).get(which, ""))
	if stem == "" or not is_inside_tree():
		return
	var fp: String = MoveRunner.sfx_path(StringName(stem))
	var st: AudioStream = load(fp) as AudioStream if fp != "" and ResourceLoader.exists(fp) else null
	sounds_played.append(stem)
	if sounds_played.size() > 20:
		sounds_played.pop_front()
	if st == null:
		return
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.name = "MapSound"
		_player.bus = &"SFX"
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_player)
	_player.stream = st
	_player.volume_db = float(data().get("sound_db", -6.0))
	_player.play()


func _input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if not is_open:
		if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_M:
			if open():
				get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()  # the open map takes every input: nothing reaches the game or the pause menu under it
	# R63G begin
	if R63Profile.travel_on() and _r63_travel_input(event):  # Run 63 G (G4, STORY > R63 PROFILE): a FINISHED chapter: the map travels
		return
	# R63G end
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_M, KEY_ESCAPE:
				close()
			KEY_A, KEY_LEFT:
				select(selected - 1)
			KEY_D, KEY_RIGHT:
				select(selected + 1)
		return
	var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
	if jm != null and jm.axis == JOY_AXIS_LEFT_X:
		if absf(jm.axis_value) < STICK_REST:
			_stick_out = false
		elif absf(jm.axis_value) > STICK_GO and not _stick_out:
			_stick_out = true  # one select per push: a drifting stick never walks the line
			select(selected + (1 if jm.axis_value > 0.0 else -1))
		return
	var jb: InputEventJoypadButton = event as InputEventJoypadButton
	if jb != null and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
				close()
			JOY_BUTTON_DPAD_LEFT:
				select(selected - 1)
			JOY_BUTTON_DPAD_RIGHT:
				select(selected + 1)
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	var mb: InputEventMouseButton = event as InputEventMouseButton
	var pos: Vector2 = Vector2.INF
	if mm != null:
		pos = mm.position
	elif mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pos = mb.position
	if pos != Vector2.INF:
		var at: Vector2 = _face.get_global_transform_with_canvas().affine_inverse() * pos if _face.is_inside_tree() else pos
		var hit: int = hit_area(at)
		var dy: float = float(data().get("boss_dy", -38))
		hover = hit if hit >= 0 and not boss_of(hit).is_empty() and at.distance_to(at_of(hit) + Vector2(0.0, dy)) <= 18.0 else -1
		if hit >= 0:
			select(hit)
		else:
			_face.queue_redraw()


# R63G begin
static var r63_travelled: Array[String] = []  ## tests, probes: "<area>" / "<area> boss" per travel asked from the map


## Run 63 G (G4): ENTER / pad A / a click on an emblem = GO (the area's first room); B / pad Y / a click on a boss icon = BOSS (that fight
## again). The map closes (the world runs), then R63Profile.travel. True when the event was a travel.
func _r63_travel_input(event: InputEvent) -> bool:
	var go: int = -1
	var boss: bool = false
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		if k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
			go = selected
		elif k.physical_keycode == KEY_B:
			go = selected
			boss = true
	var jb: InputEventJoypadButton = event as InputEventJoypadButton
	if jb != null and jb.pressed:
		if jb.button_index == JOY_BUTTON_A:
			go = selected
		elif jb.button_index == JOY_BUTTON_Y:
			go = selected
			boss = true
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
		var at: Vector2 = _face.get_global_transform_with_canvas().affine_inverse() * mb.position if _face.is_inside_tree() else mb.position
		var hit: int = hit_area(at)
		if hit >= 0:
			go = hit
			boss = not boss_of(hit).is_empty() and at.distance_to(at_of(hit) + Vector2(0.0, float(data().get("boss_dy", -38)))) <= 18.0
	if go < 0 or go >= areas().size():
		return false
	var id: String = String((areas()[go] as Dictionary).get("id", ""))
	if R63Profile.beat_of(id, boss) == "":
		return true  # no such way (HOME has no boss): the press is taken, nothing happens
	r63_travelled.append(id + (" boss" if boss else ""))
	close()
	R63Profile.travel(get_tree(), id, boss)
	return true
# R63G end


## The area whose emblem (or boss icon) is under p (screen 640x360 pixels), -1 = none.
static func hit_area(p: Vector2) -> int:
	var list: Array = areas()
	var dy: float = float(data().get("boss_dy", -38))
	for i: int in list.size():
		var c: Vector2 = at_of(i)
		if p.distance_to(c) <= 24.0 or (not boss_of(i).is_empty() and p.distance_to(c + Vector2(0.0, dy)) <= 18.0):
			return i
	return -1


# ------------------------------------------------------------------ the face (draws only; whole pixels)
class _Face extends Control:
	var map: R62Map = null
	var _rings: Dictionary = {}  ## "r,w,col" -> ImageTexture (crisp pixel rings, made once)

	## Loads every texture of the screen (first open: under the 0.3 s budget; later opens: cached).
	func warm() -> void:
		R62Map.tex(String(R62Map.data().get("picture", "")))
		for i: int in R62Map.areas().size():
			R62Map.tex(String((R62Map.areas()[i] as Dictionary).get("emblem", "")))
			var b: Dictionary = R62Map.boss_of(i)
			if not b.is_empty():
				R62Map.tex(String(b.get("icon", "")))

	func ring(r_out: int, w: int, col: Color) -> ImageTexture:
		var key: String = "%d,%d,%s" % [r_out, w, col.to_html()]
		if not _rings.has(key):
			var s: int = r_out * 2
			var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
			for y: int in s:
				for x: int in s:
					var d: float = Vector2(float(x) + 0.5 - float(r_out), float(y) + 0.5 - float(r_out)).length()
					if d <= float(r_out) and d > float(r_out - w):
						img.set_pixel(x, y, col)
			_rings[key] = ImageTexture.create_from_image(img)
		return _rings[key] as ImageTexture

	## A dithered disk (ordered 2x2, never alpha): the veil over a beaten boss or an area ahead, round like the plates.
	func disk_veil(c: Vector2, r: int, col: Color, sparse: bool = false) -> void:
		var key: String = "veil%d,%s,%s" % [r, col.to_html(), str(sparse)]
		if not _rings.has(key):
			var s: int = r * 2
			var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
			for y: int in s:
				for x: int in s:
					var on: bool = (x % 2 == 0 and y % 2 == 0) if sparse else (x + y) % 2 == 0  # sparse: 1 pixel in 4 (one dither level); else 1 in 2
					if on and Vector2(float(x) + 0.5 - float(r), float(y) + 0.5 - float(r)).length() <= float(r):
						img.set_pixel(x, y, col)
			_rings[key] = ImageTexture.create_from_image(img)
		draw_texture(_rings[key] as ImageTexture, (c - Vector2(float(r), float(r))).round())

	## The map's own plate: ink, a 1 px cloth rim (the HUD's plate has a gold rim; the map has no gold).
	func plate(r: Rect2) -> void:
		draw_rect(r, UiStyle.CLOTH)
		draw_rect(r.grow(-1.0), UiStyle.INK)

	func draw_ring(c: Vector2, r_out: int, w: int, col: Color) -> void:
		draw_texture(ring(r_out, w, col), (c - Vector2(float(r_out), float(r_out))).round())

	func _draw() -> void:
		if map == null:
			return
		var d: Dictionary = R62Map.data()
		var list: Array = R62Map.areas()
		var here_i: int = map.here
		var nxt: int = R62Map.next_goal(here_i)
		var t: float = map.shown_s()
		var reveal: float = float(d.get("reveal_s", 0.24))
		var step: float = reveal / float(maxi(1, here_i + 1))
		var pulse: bool = int(t * 2.0) % 2 == 0
		var opal: Color = OPAL[int(t * 2.5) % OPAL.size()]
		# the picture (grey lands while D's file is missing)
		var bg: Texture2D = R62Map.tex(String(d.get("picture", "")))
		if bg != null:
			draw_texture(bg, Vector2.ZERO)
		else:
			draw_rect(Rect2(0, 0, W, H), UiStyle.NIGHT)
			for i: int in list.size():
				var c: Vector2 = R62Map.at_of(i)
				draw_rect(Rect2(c.x - 50.0, 40.0, 100.0, 250.0), Color(0.16 + 0.03 * float(i % 2), 0.15, 0.22))
		# the road between the emblems: walked = bone, ahead = dusk; it lights from HOME to here in the reveal
		if bool(d.get("road_line", true)):
			for i: int in list.size() - 1:
				var lit: bool = i < here_i and t >= step * float(i + 1)
				var pts: Array[Vector2] = R62Map.road_points(i + 1)
				for k: int in pts.size() - 1:
					_seg(pts[k], pts[k + 1], BONE if lit else UiStyle.DUSK)
		var bdy: float = float(d.get("boss_dy", -38))
		var nxt_plate: Array = []  ## [icon centre, boss name]: the one name plate on the map, over the lit next goal
		for i: int in list.size():
			var c: Vector2 = R62Map.at_of(i)
			var a: Dictionary = list[i] as Dictionary
			var reached: bool = i <= here_i and t >= step * float(i)
			var em: Texture2D = R62Map.tex(String(a.get("emblem", "")))
			if em != null:
				draw_texture(em, (c - em.get_size() * 0.5).round())
			else:
				draw_texture(ring(20, 20, UiStyle.INK), (c - Vector2(20, 20)).round())
				draw_ring(c, 19, 1, UiStyle.SOFT)
			if i > here_i:
				disk_veil(c, 18, UiStyle.INK, true)  # ahead: one dither level (the emblem still reads at 1x); the boss icons ahead stay clear
			elif reached and i < here_i:
				draw_ring(c, 21, 1, BONE)  # walked
			# R63G begin
			var r63m: int = R63Grades.map_medal(String(a.get("id", ""))) if reached else -1
			if r63m >= 0:
				# Run 63 G (G3, the lead 02:30: the 2 px rims could not be told apart at 1x): a 3 px rim in the medal's own ramp (dark, light, mid),
				# an ink ring outside it, and the medal's 8 px pip (lane A's) on the emblem's lower right
				var rr: Array[Color] = R63Grades.ramp(r63m)
				if r63m == 2:
					rr = [R63Grades.OPAL_RAMP[int(t * 2.5) % 4], R63Grades.OPAL_RAMP[(int(t * 2.5) + 1) % 4], R63Grades.OPAL_RAMP[(int(t * 2.5) + 2) % 4], R63Grades.OPAL_RAMP[(int(t * 2.5) + 3) % 4]]
				draw_ring(c, 24, 1, UiStyle.INK)
				draw_ring(c, 23, 1, rr[1])
				draw_ring(c, 22, 1, rr[3])
				draw_ring(c, 21, 1, rr[2])
				R63Grades.draw_pip(self, (c + Vector2(10.0, 9.0)).round(), r63m, int(t * 60.0))
			# R63G end
			var b: Dictionary = R62Map.boss_of(i)
			if not b.is_empty():
				var bc: Vector2 = c + Vector2(0.0, bdy)
				draw_rect(Rect2(bc.x, bc.y + 16.0, 1.0, c.y - 20.0 - bc.y - 16.0), UiStyle.INK)  # the stem to the emblem
				var ic: Texture2D = R62Map.tex(String(b.get("icon", "")))
				var r: Rect2 = Rect2((bc - Vector2(16, 16)).round(), Vector2(32, 32))
				if ic != null:
					draw_texture(ic, r.position)
				else:
					draw_texture(ring(16, 16, Color("4e1030")), r.position)
					draw_ring(bc, 15, 1, UiStyle.SOFT)
				if R62Map.beaten(i, here_i):
					disk_veil(bc, 16, UiStyle.INK)
					_big_tick(bc)  # beaten: the same tick as "you have it" in NEED (readers read an X as "locked")
				elif i == nxt and t >= reveal:
					draw_ring(bc, 20, 2, LIT if pulse else OPAL[0])
					nxt_plate = [bc, String(b.get("name", ""))]
			# the name on a plate under the emblem
			var nm: String = String(a.get("short", ""))
			var nw: float = float(UiStyle.width(nm))
			var ny: float = c.y + 22.0
			plate(Rect2(floorf(c.x - nw * 0.5) - 4.0, ny, nw + 8.0, 13.0))
			UiStyle.text(self, Vector2(floorf(c.x - nw * 0.5), ny + 3.0), nm, BONE if i <= here_i else UiStyle.SOFT, false)
			if i == map.selected and i != here_i:
				draw_ring(c, 25, 1, BONE)  # the selection (the opal ring marks YOU ARE HERE)
		# YOU ARE HERE: the opal ring and the words, after the reveal
		if here_i >= 0 and t >= reveal:
			var hc: Vector2 = R62Map.at_of(here_i)
			draw_ring(hc, 23, 2, opal)
			if map.selected == here_i:
				draw_ring(hc, 26, 1, BONE)
			var yw: String = "YOU ARE HERE"
			var ww: float = float(UiStyle.width(yw))
			var yy: float = hc.y + 36.0
			plate(Rect2(floorf(hc.x - ww * 0.5) - 4.0, yy, ww + 8.0, 13.0))
			UiStyle.text(self, Vector2(floorf(hc.x - ww * 0.5), yy + 3.0), yw, OPAL[1], false)
		# a boss icon under the mouse: its name on a plate (soft), unless it is the lit next goal (its plate is already there)
		if map.hover >= 0 and map.hover != nxt:
			var hb: Dictionary = R62Map.boss_of(map.hover)
			if not hb.is_empty():
				var hc2: Vector2 = R62Map.at_of(map.hover) + Vector2(0.0, bdy)
				var hn: String = String(hb.get("name", ""))
				var hw2: float = float(UiStyle.width(hn))
				var hx: float = clampf(floorf(hc2.x - hw2 * 0.5) - 4.0, 4.0, W - hw2 - 12.0)
				plate(Rect2(hx, hc2.y - 36.0, hw2 + 8.0, 13.0))
				UiStyle.text(self, Vector2(hx + 4.0, hc2.y - 33.0), hn, UiStyle.SOFT, false)
		# the lit next goal's name, on the one plate over its icon (in the ring's colour: the ring and the panel's NEXT line read as one thing)
		if not nxt_plate.is_empty():
			var pc: Vector2 = nxt_plate[0]
			var pn: String = String(nxt_plate[1])
			var pw: float = float(UiStyle.width(pn))
			var px: float = clampf(floorf(pc.x - pw * 0.5) - 4.0, 4.0, W - pw - 12.0)
			plate(Rect2(px, pc.y - 36.0, pw + 8.0, 13.0))
			UiStyle.text(self, Vector2(px + 4.0, pc.y - 33.0), pn, LIT, false)
		# the one hint line (top left, on a plate: the top right holds Cairnspire's plate)
		var pairs: Array = [["A D", "SELECT"], ["M", "CLOSE"]]
		# R63G begin
		if R63Profile.travel_on():
			pairs = [["A D", "SELECT"], ["ENTER", "GO"], ["B", "BOSS"], ["M", "CLOSE"]]  # Run 63 G (G4): a FINISHED chapter: the map travels
		# R63G end
		var hw: float = 0.0
		for pr: Array in pairs:
			hw += float(UiStyle.width(String(pr[0]))) + 7.0 + float(UiStyle.width(String(pr[1]))) + 9.0
		plate(Rect2(6.0, 6.0, hw + 6.0, 15.0))
		UiStyle.key_line(self, Vector2(10.0, 9.0), pairs)
		_panel()

	func _panel() -> void:
		var i: int = map.selected
		if i < 0 or i >= R62Map.areas().size():
			return
		var a: Dictionary = R62Map.areas()[i] as Dictionary
		plate(PANEL)
		var lt: Texture2D = R62Map.tex(String(R62Map.data().get("lettering", "")).replace("{id}", String(a.get("id", ""))))
		if lt != null:
			draw_texture(lt, Vector2(PANEL.position.x + 10.0, PANEL.position.y + 8.0))  # the area titles' own lettering (lane D), at 1x
		else:
			UiStyle.text(self, Vector2(PANEL.position.x + 10.0, PANEL.position.y + 9.0), String(a.get("name", "")), BONE, true, UiStyle.title(), 16)
		var st: String = R62Map.status_of(i, map.here)
		if st == "NEXT":
			st = "AHEAD"  # the NEXT line under it names it; the panel of a place he is not in never looks like "here"
		UiStyle.text(self, Vector2(PANEL.position.x + 10.0, PANEL.position.y + 28.0), st, OPAL[1] if st == "YOU ARE HERE" else (LIT if st == "NEXT" else UiStyle.SOFT), false)
		# R63G begin
		var r63l: String = R63Grades.map_line(String(a.get("id", "")))  # Run 63 G (G3): the area's medal, grade and points (this game's, or the best)
		if r63l != "":
			var r63x: float = PANEL.position.x + 10.0 + float(UiStyle.width(st)) + 12.0
			var r63m2: int = R63Grades.map_medal(String(a.get("id", "")))
			R63Grades.draw_pip(self, Vector2(r63x, PANEL.position.y + 28.0), maxi(0, r63m2), int(map.shown_s() * 60.0))
			UiStyle.text(self, Vector2(r63x + 11.0, PANEL.position.y + 28.0), r63l, R63Grades.ramp(maxi(0, r63m2))[3] if r63m2 != 2 else UiStyle.CREAM, false)
		if R63Profile.travel_on() and R63Profile.blocked(String(a.get("id", "")), false):  # Run 63 G fix 1: this area's travel is cut (NOT YET)
			var nx: float = PANEL.position.x + 10.0 + float(UiStyle.width(st)) + 12.0 + ((11.0 + float(UiStyle.width(r63l)) + 10.0) if r63l != "" else 0.0)
			UiStyle.text(self, Vector2(nx, PANEL.position.y + 28.0), "GO: NOT YET", UiStyle.DIM, false)
		# R63G end
		UiStyle.text(self, Vector2(PANEL.position.x + 10.0, PANEL.position.y + 42.0), R62Map.next_line(map.here), LIT, false)  # always: whatever is selected
		var x0: float = PANEL.position.x + 232.0
		var rows: Array = R62Map.lines_of(i, map.here)
		var y: float = PANEL.position.y + 7.0 + 7.5 * float(3 - rows.size())  # one or two rows sit in the middle
		for ln: Array in rows:
			UiStyle.text(self, Vector2(x0, y), String(ln[0]), UiStyle.SOFT, false)
			var x: float = x0 + 44.0
			for it: Array in ln[1] as Array:
				var has: int = int(it[2])
				if has >= 0:
					_tick(Vector2(x, y + 1.0), has == 1)
					x += 9.0
				var word: String = String(it[0])
				UiStyle.text(self, Vector2(x, y), word, BONE if has == 1 or has == -1 else UiStyle.DIM, false)
				x += float(UiStyle.width(word)) + 4.0
				var key: String = String(it[1])
				if key != "":
					if key.begins_with("("):
						UiStyle.text(self, Vector2(x, y), key, OPAL[1] if has == 1 else UiStyle.SOFT, false)
						x += float(UiStyle.width(key))
					else:
						var kw: float = float(UiStyle.width(key)) + 4.0
						draw_rect(Rect2(x, y - 1.0, kw, 9.0), BONE if has != 0 else UiStyle.DIM)
						UiStyle.text(self, Vector2(x + 2.0, y), key, UiStyle.INK, false)
						x += kw
				x += 10.0
			y += 15.0

	## A tick (he has it, bone-white) or a hollow box (not yet, dim): 7x7 at p.
	func _tick(p: Vector2, has: bool) -> void:
		if has:
			for k: Vector2 in [Vector2(0, 3), Vector2(1, 4), Vector2(2, 5), Vector2(3, 4), Vector2(4, 3), Vector2(5, 2), Vector2(6, 1)]:
				draw_rect(Rect2(p + k, Vector2(1, 2)), BONE)
		else:
			UiStyle.select_ring(self, Rect2(p + Vector2(1, 1), Vector2(5, 5)), UiStyle.DIM)

	## The beaten mark: a 2 px bone tick with an ink edge, 15x11, centred on c.
	func _big_tick(c: Vector2) -> void:
		var o: Vector2 = (c - Vector2(7.0, 5.0)).round()
		var pts: Array[Vector2] = []
		for k: int in 5:
			pts.append(Vector2(float(k), 5.0 + float(k)))
		for k: int in 10:
			pts.append(Vector2(5.0 + float(k), 9.0 - float(k)))
		for q: Vector2 in pts:
			draw_rect(Rect2(o + q + Vector2(-1, -1), Vector2(4, 4)), UiStyle.INK)
		for q: Vector2 in pts:
			draw_rect(Rect2(o + q, Vector2(2, 2)), BONE)

	## A 2 px solid line with an ink edge below (Bresenham in whole pixels) between two road points (R62Map.road_points trims the plates).
	func _seg(a: Vector2, b: Vector2, col: Color) -> void:
		var p0: Vector2 = a.round()
		var p1: Vector2 = b.round()
		var x0: int = int(p0.x)
		var y0: int = int(p0.y)
		var x1: int = int(p1.x)
		var y1: int = int(p1.y)
		var dx: int = absi(x1 - x0)
		var dy: int = -absi(y1 - y0)
		var sx: int = 1 if x0 < x1 else -1
		var sy: int = 1 if y0 < y1 else -1
		var err: int = dx + dy
		var guard: int = 0
		while guard < 2000:
			guard += 1
			draw_rect(Rect2(x0, y0 + 2, 2, 1), UiStyle.INK)
			draw_rect(Rect2(x0, y0, 2, 2), col)
			if x0 == x1 and y0 == y1:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				x0 += sx
			if e2 <= dx:
				err += dx
				y0 += sy
