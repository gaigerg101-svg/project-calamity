class_name PauseMenu
extends Control
## Run 03 B1: the Esc / pad Start pause menu, for players. Five items and nothing else: Resume, Settings (volumes, fullscreen, screen
## shake, key rebinding; a MORE row holds the rarely used ones), Cheats (Run 07 B0: CheatsPage, switches that read and write F2 rows),
## Restart from shrine, Quit. The F2 menu (PlaytestMenu) is the testing
## menu; Esc no longer opens it.
##
## The PlaytestMenu owns this node (it makes one in _ready) and its lifecycle: pause through PauseController, the hero's input lock,
## the mouse cursor. This node is the view and the model: `handle(event)` is the keyboard / pad entry, `_gui_input` the mouse.
## Drawn in code with the pixel font at its native size, integer positions, the menu palette (no new colours).
##
## Mouse: hover highlights a row, a click selects it and does it (an action runs, a toggle flips), the < > arrows step a number or
## choice, a click or a drag on a slider track sets the number, the wheel scrolls long lists and changes nothing else.

signal close_requested  ## Resume, or Esc at the top: the owner closes the menu and unpauses
signal changed(id: StringName)  ## a setting changed (the owner syncs the per-weapon hold-repeat options)
signal restart_chosen
signal lab_chosen  ## Run 16 D
signal quit_chosen

const SIZE: int = 16
const ROW_H: int = 16
const VIEW_ROWS: int = 12
const MAIN_PANEL: Rect2 = Rect2(180, 46, 280, 268)  ## Run 07 B0: five buttons; Run 16 D: six (BACK TO LAB), 28 px taller
const WIDE_PANEL: Rect2 = Rect2(70, 40, 500, 280)
const BUTTON_H: int = 24
const BUTTON_PITCH: int = 30
const REPEAT_DELAY_F: int = 20
const REPEAT_EVERY_F: int = 4
const NAV_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]

const INK: Color = Color("0b0912")
const BG: Color = Color("1a1526")
const DUSK: Color = Color("2e2742")
const GOLD: Color = Color("ffc934")
const GOLD_LOW: Color = Color("8a4410")
const CREAM: Color = Color("f8f2e0")
const SOFT: Color = Color("b5b4d0")
const DIM: Color = Color("766c98")
const WARN: Color = Color("e0314a")

## The six items, in order. Tests count them. Run 16 D (GG: boss rooms have no door out): BACK TO LAB, in the normal menu, from any room.
const ITEMS: Array[StringName] = [&"resume", &"settings", &"cheats", &"lab", &"restart", &"quit"]
const ITEM_NAMES: Dictionary[StringName, String] = {
	&"resume": "RESUME", &"settings": "SETTINGS", &"cheats": "CHEATS", &"lab": "TO LAB", &"restart": "SHRINE RESTART", &"quit": "QUIT",  # Run 35 U item 5: <= 2 words (was BACK TO LAB, RESTART FROM SHRINE)
	&"jump": "JUMP TO", &"savelog": "SAVE LOG",
}
const ITEM_DESC: Dictionary[StringName, String] = {
	&"resume": "back to the game", &"settings": "volume, fullscreen, shake, keys",
	&"cheats": "free mode, showcase start, god mode, mana, test mode",
	&"lab": "leave this room for the lab, from anywhere", &"restart": "to the last shrine, or the room start", &"quit": "close the game",
	&"jump": "any beat, as if played", &"savelog": "to the Desktop",
}
## Run 34 T: JUMP TO, a seventh item after CHEATS while TEST MODE is on (a player's menu keeps its six); its page lists data/test/jumps.json.
const JUMP_ITEM: StringName = &"jump"
const SAVELOG_ITEM: StringName = &"savelog"  ## Run 35 U item 7: copies this session's playtest log to the Desktop (only while a log is being written: live play)
const RESTART_BEAT: StringName = &"jump_restart"

## The Settings page: the player's settings. MORE holds the rarely used ones.
## Run 07 B0: TEST MODE moved out to the CHEATS page (CheatsPage), together with the two rows that followed it.
## Run 11 D: AUTO-FIRE AT FULL CHARGE on the first page (GG plays on a trackpad: one press charges and fires a charged special).
const SETTINGS_ROWS: Array[StringName] = [&"master", &"music", &"sfx", &"fullscreen", &"shake", &"auto_charge_fire", &"damage_taken", &"game_speed", &"aim_help", &"controls", &"more"]
const MORE_ROWS: Array[StringName] = [&"window_scale", &"vsync", &"flash_reduction", &"hitstop", &"hold_repeat"]
## id -> [label, one-line description].
const INFO: Dictionary[StringName, Array] = {
	&"master": ["MASTER VOLUME", "all sound"],
	&"music": ["MUSIC VOLUME", "the music"],
	&"sfx": ["SFX VOLUME", "hits, steps, spells"],
	&"fullscreen": ["FULLSCREEN", "window or fullscreen"],
	&"shake": ["SCREEN SHAKE", "how hard the camera shakes (0 = none)"],
	&"auto_charge_fire": ["AUTO FIRE", "one press charges a charged special; it fires when full"],
	&"damage_taken": ["DAMAGE TAKEN", ""],  # Run 35 U item 6: assist rows, labels only
	&"game_speed": ["GAME SPEED", ""],
	&"aim_help": ["AIM HELP", ""],
	&"controls": ["CONTROLS >", "rebind keyboard, mouse and pad (conflicts are flagged)"],
	&"more": ["MORE >", "window size, vsync, flash reduction, hit-stop, hold to repeat"],
	&"window_scale": ["WINDOW SCALE", "whole scales of 640x360 only (x3 = 1920x1080)"],
	&"vsync": ["VSYNC", "wait for the screen refresh"],
	&"flash_reduction": ["FLASH REDUCTION", "no big white flashes"],
	&"hitstop": ["HIT-STOP", "freeze-frame strength on hits"],
	&"hold_repeat": ["AUTO REPEAT", "holding attack keeps swinging, shooting, casting"],
	&"reset_controls": ["RESET CONTROLS", "every action back to the default keys"],
	&"back": ["< BACK", "back (Esc / pad B)"],
}
## Number rows: id -> [min, max, step].
const NUMBERS: Dictionary[StringName, Array] = {
	&"master": [0.0, 1.0, 0.1], &"music": [0.0, 1.0, 0.1], &"sfx": [0.0, 1.0, 0.1],
	&"shake": [0.0, 1.0, 0.25], &"hitstop": [0.0, 2.0, 0.25],
	&"damage_taken": [0.0, 1.0, 0.5], &"game_speed": [0.8, 1.0, 0.2],  # Run 35 U item 6: 100 / 50 / 0 % and 80 / 100 %
}

