extends Node2D
## Desire's time stop made visible (Night 02 B4). One of these sits in her arena just under the hero in the draw order, so the
## hero and Desire are never graded and everything else is. It listens to the signals the fight already sends:
##   GameState.music_cue(&"desire_stop")  the stop begins (her arms open): the pixelfx arcane/time-stop CLOCK springs open behind her
##                                        (world_desire_clock_in, 33 ticks: it ticks slower and slower and freezes as the world stops);
##   Events.time_stop(true)               time stops: 2 ticks of the NEGATIVE of the whole screen (F2 STOP FLASH), then, while it is
##                                        held, the world drained of colour and a flat gold cast (F2 STOP TINT / STOP DRAIN);
##   Events.time_stop(false)              time runs: the clock cracks and bursts (world_desire_clock_out), 2 ticks of white, a small
##                                        camera shake, and the grade steps away in 3 flat steps of 4 ticks (never eased).
## The grade is one full-screen quad with game/shaders/time_stop.gdshader (colour maths on the screen's own pixels; no scale, no
## rotation, no resampling). Nothing here touches Engine.time_scale: Desire's own code holds the actors and hazards.

const SHADER_PATH: String = "res://game/shaders/time_stop.gdshader"
const CLOCK_IN: StringName = &"world_desire_clock_in"
const CLOCK_OUT: StringName = &"world_desire_clock_out"
const TAB: String = "DESIRE"
const FADE_STEPS: Array[float] = [0.6, 0.3, 0.12]
const FADE_TICKS: int = 4
const RELEASE_FLASH_TICKS: int = 2
const VIEW: Vector2 = Vector2(640.0, 360.0)
const MARGIN: float = 8.0

var desire: Node2D = null
var grade: ShaderMaterial = null  ## the screen grade (named so it never hides CanvasItem.material)
var clock: AnimatedSprite2D = null
var stage: StringName = &"off"  ## off, invert, hold, flash, fade
var stage_f: int = 0
var fade_step: int = 0
var clock_state: StringName = &"none"  ## none, in, out


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"desire_stop_flash", "STOP FLASH", "ticks of the negative over the whole screen when time stops (0 = none)", 0.0, 6.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"desire_stop_tint", "STOP TINT", "the flat gold cast over the held world (0 = none)", 0.0, 0.8, 0.05, 0.3)
	F2Tunables.add_number(TAB, &"desire_stop_drain", "STOP DRAIN", "how much colour the held world loses (0 = none, 1 = grey)", 0.0, 1.0, 0.05, 0.5)


## Adds the effect to `room` just before `hero` in the draw order (so the hero and Desire stay above the grade).
static func install(room: Node2D, boss: Node2D, hero: Node2D) -> Node2D:
	var fx: Node2D = (load("res://game/world/lighting/time_stop_fx.gd") as GDScript).new() as Node2D
	fx.name = "TimeStopFx"
	fx.set("desire", boss)
	room.add_child(fx)
	room.move_child(fx, hero.get_index())
	return fx


func _ready() -> void:
	register_f2()
	grade = ShaderMaterial.new()
	grade.shader = load(SHADER_PATH) as Shader
	material = grade
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	z_index = 0
	Events.time_stop.connect(_on_time_stop)
	GameState.music_cue.connect(_on_cue)
	if desire != null:
		_make_clock()


func _exit_tree() -> void:
	if Events.time_stop.is_connected(_on_time_stop):
		Events.time_stop.disconnect(_on_time_stop)
	if GameState.music_cue.is_connected(_on_cue):
		GameState.music_cue.disconnect(_on_cue)


func _make_clock() -> void:
	clock = AnimatedSprite2D.new()
	clock.name = "TimeClock"
	FxSpawner.configure(clock, CLOCK_IN, 1, 0.0)
	clock.position = Vector2(0.0, -8.0)  # the effect's origin is the floor under the clock: its centre is 42 px up, at her chest
	clock.show_behind_parent = true      # behind her body, in front of the room
	clock.visible = false
	clock.add_to_group(&"emissive_fx")   # a dark room draws it unshaded: a clock of light
	desire.add_child(clock)


