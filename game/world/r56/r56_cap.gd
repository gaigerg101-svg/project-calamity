class_name R56Cap
extends OpeningKeyPrompt
## Run 56 lane T (row r56_tutorial): a lesson's key cap, planted at its thing (ANSWERS 4; the baseline readers, 29 Nov 16:45).
## The same drawn caps and words as every other cap (hints.json), with what the two baseline readers asked for:
##   * a BACKING PLATE (solid ink, alpha 255, a 1 px rim) behind the caps and the word, so the word reads on any ground ("tiny yellow on the
##     dark ground"); the word on it measures CONTRAST (IVORY on INK, WCAG ratio) whatever is behind;
##   * a sequence cap ("seq" in hints.json: AIR ATTACK) shows its keys IN ORDER with a chevron between (jump > attack), not side by side;
##   * the cap PRESSES DOWN 1 px while he holds one of its keys (the leftover "the cap presses down when he presses its key");
##   * `dim` greys the word (WAIT, GO: dim while the dummy swings toward him, bright on the safe moment);
##   * it SINKS 1 px a few times when the lesson is learnt (after his second success) and is gone; `show_again()` brings it back.
## Never over his body (OpeningKeyPrompt hides it while his body covers it). Words: the hint table's (<= 3).

const PLATE: Color = Color("0b0912")  ## the backing (INK)
const RIM: Color = Color("5e5470")
const WORD_DIM: Color = Color("6e6680")
const PAD: int = 3
const SINK_F: int = 12

var dim: bool = false
var no_keys: bool = false  ## the word alone, no key glyph (WAIT)
var seq: bool = false
var keys_held: Array[StringName] = []
var sink_f: int = -1  ## -1 = standing; counts up while it sinks
var _keys: Array[StringName] = []


## The contrast of the word on its own plate (WCAG): the plate is opaque, so this holds on every ground.
static func contrast() -> float:
	return _ratio(IVORY, PLATE)


static func _lum(c: Color) -> float:
	var f: Callable = func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _ratio(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func show_lesson(id: String) -> void:
	_keys = HintTable.cap_keys(id) if HintTable.has_cap(id) else ([] as Array[StringName])
	var c: Dictionary = (HintTable.section("caps").get(id, {}) as Dictionary) if HintTable.has_cap(id) else {}
	seq = bool(c.get("seq", false))
	sink_f = -1
	sink_px = 0.0
	super(id)
	if seq:
		_w = _measure()


## A word by state (WAIT, GO's lesson: WAIT while the bag is over the pit, JUMP the moment it is safe: round-2 readers, "wait for what? go where?").
func set_word(w: String, keys_shown: bool = true) -> void:
	if w == word and keys_shown == not no_keys:
		return
	word = w
	no_keys = not keys_shown  # WAIT alone, no key ("SPACE WAIT" read as "press Space to wait": the final readers, 19:55)
	_w = _measure()
	queue_redraw()


func learnt() -> void:
	if sink_f < 0:
		sink_f = 0


func show_again() -> void:
	sink_f = -1
	sink_px = 0.0
	visible = lesson_id != ""
	queue_redraw()


func gone() -> bool:
	return sink_f >= SINK_F


func _caps_w() -> int:
	if no_keys:
		return 0
	var w: int = super()
	if seq and glyphs.size() > 1:
		w += 6 * (glyphs.size() - 1)  # the chevrons between the keys
	return w


func _measure() -> int:
	return super() + PAD * 2


## Never under his body, never hidden by it (round 2: the ATTACK plate hid itself while he stood at the barrier): where his body would cover the
## plate, the plate steps aside to the side it stands on, 4 px clear of him, and stays drawn.
func _place() -> void:
	super()
	if not _covered or avoid == null or not is_instance_valid(avoid):
		return
	var hs: Vector2 = avoid.get_global_transform_with_canvas().origin
	position.y = roundf(maxf(4.0, hs.y - 54.0 - float(PLATE_H) - 6.0))  # up over his head, never across to his other side (the final readers: "the plate jumps from the right of the post to the left")
	_covered = false
	queue_redraw()


func _physics_process(_d: float) -> void:
	if sink_f >= 0 and sink_f < SINK_F:
		sink_f += 1
		sink_px = float(mini(sink_f / 3, 4))
		if sink_f >= SINK_F:
			visible = false
	var held: Array[StringName] = []
	for k: StringName in _keys:
		if InputMap.has_action(k) and Input.is_action_pressed(k):
			held.append(k)
	if held != keys_held:
		keys_held = held
		queue_redraw()


func _draw() -> void:
	if glyphs.is_empty() or _covered:
		return
	draw_rect(Rect2(0, 0, _w, PLATE_H + 2), PLATE)
	draw_rect(Rect2(0, 0, _w, 1), RIM)
	draw_rect(Rect2(0, PLATE_H + 1, _w, 1), RIM)
	draw_rect(Rect2(0, 0, 1, PLATE_H + 2), RIM)
	draw_rect(Rect2(_w - 1, 0, 1, PLATE_H + 2), RIM)
	var x: int = (_w - _caps_w()) / 2
	for i: int in (0 if no_keys else glyphs.size()):
		if i > 0:
			x += GAP
			if seq:  # a chevron: then
				for r: int in 3:
					draw_rect(Rect2(x + r, 7 + r, 1, 1), IVORY)
					draw_rect(Rect2(x + r, 13 - r, 1, 1), IVORY)
				x += 6
		var right: bool = lesson_id == "drift" and i == 1
		if lesson_id == "drift" and not right and _arrow != null:
			draw_texture(_arrow, Vector2(x, 6 + PAD))
			x += 7
		var down: int = 1 if (i < _keys.size() and keys_held.has(_keys[i])) or (lesson_id == "drift" and not keys_held.is_empty()) else 0
		draw_set_transform(Vector2(0, PAD + down))
		x += _draw_cap(x, glyphs[i])
		draw_set_transform(Vector2.ZERO)
		if right and _arrow != null:
			draw_texture_rect(_arrow, Rect2(x + 2 + _arrow.get_width(), 6 + PAD, -_arrow.get_width(), _arrow.get_height()), false)
			x += 7
	if _font != null and word != "":
		var ww: int = int(_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		draw_string(_font, Vector2((_w - ww) / 2, 33 + PAD - 2), word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, WORD_DIM if dim else IVORY)