var is_open: bool = false
var page: StringName = &"main"  ## &"main", &"settings", &"controls" or &"cheats"
var row_index: int = 0
var scroll: int = 0
var more_open: bool = false
var waiting_bind: StringName = &""
var warning: String = ""
# R58F begin
const R58F_QUIT_ASK: String = "QUIT AGAIN TO CLOSE"  ## Run 58 F: the line under the buttons after a first QUIT (FEEL > R58 FLOW)
const R58F_DEV_ITEMS: Array[StringName] = [&"cheats", &"lab", &"savelog"]  ## Run 58 F: hidden from a player's menu (FEEL > R58 FLOW, test mode off)
var r58f_quit_armed: bool = false
# R58F end
# R60F begin
const R60F_TITLE: StringName = &"title"
const R60F_ITEMS: Array[StringName] = [&"title", &"restart"]
const R60F_DESC: Dictionary[StringName, String] = {&"title": "back to the title (CONTINUE returns here)", &"restart": "back to this room's start"}
var r60_title_armed: bool = false
var r61_skip_armed: bool = false  ## R61F (N9): SKIP ROOM asks once
var title_handler: Callable = Callable()  ## Run 60 F: tests stand in for the title's cut


## Run 60 F (U3): RESTART ROOM only where it is safe (R60Frame.restart_ok), TITLE before QUIT; both hidden while a cut is pending.
func _r60_items(ids: Array[StringName]) -> Array[StringName]:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var out: Array[StringName] = []
	for id: StringName in ids:
		if id == &"restart" and (tree == null or not R60Frame.restart_ok(tree)):
			continue
		if id == &"quit" and R60Frame.title_ok():
			out.append(R60F_TITLE)
		out.append(id)
	return out


func _r60_label(id: StringName) -> String:
	if id == R60F_TITLE:
		return "TITLE"
	return R60Frame.restart_label(get_tree() if is_inside_tree() else null)


# R60F end
# R59F begin
const R59F_TEST_MODE: StringName = &"r59f_test_mode"  ## Run 59 F (N16): the SETTINGS page's TEST MODE row (R59 TITLE ON)
# R59F end
var hover_row: int = -1
var hover_back: bool = false  ## the pointer is on the < BACK button in the header (Settings and Controls pages)
## Replaceable so a test never reloads the scene or quits the runner. The defaults do the real thing.
var restart_handler: Callable = Callable()
var lab_handler: Callable = Callable()  ## Run 16 D: BACK TO LAB (the default is BackToLab.go)
var quit_handler: Callable = Callable()
## The drawn cursor follows the last mouse position the menu saw (a tape drives it; live play uses the OS cursor).
var cursor: Vector2 = Vector2(-100.0, -100.0)

var _rows: Array[Dictionary] = []
var _row_of_page: Dictionary[StringName, int] = {}
var _held_f: Dictionary[StringName, int] = {}
var _axis_down: Dictionary[StringName, bool] = {}
var _drag_row: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Run 06 C0: set_anchors_preset() alone keeps the rect (0 x 0 for a new Control), so the menu had no size and the mouse never
	# reached it (GG: "clicking a button does nothing; only Enter works"). The offsets must be set too.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = true


# ------------------------------------------------------------------ open / close
## Shows or hides the menu (the owner pauses and locks the hero). Opens on the top page.
func show_menu(open: bool) -> void:
	is_open = open
	waiting_bind = &""
	warning = ""
	# R58F begin
	r58f_quit_armed = false  # R58F: every open asks again
	# R58F end
	# R60F begin
	r61_skip_armed = false  # R61F (N9): every open asks again
	r60_title_armed = false  # Run 60 F: every open asks again (the rows are rebuilt below on each open: RESTART ROOM / TITLE follow where he is)
	# R60F end
	_drag_row = -1
	hover_row = -1
	hover_back = false
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	if open:
		page = &"main"
		scroll = 0
		more_open = false
		for a: StringName in NAV_ACTIONS:
			_axis_down[a] = Input.is_action_pressed(a)
		_rebuild()
		row_index = 0
	queue_redraw()


func back() -> void:
	# R60S begin
	R60Sfx.play(&"ui_back")
	# R60S end
	if waiting_bind != &"":
		waiting_bind = &""
	elif page == &"controls":
		_go(&"settings", &"controls")
	elif page == &"settings":
		_go(&"main", &"settings")
	elif page == &"cheats":
		_go(&"main", &"cheats")
	elif page == &"jump":
		_go(&"main", &"jump")
	else:
		close_requested.emit()
	queue_redraw()


func _go(to: StringName, select_id: StringName = &"") -> void:
	_row_of_page[page] = row_index
	page = to
	scroll = 0
	_rebuild()
	row_index = _index_of(select_id) if select_id != &"" else clampi(int(_row_of_page.get(to, 0)), 0, maxi(0, _rows.size() - 1))
	_follow()
	queue_redraw()


# ------------------------------------------------------------------ rows
func _row(id: StringName, kind: StringName, extra: Dictionary = {}) -> Dictionary:
	var info: Array = INFO.get(id, [String(id).to_upper(), ""])
	var r: Dictionary = {"id": id, "kind": kind, "label": info[0], "desc": info[1]}
	if id == &"back" and r10_on():
		r["label"] = "DONE"  # Run 10 (critic b3): the word BACK once on screen: the corner "<" is the back button
	# R60M begin
	if id == &"sfx" and R60Scope.music():
		r["label"] = "EFFECTS VOLUME"  # Run 60 M (GG's add-on: Master, Music and Effects sliders)
		r["desc"] = "hits, steps, spells, menus"
	# R60M end
	r.merge(extra, true)
	return r


