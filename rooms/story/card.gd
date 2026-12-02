extends Node2D
## Run 27 T, beat 5: "Two weeks later" (lines.json card_later) on black, in the room card's style (m5x7 at its native 16, cream with an ink
## shadow, a short steel rule drawing out from the middle; letters in one by one, the card stands, letters out from the right). The ink from
## the spar opens on it from the edges; it closes from the edges into the cliff. About 3 s. Any key after 1 s moves on.

const HOLD_F: int = 120
const IN_F: int = 2
const OUT_F: int = 1
const FADE_F: int = 18  ## R28: the card finishes, holds, then fades (darkens, solid) before the ink: it never un-types (the critic)

var text: String = ""
var f: int = 0
# R58F begin
var _r58f_held: int = 0  ## Run 58 F: ticks the skip key has been held (SkipHold)
var _r58f_armed: bool = false
# R58F end
var done: bool = false
var _done_f: int = 0
var _face: Control = null


func _ready() -> void:
	text = StoryLines.text("card_later")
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


func total_f() -> int:
	return text.length() * IN_F + HOLD_F + text.length() * OUT_F


func shown() -> int:
	var n: int = text.length()
	if done and Story.route28():
		return n  # (R30: the words stand under the closing ink)
	if done:
		return maxi(0, n - (f - _done_f) / OUT_F)  # the letters go out from the right as the ink closes (no pop, no dead black)
	if f < n * IN_F:
		return f / IN_F
	if f < n * IN_F + HOLD_F:
		return n
	return maxi(0, n - (f - n * IN_F - HOLD_F) / OUT_F)


func _physics_process(_d: float) -> void:
	f += 1
	if f == 20:
		Story.preload_step(Story.after(&"card"))  # Run 28 O: the cliff (Run 27) or the road (R28 ROUTE)
	_face.queue_redraw()
	if done and Story.route28() and not Story.route30() and f - _done_f == FADE_F:  # faded: the ink closes on black, the road opens out of it
		StoryInk.close(get_tree(), 10, func() -> void: Story.next(get_tree(), &"card"), 40)
	var key: bool = f > (150 if Story.route30() else 60) and (Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"attack_a") or Input.is_action_just_pressed(&"pause"))
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): a card moves on with the talk key (interact as bound, or Enter) or Esc; Space and attack do nothing
		key = f > (150 if Story.route30() else 60) and (TalkKey.just_pressed() or Input.is_action_just_pressed(&"pause"))
	# R59F end
	# R58F begin
	if R58Scope.flow() and not done and f > SkipHold.HOLD_F / 3:  # Run 58 F (a card never traps input): a 0.6 s hold skips it from its first moments (no key counted before 2.5 s in Run 57), and the screen says so
		SkipHold.offer()
		_r58f_held = SkipHold.advance(_r58f_held, SkipHold.keys_down() and _r58f_armed)
		_r58f_armed = _r58f_armed or not SkipHold.keys_down()  # a key held from before the card never counts
		key = key or SkipHold.done(_r58f_held)
	# R58F end
	if not done and (f >= text.length() * IN_F + HOLD_F or key):  # the ink closes over the standing card (it never un-types into black)
		done = true
		_done_f = f
		if Story.route30():  # Run 30 (the lead: a blank black still): the words stand until the ink closes over them (no fade to black), the road opens out of it
			StoryInk.focus_close = Vector2(320.0, 176.0)
			StoryInk.close(get_tree(), 24, func() -> void: Story.next(get_tree(), &"card"), 30)
			return
		if Story.route28():
			return
		StoryInk.close(get_tree(), maxi(12, text.length() * OUT_F), func() -> void: Story.next(get_tree(), &"card"), 40)


func _draw_face() -> void:
	var n: int = shown()
	if n <= 0:
		return
	var font: Font = UiStyle.body() if Story.route28() else DamageNumber.pixel_font()  # R28: the plain face (the blackletter "T" read as "C")
	var w: int = UiStyle.width(text, font, UiStyle.TITLE_SIZE)
	var x0: int = 320 - w / 2
	var y: int = 172
	var v: float = 1.0 - clampf(float(f - _done_f) / float(FADE_F), 0.0, 1.0) if done and Story.route28() and not Story.route30() else 1.0
	if v <= 0.0:
		return
	var cream: Color = Color(UiStyle.CREAM.r * v, UiStyle.CREAM.g * v, UiStyle.CREAM.b * v, 1.0)
	UiStyle.text(_face, Vector2(x0, y), text.substr(0, n), cream, true, font, UiStyle.TITLE_SIZE)
	var half: int = mini(w / 2 + 6, f * 3)
	if f >= text.length() * IN_F + HOLD_F:
		half = mini(half, n * (w / 2 + 6) / maxi(1, text.length()))
	_face.draw_rect(Rect2(320 - half, y + 14, half * 2, 1), Color(UiStyle.SOFT.r * v, UiStyle.SOFT.g * v, UiStyle.SOFT.b * v, 1.0))
