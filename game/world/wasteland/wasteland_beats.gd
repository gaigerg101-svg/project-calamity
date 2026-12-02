class_name WastelandBeats
extends Node2D
## Run 31 W: the Wasteland's story beats (docs/goal31/WASTELAND.md §5; lines in data/story/wasteland.json, played by S's StoryLines.say:
## a line S hasn't merged yet plays nothing). The arrival thought; the dead soldier's flask (Q at the picket, W1); Desire on the pipeline (W3's
## edge); the cloak's first ride on a vent (W3); the "show" before it: a soldier's dropped cloak lifted by the first vent as he comes in.

const FLASK_X: float = 312.0  ## world x of the dead soldier at the picket (W1; the play art draws him there)
const REACH_PX: float = 26.0
const PIPE_X: float = 2600.0  ## the line about the pipeline running north, at W3's edge
const CLOAK_SHOW_X: float = 2600.0  ## he sees the cloak ride the first vent from here
const RAIL_X: float = 5050.0  ## W4's end, up out of the trench: the railhead's rails in sight (his line)
const SALUTE_X: float = 4140.0  ## the dying soldier in the Trench (W4, c6 x 300): he salutes the eye as the hero passes
const CAP_INK: Color = Color("13121c")
const CAP_LIT: Color = Color("e6cdaa")

var room: WastelandRoom = null
var done: Dictionary[String, bool] = {}  ## line ids played (tests)
var near_flask: bool = false
var vent_cap: bool = false  ## the HOLD JUMP cap over the first vent (shown in the ditch until the heat has carried him once)
var cloak_t: int = -1  ## ticks since the shown cloak started rising (-1 = not yet)
var _queue: Array[String] = []
var _t: int = 0
var _salute: Node2D = null  ## the dying soldier is painted into the play art: his words float from this spot


func _physics_process(_d: float) -> void:
	_t += 1
	if room == null or room.hero == null:
		return
	var h: Hero = room.hero
	var p: Vector2 = h.global_position
	if _t == 50:
		_play("wl_arrive")
	var close: bool = absf(p.x - FLASK_X) <= REACH_PX and absf(p.y - 320.0) <= 10.0
	if close != near_flask:
		near_flask = close
		queue_redraw()
	if near_flask and h.input.enabled and h.input.pressed(&"interact") and not done.has("wl_flask"):
		_play("wl_flask")
		_queue.append("wl_flask_d")
	if p.x >= PIPE_X and not done.has("wl_pipe_d"):
		_play("wl_pipe_d")
	if p.x >= CLOAK_SHOW_X and cloak_t < 0:
		cloak_t = 0
	if cloak_t >= 400 and not done.has("wl_cloak") and p.x < 2900.0:
		cloak_t = 0  # shown again until he has ridden a vent himself
	if cloak_t >= 0 and cloak_t < 400:
		cloak_t += 1
		if cloak_t % 4 == 0:
			queue_redraw()
	var cap_now: bool = p.x > 2700.0 and p.x < 2900.0 and p.y > 330.0 and not done.has("wl_cloak")
	if cap_now != vent_cap:
		vent_cap = cap_now
		queue_redraw()
	if not done.has("wl_cloak"):
		for v: HotVent in _vents():
			if v.lift_ticks > 6:
				_play("wl_cloak")
				break
	if p.x >= RAIL_X and p.y < 230.0 and not done.has("wl_rail"):  # up on the plain at W4's end: the want, in sight
		_play("wl_rail")
	if absf(p.x - SALUTE_X) < 60.0 and not done.has("wl_salute"):
		if _salute == null:
			_salute = Node2D.new()
			_salute.name = "SaluteSpot"
			_salute.position = Vector2(SALUTE_X, 316.0)
			add_child(_salute)
		done["wl_salute"] = true
		StoryLines.say("wl_salute", _salute)
	if not _queue.is_empty() and not StoryLines.busy():
		_play(_queue.pop_front())


func _vents() -> Array[HotVent]:
	var out: Array[HotVent] = []
	if room.chunks_host == null:
		return out
	for c: Node in room.chunks_host.get_children():
		var ch: WastelandChunk = c as WastelandChunk
		if ch != null:
			out.append_array(ch.vent_nodes)
	return out


func _play(id: String) -> void:
	done[id] = true
	StoryLines.say(id, room.hero)


## The Q cap over the soldier when he is close; the shown cloak (a 14x10 dark rag, flat tones) rising up the first vent's column and
## drifting right (world space: this node sits at the room's origin).
func _draw() -> void:
	if near_flask:
		var x: float = FLASK_X - 6.0
		draw_rect(Rect2(x, 262.0, 12.0, 12.0), CAP_LIT)
		draw_rect(Rect2(x + 1.0, 263.0, 10.0, 10.0), CAP_INK)
		UiStyle.text(self, Vector2(x + 3.0, 264.0), "Q", CAP_LIT)
	if vent_cap:  # over the first vent's column (c4 x 250-340 = world 2810-2900): hold the jump key in the heat
		var label: String = "HOLD " + InputPrompts.cap("SPACE")
		var tw: float = float(UiStyle.width(label))
		var x0: float = roundf(2855.0 - tw * 0.5 - 4.0)
		draw_rect(Rect2(x0, 230.0, tw + 8.0, 12.0), CAP_LIT)
		draw_rect(Rect2(x0 + 1.0, 231.0, tw + 6.0, 10.0), CAP_INK)
		UiStyle.text(self, Vector2(x0 + 4.0, 232.0), label, CAP_LIT)
	if cloak_t >= 0 and cloak_t < 400:
		var k: float = float(cloak_t / 4 * 4)
		var cx: float = roundf(2836.0 + k * 0.35)
		var cy: float = roundf(336.0 - minf(k * 1.1, 230.0) + (k - 210.0) * 0.4 * float(k > 210.0))
		var flap: int = (cloak_t / 12) % 2
		draw_rect(Rect2(cx - 1.0, cy - 1.0, 16.0, 12.0), Color("1d1b29"))  # a dark outline: it reads against the banks and the sky
		draw_rect(Rect2(cx, cy, 14.0, 4.0), Color("8a7a58"))
		draw_rect(Rect2(cx + 2.0 * float(flap), cy + 4.0, 10.0, 4.0), Color("6b5a44"))
		draw_rect(Rect2(cx + 4.0, cy + 8.0, 6.0, 2.0), Color("5c5038"))
		draw_rect(Rect2(cx, cy, 14.0, 1.0), Color("a58983"))  # the low sun's rim on its top edge