func _rebuild() -> void:
	_rows.clear()
	match page:
		&"main":
			for id: StringName in item_ids():
				# R62F begin
				if id == R62Frame.MAP_ID:  # Run 62 F: Esc > MAP (lane M's map)
					_rows.append({"id": id, "kind": &"action", "label": R62Frame.MAP_LABEL, "desc": "the route and the next goal"})
					continue
				# R62F end
				# R61F begin
				if R61Scope.menu() and R61Menu.LABELS.has(id):  # Run 61 F (N7): SAVE GAME, SKIP ROOM, MAIN MENU
					_rows.append({"id": id, "kind": &"action", "label": R61Menu.LABELS[id], "desc": R61Menu.DESC[id]})
					continue
				# R61F end
				# R60F begin
				if R60Scope.frame() and id in R60F_ITEMS:  # Run 60 F (U3): TITLE and RESTART ROOM's words
					_rows.append({"id": id, "kind": &"action", "label": _r60_label(id), "desc": String(R60F_DESC[id])})
					continue
				# R60F end
				_rows.append({"id": id, "kind": &"action", "label": ITEM_NAMES[id], "desc": ITEM_DESC[id]})
		&"settings":
			for id: StringName in SETTINGS_ROWS:
				_rows.append(_row(id, _kind_of(id)))
				# R64K begin
				if id == &"aim_help" and R64KDash.shown():  # Run 64 K (P6): the player's DOUBLE-TAP DASH (FEEL > R64 POLISH ON; saved, default ON)
					_rows.append(_row(R64KDash.SETTING, &"toggle", {"label": R64KDash.LABEL, "desc": R64KDash.DESC}))
				# R64K end
				if id == &"more" and more_open:
					for m: StringName in MORE_ROWS:
						_rows.append(_row(m, _kind_of(m)))
			# R59F begin
			if R59Scope.title() and not R61Scope.menu():  # R61F (N8): the toggle lives on the main menu with R61 MENU ON. Run 59 F (N16, the critic's blocker): TEST MODE is reachable from the title's SETTINGS and Esc > SETTINGS (F2, F1, CHEATS and JUMP TO come back with it)
				_rows.append({"id": R59F_TEST_MODE, "kind": &"toggle", "label": "TEST MODE", "desc": ""})
			# R59F end
			_rows.append(_row(&"back", &"action"))
		&"cheats":  # Run 07 B0: the rows come from CheatsPage (each one an F2 row)
			_rows.append_array(CheatsPage.rows())
			_rows.append(_row(&"back", &"action"))
		&"jump":  # Run 34 T: every beat of BEGIN in order (JumpTo.rows), then RESTART BEAT
			_rows.append_array(JumpTo.rows())
			_rows.append({"id": RESTART_BEAT, "kind": &"action", "label": "RESTART BEAT", "desc": "the last jump again (F6)"})
			_rows.append(_row(&"back", &"action"))
		&"controls":
			for a: StringName in GameSettings.REBIND_ACTIONS:
				_rows.append({"id": a, "kind": &"bind", "label": PlaytestMenu.ACTION_NAMES.get(a, String(a).to_upper()),
					"desc": HintTable.esc("controls_hint", "enter / click, then a key, mouse button or pad button. r: default")})
			_rows.append(_row(&"reset_controls", &"action"))
			_rows.append(_row(&"back", &"action"))
	for r: Dictionary in _rows:
		r["value"] = value_text(r)
	row_index = clampi(row_index, 0, maxi(0, _rows.size() - 1))


func _kind_of(id: StringName) -> StringName:
	if NUMBERS.has(id):
		return &"number"
	match id:
		&"window_scale":
			return &"choice"
		&"controls", &"more":
			return &"action"
	return &"toggle"


func rows() -> Array[Dictionary]:
	if _rows.is_empty():
		_rebuild()
	return _rows


func current() -> Dictionary:
	var rs: Array[Dictionary] = rows()
	return rs[row_index] if row_index >= 0 and row_index < rs.size() else {}


func _index_of(id: StringName) -> int:
	for i: int in _rows.size():
		if _rows[i]["id"] == id:
			return i
	return 0


## The ids of the top page's items (the Esc menu has six; JUMP TO is a seventh while TEST MODE is on).
func item_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ITEMS:
		if id == &"quit" and PlaytestLog.available():
			out.append(SAVELOG_ITEM)  # Run 35 U item 7: just above QUIT
		out.append(id)
		if id == &"cheats" and JumpTo.available():
			out.append(JUMP_ITEM)
	# R58F begin
	if R58Scope.flow() and not Loadout.test_mode:  # Run 58 F (AUDIT_FLOW defect 10): a player's menu without the developer rows (CHEATS, TO LAB, SAVE LOG); TEST MODE (F2) brings them back
		var keep: Array[StringName] = []
		for id: StringName in out:
			if not R58F_DEV_ITEMS.has(id):
				keep.append(id)
		out = keep
	# R58F end
	# R60F begin
	if R60Scope.frame():  # Run 60 F (U3): a player's menu: RESUME, SETTINGS, RESTART ROOM (where it is safe), TITLE, QUIT
		out = _r60_items(out)
	# R60F end
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N7): RESUME, SETTINGS, SAVE GAME, SKIP ROOM, MAIN MENU, QUIT; the lab's rows only with the main menu's toggle ON
		out = R61Menu.esc_items(out, R61Menu.skip_ok(get_tree() if is_inside_tree() else null))
	# R61F end
	# R62F begin
	if is_inside_tree() and R62Frame.map_ok(get_tree()):  # Run 62 F (D3's Esc entry, STORY > R62 MAP): MAP after RESUME, only where lane M's map can open
		out.insert(mini(1, out.size()), R62Frame.MAP_ID)
	# R62F end
	return out


# ------------------------------------------------------------------ values
func value_of(id: StringName) -> Variant:
	# R59F begin
	if id == R59F_TEST_MODE and page == &"settings":
		return CheatsPage.value(&"test_mode")
	# R59F end
	if page == &"cheats":  # Run 07 B0: an F2 row (CheatsPage)
		return CheatsPage.value(id)
	if GameSettings.DEFAULTS.has(id):
		return GameSettings.value(id)
	return null


func default_of(id: StringName) -> Variant:
	# R59F begin
	if id == R59F_TEST_MODE and page == &"settings":
		return CheatsPage.default_of(&"test_mode")
	# R59F end
	if page == &"cheats":
		return CheatsPage.default_of(id)
	return GameSettings.default_value(id)


func is_default(id: StringName) -> bool:
	# R59F begin
	if id == R59F_TEST_MODE and page == &"settings":
		return CheatsPage.is_default(&"test_mode")
	# R59F end
	if page == &"cheats":
		return CheatsPage.is_default(id)
	var v: Variant = value_of(id)
	var d: Variant = default_of(id)
	if v is float or d is float:
		return is_equal_approx(float(v), float(d))
	return v == d


func number_range(id: StringName) -> Array:
	return NUMBERS.get(id, [])


func set_value(id: StringName, v: Variant) -> void:
	# R59F begin
	if id == R59F_TEST_MODE and page == &"settings":  # the CHEATS page's own TEST MODE row (it persists: Loadout.test_mode)
		CheatsPage.set_value(&"test_mode", v)
		changed.emit(id)
		_rebuild()
		_refresh()
		return
	# R59F end
	if page == &"cheats":  # Run 07 B0: a cheat is an F2 row; TEST MODE brings its two rows (TEST TIER, SPAWN DUMMY) with it
		CheatsPage.set_value(id, v)
		changed.emit(id)
		_refresh()
		return
	if not GameSettings.DEFAULTS.has(id):
		return
	GameSettings.set_value(id, v)
	changed.emit(id)
	_refresh()


func value_text(r: Dictionary) -> String:
	var id: StringName = r["id"]
	if page == &"cheats" and id != &"back":
		return CheatsPage.value_text(id)
	match r["kind"]:
		&"action":
			return ">" if id in [&"controls", &"more"] and not r10_on() else ""  # Run 10 (critic b4): the label has the chevron already
		&"bind":
			if waiting_bind == id:
				return "PRESS..."
			return "%s / %s / %s" % [GameSettings.binding_list(id, &"key"), GameSettings.binding_list(id, &"mouse"), GameSettings.binding_list(id, &"pad")]
		&"toggle":
			return "ON" if bool(value_of(id)) else "OFF"
	var v: Variant = value_of(id)
	match id:
		&"window_scale":
			return "x%d  %dx%d" % [int(v), 640 * int(v), 360 * int(v)]
		&"master", &"music", &"sfx", &"shake", &"hitstop", &"damage_taken", &"game_speed":
			return "%d%%" % roundi(float(v) * 100.0)
	return str(v).to_upper()


