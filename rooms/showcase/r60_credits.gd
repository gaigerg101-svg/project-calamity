class_name R60Credits
extends Node2D
## Run 60 F (U1, UI > R60 FRAME): the credits. A card that scrolls data/credits.json up the screen in whole pixels over its "secs" (32 s:
## 25-40), cream on ink black in the body pixel font (m5x7 at its native 16), section titles in the title font; lane D's one drawing at the
## top when art/ui/r60_credits.png exists. After END OF CHAPTER 1 (Showcase.ending_done) and from the title's CREDITS; then the title.
## Esc skips at once; Enter / Space / pad A held HOLD_SKIP_F ticks skips (a tap does nothing: the card is read, not raced).
## While it is up the node is in group "r60_credits" and R60Credits.showing is true (lane M starts the credits track on it).
##   R60Credits.open(tree, then)   the card scene; `then` runs once when it is done

signal started
signal finished

const SCENE: String = "res://rooms/showcase/r60_credits.tscn"
const DATA: String = "res://data/credits.json"
const PICTURE: String = "res://art/ui/r60_credits.png"
const GROUP: StringName = &"r60_credits"
const HOLD_SKIP_F: int = 30  ## a 0.5 s hold of Enter / Space / pad A skips
const GUARD_F: int = 30  ## the press that opened the card (the end card's key, the title's Enter) never skips it
const LINE_PX: int = 12
const TITLE_GAP_PX: int = 10
const SECTION_GAP_PX: int = 22

static var showing: bool = false
static var then: Callable = Callable()
static var scene_handler: Callable = Callable()  ## tests: called with SCENE instead of changing the scene
static var log: Array[String] = []  ## tests: "open", "done", "skip"

var f: int = 0
var done: bool = false
var hold_f: int = 0
var total_f: int = 1920
var content_h: int = 0
var _my_then: Callable = Callable()
var _face: Control = null
var _rows: Array[Array] = []  ## [y, text, kind] with kind "title" | "line" | "picture"
var _pic: Texture2D = null


static func data() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	return v as Dictionary if v is Dictionary else {}


## Every line the card shows, titles first in each section (tests read it): the empty names hook adds nothing.
# R61F begin
const R61_MADE_BY: String = "MADE BY"  ## Run 61 F (NEXT 14): the title over the names hook's line (UI words)
# R61F end


static func lines() -> Array[String]:
	var out: Array[String] = []
	for s: Variant in (data().get("sections", []) as Array):
		var sec: Dictionary = s as Dictionary
		out.append(String(sec.get("title", "")))
		for l: Variant in (sec.get("lines", []) as Array):
			out.append(String(l))
		var hook: String = String(sec.get("hook", ""))
		# R61F begin
		if R61Scope.menu() and hook != "":
			out.append(R61_MADE_BY)
		# R61F end
		if hook != "":
			var said: String = StoryLines.text(hook)
			if said != "":
				out.append(said)
	return out


static func secs() -> float:
	return clampf(float(data().get("secs", 32.0)), 25.0, 40.0)


