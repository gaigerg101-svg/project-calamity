class_name OpeningKeyPrompt
extends Control
## Run 21 lane B (P2): the opening's lessons as drawn key caps, not words. Each lesson shows its action's OWN binding (InputMap, read
## each time it is shown, so a rebound key shows its new glyph; a pad shows the pad's name), on a small drawn plate
## (art/arenas/opening/prompts/, tools/r21/b_prompt_art.py), with one short word under it. The plate stands over his head (under his feet
## when there is no room), like the old text prompt. No gold: gold is the parry tell's only.
## Run 22 lead (RETIRE_LIST R22-L2): always on; F2 FALL > OPENING KEY CAPS and its OFF side (Run 20's text prompts) retired (GG 13 Nov).

const CAP_PNG: String = "res://art/arenas/opening/prompts/cap.png"
const MOUSE_PNG: String = "res://art/arenas/opening/prompts/mouse.png"
const ARROW_PNG: String = "res://art/arenas/opening/prompts/arrow.png"
const IVORY: Color = Color("d9cbb0")
const INK: Color = Color("0b0912")
const FONT_SIZE: int = 16
const GAP: int = 4  ## px between caps
const PREFER_KEY: Dictionary = {&"dash": KEY_SHIFT}  ## the primary key of an action with two (HeroHud.binding's prefer_key for the keys card)
const HEAD_GAP: float = 30.0  ## px over his head
const HERO_H: float = 56.0
const PLATE_H: int = 34  ## the plate's height: the cap (20) and the word under it
## lesson id -> [actions shown as caps, the one word under them]
const LESSONS: Dictionary = {
	"drift": [[&"move_left", &"move_right"], "MOVE"],
	"attack": [[&"attack_a"], "ATTACK"],
	"parry": [[&"parry"], "PARRY"],
	"dash": [[&"dash"], "DASH"],
	"flare": [[&"jump"], "FLARE"],
	"grapple": [[&"grapple"], "GRAPPLE"],
	"drop": [[&"move_down"], "DROP"],
	"duel": [[&"parry"], "PARRY"],
}

var avoid: Node2D = null  ## the hero: the plate never covers his drawing
var lesson_id: String = ""
var glyphs: Array[String] = []  ## the caps' glyphs now (tests)
var mouse_shown: bool = false  ## the attack's mouse binding is drawn (tests)
var word: String = ""
var _cap: Texture2D = null
var _mouse: Texture2D = null
var _arrow: Texture2D = null
var _font: Font = null
var _w: int = 0  ## the plate's whole width
## Run 34 U (R34 SHORT HINTS): where the plate stands. plant_at = a caller's world point (the plate's bottom middle) for a cap that belongs to a thing
## (the Mawroot, the gap's lip); else it is planted on the floor a few px ahead of him when it first shows. _plant = the world point in use.
var plant_at: Vector2 = Vector2.INF
var _plant: Vector2 = Vector2.INF
var sink_px: float = 0.0  ## FootCaps: the sink after the lesson is learnt
var _covered: bool = false  ## his body is over the plate: it is not drawn that frame (a plate never covers his drawing)


func _ready() -> void:
	add_to_group(&"key_cap")  # Run 30 S: story words never sit under a key cap (StoryLines._place steps around every one)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640, 360)
	_cap = load(CAP_PNG) as Texture2D if ResourceLoader.exists(CAP_PNG) else null
	_mouse = load(MOUSE_PNG) as Texture2D if ResourceLoader.exists(MOUSE_PNG) else null
	_arrow = load(ARROW_PNG) as Texture2D if ResourceLoader.exists(ARROW_PNG) else null
	_font = DamageNumber.pixel_font()
	visible = false