func step(dir: int) -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	if page == &"cheats":  # Run 07 B0: a toggle flips, a number or a cycle moves, a button runs (on Enter or a click, never with the arrows)
		if r["id"] != &"back" and (r["kind"] != &"action" or dir > 0):
			CheatsPage.step(r["id"], dir)
			changed.emit(r["id"])
			_refresh()
		return
	match r["kind"]:
		&"toggle":
			set_value(r["id"], not bool(value_of(r["id"])))
		&"choice":
			var opts: Array = []
			for k: int in range(1, GameSettings.max_window_scale() + 1):
				opts.append(k)
			var cur: int = maxi(0, opts.find(value_of(r["id"])))
			set_value(r["id"], opts[posmod(cur + dir, opts.size())])
		&"number":
			var n: Array = NUMBERS[r["id"]]
			var v: float = clampf(float(value_of(r["id"])) + float(n[2]) * float(dir), float(n[0]), float(n[1]))
			set_value(r["id"], snappedf(v, float(n[2])))
			# R60S begin
			R60Sfx.play(&"ui_slider")
			# R60S end


func activate() -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	# R60S begin
	R60Sfx.play(&"ui_confirm")
	# R60S end
	match r["kind"]:
		&"action":
			_run(r["id"])
		&"bind":
			waiting_bind = r["id"]
			warning = ""
			_refresh()
		_:
			step(1)


func _run(id: StringName) -> void:
	if String(id).begins_with("jump:"):  # Run 34 T: a beat: the menu closes (unpause), then the scene changes
		close_requested.emit()
		if is_inside_tree():
			JumpTo.go(get_tree(), String(id).trim_prefix("jump:"))
		return
	match id:
		&"jump":
			_go(&"jump")
		&"jump_restart":
			close_requested.emit()
			if is_inside_tree():
				JumpTo.restart(get_tree())
		&"resume":
			close_requested.emit()
		&"savelog":  # Run 35 U item 7: the file goes to the Desktop; the line under the buttons says so for a moment
			var dest: String = PlaytestLog.save_to_desktop()
			warning = "SAVED TO DESKTOP" if dest != "" else "NOTHING TO SAVE"
			queue_redraw()
		&"settings":
			_go(&"settings")
		&"cheats":
			_go(&"cheats")
		&"lab":  # Run 16 D: the menu closes (unpause), then the lab loads (BackToLab ends any beat and clears the finale's state)
			lab_chosen.emit()
			close_requested.emit()
			if lab_handler.is_valid():
				lab_handler.call()
			elif is_inside_tree():
				BackToLab.go(get_tree())
		&"restart":
			restart_chosen.emit()
			if restart_handler.is_valid():
				restart_handler.call()
			# R60F begin
			elif R60Scope.frame() and is_inside_tree() and R60Frame.restart_in_place(get_tree()):  # Run 60 F (U3): the yard restarts its lesson
				close_requested.emit()
			# R60F end
			else:
				_default_restart()
		# R60F begin
		&"title":  # Run 60 F (U3): asks once; the second press leaves for the title (the mark stands for CONTINUE)
			if not r60_title_armed:
				r60_title_armed = true
				warning = R61Menu.main_ask(get_tree() if is_inside_tree() else null) if R61Scope.menu() else R60Frame.TITLE_ASK  # R61F (N7, NEXT 15): MAIN MENU; in a fight it says where CONTINUE starts
				_refresh()
				return
			r60_title_armed = false
			close_requested.emit()
			if title_handler.is_valid():
				title_handler.call()
			elif is_inside_tree():
				R60Frame.to_title(get_tree())
		# R60F end
		# R62F begin
		&"r62_map":  # R62Frame.MAP_ID. Run 62 F: the map opens over this menu (it pauses the world itself and restores the state on close)
			r60_title_armed = false
			r61_skip_armed = false
			if not (is_inside_tree() and R62Frame.open_map(get_tree())):
				warning = R62Frame.MAP_REFUSED
			_refresh()
		# R62F end
		# R61F begin
		&"r61_save":  # R61Menu.SAVE_ID. Run 61 F (N7): the checkpoint written now; the line under the buttons says so
			r60_title_armed = false
			warning = R61Menu.saved_line(get_tree() if is_inside_tree() else null) if R61Menu.save_game() else R61Menu.NOTHING
			if warning != R61Menu.NOTHING and is_inside_tree():
				R61Plate.saved(get_tree())  # Run 61 F polish: a one-second plate in the top band says where he is now
			_refresh()
		&"r61_skip":  # R61Menu.SKIP_ID. Run 61 F (N9): asks once, then the next room / lesson / place
			r60_title_armed = false
			if not r61_skip_armed:
				r61_skip_armed = true
				warning = R61Menu.SKIP_ASK
				_refresh()
				return
			r61_skip_armed = false
			close_requested.emit()
			if is_inside_tree():
				R61Menu.skip(get_tree())
				if not R61Skip.log.is_empty() and R61Skip.log[-1] != "end" and R61Skip.log[-1] != "refused":
					R61Plate.landed(get_tree())  # Run 61 F polish: where the skip put him, once the room is up
		# R61F end
		&"quit":
			# R60F begin
			r60_title_armed = false
			# R60F end
			# R58F begin
			if R58Scope.flow() and not r58f_quit_armed:  # Run 58 F (AUDIT_FLOW defect 9): QUIT asks once; the second press closes the game
				r58f_quit_armed = true
				warning = R58F_QUIT_ASK
				_refresh()
				return
			# R58F end
			quit_chosen.emit()
			if quit_handler.is_valid():
				quit_handler.call()
			elif is_inside_tree():
				get_tree().quit()
		&"controls":
			_go(&"controls")
		&"more":
			more_open = not more_open
			_rebuild()
			_follow()
			queue_redraw()
		&"test_dummy", &"talk", &"record":  # Run 07 B0: the CHEATS page's SPAWN DUMMY button (Run 34 T: TALK and RECORD cycle the same way)
			step(1)
		&"showcase":  # Run 11 D: the CHEATS page's SHOWCASE START: the menu closes (unpause), then the room starts again
			close_requested.emit()
			if is_inside_tree():
				Progression.start_showcase(get_tree())
		&"showcase_chain", &"showcase_skip":  # Run 15 D: the showcase chain (rooms/showcase/showcase.gd): the menu closes, then the scene changes
			close_requested.emit()
			if is_inside_tree():
				if id == &"showcase_chain":
					Showcase.title(get_tree())  # Run 16 D: the title card and the controls card first
				else:
					Showcase.skip(get_tree())
		&"finale_run":  # Run 19 C: the CHEATS page's FINALE RUN (= the title's BEGIN, without the title)
			close_requested.emit()
			if is_inside_tree():
				Showcase.begin(get_tree())
		&"finale_1", &"finale_2", &"finale_3", &"finale_opening", &"finale_lab", &"finale_gallery_1", &"finale_gallery_2", &"finale_gallery_3":  # Run 13 A: the menu closes (unpause), then the scene changes
			close_requested.emit()
			if is_inside_tree():
				FinaleRoom.cheat(get_tree(), id)
		&"reset_controls":
			GameSettings.reset_to_default_inputs()
			warning = ""
			_refresh()
		&"back":
			back()