static func open(tree: SceneTree, after: Callable) -> void:
	then = after
	log.append("open")
	if scene_handler.is_valid():
		scene_handler.call(SCENE)
		return
	if tree == null:
		return
	tree.paused = false
	ChainVeil.fade_then(tree, func() -> void: tree.change_scene_to_file.call_deferred(SCENE))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	showing = true
	_my_then = then
	then = Callable()
	if ResourceLoader.exists(PICTURE):
		_pic = load(PICTURE) as Texture2D
	_layout()
	total_f = int(secs() * 60.0)
	var l: CanvasLayer = CanvasLayer.new()
	l.layer = 10
	add_child(l)
	var black: ColorRect = ColorRect.new()
	black.color = UiStyle.INK
	black.size = Vector2(640.0, 360.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(black)
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	l.add_child(_face)
	started.emit()


func _exit_tree() -> void:
	showing = false


func _layout() -> void:
	_rows.clear()
	var y: int = 0
	if _pic != null:
		_rows.append([y, "", "picture"])
		y += _pic.get_height() + SECTION_GAP_PX
	for s: Variant in (data().get("sections", []) as Array):
		var sec: Dictionary = s as Dictionary
		# R64R begin
		_rows.append([y, String(sec.get("title", "")), "maker" if String(sec.get("tone", "")) == MAKER_TONE else "title"])  # Run 64 R (P7): a maker's name in his own colour
		# R64R end
		y += LINE_PX + TITLE_GAP_PX
		for l: Variant in (sec.get("lines", []) as Array):
			_rows.append([y, String(l), "line"])
			y += LINE_PX
		var hook: String = String(sec.get("hook", ""))
		# R61F begin
		if R61Scope.menu() and hook != "":  # Run 61 F (NEXT 14): MADE BY, then the names hook's line (empty until GG and his partner write it: a blank row)
			y += SECTION_GAP_PX
			_rows.append([y, R61_MADE_BY, "title"])
			y += LINE_PX + TITLE_GAP_PX
			_rows.append([y, StoryLines.text(hook), "line"])
			y += LINE_PX
			hook = ""
		# R61F end
		if hook != "" and StoryLines.text(hook) != "":
			_rows.append([y, StoryLines.text(hook), "line"])
			y += LINE_PX
		y += SECTION_GAP_PX
	content_h = y


## The scroll in whole pixels: the first row starts just under the screen and the last leaves the top at total_f.
func scroll_px() -> int:
	var travel: int = 360 + content_h
	return int(floor(float(travel) * float(mini(f, total_f)) / float(total_f)))


func _physics_process(_d: float) -> void:
	if done:
		return
	f += 1
	if f > GUARD_F:
		if Input.is_action_pressed(&"ui_accept") or Input.is_action_pressed(&"jump") or (R61Scope.menu() and Input.is_action_pressed(&"interact")):  # R61F (NEXT 14): the talk key's hold skips here too
			hold_f += 1
		else:
			hold_f = 0
		if hold_f >= HOLD_SKIP_F:
			log.append("skip")
			_finish()
			return
	if f >= total_f:
		_finish()
		return
	_face.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if done or f <= GUARD_F:
		return
	if e.is_action_pressed(&"pause") or e.is_action_pressed(&"ui_cancel"):
		R60Sfx.play(&"ui_back")  # R60S
		log.append("skip")
		_finish()


func _finish() -> void:
	if done:
		return
	done = true
	showing = false
	log.append("done")
	finished.emit()
	if _my_then.is_valid():
		_my_then.call()
	elif is_inside_tree():
		Showcase.title(get_tree())


# R63R begin
## A section title in the title header's own lettering (UiStyle.header_font / header_text / header_char, as title.gd draws the game's name),
## centred on x 320 at the old text_mid's y, in the section titles' colour.
func _r63_header_mid(y: float, s: String, col: Color = UiStyle.SOFT) -> void:  # R64R: the colour (a maker's name in MAKER)
	var font: Font = UiStyle.header_font()
	var t: String = UiStyle.header_text(s)
	var total: int = 0
	for c: int in t.length():
		total += UiStyle.width(t[c], font, UiStyle.TITLE_SIZE)
	var x: int = 320 - total / 2
	for c2: int in t.length():
		UiStyle.header_char(_face, Vector2(float(x), y), t[c2], col, true, UiStyle.TITLE_SIZE)
		x += UiStyle.width(t[c2], font, UiStyle.TITLE_SIZE)
# R63R end
# R64R begin
## Run 64 R (P7, GG 2 Dec 07:56: "make our name a differnt color me and alex to contrast"): a section whose "tone" is "maker" (GAIGE GERACI,
## ALEX KATSNELSON in data/credits.json) draws its title in MAKER, the opal cyan of the title's CREDITS entry and SKIP ROOM (R61Menu.SKIP_EDGE;
## never gold: gold means parry); its lines (the role) stay in the cream of every line. Plain, no row.
const MAKER_TONE: String = "maker"
const MAKER: Color = R61Menu.SKIP_EDGE


## The kind of each row the card draws, in order ("picture" | "title" | "maker" | "line"): tests read it without a tree.
func row_kinds() -> Array[String]:
	var out: Array[String] = []
	for r: Array in _rows:
		out.append(String(r[2]))
	return out


## The colour a row of that kind is drawn in (tests read it): a maker's name MAKER, a section title SOFT, a line CREAM.
static func colour_of(kind: String) -> Color:
	match kind:
		"maker": return MAKER
		"title": return UiStyle.SOFT
	return UiStyle.CREAM
# R64R end


func _draw_face() -> void:
	var top: int = 360 - scroll_px()
	for r: Array in _rows:
		var y: int = top + int(r[0])
		if y < -200 or y > 372:
			continue
		match String(r[2]):
			"picture":
				if _pic != null:
					_face.draw_texture(_pic, Vector2(float(320 - _pic.get_width() / 2), float(y)))
			"title":
				# R63R begin
				_r63_header_mid(float(y + 10), String(r[1]))  # Run 63 R (GG: the header font "a little hard to read"): the title header's alagard capitals
				# R63R end
			# R64R begin
			"maker":
				_r63_header_mid(float(y + 10), String(r[1]), MAKER)  # Run 64 R (P7): the maker's name in the opal cyan, the same lettering
			# R64R end
			_:
				UiStyle.text_mid(_face, Vector2(320.0, float(y + 10)), String(r[1]), UiStyle.CREAM)
	if f > GUARD_F:
		UiStyle.text_right(_face, Vector2(632.0, 352.0), ("%s HOLD TO SKIP" % HeroHud.binding(&"interact")) if R61Scope.menu() else "HOLD ENTER TO SKIP", UiStyle.DIM)  # R61F (NEXT 14): the words the game's talk uses (Q HOLD)
