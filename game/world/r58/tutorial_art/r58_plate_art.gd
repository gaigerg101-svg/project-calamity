class_name R58PlateArt
extends Node2D
## Run 58 lane Y: a teaching plate as a DRAWN OBJECT in the world (a weathered notice board on two posts standing on the floor): the
## lesson's key caps (the same drawn caps and glyphs as every other cap: OpeningKeyPrompt.glyph, the hint table's keys and word: existing
## key names and words only, no story text) and a small burnt-in pictogram of the move. It stands where T's plate node stands (its x =
## the board's centre, its posts reach down to the first floor under it: nothing floats) and never moves.

const BOARD_PNG: String = "board.png"  ## the empty board on its posts (assets/world/tutorial58/)
const PICTO_PNG: String = "picto_%s.png"
const CAP_H: int = 20
## cap id -> [actions, the existing word] for the class lessons' caps (T's paper: SPECIAL from the keys card, MANA from the cards)
const FALLBACK: Dictionary = {"r58_special": [["attack_b"], "SPECIAL"], "r58_mana": [["attack_a"], "MANA"]}
const BURN: Color = Color("1d1b29")  ## the pictogram's burnt ink (palette gate ramp)

var art: R58TutorialArt = null
var plate: Node2D = null
var cap_id: String = ""
var glyphs: Array[String] = []
var word: String = ""
var board: Texture2D = null
var picto: Texture2D = null
var face: Rect2 = Rect2(6, 5, 64, 32)  ## the board's writable face inside its drawing (place.json "board_face")
var _cap: Texture2D = null
var _font: Font = null
var hung: float = 0.0  ## R59Y: > 0 = the board hangs on two chains this many px under the layer it stood on (its top was out of the view: N6)


func setup(a: R58TutorialArt, p: Node2D) -> void:
	art = a
	plate = p
	z_index = -6  # behind the hero always; the sacks (z -7) hang BEHIND it so its words are never crossed by a cord (the readers 13:30)
	board = a.tex(String(a.cfg.get("board", BOARD_PNG)))
	var fr: Array = a.cfg.get("board_face", [6, 5, 64, 32]) as Array
	face = Rect2(float(fr[0]), float(fr[1]), float(fr[2]), float(fr[3]))
	cap_id = String(p.get_meta(&"cap", ""))
	var pic: String = String(p.get_meta(&"picto", ""))
	if cap_id == "":
		cap_id = String((a.cfg.get("picto_cap", {}) as Dictionary).get(pic, pic))
	if pic != "":
		picto = a.tex(PICTO_PNG % pic)
	_cap = load(OpeningKeyPrompt.CAP_PNG) as Texture2D if ResourceLoader.exists(OpeningKeyPrompt.CAP_PNG) else null
	_font = DamageNumber.pixel_font()
	_read_keys(String(p.get_meta(&"action", "")))
	_place()
	queue_redraw()


func _read_keys(action: String) -> void:
	glyphs.clear()
	word = ""
	if cap_id != "" and HintTable.has_cap(cap_id):
		for k: StringName in HintTable.cap_keys(cap_id):
			glyphs.append(OpeningKeyPrompt.glyph(k))
		word = HintTable.cap_words(cap_id)
	elif FALLBACK.has(cap_id):  # T's new cap entries (r58_special, r58_mana) before they are in the hint table: the same keys and words
		for k2: Variant in (FALLBACK[cap_id] as Array)[0] as Array:
			glyphs.append(OpeningKeyPrompt.glyph(StringName(String(k2))))
		word = String((FALLBACK[cap_id] as Array)[1])
	elif action != "":
		glyphs.append(OpeningKeyPrompt.glyph(StringName(action)))


## The board's foot on the first floor line under the plate node (T's node gives x and roughly y).
func _place() -> void:
	if board == null:
		return
	var base: Vector2 = plate.global_position - art.global_position
	var foot: float = roundf(base.y)  # T: the node is the board's foot-centre on the floor it stands on
	if plate.has_meta(&"floor_y"):
		foot = float(plate.get_meta(&"floor_y"))
	position = Vector2(roundf(base.x - float(board.get_width()) * 0.5), foot - float(board.get_height())).round()
	# R59Y begin: a board whose top would leave the view (the DROP board on the top layer) hangs UNDER that layer on two chains instead
	hung = 0.0
	if art.r59 and position.y < 4.0:
		var under: float = foot + 12.0  # the layer's drawn timber (12 px) under its walk line
		for r: Rect2 in art.oneway_rects + art.ground_rects:
			if absf(r.position.y - foot) <= 2.0 and r.position.x <= base.x and r.end.x >= base.x:
				under = maxf(under, r.position.y + maxf(12.0, minf(r.size.y, 24.0)))
		hung = 6.0
		position.y = under + hung
	# R59Y end


