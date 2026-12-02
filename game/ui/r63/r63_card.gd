class_name R63Card
extends CanvasLayer
## Run 63 G (G2, STORY > R63 GRADES; GG 1 Dec ~22:00: "after boss it should have a cool animation or garphic before next area on time, some
## stas, grades and other stuff"). The results card after a route boss (and, with chapter = true, at the chapter's end): the area's name, TIME,
## HITS, KILLS, PARRIES, BEST STREAK, FINDS n / N, POINTS counting in one line at a time, the grade letter, then the medal stamping in.
## The world is paused under it; any key / click / pad button closes it after SKIP_F; it closes itself at CARD_F (5.5 s). The next area's big
## title comes on its first entry (R62Titles). (The lead, 03:05: "a MOMENT": most of the screen's middle, the area's big-title lettering as its
## header, the points counting up, the grade 40 x 56, the medal stamping in with a 2-frame flash and a 4 px nudge.) The frame is lane A's:
## card_frame_big.png when it exists, else A's card_frame.png scheme (ink, the steel edge lit top-left, the dithered header band, the rule with
## a wine lozenge at each end) drawn at this size in A's own colours.

const W: int = 520  ## lane A's card_frame_big.png (520 x 260, its rule at y 40-41)
const H: int = 260
const OX: int = 60  ## the card's top-left on the 640x360 screen
const OY: int = 50
const HEAD_H: int = 40  ## the header band (the big-title lettering) and the rule under it
const REVEAL_F: int = 10  ## the card comes in by a 3-step dither
const LINE_AT: int = 14  ## the first stat line
const LINE_F: int = 5  ## a stat line every 5 ticks
const COUNT_AT: int = 50  ## POINTS counts up from 0 ...
const COUNT_F: int = 40  ## ... over 40 ticks
const GRADE_AT: int = 96  ## the letter slams in (S reads this: the grade's sound)
const STAMP_AT: int = 118  ## the medal stamps in: A's flash frame 2 ticks, a 4 px nudge 4 ticks (S reads this: the stamp's sound)
const FRAME: String = "res://art/ui/r63/grades/card_frame_big.png"
## A's card_frame.png colours (sampled): ink, night, the band's dither pair, steel light, steel dark, the lozenge's wine pair.
const C_INK: Color = Color("0b0912")
const C_NIGHT: Color = Color("1a1526")
const C_BAND: Color = Color("2e2742")
const C_STEEL: Color = Color("b5b4d0")
const C_STEEL_DK: Color = Color("766c98")
const C_WINE: Color = Color("9a1d3c")
const C_WINE_DK: Color = Color("7a2e3a")

static var opened: int = 0  ## tests
static var walk_press_f: int = -1  ## the walk tools (tools/bots/walkthrough.gd): a real key press on the card at this tick (-1 = never: a player's game)
static var last_lines: Array[String] = []  ## the stat lines of the last card (tests, the walk log)

var area: String = ""
var chapter: bool = false  ## the chapter's end: every graded area summed
var t: int = 0
var closed_by: String = ""  ## "key" / "time" (tests)
var _was_paused: bool = false
var _c: Control = null
var _lines: Array[Array] = []  ## [label, value]
var _grade: String = "C"
var _medal: int = 0
var _card_f: int = 330
var _skip_f: int = 20
var _title_tex: Texture2D = null  ## the area's big-title lettering (R62Titles.art), held here: a texture dropped after _draw renders white


func _ready() -> void:
	layer = 60
	name = "R63Card"
	process_mode = Node.PROCESS_MODE_ALWAYS
	R63Grades.card_up = self
	opened += 1
	_card_f = int(R63Grades.num("card_f", 330.0))
	_skip_f = int(R63Grades.num("card_skip_f", 20.0))
	_build()
	_title_tex = R62Titles.art("chapter" if chapter else area)  # lane A's CHAPTER 1 lettering when it lands (art/ui/r62/titles/chapter_big.png)
	_was_paused = get_tree().paused
	get_tree().paused = true
	_c = Control.new()
	_c.size = Vector2(640.0, 360.0)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_c.draw.connect(_draw_card)
	add_child(_c)
	print("R63_CARD %s %s grade=%s medal=%s %s | max=%d foes=%d placed=%d" % ["chapter" if chapter else area, R63Grades.points_text(_score()), _grade, R63Grades.MEDALS[_medal],
		" / ".join(last_lines), int(R63Grades.chapter_result()["max"]) if chapter else R63Grades.max_of(area), 0 if chapter else R63Grades.foes(area),
		0 if chapter else R63Grades.placed(area)[0]])  # the walk's audit reads MAX's live foe count against the placement (the critic's 10)