## Restart from the last shrine. The hero has no such method yet, so: a public hero method when one exists (guarded), else the
## room starts again (the scene reloads, which puts the hero at the room start). Lane A can add `restart_from_shrine()` to the hero.
func _default_restart() -> void:
	close_requested.emit()  # unpause first
	if not is_inside_tree():
		return
	var hero: Node = get_tree().get_first_node_in_group(&"hero")
	for m: StringName in [&"restart_from_shrine", &"respawn_at_shrine", &"respawn_at_start"]:
		if hero != null and hero.has_method(m):
			hero.call(m)
			return
	get_tree().reload_current_scene()


func reset_row() -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	match r["kind"]:
		&"toggle", &"choice", &"number":
			set_value(r["id"], default_of(r["id"]))
		&"bind":
			var action: StringName = r["id"]
			if InputMap.has_action(action):
				InputMap.action_erase_events(action)
				var evs: Array[InputEvent] = GameSettings.default_events(action)
				for e: InputEvent in evs:
					InputMap.action_add_event(action, e)
				GameSettings.set_config_input_events(action, evs)
				warning = ""
	_refresh()


func _refresh() -> void:
	var keep: int = row_index
	_rebuild()
	row_index = clampi(keep, 0, maxi(0, _rows.size() - 1))
	queue_redraw()


# ------------------------------------------------------------------ keyboard and pad
## Returns true when the menu used the event. The owner calls this for every unhandled input while the menu is open.
func handle(event: InputEvent) -> bool:
	if not is_open:
		return false
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick != null and waiting_bind == &"":
		for a: StringName in NAV_ACTIONS:
			if InputMap.has_action(a) and stick.is_action(a):
				var on: bool = stick.is_action_pressed(a)
				var was: bool = bool(_axis_down.get(a, false))
				_axis_down[a] = on
				if on and not was:
					_nav(a)
		return true
	if not event.is_pressed():
		return false
	if event is InputEventMouseButton:
		# Run 06 C0: the left button is also bound to attack_a, so a click that reached this far used to run the row picked with the
		# keyboard. The mouse belongs to _gui_input (the menu is a full-screen Control); never act on it here.
		return false
	if waiting_bind != &"":
		return _capture_bind(event)
	var k: InputEventKey = event as InputEventKey
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if k != null:
		match k.physical_keycode:
			KEY_ESCAPE:
				back()
				return true
			KEY_R:
				reset_row()
				return true
			KEY_ENTER, KEY_KP_ENTER:
				activate()
				return true
	if pad != null and (pad.button_index == JOY_BUTTON_B or pad.button_index == JOY_BUTTON_START):
		back()
		return true
	if pad != null and pad.button_index == JOY_BUTTON_Y:
		reset_row()
		return true
	if event.is_action_pressed(&"pause"):
		back()
	elif event.is_action_pressed(&"move_up") or (pad != null and event.is_action_pressed(&"ui_up")):  # Run 11 D: the d-pad left the move actions
		_nav(&"move_up")
	elif event.is_action_pressed(&"move_down") or (pad != null and event.is_action_pressed(&"ui_down")):
		_nav(&"move_down")
	elif event.is_action_pressed(&"move_left") or (pad != null and event.is_action_pressed(&"ui_left")):
		_nav(&"move_left")
	elif event.is_action_pressed(&"move_right") or (pad != null and event.is_action_pressed(&"ui_right")):
		_nav(&"move_right")
	elif event.is_action_pressed(&"jump") or event.is_action_pressed(&"attack_a") or event.is_action_pressed(&"ui_accept"):
		activate()
	elif event is InputEventMouseButton:
		return false
	return true  # modal: nothing else reaches the paused game


func _nav(a: StringName) -> void:
	match a:
		&"move_up":
			move_row(-1)
		&"move_down":
			move_row(1)
		&"move_left":
			step(-1)
		&"move_right":
			step(1)


func move_row(dir: int) -> void:
	# R60S begin
	R60Sfx.play(&"ui_move")
	# R60S end
	if _rows.is_empty():
		_rebuild()
	row_index = posmod(row_index + dir, _rows.size())
	warning = ""
	_follow()
	queue_redraw()


func _capture_bind(event: InputEvent) -> bool:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.physical_keycode == KEY_ESCAPE:
		waiting_bind = &""
		queue_redraw()
		return true
	var m: InputEventJoypadMotion = event as InputEventJoypadMotion
	if m != null and absf(m.axis_value) < 0.6:
		return true
	if not (k != null or event is InputEventJoypadButton or m != null or event is InputEventMouseButton):
		return false
	var action: StringName = waiting_bind
	waiting_bind = &""
	var clash: Array[StringName] = GameSettings.rebind(action, event)
	warning = ""
	if not clash.is_empty():
		var names: Array[String] = []
		for c: StringName in clash:
			names.append(PlaytestMenu.ACTION_NAMES.get(c, String(c)))
		warning = "%s IS ALSO %s" % [InputNames.short(event), ", ".join(names)]
	changed.emit(action)
	_refresh()
	return true


func _physics_process(_delta: float) -> void:
	if not is_open or Bridge.playing or waiting_bind != &"":
		return
	for a: StringName in NAV_ACTIONS:
		if Input.is_action_pressed(a):
			var f: int = int(_held_f.get(a, 0)) + 1
			_held_f[a] = f
			if f > REPEAT_DELAY_F and (f - REPEAT_DELAY_F) % REPEAT_EVERY_F == 0:
				_nav(a)
		else:
			_held_f[a] = 0


# ------------------------------------------------------------------ layout
# R61F begin
const R61_PITCH: int = 24  ## Run 61 F: a long player + lab menu (more than 8 rows, TEST MODE ON) packs its buttons so it fits 360 px
const R61_BUTTON_H: int = 20


func _r61_compact() -> bool:
	return page == &"main" and R61Scope.menu() and item_ids().size() > 8
# R61F end


func panel() -> Rect2:
	if page == &"main":
		# R61F begin
		if _r61_compact():
			var h61: float = 40.0 + float(item_ids().size() * R61_PITCH) + 48.0
			return Rect2(MAIN_PANEL.position.x, floorf((360.0 - h61) * 0.5), MAIN_PANEL.size.x, h61)
		# R61F end
		var extra: int = maxi(0, item_ids().size() - ITEMS.size())  # Run 34 T: JUMP TO in test mode; Run 35 U: SAVE LOG in live play: one button pitch taller each, still centred
		if extra > 0:
			return Rect2(MAIN_PANEL.position.x, MAIN_PANEL.position.y - float(BUTTON_PITCH) * 0.5 * float(extra), MAIN_PANEL.size.x, MAIN_PANEL.size.y + float(BUTTON_PITCH) * float(extra))
		# R58F begin
		var fewer: int = maxi(0, ITEMS.size() - item_ids().size())  # Run 58 F: the developer rows hidden: one button pitch shorter each, still centred
		if fewer > 0:
			return Rect2(MAIN_PANEL.position.x, MAIN_PANEL.position.y + float(BUTTON_PITCH) * 0.5 * float(fewer), MAIN_PANEL.size.x, MAIN_PANEL.size.y - float(BUTTON_PITCH) * float(fewer))
		# R58F end
		return MAIN_PANEL
	if not r10_on():
		return WIDE_PANEL
	# Run 10 (critic b2): 440 px wide (the < slider > zones need ~320 px from the row's right edge) and only as tall as its rows
	var h: float = minf(WIDE_PANEL.size.y, 30.0 + float(mini(VIEW_ROWS, rows().size()) * ROW_H) + 52.0)
	return Rect2(100.0, floorf((360.0 - h) * 0.5), 440.0, h)


