class_name R58Gate
extends StaticBody2D
## Run 58 T (docs/goal58/TUTORIAL_DESIGN.md section 6; GG 30 Nov: "you cant just run through it"): a lesson's closed gate.
## A column `width` px wide whose collision runs from SEAL_TOP (far above the view: no jump or dash ever clears it) down to `bottom_y`.
## It carries one lamp per repetition (`reps_needed`); add_rep() lights the next lamp; on the last lamp it opens: the collision goes off and
## its drawing sinks into the ground over SINK_F ticks. IT NEVER OPENS ANY OTHER WAY: no timer, no frame count, no distance; only add_rep()
## from its lesson's counter (tests/r58_t_gate_test.gd scans this script and drives it).
## Lane Y dresses it (R58TutorialArt): group `r58t_gate`, `state` (0 closed, 1 opening, 2 open), `reps_done`, `reps_needed`, signal `opened`.

signal opened
signal rep_lit(n: int)

const SEAL_TOP: float = -480.0  ## the collision's top in world y (the camera's top is y 0): sealed to above the view
const SINK_F: int = 20  ## ticks the drawing takes to sink once open (the collision is already off)
const GREY: Color = Color("5a5a66")
const GREY_DARK: Color = Color("3a3a44")
const LAMP_OFF: Color = Color("2a2430")
const LAMP_ON: Color = Color("ffd38a")  ## warm lamp light (never gold-parry yellow: a lamp, not a tell)
const LAMP_PX: float = 8.0
const LAMP_GAP: float = 12.0

@export var reps_needed: int = 3
@export var width: float = 24.0
@export var bottom_y: float = 320.0  ## world y of the gate's foot (the floor it stands on, or a raised opening's sill)
@export var lamp_mid_y: float = 180.0  ## world y the lamp column is centred on

var reps_done: int = 0
var state: int = 0  ## 0 closed, 1 opening (sinking), 2 open
var lesson_index: int = -1
var _sink: int = 0
var _shape: CollisionShape2D = null
var _grey: Node2D = null


func _ready() -> void:
	add_to_group(&"r58t_gate")
	set_meta(&"reps_needed", reps_needed)
	collision_layer = Actor.L_WORLD
	collision_mask = 0
	_shape = CollisionShape2D.new()
	_shape.name = "Seal"
	var r: RectangleShape2D = RectangleShape2D.new()
	var top: float = SEAL_TOP - global_position.y  # local top (the node sits at the gate's foot-left corner's x, y = 0 of the world)
	r.size = Vector2(width, bottom_y - SEAL_TOP)
	_shape.shape = r
	_shape.position = Vector2(width * 0.5, top + r.size.y * 0.5)
	add_child(_shape)
	_grey = _Draw.new()
	_grey.name = "Grey"
	_grey.add_to_group(&"r58t_grey")
	(_grey as _Draw).gate = self
	add_child(_grey)


## World-space rect of the collision (tests: sealed above the view).
func seal_rect() -> Rect2:
	var r: RectangleShape2D = _shape.shape as RectangleShape2D
	return Rect2(global_position + _shape.position - r.size * 0.5, r.size)


func is_open() -> bool:
	return state != 0


## The ONE way a lamp lights (its lesson's counter calls it on a clean repetition). Opens on the last lamp.
func add_rep() -> void:
	if state != 0:
		return
	reps_done = mini(reps_done + 1, reps_needed)
	set_meta(&"reps_done", reps_done)
	rep_lit.emit(reps_done)
	if _grey != null:
		_grey.queue_redraw()
	if reps_done >= reps_needed:
		_open()


func _open() -> void:
	state = 1
	_sink = 0
	_shape.set_deferred(&"disabled", true)
	opened.emit()


func _physics_process(_d: float) -> void:
	if state == 1:
		_sink += 1
		if _grey != null:
			_grey.position.y = roundf(float(_sink) / float(SINK_F) * (bottom_y - lamp_mid_y + 120.0))
			_grey.queue_redraw()
		if _sink >= SINK_F:
			state = 2
			if _grey != null:
				_grey.visible = false


## The grey stand-in (hidden by lane Y's art when it is ON): the column from the view's top to its foot, its lamps.
class _Draw extends Node2D:
	var gate: R58Gate = null

	func _draw() -> void:
		if gate == null:
			return
		var top: float = -gate.global_position.y  # world y 0 (the view's top) in local space
		var h: float = gate.bottom_y - 0.0
		draw_rect(Rect2(0.0, top, gate.width, h), R58Gate.GREY)
		draw_rect(Rect2(2.0, top, 2.0, h), R58Gate.GREY_DARK)
		draw_rect(Rect2(gate.width - 4.0, top, 2.0, h), R58Gate.GREY_DARK)
		var n: int = gate.reps_needed
		var col_h: float = float(n) * R58Gate.LAMP_PX + float(n - 1) * (R58Gate.LAMP_GAP - R58Gate.LAMP_PX)
		var y0: float = gate.lamp_mid_y - gate.global_position.y - col_h * 0.5
		for i: int in n:
			var c: Color = R58Gate.LAMP_ON if i < gate.reps_done else R58Gate.LAMP_OFF
			# the lamps light from the bottom up (the count reads like a gauge filling)
			var y: float = y0 + float(n - 1 - i) * R58Gate.LAMP_GAP
			draw_rect(Rect2(roundf(gate.width * 0.5 - R58Gate.LAMP_PX * 0.5), roundf(y), R58Gate.LAMP_PX, R58Gate.LAMP_PX), c)