func _score() -> int:
	if not chapter:
		return int(R63Grades.sheet(area).get("score", 0))
	var n: int = 0
	for k: Variant in R63Grades.sheets.keys():
		if R63Grades.graded(String(k)):
			n += int((R63Grades.sheets[k] as Dictionary).get("score", 0))
	return n


func _sum(key: String) -> int:
	if not chapter:
		return int(R63Grades.sheet(area).get(key, 0))
	var n: int = 0
	for k: Variant in R63Grades.sheets.keys():
		if R63Grades.graded(String(k)):
			n += int((R63Grades.sheets[k] as Dictionary).get(key, 0))
	return n


func _build() -> void:
	var finds_n: int = 0
	var mx: int = 0
	var deaths: int = _sum("deaths")
	if chapter:
		for k: Variant in R63Grades.sheets.keys():
			if R63Grades.graded(String(k)):
				mx += R63Grades.max_of(String(k))
				finds_n += maxi(R63Grades.placed(String(k))[3], int((R63Grades.sheets[k] as Dictionary).get("finds", 0)))
	else:
		mx = R63Grades.max_of(area)
		finds_n = maxi(R63Grades.placed(area)[3], _sum("finds"))  # the live placement (the Deep's caches), never fewer than he found
	var best: int = 0
	if chapter:
		for k: Variant in R63Grades.sheets.keys():
			best = maxi(best, int((R63Grades.sheets[k] as Dictionary).get("best_streak", 0)))
	else:
		best = _sum("best_streak")
	_lines = [["TIME", R63Grades.clock(_sum("time_f"))], ["HITS", str(_sum("hits"))], ["KILLS", str(_sum("kills"))], ["PARRIES", str(_sum("parries"))],
		["BEST STREAK", str(best)], ["FINDS", "%d / %d" % [_sum("finds"), finds_n]], ["POINTS", R63Grades.points_text(_score())]]
	var r: float = float(_score()) / float(maxi(1, mx))
	if chapter:
		var foes: int = 0
		var all_finds: bool = true
		for k: Variant in R63Grades.sheets.keys():
			if R63Grades.graded(String(k)):
				foes += R63Grades.foes(String(k))
				all_finds = all_finds and R63Grades.finds_all(String(k))
		var share: float = 1.0 if foes <= 0 else float(_sum("kills")) / float(foes)
		_medal = R63Grades.medal_of(r, share, all_finds, deaths)
	else:
		_medal = R63Grades.medal(area)
	_grade = R63Grades.grade_of(_medal, r, deaths)
	last_lines.clear()
	for l: Array in _lines:
		last_lines.append("%s %s" % [l[0], l[1]])


func title_text() -> String:
	return "CHAPTER 1" if chapter else R62Titles.name_of(area)


func _physics_process(_d: float) -> void:
	t += 1
	if walk_press_f >= _skip_f and t == walk_press_f:  # a walk presses through the card as a person would (its frame times stay real)
		for down: bool in [true, false]:
			var k: InputEventKey = InputEventKey.new()
			k.keycode = KEY_SPACE
			k.physical_keycode = KEY_SPACE
			k.pressed = down
			Input.parse_input_event(k)
	if t >= _card_f:
		close("time")
		return
	_c.queue_redraw()


func _input(event: InputEvent) -> void:
	if t < _skip_f or closed_by != "":
		return
	var press: bool = (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
		or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed)
	if press:
		get_viewport().set_input_as_handled()
		close("key")


## Freed any way (close, a scene change, a test's free()): nobody keeps a pointer to a freed card (S's lane found one in the gate).
func _exit_tree() -> void:
	if R63Grades.card_up == self:
		R63Grades.card_up = null


func close(why: String) -> void:
	if closed_by != "":
		return
	closed_by = why
	get_tree().paused = _was_paused
	if R63Grades.card_up == self:
		R63Grades.card_up = null
	queue_free()


