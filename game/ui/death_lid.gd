class_name DeathLid
extends CanvasLayer
## Run 16 lane D: the death beat's LOOK in the finale (lane A owns the retry itself: Events.finale_retry(phase, false) when he dies, then
## (phase, true) when the phase is live again, about 110 ticks later). Short and sharp, and it is his eye again: the screen SHUTS like an
## eyelid on his eye line (two ink bars meet in four hard steps, 12 ticks), one thin ivory line is left where they met and draws in to a point,
## black; when the phase is live the lid OPENS in three steps (9 ticks) and he is straight back in. Flat ink rects, whole pixels, no fade.
## One node per boss bar (BossBar makes it; a canvas layer of its own, so it draws while the bar is hidden). F2 BOSS FEEL > DEATH LID (ON). OFF: nothing is drawn.
## It can never stay shut: SHUT_MAX_F ticks after it closed it opens by itself.

const ROW: StringName = &"r16d_death_lid"
const WAIT_F: int = 6  ## ticks after the death before it starts to shut (the blow itself is seen)
const SHUT_STEPS: Array[float] = [0.4, 0.7, 0.9, 1.0]  ## how far the two bars have come, a step every STEP_F ticks
const STEP_F: int = 3
const LINE_F: int = 10  ## ticks the ivory line takes to draw in to a point
const LINE_HALF: int = 72
const OPEN_HOLD_F: int = 4  ## ticks it stays shut once the phase is live
const OPEN_STEPS: Array[float] = [0.9, 0.55, 0.2]
const SHUT_MAX_F: int = 240
const INK: Color = Color("0b0912")
const IVORY: Color = Color("d9cbb0")

var mode: StringName = &"idle"  ## idle, shut, open
var f: int = 0
var eye_y: int = 150  ## the screen row the lid meets on
var eye_x: int = 320  ## where the ivory line is centred (pass 2: on him, not on the middle of the screen)
var phase: StringName = &""
var shuts: int = 0  ## tests
var opens: int = 0  ## tests
var _face: _Face = _Face.new()


static func register_f2() -> void:
	F2Tunables.add_toggle("BOSS FEEL", ROW, "DEATH LID", "ON (Run 16): dying in the finale shuts the screen like an eyelid on his eye line (4 hard steps, a thin line, black), and it opens in 3 steps when the phase starts again. OFF: nothing", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


func _ready() -> void:
	register_f2()
	layer = 55  # over the HUD and the boss bar
	_face.lid = self
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_face)
	Events.finale_retry.connect(_on_retry)


func _exit_tree() -> void:
	if Events.finale_retry.is_connected(_on_retry):
		Events.finale_retry.disconnect(_on_retry)


func _on_retry(phase_id: StringName, ready: bool) -> void:
	phase = phase_id
	if ready:
		open()
	else:
		shut()


## He died: the lid shuts on his eye line.
func shut() -> void:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D if is_inside_tree() else null
	if hero != null:
		eye_y = clampi(roundi(hero.get_global_transform_with_canvas().origin.y) - 43, 40, 320)
		eye_x = clampi(roundi(hero.get_global_transform_with_canvas().origin.x), LINE_HALF, 640 - LINE_HALF)
	mode = &"shut"
	f = 0
	shuts += 1


## The phase is live again: it opens (from fully shut, whatever it was doing).
func open() -> void:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D if is_inside_tree() else null
	if hero != null:
		eye_y = clampi(roundi(hero.get_global_transform_with_canvas().origin.y) - 43, 40, 320)
	mode = &"open"
	f = 0
	opens += 1


## 0 = wide open .. 1 = shut, in hard steps.
func closed_share() -> float:
	match mode:
		&"shut":
			if f < WAIT_F:
				return 0.0
			return SHUT_STEPS[clampi((f - WAIT_F) / STEP_F, 0, SHUT_STEPS.size() - 1)]
		&"open":
			if f < OPEN_HOLD_F:
				return 1.0
			var i: int = (f - OPEN_HOLD_F) / STEP_F
			return OPEN_STEPS[i] if i < OPEN_STEPS.size() else 0.0
	return 0.0


## Half the ivory line's length this tick (0 = none): full as the lid meets, then drawing in to a point.
func line_half() -> int:
	if mode != &"shut":
		return 0
	var t: int = f - WAIT_F - STEP_F * (SHUT_STEPS.size() - 1)
	if t < 0 or t >= LINE_F:
		return 0
	return roundi(float(LINE_HALF) * (1.0 - float(t) / float(LINE_F)))


func _physics_process(_delta: float) -> void:
	if mode == &"idle":
		return
	f += 1
	if mode == &"open" and f >= OPEN_HOLD_F + STEP_F * OPEN_STEPS.size():
		mode = &"idle"
	elif mode == &"shut" and f >= SHUT_MAX_F:
		open()  # never stuck in the dark
	_face.queue_redraw()


class _Face:
	extends Control
	var lid: DeathLid = null

	func _draw() -> void:
		if lid == null or not DeathLid.on():
			return
		var k: float = lid.closed_share()
		if k <= 0.0:
			return
		var top_h: int = roundi(float(lid.eye_y) * k)
		var bot_h: int = roundi(float(360 - lid.eye_y) * k)
		draw_rect(Rect2(0, 0, 640, top_h), DeathLid.INK)
		draw_rect(Rect2(0, 360 - bot_h, 640, bot_h), DeathLid.INK)
		var half: int = lid.line_half()
		if half > 0:
			draw_rect(Rect2(lid.eye_x - half, lid.eye_y, half * 2, 1), DeathLid.IVORY)
