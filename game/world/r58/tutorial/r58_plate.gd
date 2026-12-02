class_name R58Plate
extends Node2D
## Run 58 T (docs/goal58/TUTORIAL_DESIGN.md rule 1 and 4): a lesson's key plate standing on the floor beside the thing it teaches: a board
## with the key(s) bound NOW (OpeningKeyPrompt.glyph, the same glyphs as every cap) and the cap's one existing word (data/ui/hints.json
## caps: MOVE, JUMP, JUMP ACROSS, HOLD JUMP, DROP, ATTACK, COMBO, AIR ATTACK, DASH, PARRY, SPECIAL, MANA). No other text, ever.
## It is up from the room's first frame (the key before the ask). Lane Y dresses it (group r58t_plate, metas action / picto); the grey board
## below is in r58t_grey. The node's position is the board's foot-centre on the floor. `shown` is what the novice bot reads (as drawn:
## visible, on camera, not under his body: see seen_by()).

const W: int = 72
const H: int = 30
const BOARD: Color = Color("4a4652")
const BOARD_EDGE: Color = Color("2a2630")
const CAP: Color = Color("1c1a22")
const IVORY: Color = Color("f2ead8")
const SEQ_GAP: int = 4

var cap_id: String = ""
var keys: Array[StringName] = []
var word: String = ""
var seq: bool = false  ## the keys in order (AIR ATTACK = SPACE > LMB)
var _font: Font = null
var _grey: Node2D = null


static func make(id: String, action: String, picto: String, at: Vector2) -> R58Plate:
	var p: R58Plate = R58Plate.new()
	p.cap_id = id
	p.position = at
	p.set_meta(&"action", action)
	p.set_meta(&"picto", picto)
	p.set_meta(&"cap", id)
	return p


func _ready() -> void:
	add_to_group(&"r58t_plate")
	_font = DamageNumber.pixel_font()
	if HintTable.has_cap(cap_id):
		keys = HintTable.cap_keys(cap_id)
		word = HintTable.cap_words(cap_id)
		seq = bool(HintTable.cap(cap_id).get("seq", false))
	if keys.is_empty() and has_meta(&"action"):
		keys = [StringName(String(get_meta(&"action")))]
	_grey = _Board.new()
	_grey.name = "Grey"
	_grey.add_to_group(&"r58t_grey")
	(_grey as _Board).plate = self
	add_child(_grey)


## Set the word and keys at run time (lesson 14: SPECIAL -> MANA). Existing cap ids only.
func set_cap(id: String) -> void:
	if not HintTable.has_cap(id):
		return
	cap_id = id
	keys = HintTable.cap_keys(id)
	word = HintTable.cap_words(id)
	seq = bool(HintTable.cap(id).get("seq", false))
	set_meta(&"cap", id)
	if _grey != null:
		_grey.queue_redraw()


func glyphs() -> Array[String]:
	var out: Array[String] = []
	for k: StringName in keys:
		out.append(OpeningKeyPrompt.glyph(k))
	return out


## The plate AS DRAWN, for the novice bot and the readers: visible in the tree, inside the camera's view, its board not under his body.
func seen_by(hero: Node2D, view: Rect2) -> bool:
	if not is_visible_in_tree():
		return false
	var r: Rect2 = Rect2(global_position + Vector2(-W * 0.5, -H - 2.0), Vector2(W, H))
	if not view.encloses(r):
		return false
	if hero != null:
		var body: Rect2 = Rect2(hero.global_position + Vector2(-8.0, -46.0), Vector2(16.0, 46.0))
		if body.intersects(r.grow(-6.0)):
			return false
	return true


class _Board extends Node2D:
	var plate: R58Plate = null

	func _draw() -> void:
		if plate == null:
			return
		var x0: float = -R58Plate.W * 0.5
		var y0: float = -R58Plate.H - 2.0
		draw_rect(Rect2(x0 + 6.0, -4.0, 4.0, 4.0), R58Plate.BOARD_EDGE)  # two stubby legs: it stands on the floor
		draw_rect(Rect2(-x0 - 10.0, -4.0, 4.0, 4.0), R58Plate.BOARD_EDGE)
		draw_rect(Rect2(x0, y0, R58Plate.W, R58Plate.H), R58Plate.BOARD_EDGE)
		draw_rect(Rect2(x0 + 1.0, y0 + 1.0, R58Plate.W - 2.0, R58Plate.H - 2.0), R58Plate.BOARD)
		var f: Font = plate._font
		var fs: int = OpeningKeyPrompt.FONT_SIZE
		var gl: Array[String] = plate.glyphs()
		var widths: Array[int] = []
		var total: int = 0
		for g: String in gl:
			var tw: int = int(f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) if f != null else 6 * g.length()
			var cw: int = maxi(12, tw + 6)
			widths.append(cw)
			total += cw
		total += (gl.size() - 1) * (R58Plate.SEQ_GAP + (6 if plate.seq else 0))
		var cx: int = roundi(-total * 0.5)
		for i: int in gl.size():
			var cw: int = widths[i]
			draw_rect(Rect2(cx, y0 + 3.0, cw, 12.0), R58Plate.CAP)
			if f != null:
				var tw2: int = int(f.get_string_size(gl[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
				draw_string(f, Vector2(cx + (cw - tw2) / 2, y0 + 13.0), gl[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, R58Plate.IVORY)
			cx += cw
			if i < gl.size() - 1:
				if plate.seq and f != null:
					draw_string(f, Vector2(cx + 2, y0 + 13.0), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, R58Plate.IVORY)
					cx += 6
				cx += R58Plate.SEQ_GAP
		if f != null and plate.word != "":
			var ww: int = int(f.get_string_size(plate.word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			draw_string(f, Vector2(roundi(-ww * 0.5), y0 + 26.0), plate.word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, R58Plate.IVORY)