func _draw_card() -> void:
	UiStyle.dither_rect(_c, Rect2(0, 0, 640, 360), UiStyle.INK, 8)  # the world behind, half dark (ordered dither, opaque pixels)
	var nudge: int = 4 if t >= STAMP_AT and t < STAMP_AT + 4 and (t - STAMP_AT) % 2 == 0 else 0  # the stamp's 4 px nudge
	var o: Vector2 = Vector2(OX, OY + nudge)
	_frame(o)
	# the header: the area's own big-title lettering (lane D's, 44 px canvas), else its name in the body font
	if _title_tex != null:
		_c.draw_texture(_title_tex, (o + Vector2(float(W - _title_tex.get_width()) * 0.5, 1.0)).round())  # the 44 px canvas's letters are rows 3-38: rows 4-39 of the band, their foot on the rule
	else:
		UiStyle.text_mid(_c, o + Vector2(W / 2, 16), title_text(), UiStyle.CREAM)
	# the stats, one line every LINE_F ticks; POINTS counts up
	for i: int in _lines.size():
		if t < LINE_AT + i * LINE_F:
			break
		var y: float = float(HEAD_H) + 16.0 + float(i) * 18.0
		var l: Array = _lines[i]
		var last: bool = i == _lines.size() - 1
		var val: String = String(l[1])
		if last:
			var k: float = clampf(float(t - COUNT_AT) / float(COUNT_F), 0.0, 1.0)
			val = R63Grades.points_text(roundi(float(_score()) * k))
		UiStyle.text(_c, o + Vector2(40, y), String(l[0]), UiStyle.SOFT)
		UiStyle.text_right(_c, o + Vector2(250, y), val, R63Grades.ramp(_medal)[3] if last and t >= COUNT_AT + COUNT_F else UiStyle.CREAM)
	_c.draw_rect(Rect2(o + Vector2(282, HEAD_H + 14), Vector2(1, 150)), C_BAND)  # a quiet divider between the numbers and the verdict
	# the grade: a 5x7 letter in 8 px blocks (40 x 56) in the medal's ramp; it slams in (a 2-step dither of its blocks, then whole)
	if t >= GRADE_AT:
		var gp: Vector2 = o + Vector2(314, HEAD_H + 38)
		var gl: String = _grade.to_lower()
		var gtex: Texture2D = UiStyle.tex("res://art/ui/r63/grades/grade_%s_%s.png" % [gl, R63Grades.MEDALS[_medal].to_lower()])
		if gtex == null:
			gtex = UiStyle.tex("res://art/ui/r63/grades/grade_%s.png" % gl)
		if gtex != null:
			if t >= GRADE_AT + 2:
				_c.draw_texture(gtex, gp)  # lane A's 40 x 56 letter when it lands
		else:
			R63Grades.draw_big_letter(_c, gp, _grade, 8, _medal, t, mini(3, (t - GRADE_AT) / 2 + 1))
		UiStyle.text_mid(_c, gp + Vector2(20, 66), "GRADE", UiStyle.DIM)
	# the medal stamps in: A's flash frame for 2 ticks, then A's native 64 px stamp, its name under it
	if t >= STAMP_AT:
		var sp: Vector2 = o + Vector2(400, HEAD_H + 34)
		var big: Texture2D = R63Grades.medal_tex(_medal, 64)
		var hit: Texture2D = UiStyle.tex("res://art/ui/r63/grades/medal_%s_64_hit.png" % R63Grades.MEDALS[_medal].to_lower()) if big != null else R63Grades.medal_hit_tex(_medal)
		var tex: Texture2D = hit if hit != null and t < STAMP_AT + 2 else (big if big != null else R63Grades.medal_tex(_medal, 32))
		if tex != null and tex.get_width() >= 64:
			_c.draw_texture(tex, sp)  # no scaling: A's 64 px drawing
		elif tex != null:
			_c.draw_texture(tex, sp + Vector2(16, 16))  # the 32 px one at 1x, centred
		else:
			R63Grades.draw_stamp(_c, sp + Vector2(16, 16), _medal, t)
		if t < STAMP_AT + 8:  # the stamp's burst: a square ring flying out 2 px a tick in the medal's light
			var rc: Color = R63Grades.ramp(_medal)[3]
			var g: int = 2 + (t - STAMP_AT) * 2
			_c.draw_rect(Rect2(sp - Vector2(g, g), Vector2(64 + g * 2, 1)), rc)
			_c.draw_rect(Rect2(sp + Vector2(-g, 63 + g), Vector2(64 + g * 2, 1)), rc)
			_c.draw_rect(Rect2(sp - Vector2(g, g), Vector2(1, 64 + g * 2)), rc)
			_c.draw_rect(Rect2(sp + Vector2(63 + g, -g), Vector2(1, 64 + g * 2)), rc)
		UiStyle.text_mid(_c, sp + Vector2(32, 70), R63Grades.MEDALS[_medal], R63Grades.ramp(_medal)[3] if _medal != 2 else UiStyle.CREAM)
	# under the verdict: NEW BEST (or the best to beat); the chapter's card: each area's medal and grade in a row
	if t >= STAMP_AT + 14:
		var by: float = float(HEAD_H) + 140.0
		if chapter:
			var ids: Array[String] = ["forest", "deep", "snow", "wasteland", "cairnspire"]
			var x: float = 304.0
			for id: String in ids:
				if not R63Grades.sheets.has(id):
					continue
				var am: int = R63Grades.medal(id)
				R63Grades.draw_pip14(_c, o + Vector2(x, by), am, t)
				UiStyle.text(_c, o + Vector2(x + 17, by + 3), R63Grades.grade(id), R63Grades.ramp(am)[3] if am != 2 else UiStyle.CREAM)
				x += 40.0
		else:
			var s: Dictionary = R63Grades.sheet(area)
			if bool(s.get("new_best", false)):
				if (t / 15) % 2 == 0 or t >= STAMP_AT + 74:
					UiStyle.text_mid(_c, o + Vector2(400, by + 2), "NEW BEST", R63Grades.ramp(_medal)[3] if _medal != 2 else UiStyle.CREAM)
			elif int(s.get("prev_best", -1)) > 0:
				UiStyle.text_mid(_c, o + Vector2(400, by + 2), "BEST  %s" % R63Grades.points_text(int(s["prev_best"])), UiStyle.DIM)
	if t >= _skip_f:
		UiStyle.text_mid(_c, o + Vector2(W / 2, H - 20), "PRESS ANY KEY", UiStyle.DIM)
	if t < REVEAL_F:  # the card comes in: ink over it at 3 dither steps
		UiStyle.dither_rect(_c, Rect2(o, Vector2(W, H)), C_INK, 12 - (t * 12) / REVEAL_F)


