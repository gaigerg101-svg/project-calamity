class_name HandCatchShot
extends CanvasLayer
## Run 18 lane B (GG, 12 Nov: "when the screen goes black or flashes, it should cut to a real drawn sprite of the hand grabbing him"): the
## hand catch as a hard CUT to a drawn close-up and a cut back, never a flash, a black screen or a comic panel. A beat step
## {"op": "closeup", "id": "hand_catch", "f": 96} shows it over the world and under the letterbox bars; it frees itself after `f` ticks.
## At 1x (no scaling): the storm sky (ordered dither, slanted rain), Desire's huge hand rising from below (7 drawings: open -> fist,
## assets/approved/cutscenes/hand_catch/, PixelLab, Desire's own claw as the reference), and HIM at his own size, falling into the palm
## (fall_reel drawing 2, reaching up), landing on his back (drawing 0), and the fingers closing over him: they draw IN FRONT of him
## (hand_<k>_front.png, tools/r18b/hand_catch_layers.py), the palm behind him. Then it grips: a 1 px tremor, held.

const LAYER: int = 50  ## over the world and the overlay's under layer (39), under its bars and cards (55)
const DIR: String = "res://assets/approved/cutscenes/hand_catch/"
const HERO_STRIP: String = "res://assets/approved/cutscenes/hand_catch/hero_fall_rim.png"  ## his fall_reel drawings with a 1 px steel rim (the storm light on him: a dark coat on a dark sky)
const HAND_AT: Vector2i = Vector2i(210, 120)  ## the hand drawing's top-left on the screen (its wrist runs under the bottom bar)
const PALM: Vector2i = Vector2i(118, 122)  ## hand px where his feet anchor rests (on his back in the palm)
const RISE_F: int = 30  ## the hand rises into the shot from 24 px lower (Run 21 B: over 30 ticks, was 14: it rose, then stood open and still 16 ticks while he fell into it; now it is still rising, slowing, when he lands)
const FALL_FROM_F: int = 6  ## he enters from the top of the frame ...
const LAND_F: int = 30  ## ... and lands in the palm on this tick
const CLOSE_AT: Array[int] = [30, 34, 38, 42, 46, 50, 54]  ## Run 18's ticks for its 7 drawings (open -> fist); Run 19 plays CLOSE_SEQ instead
## Run 19 B (the brief: "more drawings in the hand closing, a beat of stillness, the cut back on a beat"): 13 drawings close the hand, 3 ticks
## each (Run 18's 7 + 6 PixelLab in-betweens between 2 -> 3 -> 4, ids 10-15 = hand_i0..i5, tools/r19b/hand_inbetweens.py); then the fist
## holds STILL (no tremor) for STILL_F ticks; then it squeezes; the shot's end waits for the music's next beat (at most MAX_BEAT_WAIT).
const CLOSE_SEQ: Array[int] = [0, 1, 2, 10, 11, 12, 3, 13, 14, 15, 4, 5, 6]
const CLOSE_FROM: int = 30
const CLOSE_STEP: int = 3
const STILL_F: int = 30
const STILL_FROM: int = CLOSE_FROM + 13 * CLOSE_STEP  ## Run 20 C (R1, "no 2 s still fist"): the still beat breathes (1 px, every 10 ticks) and a far lightning lights it
const SQUEEZE_AT: int = CLOSE_FROM + 13 * CLOSE_STEP + STILL_F  ## then it squeezes (Run 18 lead, B1: "the closed grip holds one drawing 24+ ticks")
const MAX_BEAT_WAIT: int = 30
const BARS: int = 40
const BAR: Color = Color("0b0912")
const RAIN: Color = Color("4a4166")
const RAIN_HI: Color = Color("766c98")

static var shown: int = 0  ## shots shown (tests)

