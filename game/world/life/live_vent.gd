class_name LiveVent
extends Node2D
## Run 43 lane L: the steam of ONE hot vent (a HotVent in group hot_vent, its child), acted out in four drawn pieces on the vent's own cycle (the act: wind-up, release, hold, recovery):
##   TELL   `vent_tell`  a thin wisp that GROWS over the tell (the generated wisp played backwards, one frame per ~2 ticks, so it is full when the blow starts)
##   BLOW   `vent_burst` the first ticks of the blow: the plume boils out of the grate (play once), then `vent_loop` rises as a seamless loop,
##   END    `vent_end`   the last ticks of the blow: the plume breaks apart into wisps (play once), then nothing while it is cold.
## Every piece is anchored at the grate's foot (centre of the column's bottom edge), whole pixels, behind him (the vent's own z), dither as its only translucency. A vent with `period` 0 (steady)
## only runs the loop. Numbers (burst / end ticks) are the data's (data/live_wasteland.json "kinds"."vent_steam").

var vent: HotVent = null
var kd: Dictionary = {}
var tell_s: LiveSprite = null
var burst_s: LiveSprite = null
var loop_s: LiveSprite = null
var loop_up: Array[LiveSprite] = []  ## the thinner copies stacked above the loop (the column thins out toward its top: lighter dither, an offset phase)
var end_s: LiveSprite = null
var shown: String = ""  ## tests: which piece draws now ("", "tell", "burst", "loop", "end")


static func make(v: HotVent, k: Dictionary) -> LiveVent:
	var lv: LiveVent = LiveVent.new()
	lv.name = "LiveVent"
	lv.vent = v
	lv.kd = k
	lv.position = Vector2(roundf(v.column.position.x + v.column.size.x * 0.5), roundf(v.column.position.y + v.column.size.y))
	var st: Dictionary = k.get("strips", {}) as Dictionary  # the pieces' strip names (the candidates of the pick page swap them); the defaults are the shipped vent_* strips
	lv.tell_s = LiveSprite.make(String(st.get("tell", "vent_tell")))
	lv.burst_s = LiveSprite.make(String(st.get("burst", "vent_burst")))
	lv.loop_s = LiveSprite.make(String(st.get("loop", "vent_loop")))
	lv.end_s = LiveSprite.make(String(st.get("end", "vent_end")))
	var rise: int = int(k.get("loop_rise", 50))
	var ups: Array = st.get("up", k.get("loop_up", ["vent_loop2", "vent_loop3"])) as Array
	for i: int in ups.size():
		var u: LiveSprite = LiveSprite.make(String(ups[i]))
		if u != null:
			u.position = Vector2(0.0, -float(rise * (i + 1)))
			u.phase = 7 * (i + 1)
			u.set_physics_process(false)
			u.hold_hidden = true
			lv.loop_up.append(u)
			lv.add_child(u)
	for s: LiveSprite in [lv.tell_s, lv.burst_s, lv.loop_s, lv.end_s]:
		if s != null:
			s.set_physics_process(false)  # this node steps them in the order it chooses
			s.hold_hidden = true
			lv.add_child(s)
	return lv


func _physics_process(_d: float) -> void:
	drive()


## One tick: choose the piece for the vent's state and step it.
func drive() -> void:
	if vent == null or not is_instance_valid(vent):
		return
	var st: int = vent.state()
	var tick: int = vent.clock()
	var piece: String = ""
	var t_in: int = 0  ## ticks into the piece
	var period: int = vent.period
	var burst_ticks: int = int(kd.get("burst_ticks", 28))
	var end_ticks: int = int(kd.get("end_ticks", 36))
	if st == HotVent.TELL:
		piece = "tell"
		t_in = ((tick + vent.phase) % maxi(1, period)) - (period - vent.tell)
	elif st == HotVent.BLOW:
		if period <= 0:
			piece = "loop"
		else:
			var ph: int = (tick + vent.phase) % period
			if ph < burst_ticks:
				piece = "burst"
				t_in = ph
			elif ph >= vent.blow - end_ticks:
				piece = "end"
				t_in = ph - (vent.blow - end_ticks)
			else:
				piece = "loop"
				t_in = ph - burst_ticks
	shown = piece
	for u: LiveSprite in loop_up:
		var uon: bool = piece == "loop"
		if u.hold_hidden == uon:
			u.hold_hidden = not uon
			u.frame_now = -1
			u.queue_redraw()
		if uon:
			u.tpf = int(kd.get("loop_tpf", 5))
			u.step_now()
	for p: String in ["tell", "burst", "loop", "end"]:
		var s: LiveSprite = _sprite(p)
		if s == null:
			continue
		var on: bool = p == piece
		if s.hold_hidden == on:
			s.hold_hidden = not on
			s.frame_now = -1
			s.queue_redraw()
		if not on:
			continue
		if p == "loop":
			s.once = false
			s.tpf = int(kd.get("loop_tpf", 5))
			s.phase = 0
			s.step_now()
		else:
			s.once = true
			var span: int = vent.tell if p == "tell" else (burst_ticks if p == "burst" else end_ticks)
			s.tpf = maxi(1, int(ceilf(float(span) / float(maxi(1, s.count)))))
			var nf: int = clampi(t_in * s.count / maxi(1, span), 0, s.count - 1)  # the whole piece spread over its span: the tell's wisp is FULL on the tick the blow starts
			if nf != s.frame_now:
				s.frame_now = nf
				s.drawn_frames += 1
				s.queue_redraw()


func _sprite(p: String) -> LiveSprite:
	match p:
		"tell":
			return tell_s
		"burst":
			return burst_s
		"loop":
			return loop_s
		"end":
			return end_s
	return null