func view_rows() -> int:
	return rows().size() if page == &"main" else mini(VIEW_ROWS, rows().size())


func max_scroll() -> int:
	return maxi(0, rows().size() - VIEW_ROWS) if page != &"main" else 0


## Keeps the selected row inside the window of VIEW_ROWS.
func _follow() -> void:
	if page == &"main":
		scroll = 0
		return
	if row_index < scroll:
		scroll = row_index
	elif row_index >= scroll + VIEW_ROWS:
		scroll = row_index - VIEW_ROWS + 1
	scroll = clampi(scroll, 0, max_scroll())


func row_rect(i: int) -> Rect2:
	var p: Rect2 = panel()
	if page == &"main":
		# R61F begin
		if _r61_compact():
			return Rect2(p.position.x + 20.0, p.position.y + 40.0 + float(i * R61_PITCH), p.size.x - 40.0, float(R61_BUTTON_H))
		# R61F end
		return Rect2(p.position.x + 20.0, p.position.y + 40.0 + float(i * BUTTON_PITCH), p.size.x - 40.0, float(BUTTON_H))
	var slot: int = i - scroll
	if slot < 0 or slot >= VIEW_ROWS:
		return Rect2()
	return Rect2(p.position.x + 8.0, p.position.y + 30.0 + float(slot * ROW_H), p.size.x - 22.0, float(ROW_H))


func row_at(pos: Vector2) -> int:
	for i: int in rows().size():
		if row_rect(i).has_point(pos):
			return i
	return -1


## Run 06 C0: the < BACK button in the header of the Settings and Controls pages. The BACK row sits at the end of a list that scrolls,
## so a mouse player had to turn the wheel to leave; this one is always on screen. (Esc / pad B go back too.)
func back_rect() -> Rect2:
	if page == &"main":
		return Rect2()
	var p: Rect2 = panel()
	if r10_on():
		return Rect2(p.end.x - 30.0, p.position.y + 8.0, 20.0, 14.0)  # the "<" corner button (always on screen); the last row says DONE
	return Rect2(p.end.x - 66.0, p.position.y + 5.0, 58.0, 18.0)