var f: int = 96
var t: int = 0
var hand_k: int = 0  ## the last of Run 18's hand drawings (0-8) reached (tests)
var draw_id: int = 0  ## the drawing on screen: 0-8 hand_k, 10-15 the Run 19 in-betweens
var _ins: Array[Texture2D] = []
var _ins_front: Array[Texture2D] = []
var _beat_checked: bool = false
var _squeeze_at: int = -1  ## the tick the squeeze starts (SQUEEZE_AT, held to the music's next beat)
var hero_on_palm: bool = false  ## tests
var _hands: Array[Texture2D] = []
var _fronts: Array[Texture2D] = []
var _hero: Texture2D = null
var _sky: Texture2D = null
## Run 19 B (the B1 critic: "the backdrop is a plain gradient"): the opening's own painted sky (lane C's, the clouds under the academy), its
## lower part, drifting UP past the frame as he falls (whole pixels): the same sky he was falling through.
const OPEN_SKY: String = "res://art/arenas/opening/sky.png"
var _open_sky: Texture2D = null
const OPEN_SKY_R21: String = "res://art/arenas/opening/r21/catch_sky.png"
## Run 21 B (P4: the brief, "the fist never holds over 12 ticks"): through the still beat (STILL_F + the wait for the beat, 30-60 ticks
## of drawing 6) the closed fist shifts its grip: drawings 6 and 7 trade every STILL_SHIFT_F ticks (8: the closing reaches 6 three ticks before the still beat) (with the 1 px breath).
const STILL_SHIFT_F: int = 8
var _canvas: Control = null
## Run 18 B: the ending's spare mirrors the catch (the old "both hands" comic panel is gone), as GG asked (K17: "you reach out and catch her,
## as she caught you"): HE catches IT. Its huge hand, open and limp, falls away below him; he dives after it, his arm reaching out (his
## reach_out drawings), and on SPARE_CATCH his hand closes on its fingertip: the fall stops with a jolt (its weight pulls them both down
## 3 px) and he holds it, a 1 px tug every 8 ticks. Its hand never closes: it is the one being caught.
var spare: bool = false
var caught: bool = false  ## tests: his hand is on its fingertip
var _stand: Texture2D = null
var _reach: Texture2D = null
const SPARE_CATCH: int = 40  ## the tick his hand reaches its fingertip
const SPARE_TIP_AT: Vector2i = Vector2i(330, 150)  ## where its fingertip is caught, on the screen
const SPARE_TIPS: Array[Vector2i] = [Vector2i(97, 31), Vector2i(109, 35)]  ## the top of its middle finger's bone (under the dark claw) in hand_0 / hand_1: held there, the hand swings from his grip
const SPARE_HIS_HAND: Vector2i = Vector2i(54, 56)  ## his reaching hand in reach_out drawing 4
const SPARE_FROM: Vector2i = Vector2i(-56, -70)  ## he starts this far up-left of where he catches it
const SPARE_DROP: int = 16  ## its hand falls this far before he catches it
const SPARE_JOLT: Array[int] = [3, 3, 2, 2, 1, 1]  ## the weight on his arm in the ticks after the catch


static func show_shot(tree: SceneTree, id: StringName, ticks: int) -> HandCatchShot:
	if (id != &"hand_catch" and id != &"spare") or tree == null:
		return null
	var s: HandCatchShot = HandCatchShot.new()
	s.spare = id == &"spare"
	s.f = maxi(ticks, 1)
	tree.root.add_child(s)
	shown += 1
	return s


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k: int in 9:
		_hands.append(load(DIR + "hand_%d.png" % k) as Texture2D)
		_fronts.append(load(DIR + "hand_%d_front.png" % k) as Texture2D)
	for k2: int in 6:
		var p: String = DIR + "hand_i%d.png" % k2
		_ins.append(load(p) as Texture2D if ResourceLoader.exists(p) else null)
		_ins_front.append(load(DIR + "hand_i%d_front.png" % k2) as Texture2D if ResourceLoader.exists(p) else null)
	_hero = load(HERO_STRIP) as Texture2D
	_sky = load(DIR + "sky.png") as Texture2D
	if ResourceLoader.exists(OPEN_SKY_R21):  # Run 22 lead (R22-L1): F2 FALL > OPENING STORM SKY retired
		_open_sky = load(OPEN_SKY_R21) as Texture2D  # Run 21 B (P4): the opening's new storm sky (F2 FALL > OPENING STORM SKY)
	elif ResourceLoader.exists(OPEN_SKY):
		_open_sky = load(OPEN_SKY) as Texture2D
	_stand = load(DIR + "hero_idle_rim.png") as Texture2D
	_reach = load(DIR + "hero_reach_out_rim.png") as Texture2D
	_canvas = Control.new()
	_canvas.size = Vector2(640.0, 360.0)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_shot)
	add_child(_canvas)