## The short glyph of an action's binding on the device in use: the first key ("A", "J", "SPACE"); on a pad the pad's ("A", "RB").
static func glyph(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	if InputPrompts.pad():
		var p: String = InputPrompts.pad_label(action)
		if p != "":
			return p
	if HintTable.on() and (action == &"attack_a" or action == &"attack_b"):  # Run 34 U (the lead): the keys card says LMB / RMB, so the cap does (no mouse picture beside "J")
		var mb: String = HeroHud.binding(action, true)
		if mb != "-" and mb != "":
			return mb
	var want: int = int(PREFER_KEY.get(action, 0))
	if want != 0:  # Run 34 U (the lead): a cap shows the key the HUD's keys card shows (the dash: SHIFT, not L)
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == want:
				return InputNames.short(e)
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			return InputNames.short(e)
	for e: InputEvent in InputMap.action_get_events(action):
		return InputNames.short(e)
	return "?"


## The action has a mouse button (the attack): its mouse is drawn beside the cap.
static func has_mouse(action: StringName) -> bool:
	if not InputMap.has_action(action) or InputPrompts.pad() or HintTable.on():  # R34 SHORT HINTS ON: the cap itself says LMB
		return false
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			return true
	return false


func show_lesson(id: String) -> void:
	lesson_id = id
	glyphs.clear()
	mouse_shown = false
	word = ""
	_plant = Vector2.INF
	_covered = false
	var spec: Array = _spec(id)
	if spec.is_empty():
		visible = false
		return
	for a: Variant in spec[0] as Array:
		glyphs.append(glyph(a as StringName))
		if has_mouse(a as StringName):
			mouse_shown = true
	word = String(spec[1])
	_w = _measure()
	visible = true
	_place()
	queue_redraw()


## [the actions shown as caps, the one word under them] for a lesson: the hint table's while R34 SHORT HINTS is ON, else this file's LESSONS ([] = none).
func _spec(id: String) -> Array:
	if HintTable.on() and HintTable.has_cap(id):
		return [HintTable.cap_keys(id), HintTable.cap_words(id)]
	return LESSONS.get(id, []) as Array


func clear() -> void:
	lesson_id = ""
	_plant = Vector2.INF
	_covered = false
	glyphs.clear()
	visible = false


func _cap_w(g: String) -> int:
	var tw: int = int(_font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) if _font != null else 6 * g.length()
	return maxi(tw + 8, 15)  # 4 px of face each side of the glyph


## The caps' own width (the glyph plates, their gaps, the arrows and the mouse picture).
func _caps_w() -> int:
	var w: int = 0
	for i: int in glyphs.size():
		w += _cap_w(glyphs[i]) + (GAP if i > 0 else 0)
		if lesson_id == "drift":
			w += 7  # its arrow
	if mouse_shown and _mouse != null:
		w += GAP + _mouse.get_width()
	return w


func _word_w() -> int:
	return int(_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) if _font != null else 6 * word.length()


## The plate's whole width: the caps', or the word's when the word under them is wider (R34 SHORT HINTS ON: the plate is the drawn extent, so the gap to his body is real).
func _measure() -> int:
	var w: int = _caps_w()
	if HintTable.on() and word != "":
		w = maxi(w, _word_w())
	return w


## The plate's screen rect (tests).
func plate_rect() -> Rect2:
	return Rect2(position + Vector2(0.0, 0.0), Vector2(float(_w), 34.0))


## Run 34 U: planted on the floor (R34 SHORT HINTS ON, a hero to read and a floor to stand on): the plate's bottom rests on the floor, a signpost
## in the world, not a label over his head. False = no floor found (a fall): the head placement below.
func _place_planted() -> bool:
	var h: Node2D = avoid
	if h == null or not is_instance_valid(h) or not h.is_inside_tree():
		return false
	if not _plant.is_finite():
		_plant = plant_at if plant_at.is_finite() else _plant_ahead(h)
	if not _plant.is_finite():
		return false
	var hs: Vector2 = h.get_global_transform_with_canvas().origin
	var p: Vector2 = hs + (_plant - h.global_position)  # zoom 1: screen delta = world delta
	position = Vector2(roundf(p.x - float(_w) * 0.5), roundf(p.y - float(PLATE_H) + sink_px))
	size = Vector2(float(_w), float(PLATE_H))
	var bh: float = HintTable.body_half()
	var body: Rect2 = Rect2(hs + Vector2(-bh, -54.0), Vector2(bh * 2.0, 54.0))
	var cov: bool = Rect2(position, size).intersects(body)  # hidden only while his body is really over it (the 4 px gap is kept when it is planted)
	if cov != _covered:
		_covered = cov
		queue_redraw()
	return true


## The world point ahead of him (else behind) where the floor is level with his own: the plate's bottom middle. INF = none.
func _plant_ahead(h: Node2D) -> Vector2:
	var mask: int = Actor.L_WORLD | Actor.L_ONEWAY
	var ex: Array[RID] = []
	if h is CollisionObject2D:
		ex.append((h as CollisionObject2D).get_rid())
	var world: World2D = h.get_world_2d()
	var mine: float = HintTable.floor_y(world, h.global_position.x, h.global_position.y - 8.0, mask, ex, INF)
	if not is_finite(mine) or mine - h.global_position.y > 120.0:
		return Vector2.INF  # no floor near him (a fall): the head placement
	var face: float = float(h.get("facing")) if h.get("facing") != null else 1.0
	face = -1.0 if face < 0.0 else 1.0
	var hs: Vector2 = h.get_global_transform_with_canvas().origin
	var off: float = maxf(HintTable.plant_px(), HintTable.body_half() + HintTable.clear_px() + HintTable.slide_px() + float(_w) * 0.5)  # a wide plate stands further out: never within clear_px of his body
	for side: float in [face, -face]:
		var x: float = h.global_position.x + side * off
		var sx: float = hs.x + side * off
		if sx - float(_w) * 0.5 < 8.0 or sx + float(_w) * 0.5 > 632.0:
			continue  # off the screen: the other side
		var fy: float = HintTable.floor_y(world, x, mine - 12.0, mask, ex, INF)
		if is_finite(fy) and absf(fy - mine) <= 16.0:
			return Vector2(x, fy)
	return Vector2.INF


func _place() -> void:
	if HintTable.on() and lesson_id != "" and _place_planted():
		return
	var cx: float = 320.0
	var y: float = 92.0
	if avoid != null and is_instance_valid(avoid):
		var at: Vector2 = avoid.get_global_transform_with_canvas().origin
		cx = at.x
		y = at.y - HERO_H - HEAD_GAP - 34.0
		if y < 20.0:
			y = at.y + 14.0
	position = Vector2(roundf(clampf(cx - float(_w) * 0.5, 8.0, 632.0 - float(_w))), roundf(clampf(y, 4.0, 324.0)))
	size = Vector2(float(_w), 34.0)


func _process(_delta: float) -> void:
	if visible:
		_place()


func _draw_cap(x: int, g: String) -> int:
	var w: int = _cap_w(g)
	if _cap != null:
		draw_texture_rect_region(_cap, Rect2(x, 0, 5, 20), Rect2(0, 0, 5, 20))
		for i: int in range(5, w - 5):
			draw_texture_rect_region(_cap, Rect2(x + i, 0, 1, 20), Rect2(5, 0, 1, 20))
		draw_texture_rect_region(_cap, Rect2(x + w - 5, 0, 5, 20), Rect2(6, 0, 5, 20))
	if _font != null:
		var tw: int = int(_font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		draw_string(_font, Vector2(x + (w - tw) / 2, 13), g, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, IVORY)
	return w


func _draw() -> void:
	if glyphs.is_empty() or _covered:
		return
	var x: int = (_w - _caps_w()) / 2 if HintTable.on() else 0  # the caps centred over a wider word
	for i: int in glyphs.size():
		if i > 0:
			x += GAP
		var right: bool = lesson_id == "drift" and i == 1
		if lesson_id == "drift" and not right and _arrow != null:
			draw_texture(_arrow, Vector2(x, 6))
			x += 7
		x += _draw_cap(x, glyphs[i])
		if right and _arrow != null:
			draw_texture_rect(_arrow, Rect2(x + 2 + _arrow.get_width(), 6, -_arrow.get_width(), _arrow.get_height()), false)  # flip_h only
			x += 7
	if mouse_shown and _mouse != null:
		x += GAP
		draw_texture(_mouse, Vector2(x, 0))
	if _font != null and word != "":
		var ww: int = int(_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		var wx: int = (_w - ww) / 2
		for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_string(_font, Vector2(wx, 33) + o, word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
		draw_string(_font, Vector2(wx, 33), word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, IVORY)