# ------------------------------------------------------------------ mouse
func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		mouse_move(mm.position, (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null:
		return
	cursor = mb.position
	if waiting_bind != &"" and mb.pressed:  # Run 11 D: a mouse button can be bound (left, right, middle, the side buttons; not the wheel)
		if GameSettings.bindable_mouse(mb.button_index):
			_capture_bind(mb)
		accept_event()
		return
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_release()
		return
	press(mb.position, mb.button_index)
	accept_event()


func mouse_move(pos: Vector2, left_down: bool) -> void:
	cursor = pos
	if _drag_row >= 0 and left_down:
		drag_to(pos)
		return
	var hit: int = row_at(pos)
	if hit != hover_row:
		hover_row = hit
	hover_back = back_rect().has_point(pos)
	queue_redraw()


## A button press at a menu position (tests call it too): left selects and does, right steps back, the wheel scrolls.
func press(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	cursor = pos
	if waiting_bind != &"":
		return
	if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_rows(-1 if button == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if button == MOUSE_BUTTON_LEFT and back_rect().has_point(pos):
		back()
		return
	var hit: int = row_at(pos)
	if hit < 0:
		return
	row_index = hit
	var r: Dictionary = current()
	var zone: StringName = MenuWidgets.zone(row_rect(hit), r["kind"], pos)
	match button:
		MOUSE_BUTTON_LEFT:
			match zone:
				&"left":
					step(-1)
				&"right":
					step(1)
				&"track":
					_drag_row = hit
					drag_to(pos)
				_:
					if r["kind"] != &"number":
						activate()
		MOUSE_BUTTON_RIGHT:
			if r["kind"] in [&"toggle", &"choice", &"number"]:
				step(-1)
	queue_redraw()


func drag_to(pos: Vector2) -> void:
	if _drag_row < 0 or _drag_row >= rows().size():
		return
	var r: Dictionary = rows()[_drag_row]
	var n: Array = number_range(r["id"])
	if n.is_empty():
		return
	var v: float = MenuWidgets.slider_value(float(n[0]), float(n[1]), float(n[2]), MenuWidgets.ratio_at(row_rect(_drag_row), pos.x))
	if not is_equal_approx(v, float(value_of(r["id"]))):
		set_value(r["id"], v)


func mouse_release() -> void:
	_drag_row = -1


func is_dragging() -> bool:
	return _drag_row >= 0


func scroll_rows(dir: int) -> void:
	scroll = clampi(scroll + dir, 0, max_scroll())
	hover_row = -1
	queue_redraw()


## True when the drawn cursor should show: a tape is playing or there is no window (the OS cursor is not in a capture).
func soft_cursor() -> bool:
	return Bridge.playing or DisplayServer.get_name() == "headless"


# ------------------------------------------------------------------ drawing
## Run 10 lane D: the one UI style (UiStyle): the Grimoire's leather-and-gold panel, a blackletter title, the 8 px body font, kit
## buttons, drawn sliders with a gold fill. Geometry (rows, zones, the < > arrows, the track) is unchanged, so mouse and keys act the same.
## F2 MENU > R10 PAUSE STYLE OFF draws the Run 03 look.
const R10_ROW: StringName = &"r10d_pause"


## Read only: the row is registered with the HUD's rows (HeroHud.r10_on).
static func r10_on() -> bool:
	return true


func _draw() -> void:
	if not is_open:
		return
	if not r10_on():
		_draw_old()
		return
	var p: Rect2 = panel()
	UiStyle.dither_rect(self, Rect2(0, 0, 640, 360), INK, 8)  # the game behind, half hidden (ordered dither, no alpha)
	UiStyle.panel(self, p)
	# Run 10 (critic b2): ONE font in the panel: the title is the body font in gold over a rule (the blackletter read "Pautsed")
	var title: String = "PAUSED" if page == &"main" else ("SETTINGS" if page == &"settings" else ("CHEATS" if page == &"cheats" else ("JUMP TO" if page == &"jump" else "CONTROLS")))
	# R62F begin
	var r62_lean: bool = page == &"main" and R62Frame.esc_lean()  # Run 62 F (D5): the Esc page is its buttons (no PAUSED, no row line, no footer)
	if not r62_lean:
		UiStyle.text(self, Vector2(p.position.x + 12.0, p.position.y + 12.0), title, UiStyle.GOLD)
		draw_rect(Rect2(p.position.x + 12.0, p.position.y + 22.0, float(UiStyle.width(title)) + 8.0, 1.0), UiStyle.GOLD_LOW)
	# R62F end
	if page != &"main":  # the header button is just an arrow: the word BACK is said once, by the last row
		UiStyle.button(self, back_rect(), "<", hover_back)
	var rs: Array[Dictionary] = rows()
	for i: int in rs.size():
		var rr: Rect2 = row_rect(i)
		if rr.size.x <= 0.0:
			continue
		if page == &"main":
			# R61F begin
			if R61Scope.menu() and rs[i]["id"] == R61Menu.SKIP_ID:  # Run 61 F (N9): SKIP ROOM in its own colour (opal, never gold or crimson)
				R61Menu.draw_skip(self, rr, i == row_index or i == hover_row)
			else:
				UiStyle.button(self, rr, String(rs[i]["label"]), i == row_index or i == hover_row)
			# R61F end
			if i == row_index:  # selected = a cream bracket everywhere (gold means equipped / owned)
				UiStyle.select_ring(self, rr.grow(2.0), UiStyle.CREAM)
		else:
			_draw_row_r10(i, rs[i], rr)
	if page != &"main" and max_scroll() > 0:
		var track: Rect2 = Rect2(p.end.x - 12.0, p.position.y + 30.0, 3.0, float(VIEW_ROWS * ROW_H))
		draw_rect(track, UiStyle.NIGHT)
		var th: float = floorf(track.size.y * float(VIEW_ROWS) / float(rs.size()))
		var ty: float = floorf((track.size.y - th) * float(scroll) / float(max_scroll()))
		draw_rect(Rect2(track.position.x, track.position.y + ty, track.size.x, th), UiStyle.GOLD_MID)
	var cur: Dictionary = current()
	var dy: float = p.end.y - 44.0
	# R62F begin
	if not (r62_lean and warning == "" and waiting_bind == &""):  # Run 62 F (D5): the lean Esc page draws the rule only over a line
		draw_rect(Rect2(p.position.x + 12.0, dy - 4.0, p.size.x - 24.0, 1), UiStyle.GOLD_LOW)
	# R62F end
	var line: String = ""
	var col: Color = UiStyle.CREAM
	if waiting_bind != &"":
		line = HintTable.esc("bind_wait", "PRESS A KEY, MOUSE BUTTON OR PAD BUTTON  (ESC CANCELS)")  # Run 34 U: the Esc lines cut (F2 R34 SHORT HINTS)
		col = UiStyle.GOLD
	elif warning != "":
		var notice: bool = warning.begins_with("SAVED") or warning.begins_with("NOTHING")  # Run 35 U item 7: SAVE LOG's answer is not a warning
		# R61F begin
		if R61Scope.menu() and R61Menu.ASKS.has(warning):  # SKIP ROOM's and MAIN MENU's asks are plain lines (crimson is danger)
			notice = true
		# R61F end
		line = warning if notice else "WARNING: " + warning
		col = UiStyle.CREAM if notice else UiStyle.WARN
		# R62F begin
		if r62_lean:  # Run 62 F (D5): the asks and answers from the word table ("PRESS AGAIN", "SAVED"), no WARNING word (the colour says it)
			line = R62Frame.w(warning)
		# R62F end
	elif not cur.is_empty():
		line = HintTable.esc(String(cur.get("id", "")), String(cur["desc"]))
	# R62F begin
	if r62_lean and warning == "" and waiting_bind == &"":  # Run 62 F (D5): no row line on the lean Esc page
		line = ""
	# R62F end
	if line != "":
		UiStyle.text(self, Vector2(p.position.x + 12.0, dy + 2.0), line.to_upper(), col)  # one case everywhere
	var hint: String = HintTable.esc("footer_main", "UP/DOWN PICK   ENTER SELECT   ESC RESUME") if page == &"main" else HintTable.esc("footer_page", "UP/DOWN PICK   LEFT/RIGHT CHANGE   ENTER SELECT   R RESET")
	if InputPrompts.pad():  # Run 11 D: the prompts follow the last device used
		hint = HintTable.esc("footer_main_pad", "D-PAD PICK   A SELECT   B RESUME") if page == &"main" else HintTable.esc("footer_page_pad", "D-PAD PICK   LEFT/RIGHT CHANGE   A SELECT   Y RESET")
	# R62F begin
	if r62_lean:  # Run 62 F (D5): no footer on the lean Esc page (the ring shows the row; Esc closes)
		hint = ""
	# R62F end
	UiStyle.text(self, Vector2(p.position.x + 12.0, p.end.y - 22.0), hint, UiStyle.SOFT)  # Run 10 (critic): readable footer
	if soft_cursor() and cursor.x >= 0.0:
		MenuWidgets.draw_cursor(self, cursor)


func _draw_row_r10(i: int, r: Dictionary, rr: Rect2) -> void:
	var sel: bool = i == row_index
	var hot: bool = i == hover_row
	if sel:
		draw_rect(rr, UiStyle.DUSK)
		UiStyle.select_ring(self, rr, UiStyle.CREAM)
	elif hot:
		UiStyle.dither_rect(self, rr, UiStyle.DUSK, 8)
	var kind: StringName = r["kind"]
	var ty: float = rr.position.y + floorf((rr.size.y - float(UiStyle.BODY_CAP)) * 0.5)
	if kind in [&"toggle", &"choice", &"number"] and not is_default(r["id"]):
		draw_rect(Rect2(rr.position.x + 4, ty + 3.0, 2, 2), UiStyle.GOLD)  # changed from its default
	UiStyle.text(self, Vector2(rr.position.x + 10.0, ty), String(r["label"]), UiStyle.CREAM, false)  # one step lighter (critic b3)
	var value: String = String(r.get("value", ""))
	var is_on: bool = kind == &"toggle" and (value == "ON" or (page == &"cheats" and bool(CheatsPage.value(r["id"]))))
	var vc: Color = UiStyle.GOLD if is_on else (UiStyle.WARN if kind == &"bind" and _bind_conflicts(r["id"]) else (UiStyle.SOFT if kind == &"toggle" else UiStyle.CREAM))
	UiStyle.text_right(self, Vector2(rr.end.x - 6.0, ty), value, vc, false)
	if kind == &"number" or kind == &"choice":
		var arrow: Color = UiStyle.CREAM if (sel or hot) else UiStyle.SOFT
		var l: Rect2 = MenuWidgets.left_rect(rr)
		var rt: Rect2 = MenuWidgets.right_rect(rr)
		UiStyle.text(self, Vector2(l.position.x + 4.0, ty), "<", arrow, false)
		UiStyle.text(self, Vector2(rt.position.x + 4.0, ty), ">", arrow, false)
	if kind == &"number":
		var n: Array = number_range(r["id"])
		var ratio: float = MenuWidgets.ratio_of(float(n[0]), float(n[1]), float(value_of(r["id"])))
		var t: Rect2 = MenuWidgets.track_rect(rr)
		t = Rect2(t.position.x, t.position.y + 1.0, t.size.x, 4.0)
		draw_rect(t.grow(1.0), UiStyle.INK)
		UiStyle.dither_rect(self, t, UiStyle.DUSK, 16)
		var fill: float = floorf(t.size.x * ratio)
		if fill > 0.0:
			draw_rect(Rect2(t.position, Vector2(fill, t.size.y)), UiStyle.GOLD_MID)
			draw_rect(Rect2(t.position, Vector2(fill, 1.0)), UiStyle.GOLD_HI)
		var kx: float = t.position.x + fill - 2.0
		draw_rect(Rect2(kx - 1.0, t.position.y - 3.0, 6.0, t.size.y + 6.0), UiStyle.INK)
		draw_rect(Rect2(kx, t.position.y - 2.0, 4.0, t.size.y + 4.0), UiStyle.CREAM if (sel or hot) else UiStyle.SOFT)


# ------------------------------------------------------------------ the Run 03 look (F2 MENU > R10 PAUSE STYLE OFF)
func _draw_old() -> void:
	if not is_open:
		return
	var font: Font = DamageNumber.pixel_font()
	var p: Rect2 = panel()
	draw_rect(p, INK)
	draw_rect(p.grow(-1), BG)
	draw_rect(Rect2(p.position.x + 1, p.position.y + 1, p.size.x - 2, 1), GOLD_LOW)
	var title: String = "PAUSED" if page == &"main" else ("SETTINGS" if page == &"settings" else ("CHEATS" if page == &"cheats" else "CONTROLS"))
	draw_string(font, Vector2(p.position.x + 8.0, p.position.y + 20.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, GOLD)
	if page != &"main":
		var br: Rect2 = back_rect()
		draw_rect(br, GOLD_LOW if hover_back else DUSK)
		draw_string(font, Vector2(br.position.x + 5.0, br.position.y + 14.0), "< BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, GOLD if hover_back else SOFT)
	var rs: Array[Dictionary] = rows()
	for i: int in rs.size():
		var rr: Rect2 = row_rect(i)
		if rr.size.x <= 0.0:
			continue
		if page == &"main":
			_draw_button(font, i, rs[i], rr)
		else:
			_draw_row(font, i, rs[i], rr)
	if page != &"main" and max_scroll() > 0:
		var track: Rect2 = Rect2(p.end.x - 10.0, p.position.y + 30.0, 4.0, float(VIEW_ROWS * ROW_H))
		draw_rect(track, DUSK)
		var th: float = floorf(track.size.y * float(VIEW_ROWS) / float(rs.size()))
		var ty: float = floorf((track.size.y - th) * float(scroll) / float(max_scroll()))
		draw_rect(Rect2(track.position.x, track.position.y + ty, track.size.x, th), GOLD_LOW)
	var cur: Dictionary = current()
	var dy: float = p.end.y - 48.0
	draw_rect(Rect2(p.position.x + 8.0, dy - 4.0, p.size.x - 16.0, 1), GOLD_LOW)
	if waiting_bind != &"":
		draw_string(font, Vector2(p.position.x + 8.0, dy + 12.0), HintTable.esc("bind_wait", "PRESS THE NEW KEY OR PAD BUTTON  (ESC CANCELS)"), HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16.0, SIZE, GOLD)
	elif warning != "":
		draw_string(font, Vector2(p.position.x + 8.0, dy + 12.0), "WARNING: " + warning, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16.0, SIZE, WARN)
	elif not cur.is_empty():
		draw_string(font, Vector2(p.position.x + 8.0, dy + 12.0), HintTable.esc(String(cur.get("id", "")), String(cur["desc"])), HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16.0, SIZE, CREAM)
	var hint: String = HintTable.esc("footer_main", "UP/DOWN PICK  ENTER DO  ESC BACK") if page == &"main" else HintTable.esc("footer_page", "UP/DOWN PICK  LEFT/RIGHT CHANGE  ENTER DO  ESC BACK")
	# R54 begin
	draw_string(font, Vector2(p.position.x + 8.0, p.end.y - 10.0), hint, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16.0, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U1, R54 UI): hint text at 4.5:1
	# R54 end
	if soft_cursor() and cursor.x >= 0.0:
		MenuWidgets.draw_cursor(self, cursor)


func _draw_button(font: Font, i: int, r: Dictionary, rr: Rect2) -> void:
	var sel: bool = i == row_index
	var hot: bool = i == hover_row
	draw_rect(rr, GOLD_LOW if sel else DUSK)
	if sel:
		draw_rect(Rect2(rr.position.x, rr.position.y, 2, rr.size.y), GOLD)
	elif hot:
		draw_rect(Rect2(rr.position.x, rr.position.y, 2, rr.size.y), DIM)
	var label: String = String(r["label"])
	var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	draw_string(font, Vector2(floorf(rr.position.x + (rr.size.x - w) * 0.5), rr.position.y + 17.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, GOLD if sel else (CREAM if hot else SOFT))


func _draw_row(font: Font, i: int, r: Dictionary, rr: Rect2) -> void:
	var sel: bool = i == row_index
	var hot: bool = i == hover_row
	if sel:
		draw_rect(rr, GOLD_LOW)
		draw_rect(Rect2(rr.position.x, rr.position.y, 2, rr.size.y), GOLD)
	elif hot:
		draw_rect(rr, DUSK)
	var kind: StringName = r["kind"]
	if kind in [&"toggle", &"choice", &"number"] and not is_default(r["id"]):
		draw_rect(Rect2(rr.position.x + 4, rr.position.y + 6, 3, 3), GOLD)
	draw_string(font, Vector2(rr.position.x + 10.0, rr.position.y + 12.0), String(r["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, CREAM)
	var value: String = String(r.get("value", ""))
	var vw: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var is_on: bool = kind == &"toggle" and (value == "ON" or (page == &"cheats" and bool(CheatsPage.value(r["id"]))))
	var vc: Color = GOLD if is_on else (WARN if kind == &"bind" and _bind_conflicts(r["id"]) else (SOFT if kind == &"toggle" else CREAM))
	draw_string(font, Vector2(rr.end.x - 4.0 - vw, rr.position.y + 12.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, vc)
	if kind == &"number":
		var n: Array = number_range(r["id"])
		MenuWidgets.draw_controls(self, font, rr, MenuWidgets.ratio_of(float(n[0]), float(n[1]), float(value_of(r["id"]))), SIZE, GOLD, DUSK, CREAM if (sel or hot) else SOFT)
	elif kind == &"choice":
		MenuWidgets.draw_controls(self, font, rr, -1.0, SIZE, GOLD, DUSK, CREAM if (sel or hot) else SOFT)


func _bind_conflicts(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	for e: InputEvent in InputMap.action_get_events(action):
		if not GameSettings.conflicts(action, e).is_empty():
			return true
	return false