func _physics_process(_delta: float) -> void:
	t += 1
	hand_k = 0
	if spare:
		caught = t >= SPARE_CATCH
		hand_k = 0  # its open hand, limp, never the fist (hand_1 aligned on the fingertip moved its wrist 12 px: a pop; it hangs and tugs instead)
		hero_on_palm = false
		_canvas.queue_redraw()
		if t >= f:
			queue_free()
		return
	var step: int = clampi((t - CLOSE_FROM) / CLOSE_STEP, -1, CLOSE_SEQ.size() - 1)
	draw_id = CLOSE_SEQ[step] if step >= 0 else 0
	if draw_id >= 10 and _ins[draw_id - 10] == null:
		draw_id = CLOSE_SEQ[step - 1] if step > 0 and CLOSE_SEQ[step - 1] < 10 else 2
	for q2: int in range(0, step + 1):
		if CLOSE_SEQ[q2] < 10:
			hand_k = CLOSE_SEQ[q2]
	if t == SQUEEZE_AT and _squeeze_at < 0:
		_squeeze_at = SQUEEZE_AT + CinemaShot.beat_wait()  # Run 19 B (the lead, B3b: "the stillness beat lands"): the squeeze lands ON the next beat
	if _squeeze_at >= 0 and t >= _squeeze_at:  # the grip never freezes: it squeezes (drawings 7, 8: the knuckles press in) and pulses 8 / 7 / 8 / 6
		var q: int = (t - _squeeze_at) / 5
		hand_k = 7 if q == 0 else [8, 8, 7, 8, 6, 7][(q - 1) % 6]
		draw_id = hand_k
	if t >= STILL_FROM and (_squeeze_at < 0 or t < _squeeze_at) and draw_id == 6 and ((t - STILL_FROM) / STILL_SHIFT_F) % 2 == 1:
		draw_id = 7
		hand_k = 7
	hero_on_palm = t >= LAND_F
	_canvas.queue_redraw()
	if t >= f and not _beat_checked:
		_beat_checked = true
		f += CinemaShot.beat_wait()  # the cut back lands on the music's next beat
	if t >= f:
		queue_free()


func _draw_shot() -> void:
	# the storm sky (sky.png: four bands of night stepped by a 4x4 ordered dither, no gradient) and slanted rain
	if _open_sky != null and _open_sky.get_height() >= 360:
		var top: float = float(_open_sky.get_height() - 360) - 60.0 + roundf(minf(float(t), 120.0) * 0.5)
		_canvas.draw_texture_rect_region(_open_sky, Rect2(0.0, 0.0, 640.0, 360.0), Rect2(0.0, clampf(top, 0.0, float(_open_sky.get_height() - 360)), 640.0, 360.0), _sky_light())
	else:
		_canvas.draw_texture(_sky, Vector2.ZERO)
	for r: int in 70:
		var rx: int = (r * 97 + t * 5) % 700 - 30
		var ry: int = (r * 53 + t * 9) % 400 - 20
		_canvas.draw_line(Vector2(rx, ry), Vector2(rx - 3, ry + 9), RAIN_HI if r % 5 == 0 else RAIN)
	# the hand rises into the shot (whole pixels, eased out), then holds; the fist trembles 1 px
	var rise: int = int(round(24.0 * pow(1.0 - clampf(float(t) / float(RISE_F), 0.0, 1.0), 2.0)))
	var tremor: Vector2i = Vector2i(1 if (t / 3) % 2 == 0 else 0, 0) if _squeeze_at >= 0 and t >= _squeeze_at and not spare else Vector2i.ZERO  # the still beat before it: none
	if spare:
		_draw_spare()
		return
	# Run 20 C (R1): the still beat is alive: the fist breathes 1 px (every 10 ticks) until the squeeze
	var breath: int = 1 if (not spare and t >= STILL_FROM and (_squeeze_at < 0 or t < _squeeze_at) and ((t - STILL_FROM) / 10) % 2 == 1) else 0
	var at: Vector2i = HAND_AT + Vector2i(0, rise + breath) + tremor
	_canvas.draw_texture(_hand_tex(false), Vector2(at))
	# him: falling into the palm (reaching up), then lying on it
	if t >= FALL_FROM_F:
		var drawing: int = 0 if hero_on_palm else 2
		var feet: Vector2 = Vector2(at + PALM)
		if not hero_on_palm:
			var u: float = clampf(float(t - FALL_FROM_F) / float(LAND_F - FALL_FROM_F), 0.0, 1.0)
			feet = Vector2(at + PALM).lerp(Vector2(at + PALM) + Vector2(10.0, -170.0), (1.0 - u) * (1.0 - u))
		var src: Rect2 = Rect2(float(drawing * 64), 0.0, 64.0, 64.0)
		_canvas.draw_texture_rect_region(_hero, Rect2(feet.round() - Vector2(32.0, 59.0), Vector2(64.0, 64.0)), src)
	_canvas.draw_texture(_hand_tex(true), Vector2(at))
	# the cut keeps the scene's letterbox (the bars are drawn with the shot: it sits over the overlay's own)
	_canvas.draw_rect(Rect2(0.0, 0.0, 640.0, float(BARS)), BAR)
	_canvas.draw_rect(Rect2(0.0, 360.0 - float(BARS), 640.0, float(BARS)), BAR)