# R61O begin: the current step's plate (meta r61_lit, R58Lessons) pulses: a 1 px opal rim round the board's face, cycling (never gold)
const R61_OPAL: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]


func _process(_d: float) -> void:
	if plate != null and is_instance_valid(plate) and bool(plate.get_meta(&"r61_lit", false)) != _r61_was:
		_r61_was = not _r61_was
		queue_redraw()
	if _r61_was and Engine.get_process_frames() % 8 == 0:
		queue_redraw()


var _r61_was: bool = false


func _r61_rim() -> void:
	if not _r61_was or board == null:
		return
	var k: int = (Engine.get_process_frames() / 8) % R61_OPAL.size()
	var r: Rect2 = Rect2((face.position - Vector2(2.0, 2.0)).round(), (face.size + Vector2(4.0, 4.0)).round())
	var c: Color = R61_OPAL[k]
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), c)  # whole pixels: four 1 px bars, solid
	draw_rect(Rect2(r.position + Vector2(0.0, r.size.y - 1.0), Vector2(r.size.x, 1.0)), c)
	draw_rect(Rect2(r.position, Vector2(1.0, r.size.y)), c)
	draw_rect(Rect2(r.position + Vector2(r.size.x - 1.0, 0.0), Vector2(1.0, r.size.y)), c)
# R61O end


func _cap_w(g: String) -> int:
	var tw: int = int(_font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE).x) if _font != null else 6 * g.length()
	return maxi(tw + 8, 15)


func _draw() -> void:
	if board == null:
		return
	if hung > 0.0:  # R59Y: the board's face only (no legs), two iron chains up to the layer
		var fh: float = face.end.y + 5.0
		draw_texture_rect_region(board, Rect2(0.0, 0.0, float(board.get_width()), fh), Rect2(0.0, 0.0, float(board.get_width()), fh))
		for cx: float in [10.0, float(board.get_width()) - 12.0]:
			draw_rect(Rect2(cx, -hung, 2.0, hung + 2.0), Color("383345"))
			for cy: int in range(0, int(hung), 2):
				draw_rect(Rect2(cx, -hung + float(cy), 1.0, 1.0), Color("75646f"))
	else:
		draw_texture(board, Vector2.ZERO)
	var caps_w: int = 0
	for i: int in glyphs.size():
		caps_w += _cap_w(glyphs[i]) + (OpeningKeyPrompt.GAP if i > 0 else 0)
	var pic_w: int = picto.get_width() + 3 if picto != null else 0
	# row 1: the pictogram, then the caps; row 2: the word (centred on the face)
	var x: int = int(face.position.x) + (int(face.size.x) - caps_w - pic_w) / 2
	var y: int = int(face.position.y) + 1
	if picto != null:
		draw_texture(picto, Vector2(x, y + (CAP_H - picto.get_height()) / 2))
		x += pic_w
	for i: int in glyphs.size():
		if i > 0:
			x += OpeningKeyPrompt.GAP
		x += _draw_cap(x, y, glyphs[i])
	if _font != null and word != "":
		var ww: int = int(_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE).x)
		var wx: int = int(face.position.x) + (int(face.size.x) - ww) / 2
		var wy: int = y + CAP_H + 10
		draw_string(_font, Vector2(wx, wy + 1), word, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE, BURN)
		draw_string(_font, Vector2(wx, wy), word, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE, OpeningKeyPrompt.IVORY)
	# R61O begin
	_r61_rim()
	# R61O end


func _draw_cap(x: int, y: int, g: String) -> int:
	var w: int = _cap_w(g)
	if _cap != null:
		draw_texture_rect_region(_cap, Rect2(x, y, 5, 20), Rect2(0, 0, 5, 20))
		for i: int in range(5, w - 5):
			draw_texture_rect_region(_cap, Rect2(x + i, y, 1, 20), Rect2(5, 0, 1, 20))
		draw_texture_rect_region(_cap, Rect2(x + w - 5, y, 5, 20), Rect2(6, 0, 5, 20))
	if _font != null:
		var tw: int = int(_font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE).x)
		draw_string(_font, Vector2(x + (w - tw) / 2, y + 13), g, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE, OpeningKeyPrompt.IVORY)
	return w