func _draw() -> void:
	draw_rect(Rect2(-MARGIN, -MARGIN, VIEW.x + MARGIN * 2.0, VIEW.y + MARGIN * 2.0), Color.WHITE)


func _process(_delta: float) -> void:
	if not visible:
		return
	global_position = get_viewport().get_canvas_transform().affine_inverse().origin.round()


func _physics_process(_delta: float) -> void:
	if stage == &"off":
		return
	stage_f += 1
	match stage:
		&"invert":
			if stage_f >= int(F2Tunables.get_f(&"desire_stop_flash", 2.0)):
				_to(&"hold")
		&"hold":
			_apply()  # the F2 rows are read live
		&"flash":
			if stage_f >= RELEASE_FLASH_TICKS:
				fade_step = 0
				_to(&"fade")
		&"fade":
			if stage_f >= FADE_TICKS:
				fade_step += 1
				if fade_step >= FADE_STEPS.size():
					_to(&"off")
				else:
					stage_f = 0
					_apply()


func _to(next: StringName) -> void:
	stage = next
	stage_f = 0
	visible = next != &"off"
	_apply()


## The grade of the current stage: the negative, the held tint, the white of the release, the three steps back to the room.
func _apply() -> void:
	var tint: float = F2Tunables.get_f(&"desire_stop_tint", 0.3)
	var drain: float = F2Tunables.get_f(&"desire_stop_drain", 0.5)
	match stage:
		&"invert":
			_grade(1.0, drain, tint, 0.0)
		&"hold":
			_grade(0.0, drain, tint, 0.0)
		&"flash":
			_grade(0.0, drain, tint, 0.55)
		&"fade":
			var k: float = FADE_STEPS[fade_step]
			_grade(0.0, drain * k, tint * k, 0.0)
		_:
			_grade(0.0, 0.0, 0.0, 0.0)


func _grade(invert: float, desat: float, tint_k: float, flash: float) -> void:
	grade.set_shader_parameter(&"invert", invert)
	grade.set_shader_parameter(&"desat", desat)
	grade.set_shader_parameter(&"tint_k", tint_k)
	grade.set_shader_parameter(&"flash", flash)


# ------------------------------------------------------------------ the fight's signals
func _on_cue(cue: StringName) -> void:
	if cue == &"desire_stop":
		_clock_play(&"in")


func _on_time_stop(active: bool) -> void:
	if active:
		if clock_state != &"in":
			_clock_play(&"in")
		if F2Tunables.get_f(&"desire_stop_flash", 2.0) >= 1.0:
			_to(&"invert")
		else:
			_to(&"hold")
	else:
		_clock_play(&"out")
		if stage != &"off":
			Events.camera_shake.emit(2, 6)
			_to(&"flash")


func _clock_play(which: StringName) -> void:
	if clock == null or not is_instance_valid(clock):
		return
	clock_state = which
	var id: StringName = CLOCK_IN if which == &"in" else CLOCK_OUT
	var anim: StringName = FxSpawner.configure(clock, id, 1, 0.0)
	if anim == &"":
		return
	clock.position = Vector2(0.0, -8.0)
	clock.visible = true
	clock.play(anim)
	if which == &"out":
		if not clock.animation_finished.is_connected(_on_clock_done):
			clock.animation_finished.connect(_on_clock_done, CONNECT_ONE_SHOT)


func _on_clock_done() -> void:
	if clock_state == &"out" and clock != null and is_instance_valid(clock):
		clock.visible = false
		clock_state = &"none"


## Everything off at once (Desire died or the fight restarted).
func reset() -> void:
	_to(&"off")
	clock_state = &"none"
	if clock != null and is_instance_valid(clock):
		clock.stop()
		clock.visible = false