## Lane A's frame: card_frame_big.png when it exists, else A's card_frame.png scheme at W x H in A's own colours: the stepped corners, ink, the
## steel edge lit top-left (dark bottom-right), the header band's checker dither, the rule (steel light over steel dark) with a wine lozenge
## at each end, the night plate.
func _frame(o: Vector2) -> void:
	var fr: Texture2D = UiStyle.tex(FRAME)
	if fr != null:
		_c.draw_texture(fr, o)
		return
	var x0: float = o.x
	var y0: float = o.y
	_c.draw_rect(Rect2(x0 + 2, y0, W - 4, H), C_INK)  # stepped corners: the outer ink skips the corner pixels
	_c.draw_rect(Rect2(x0, y0 + 2, W, H - 4), C_INK)
	_c.draw_rect(Rect2(x0 + 1, y0 + 1, W - 2, H - 2), C_INK)
	_c.draw_rect(Rect2(x0 + 3, y0 + 1, W - 6, 1), C_STEEL)  # the lit edge: top and left
	_c.draw_rect(Rect2(x0 + 1, y0 + 3, 1, H - 6), C_STEEL)
	_c.draw_rect(Rect2(x0 + 3, y0 + H - 2, W - 6, 1), C_STEEL_DK)  # the dark edge: bottom and right
	_c.draw_rect(Rect2(x0 + W - 2, y0 + 3, 1, H - 6), C_STEEL_DK)
	_c.draw_rect(Rect2(x0 + 3, y0 + 3, W - 6, H - 6), C_NIGHT)
	UiStyle.dither_rect(_c, Rect2(x0 + 3, y0 + 3, W - 6, HEAD_H - 4), C_BAND, 8)  # the header band
	var ry: float = y0 + HEAD_H
	_c.draw_rect(Rect2(x0 + 14, ry, W - 28, 1), C_STEEL)
	_c.draw_rect(Rect2(x0 + 14, ry + 1, W - 28, 1), C_STEEL_DK)
	for lx: float in [x0 + 12.0, x0 + W - 15.0]:  # the lozenges
		_c.draw_rect(Rect2(lx + 1, ry - 1, 1, 1), C_WINE)
		_c.draw_rect(Rect2(lx, ry, 3, 1), C_WINE)
		_c.draw_rect(Rect2(lx, ry + 1, 3, 1), C_WINE_DK)
		_c.draw_rect(Rect2(lx + 1, ry + 2, 1, 1), C_WINE_DK)