## Run 20 C (R1): a far lightning in the still beat (two short flickers): the sky steps brighter, never a white frame.
func _sky_light() -> Color:
	var k: int = t - (STILL_FROM + 8)
	if not spare and ((k >= 0 and k < 3) or (k >= 6 and k < 8)):
		return Color(1.35, 1.35, 1.5, 1.0)
	return Color.WHITE


func _hand_tex(front_layer: bool) -> Texture2D:
	if draw_id >= 10 and _ins[draw_id - 10] != null:
		return _ins_front[draw_id - 10] if front_layer else _ins[draw_id - 10]
	return _fronts[draw_id] if front_layer else _hands[draw_id]


## The spare (HE catches IT): its open hand falls away below him, he dives after it reaching out, and holds it by its fingertip.
func _draw_spare() -> void:
	var u: float = clampf(float(t) / float(SPARE_CATCH), 0.0, 1.0)
	var e: float = 1.0 - (1.0 - u) * (1.0 - u)  # he dives in fast and slows into the catch
	var pull: int = 0  # after the catch: its weight on his arm, then a 1 px tug every 8 ticks
	if caught:
		var k: int = t - SPARE_CATCH
		pull = SPARE_JOLT[k] if k < SPARE_JOLT.size() else (1 if (k / 8) % 2 == 0 else 0)
	# its hand: the fingertip falls SPARE_DROP px (accelerating) into the catch point, then hangs from his grip
	var drop: int = int(round(float(SPARE_DROP) * u * u)) - SPARE_DROP
	var tip: Vector2i = SPARE_TIP_AT + Vector2i(0, (0 if caught else drop) + pull)
	_canvas.draw_texture(_hands[hand_k], Vector2(tip - SPARE_TIPS[mini(hand_k, 1)]))
	# him: the reach drawings 0 -> 4 as he closes in; held, 4 and 3 in turn (nothing held over 8 ticks)
	var di: int = mini(4, int(u * 4.999)) if not caught else (4 if ((t - SPARE_CATCH) / 8) % 2 == 0 else 3)
	var final: Vector2i = SPARE_TIP_AT + Vector2i(0, pull) - SPARE_HIS_HAND  # his hand ON the bone, drawn over it
	var from: Vector2i = final + SPARE_FROM
	var pos: Vector2 = Vector2(from).lerp(Vector2(final), e).round() if not caught else Vector2(final)
	_canvas.draw_texture_rect_region(_reach, Rect2(pos, Vector2(64.0, 64.0)), Rect2(float(di * 64), 0.0, 64.0, 64.0))
	_canvas.draw_rect(Rect2(0.0, 0.0, 640.0, float(BARS)), BAR)
	_canvas.draw_rect(Rect2(0.0, 360.0 - float(BARS), 640.0, float(BARS)), BAR)
