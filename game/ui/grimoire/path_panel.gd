class_name PathPanel
extends Control
## Run 59 F (N17; GG 30 Nov 18:20: "somewher on the game or isn the tab menu it shouws what path youir going on or if you are sparing killing
## and what ending you may end up at"): with UI > R59 PATH ON (R59Scope.path()), P in Tab (the skill tree, or the simple Tab) shows this panel:
## every route boss with KILLED / SPARED ("-" not met yet), the lean (SPARING / KILLING / MIXED) and the ending it leads to: the words of the
## empty hooks hook_r59_ending_<lean> (data/story/hooks.json; read with StoryLines.text, never fired), "?" while they are empty. The names are
## the boss bars' own (data/bosses/*.json). Labels only (PATH, YOUR PATH, ENDING, KILLED, SPARED): no story text.
## As a node (the skill tree's overlay): hidden it draws only the "[P] PATH" key at the top left; shown it draws the panel over the tree.

const KEY: Key = KEY_P
const KEY_NAME: String = "P"
const PANEL_W: float = 448.0
const ROW_H: float = 22.0
const PAD: float = 14.0
const TEXT_X: float = 254.0
const BOSSES: Array[Array] = [
	[&"forest", "res://data/bosses/rot_serpent.json", "THE ROT SERPENT"],
	[&"rimefang", "res://data/bosses/rimefang.json", "RIMEFANG"],
	[&"machine", "res://data/bosses/r57_boss.json", "THE IRON PROCESSION"],
	[&"r59_boss", "res://data/bosses/r59_boss.json", "CAIRNSPIRE"],
]

var open: bool = false


static func boss_name(path: String, fallback: String) -> String:
	if not FileAccess.file_exists(path):
		return fallback
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return str((v as Dictionary).get("name", fallback)) if v is Dictionary else fallback


## The rows: [name, "KILLED" / "SPARED" / "-"]. The Warden's Eye stands in for the machine when only it was met; the Cairnspire boss shows
## when its row is on or it was met.
static func rows() -> Array[Array]:
	var res: Dictionary = GameState.boss_results
	var out: Array[Array] = []
	for b: Array in BOSSES:
		var id: StringName = b[0]
		var nm: String = boss_name(String(b[1]), String(b[2]))
		if id == &"machine" and not res.has(&"machine") and res.has(&"eye"):
			id = &"eye"
			nm = boss_name("res://data/bosses/wasteland_eye.json", "THE WARDEN'S EYE")
		if id == &"r59_boss" and not res.has(id) and not R59Scope.final_boss():
			continue
		var st: String = "-"
		if res.has(id):
			st = "KILLED" if StringName(res[id]) == &"killed" else "SPARED"
			# R61F begin
			if StringName(res[id]) == R61Skip.SKIPPED:  # Run 61 F (N9): Esc > SKIP ROOM in its arena: neither
				st = "SKIPPED"
			# R61F end
		out.append([nm, st])
	return out


## The ending's words for the lean ("?" while the partner's line is empty, "-" before any boss).
static func ending() -> String:
	var lean: String = GameState.path_lean()
	if lean == "":
		return "-"
	var t: String = StoryLines.text("hook_r59_ending_" + lean)
	return t if t != "" else "?"


static func panel_rect(n_rows: int) -> Rect2:
	var h: float = 30.0 + float(n_rows) * ROW_H + 10.0 + 2.0 * ROW_H + 26.0
	return Rect2(floorf((640.0 - PANEL_W) * 0.5), floorf((360.0 - h) * 0.5), PANEL_W, h)


## The panel on any canvas item (the simple Tab's page, this node).
static func draw_panel(ci: CanvasItem) -> void:
	var rs: Array[Array] = rows()
	var p: Rect2 = panel_rect(rs.size())
	UiStyle.panel_dark(ci, p)
	UiStyle.text(ci, p.position + Vector2(PAD, 9.0), "PATH", UiStyle.CREAM)
	var y: float = p.position.y + 30.0
	for r: Array in rs:
		UiStyle.text(ci, Vector2(p.position.x + PAD, y + 3.0), String(r[0]), UiStyle.SOFT)
		UiStyle.text(ci, Vector2(p.position.x + TEXT_X, y + 3.0), String(r[1]), UiStyle.DIM if String(r[1]) == "-" else UiStyle.CREAM)
		y += ROW_H
	y += 10.0
	var lean: String = GameState.path_lean()
	UiStyle.text(ci, Vector2(p.position.x + PAD, y + 3.0), "YOUR PATH", UiStyle.SOFT)
	UiStyle.text(ci, Vector2(p.position.x + TEXT_X, y + 3.0), lean.to_upper() if lean != "" else "-", UiStyle.CREAM if lean != "" else UiStyle.DIM)
	y += ROW_H
	UiStyle.text(ci, Vector2(p.position.x + PAD, y + 3.0), "ENDING", UiStyle.SOFT)
	var e: String = ending()
	UiStyle.text(ci, Vector2(p.position.x + TEXT_X, y + 3.0), e, UiStyle.DIM if e == "?" or e == "-" else UiStyle.CREAM)
	UiStyle.key_line(ci, Vector2(p.position.x + PAD, p.end.y - 18.0), [[KEY_NAME, "BACK"]])


func _ready() -> void:
	name = "R59PathPanel"
	size = Vector2(640.0, 360.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A key while the tree is open: P turns the panel on and off; while it is up it takes every key (Esc puts it away). True when used.
func handle(event: InputEvent) -> bool:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return open and (event is InputEventKey or event is InputEventJoypadButton)
	if k.physical_keycode == KEY:
		open = not open
		queue_redraw()
		return true
	if open:
		if k.physical_keycode == KEY_ESCAPE:
			open = false
			queue_redraw()
			return true
		return k.physical_keycode != KEY_TAB  # Tab still closes the whole screen
	return false


func _draw() -> void:
	if not visible:
		return
	if open:
		draw_rect(Rect2(0.0, 0.0, 640.0, 360.0), Color(UiStyle.INK, 1.0))  # the tree goes under ink (alpha 255: no translucency)
		draw_panel(self)
	else:
		UiStyle.key_line(self, Vector2(70.0, 4.0), [[KEY_NAME, "PATH"]])
