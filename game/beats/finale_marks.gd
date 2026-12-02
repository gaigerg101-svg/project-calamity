class_name FinaleMarks
extends Node
## Run 14 lane B: what the finale's world does on the transition beats' marks (FINALE.md 15.3). The room calls FinaleMarks.on_mark from its beat-mark
## handler and FinaleMarks.ramp_top when he reaches the top of the ramp; everything else lives here, counted in physics ticks. It only calls the room's
## public hooks (set_shaft_x, drop_door, open_cloud_break, sky_lightning, cloud_bank) and its `dim` light.
## Marks fire on a skip or a refusal too, all at once: every handler below sets the final state when it is called late, and `_settle` finishes the rest.

const DARK: Array[Color] = [Color(0.8, 0.8, 0.86), Color(0.62, 0.62, 0.72), Color(0.46, 0.46, 0.58)]  ## 3 banded steps down, never black
## Run 17 C (the lead, walkthrough of 6bac997a: "the entrance is much darker than the fight"): over the painted Hall the dim is a light
## moonlit-blue veil (02's mood), so the nave and its chandeliers read while the camera travels; the plain room keeps the deep steps.
const DARK_PAINTED: Array[Color] = [Color(0.94, 0.94, 1.0), Color(0.88, 0.89, 1.0), Color(0.82, 0.84, 0.98)]
const DARK_STEP_F: int = 12
const SHAFT_PX_F: float = 4.0  ## the shaft travels this far a tick
const FIRST_ATTACK_F: int = 60  ## her first attack comes no sooner than this after the entrance ends
const DESCENT_F: int = 34
const DESCENT_PX: float = 60.0  ## Run 15 (critic: "she leaves the top for ~15 ticks"): she hovers IN SHOT this far above her landing, then comes down
const HOVER_BOB_PX: float = 3.0
const CLOUD_IN_F: int = 6  ## Run 15: the cloud streams up over the frame (was a 6-tick card)
const CLOUD_OUT_F: int = 8  ## Run 15 (critic B2): full cover under 10 ticks
const THROW_F: int = 10
## Run 15 T2 (cause before effect): she tumbles in an arc from where she stood to the wall's face in WALL_F ticks; the wall breaks only when she is there
## (the beat's "wall" mark, with the trauma and the ring on that tick); then she carries on out through the hole, along the walk, and is hidden.
const WALL_F: int = 8
const FLY_PX_F: float = 30.0  ## Run 16 C: the throw's speed across the big hall (px a tick); a short throw still takes WALL_F ticks
const FLY_MAX_F: int = 38
var fly_n: int = WALL_F  ## ticks this throw's flight takes (tests)
var _wall_due: bool = false  ## the beat's "wall" mark came before it reached the wall: the break waits for contact
const ARC_PX: float = 26.0
const OUT_F: int = 22  ## ticks she tumbles out through the hole, then she lies on the walk, in shot, until the beat ends
const OUT_PX_F: float = 7.0
const REST_F: int = 18
const REST_IN_PX: float = 52.0  ## her feet this far inside the screen's right edge when she rests (her half width plus a few px)

var room: FinaleRoom = null
var _dark_i: int = -1  ## the darkening step now (-1: not darkening)
var _dark_t: int = 0
var _light_up_t: int = -1
var _shaft_to: float = NAN
var _shaft_x: float = NAN
var _descend_t: int = -1
## Run 19 B (the entrance, GG: "too fast"): Desire's tall form comes down from the rose window over INTRO_DESC_F ticks (eased out: slow at the end)
const INTRO_DESC_F: int = 220  ## Run 20 C: with the view coming down the Hall with it
const INTRO_DESC_PX: float = 470.0  ## Run 20 C (GG's screenshot): it waits ABOVE the frame (was 150: its body hung in view at the frame's edge while the view travelled)
var _intro_home: Vector2 = Vector2.INF
var _intro_desc_t: int = -1
var _sink_t: int = -1
var sink_px: float = 0.0  ## how far he has sunk after the blow (tests)
var _dive_t: int = -1
var _dive_from: Vector2 = Vector2.ZERO
var _dive_to: Vector2 = Vector2.ZERO
const DIVE_F: int = 40
const DIVE_PX: float = 28.0
const DIVE_GAP_PX: float = 30.0  ## critic B3: he stood on her back: he holds this far off her body
var _turn_begun: bool = false
var _turning: bool = false
var _hover_t: int = -1  ## Run 15 T3: ticks she has hovered (she bobs in shot until the descent)
var _her_home: Vector2 = Vector2.ZERO
var _reveal_on: bool = false
var _cloud_dir: int = 0
var _cloud_k: float = 0.0
var _intro_on: bool = false
var _throw_t: int = -1
const FALL_AWAY_F: int = 20
const ENDING_HOLD_F: int = 360  ## the clean ending shot lasts this long before the way out and the HUD return
var _away_t: int = -1
var _ending_t: int = -1
var _ending_door: Node2D = null
var _ending_hud: Array[CanvasLayer] = []
var _throw_from: Vector2 = Vector2.ZERO
var _throw_to: Vector2 = Vector2.ZERO
var _fly_t: int = -1  ## ticks since the throw (-1: no flight)
var _fly_from: Vector2 = Vector2.ZERO
var _fly_wall: Vector2 = Vector2.ZERO  ## where she meets the wall (her feet)
var _out_t: int = -1  ## ticks since the wall broke (-1: not flying out)
var _out_v: Vector2 = Vector2.ZERO
var wall_hit_tick: int = -1  ## the flight tick the wall broke on (tests: never before she reached it)


static func of(r: FinaleRoom) -> FinaleMarks:
	var m: FinaleMarks = r.get_node_or_null(^"FinaleMarks") as FinaleMarks
	if m == null:
		m = FinaleMarks.new()
		m.name = "FinaleMarks"
		m.room = r
		r.add_child(m)
		Beats.finished.connect(m._on_finished)
	return m


## The room's beat-mark handler calls this first, for every mark of every beat.
static func on_mark(r: FinaleRoom, id: StringName, mark: StringName) -> void:
	of(r)._mark(Beats.canon(id), mark)
	FinaleScenes.of(r).on_mark(Beats.canon(id), mark)  # Run 16 E: the scenes in the stitched world (game/beats/finale_scenes.gd)


## He reached the top of the ramp (the room has just begun the Ledge). The first time, the reveal plays; she is held above the frame until she comes down.
static func ramp_top(r: FinaleRoom) -> void:
	var m: FinaleMarks = of(r)
	if not Beats.play(&"fin_ledge_reveal", {"boss": r.desire, "hero": r.hero}):
		return
	m._reveal_on = true
	m._her_home = r.desire.global_position
	r.desire.hold()
	m._hover_t = 0
	m._place_her(m._her_home + Vector2(0.0, -DESCENT_PX))  # her own position too: her snap would put her back home otherwise (the Run 14 pop)


## T2: the room's "thrown" mark. Played as a beat: she flies at the wall and the beat's "wall" mark breaks it. Skipped or refused: all at once.
static func throw_her(r: FinaleRoom) -> void:
	var m: FinaleMarks = of(r)
	var d: DesireFinale = r.desire
	m._fly_from = d.global_position
	d.thrown_out()  # her fight stops, no shield, no hurtbox ...
	d.hold()  # ... and nothing of hers moves her: this flight does
	d.visible = true
	var blown: bool = d.visual.has_anim(&"blown_back")  # Run 16 E: lane B's blown_back: it flies backward, still facing him
	if FinaleTransform.on():
		d.visual.play(&"p1_drift" if d.visual.has_anim(&"p1_drift") else &"drift")  # Run 20 C (R10): the tall form flies out at the wall (it transforms outside)
		d.facing = 1
		d.visual.set_flipped(false)
	else:
		d.visual.play(&"blown_back" if blown else &"tumble")
		d.facing = -1 if blown else 1
		d.visual.set_flipped(blown)
	m._fly_wall = Vector2(m._wall_face_x() - 12.0, FinaleRoom.FLOOR_Y)
	# Run 16 C (the hall is 1120 px wide): the flight takes as long as the distance needs at FLY_PX_F a tick, never less than WALL_F; the beat's
	# wait before its "wall" mark is stretched by the same ticks, so the break, the shake and the ring still land on the tick of contact
	m.fly_n = clampi(ceili(absf(m._fly_wall.x - m._fly_from.x) / FLY_PX_F), WALL_F, FLY_MAX_F)
	m._wall_due = false
	if Beats.canon(Beats.current()) != &"finale_t1":
		m._hit_wall()
		m._finish_flight()
		return
	Beats.stretch = m.fly_n - WALL_F
	m._fly_t = 0
	m.wall_hit_tick = -1


## The inside face of the Chamber's back wall, world px (the room's own answer when it has one: lane A is widening the Chamber).
func _wall_face_x() -> float:
	if room.has_method(&"wall_face_x"):
		return float(room.call(&"wall_face_x"))
	return room.dressing.global_position.x + float(ChamberDressing.AREA.x)


func _place_her(p: Vector2) -> void:
	var d: DesireFinale = room.desire
	d.set(&"_fx", p.x)
	d.set(&"_fy", p.y)
	d.global_position = p.round()


## The wall breaks now, where she is: the room opens the hole, she starts out through it.
func _hit_wall() -> void:
	if room.dressing.breached:
		return
	wall_hit_tick = _fly_t
	_fly_t = -1
	_place_her(_fly_wall)
	room._break_wall()
	if Beats.canon(Beats.current()) == &"finale_t1":
		if F2Tunables.get_b(GlassBurst.ROW, true):
			GlassBurst.burst(room, _fly_wall + Vector2(16.0, -40.0), 1, float(FinaleRoom.LEDGE_Y))  # Run 20 C (R1): the window's glass and the wall's rubble burst OUT of the hole (the view cuts outside: no seam to cover)
		else:
			DebrisWipe.burst(get_tree(), 36, -1)  # Run 19 B: the view follows it out through a burst of the wall's rubble (no seam in the pan)
	room._view(FinaleRoom.OUTSIDE_VIEW)  # Run 16 E (C2 pass 1): the view may leave the Hall only once the wall is open (before, 150 px of black showed past the wall)
	_out_t = 0
	_out_v = Vector2(OUT_PX_F, -3.0)


func _finish_flight() -> void:
	_fly_t = -1
	_out_t = -1
	if is_instance_valid(room.desire):
		room.desire.visible = false


## The last blow: she falls away from him over FALL_AWAY_F ticks (down and back, speeding up), then she is hidden.
func fall_away() -> void:
	_away_t = 0


## The ending shot (the room has just made the ground and the way out): the end text sits in the upper part of the frame, clear of him; the door back
## to the lab and the hero's HUD stay out of the picture for ENDING_HOLD_F ticks.
func ending_shot(door: Node2D) -> void:
	_ending_t = 0
	_ending_door = door
	if door != null:
		door.visible = false
		door.process_mode = Node.PROCESS_MODE_DISABLED
	var end_label: Label = room.hud.get(&"_end") as Label
	if end_label != null:
		end_label.position.y = 56.0
	var hh: CanvasLayer = room.hero.get_node_or_null(^"HeroHud") as CanvasLayer
	if hh != null and hh.visible:
		hh.visible = false
		_ending_hud.append(hh)


func _exit_tree() -> void:
	if Beats.finished.is_connected(_on_finished):
		Beats.finished.disconnect(_on_finished)


func _mark(id: StringName, mark: StringName) -> void:
	match id:
		&"finale_intro":
			_intro_on = true
			room.desire.intro_f = 1 << 20  # she waits for the entrance to end (_on_finished starts her clock)
			room.desire.process_mode = Node.PROCESS_MODE_DISABLED  # ... and nothing of hers runs meanwhile
			if not _turn_begun:
				_turn_begun = true
				_turn_away()
			match mark:
				&"door":
					room.drop_door()
				&"dark":
					_dark_i = 0
					_dark_t = 0
					room.dim.color = _dark()[0]
				&"shaft":
					_shaft_x = room.dressing.global_position.x + room.dressing.shaft_floor_x()
					_shaft_to = room.desire.global_position.x
					room.set_shaft_x(_shaft_x)
				&"on_her":
					_shaft_x = room.desire.global_position.x
					_shaft_to = _shaft_x
					room.set_shaft_x(_shaft_x)
					_turn_to_him()  # Run 15 T1 (critic: "she never turns"): the light finds her, she turns
				&"music_intro":
					pass  # Run 19 B: a marker only: the music has one owner (lane C's BeginRun starts the theme on the intro's first tick)
				&"descend_set":
					_intro_home = room.desire.global_position  # Run 19 B: it waits up at the rose window, its back to him
					_place_her(_intro_home + Vector2(0.0, -INTRO_DESC_PX))
				&"descend_in":
					_intro_desc_t = 0  # ... and comes down slowly to its place
				# Run 21 lead (RETIRE_LIST R21-5): the "feather" mark's handler is gone (Run 20 took the mark out; GG: "a stray white streak")
				&"light_up":
					_dark_i = -1
					_light_up_t = 0
					room.dim.color = _dark()[1]
		&"finale_t1":
			match mark:
				&"shatter":
					FinaleTransform.of(room).begin()  # Run 18 B: the window bursts inward and the tall form transforms (docs/design/TRANSFORMATION.md)
				&"wall":
					if _fly_t >= 0 and _fly_t < fly_n:
						_wall_due = true  # Run 16 C: cause before effect: never break a wall it has not reached; the flight breaks it on contact
					else:
						_hit_wall()  # it is at the wall (the flight holds it there if it is early)
				&"crack":
					room.dressing.cracks = maxi(room.dressing.cracks, 3)
				&"transform_out":
					FinaleTransform.of(room).transform_now()  # Run 20 C (R10): on the Cloister's deck, after he has walked out
				&"wide":
					room.set_shaft_x(NAN)
		&"fin_ledge_reveal":
			match mark:
				&"lightning":
					room.sky_lightning()
					room.open_cloud_break(1)
				&"descend":
					_descend_t = 0
				&"landed":
					_land_her()
				&"clouds_part":
					room.open_cloud_break(2)
		&"finale_lightning":
			if mark == &"lightning":
				room.sky_lightning()
		&"finale_kill":
			if mark == &"blow":
				_dive_t = -1
				_sink_t = 0  # Run 15 T5 (critic: "he hangs still"): after the blow he sinks, slowly then faster, until the ground takes him
			elif mark == &"windup" and is_instance_valid(room.desire):
				_dive_t = 0  # ... and before it he closes on her through the slowed wind-up; the blow ends the movement
				_dive_from = room.hero.global_position
				# Run 15 (critic B2: "he overlaps her body"): he closes on her body's EDGE, never into it; already touching it, he holds off it
				var body: Rect2 = room.desire.body_rect().grow(DIVE_GAP_PX)
				var goal: Vector2 = Vector2(clampf(_dive_from.x, body.position.x, body.end.x), body.position.y)  # the nearest point on her top edge
				if body.has_point(_dive_from):
					goal = Vector2(_dive_from.x, body.position.y)
				_dive_to = _dive_from + (goal - _dive_from).limit_length(DIVE_PX)
		&"finale_t2":
			match mark:
				&"cloud_in":
					_cloud_dir = 1
				&"cloud_out":
					_cloud_dir = -1
					room.cover.leaving = true  # it streams off through the top: we fall out of it


func _dark() -> Array[Color]:
	return DARK_PAINTED if HallSet.painted() else DARK


func _physics_process(_delta: float) -> void:
	if room == null:
		return
	if _dark_i >= 0 and _dark_i < DARK.size() - 1:
		_dark_t += 1
		if _dark_t >= DARK_STEP_F:
			_dark_t = 0
			_dark_i += 1
			room.dim.color = _dark()[_dark_i]
	if _light_up_t >= 0:
		_light_up_t += 1
		if _light_up_t >= DARK_STEP_F:
			_light_up_t = -1
			room.dim.color = Color.WHITE
	if not is_nan(_shaft_to) and not is_nan(_shaft_x) and _shaft_x != _shaft_to:
		_shaft_x = move_toward(_shaft_x, _shaft_to, SHAFT_PX_F)
		room.set_shaft_x(roundf(_shaft_x))
	if _away_t >= 0 and is_instance_valid(room.desire):
		_away_t += 1
		var a: float = float(_away_t) / float(FALL_AWAY_F)
		room.desire.global_position += Vector2(-float(room.hero.facing) * -2.0, 2.0 + 14.0 * a).round()  # away from his blow, then down
		if _away_t >= FALL_AWAY_F:
			_away_t = -1
			room.desire.visible = false
	if _ending_t >= 0:
		_ending_t += 1
		if _ending_t >= ENDING_HOLD_F:
			_ending_t = -1
			if is_instance_valid(_ending_door):
				_ending_door.visible = true
				_ending_door.process_mode = Node.PROCESS_MODE_INHERIT
			for l: CanvasLayer in _ending_hud:
				if is_instance_valid(l):
					l.visible = true
			_ending_hud.clear()
	if _fly_t >= 0 and is_instance_valid(room.desire):
		_fly_t += 1
		var u: float = clampf(float(_fly_t) / float(fly_n), 0.0, 1.0)
		var e: float = 1.0 - (1.0 - u) * (1.0 - u)  # thrown hard: fast off his blow, still fast at the wall
		_place_her(_fly_from.lerp(_fly_wall, e) + Vector2(0.0, -ARC_PX * sin(u * PI)))
		if _fly_t >= fly_n and _wall_due:
			_wall_due = false
			_hit_wall()
			room.cam.add_trauma(&"burst", Vector2.RIGHT)  # the beat's own shake came early: the contact gets its own
		elif _fly_t > fly_n + WALL_F * 2:
			_hit_wall()  # no beat came to break it: never leave her stuck at the wall
	if _out_t >= 0 and is_instance_valid(room.desire):
		_out_t += 1
		_out_v.y += 0.8  # through the hole and down the slope of the walk, still turning over
		_out_v.x = maxf(_out_v.x * 0.94, 3.0)
		var floor_y: float = FinaleRoom.FLOOR_Y
		var p: Vector2 = room.desire.global_position + _out_v
		if p.y > floor_y:
			p.y = floor_y
			_out_v.y = -absf(_out_v.y) * 0.35  # she hits the stone and skips once
		# Run 15 (critic B2: "she leaves the frame, the screen is empty"): she stops IN the hole, lies there a beat in shot, then drags herself out
		# sideways along the walk at 2 px a tick, a visible exit; she is hidden only when she is past the frame or the beat ends
		# Run 15 (lead): she rests a few px INSIDE the frame (the wide hall puts the hole at the screen edge): her body's far edge stays on screen
		# Run 16 C (Step 0, r15_b_t2: "the wall broke with Desire at x 596, 28 px before its face"): that rest point follows the camera, and in a room
		# whose wall is at the screen edge it sat BEFORE the wall, so on the very tick of the break it was pulled 16 px back off the wall. The rest
		# point is never before the wall, and it never moves backward: the break happens with it AT the wall, then it only goes on outward.
		# Run 16 C: it comes to rest 32 px past the wall's outer face (was 8: half of it lay inside the wall); the beat's camera now leads with it, so it stays in shot
		var stop_x: float = maxf(minf(_fly_wall.x + 60.0, room.cam.get_screen_center_position().x + 320.0 - REST_IN_PX), _fly_wall.x)
		if p.x >= stop_x and _out_t <= OUT_F:
			p.x = maxf(stop_x, room.desire.global_position.x)
		if _out_t > OUT_F + REST_F:
			p = room.desire.global_position + Vector2(2.0, 0.0)
		elif _out_t > OUT_F:
			p = room.desire.global_position
		_place_her(p)
		if p.x > room.cam.get_screen_center_position().x + 380.0:
			_finish_flight()
	if _intro_desc_t >= 0 and is_instance_valid(room.desire) and _intro_home != Vector2.INF:
		_intro_desc_t += 1
		var kd: float = clampf(float(_intro_desc_t) / float(INTRO_DESC_F), 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - kd, 3.0)
		_place_her(_intro_home + Vector2(0.0, -INTRO_DESC_PX * (1.0 - e) + roundf(sin(float(_intro_desc_t) / 18.0) * 2.0 * (1.0 - kd))))
		if _intro_desc_t >= INTRO_DESC_F:
			_intro_desc_t = -1
			_place_her(_intro_home)
	if _turning and is_instance_valid(room.desire) and room.desire.visual.finished:
		_turn_done()
	if _slow_t >= 0 and is_instance_valid(room.desire):
		var dr: int = _slow_turn_drawing(_slow_t)
		if dr < 0:
			_slow_t = -1
			room.desire.visual.play(&"p1_idle" if room.desire.visual.has_anim(&"p1_idle") else &"idle")
			room.desire.visual.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			room.desire.visual.show_drawing(&"p1_turn" if room.desire.visual.has_anim(&"p1_turn") else &"turn", dr)
			_slow_t += 1
	if _dive_t >= 0 and is_instance_valid(room.hero):
		_dive_t += 1
		var u: float = clampf(float(_dive_t) / float(DIVE_F), 0.0, 1.0)
		room.hero.global_position = _dive_from.lerp(_dive_to, u * u).round()  # slow, then fast into the blow
		room.hero.velocity = Vector2.ZERO
		if _dive_t >= DIVE_F:
			_dive_t = -1
	if _sink_t >= 0 and is_instance_valid(room.hero):
		_sink_t += 1
		var step: float = minf(0.15 * float(_sink_t), 3.0)
		sink_px += step
		room.hero.global_position.y = roundf(room.hero.global_position.y + step)
		room.hero.velocity = Vector2.ZERO
		if room.stage != &"ending" or _sink_t > 90:
			_sink_t = -1
	if _hover_t >= 0 and _descend_t < 0 and _reveal_on and is_instance_valid(room.desire):
		_hover_t += 1
		_place_her(_her_home + Vector2(0.0, -DESCENT_PX + roundf(sin(float(_hover_t) / 14.0) * HOVER_BOB_PX)))
	if _descend_t >= 0:
		_hover_t = -1
		_descend_t += 1
		var k: float = clampf(float(_descend_t) / float(DESCENT_F), 0.0, 1.0)
		_place_her(_her_home + Vector2(0.0, -DESCENT_PX * (1.0 - k * k)))  # she speeds up into the landing
		if _descend_t >= DESCENT_F:
			_descend_t = -1
	if _cloud_dir != 0:
		_cloud_k = clampf(_cloud_k + float(_cloud_dir) / float(CLOUD_IN_F if _cloud_dir > 0 else CLOUD_OUT_F), 0.0, 1.0)
		room.cloud_bank(_cloud_k)
		if _cloud_k <= 0.0 or (_cloud_k >= 1.0 and _cloud_dir > 0):
			_cloud_dir = 0
	elif _cloud_k > 0.0 and room.cover.k != _cloud_k:
		room.cloud_bank(_cloud_k)  # Run 15: hold the cloud while it is up (the cut into the box clears the cover; the frame must stay inside the cloud)


## Run 15 T1, lane C's clips: her back to him through the entrance (turn_away, a breathing loop), then `turn` once when the light finds her, then
## idle. Her node is held (process off) during the entrance, so only her drawing is let run. Without the clips (an older build) nothing changes.
func _turn_away() -> void:
	var v: DesireVisual = room.desire.visual
	if v == null or not v.has_anim_ext(&"turn_away"):
		return
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	if v.has_anim(&"p1_back_idle"):
		v.play(&"p1_back_idle")  # Run 18 B: phase 1 is the tall form: its own back to him at the lectern (the Hunger's back read as the wrong body)
		return
	v.play(&"intro_back_idle" if v.has_anim(&"intro_back_idle") else &"turn_away")  # Run 16 E: lane B's 16-drawing back idle for the entrance


func _turn_to_him() -> void:
	var v: DesireVisual = room.desire.visual
	if v == null or not v.has_anim_ext(&"turn"):
		return
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	# Run 17 C (the lead: "add Desire's turn at the chair using lane B's `turn` clip"): intro_turn is 9 copies of the back idle's first
	# drawings (no turn shows). The entrance plays lane B's `turn` drawings at the scene's pace instead: each drawing TURN_HOLD_F ticks and
	# the front-facing key pose (wings open, the one the 2x smash lands on) TURN_KEY_F, about 1 s in all.
	var turn_clip: StringName = &"p1_turn" if v.has_anim(&"p1_turn") else &"turn"  # Run 18 B: the tall form's turn (its 4th drawing is the front-facing key)
	if v.has_anim(turn_clip):
		_slow_turn.clear()
		for d: int in v.tickmap(turn_clip):
			if _slow_turn.is_empty() or _slow_turn[_slow_turn.size() - 1] != d:
				_slow_turn.append(d)
		_slow_t = 0
		v.show_drawing(turn_clip, _slow_turn[0])
		return
	v.play(&"intro_turn" if v.has_anim(&"intro_turn") else &"turn")  # Run 16 B: `turn` is now the contract's 10-tick turn-around in the fight; the entrance turn is intro_turn
	_turning = true


const TURN_HOLD_F: int = 6
const TURN_KEY_F: int = 24
var _slow_turn: Array[int] = []  ## the turn's drawings in order (the entrance)
var _slow_t: int = -1


## The entrance turn's drawing for tick `t` (-1 when it is over).
func _slow_turn_drawing(t: int) -> int:
	var at: int = 0
	for i: int in _slow_turn.size():
		var hold: int = TURN_KEY_F if i == 3 else TURN_HOLD_F  # the 4th drawing is the front-facing key (wings open)
		if t < at + hold:
			return _slow_turn[i]
		at += hold
	return -1


## Run 19 B: start the section the conductor gives for `role` (lane C's MUSIC_PLAN roles), else `fallback`; nothing without a conductor.
func _music_role(role: StringName, fallback: StringName) -> void:
	var m: Node = get_tree().root.get_node_or_null(^"Music") if is_inside_tree() else null
	if m == null or not m.has_method(&"play_section"):
		return
	var sec: StringName = role
	if m.has_method(&"section_for_role"):
		sec = StringName(m.call(&"section_for_role", role))
	if m.has_method(&"has_section") and not bool(m.call(&"has_section", sec)):
		sec = fallback
	if m.has_method(&"has_section") and not bool(m.call(&"has_section", sec)):
		return
	m.call(&"play_section", sec)


func _turn_done() -> void:
	_turning = false
	if room == null or not is_instance_valid(room.desire):
		return
	var v: DesireVisual = room.desire.visual
	if v == null:
		return
	if v.anim in [&"turn", &"intro_turn", &"turn_away", &"intro_back_idle", &"p1_back_idle", &"p1_turn"]:
		v.play(&"p1_idle" if v.has_anim(&"p1_idle") else &"idle")
	v.process_mode = Node.PROCESS_MODE_INHERIT


func _land_her() -> void:
	_descend_t = -1
	_hover_t = -1
	if _reveal_on:
		_place_her(_her_home)


## A beat ended (played out, skipped, or landed by a room change): everything it left half done is finished here.
func _on_finished(id: StringName, _skipped: bool) -> void:
	if room == null or not is_instance_valid(room.desire):
		return
	match Beats.canon(id):
		&"finale_intro":
			if _intro_on:
				_intro_on = false
				if _slow_t >= 0:
					_slow_t = -1
					room.desire.visual.play(&"idle")  # a skip lands on the turned pose's end: its hover
				_turn_done()
				if _intro_home != Vector2.INF:
					_intro_desc_t = -1
					_place_her(_intro_home)  # a skip: it is down at its place
					_intro_home = Vector2.INF
				_dark_i = -1
				_light_up_t = -1
				room.dim.color = Color.WHITE
				room.set_shaft_x(NAN)
				room.desire.process_mode = Node.PROCESS_MODE_INHERIT
				room.desire.intro_f = room.desire.state_f + FIRST_ATTACK_F
		&"finale_t1":
			# Run 16 C (Step 0, r15_b_t2's last check): "it is hidden only when it is past the frame or the beat ends" was only half built: the beat
			# could end with it still dragging along the walk, out of shot but there (the test saw it 2 px short of the hide line). The beat's end
			# finishes the flight: the wall is open (if no mark broke it) and it is gone before the walk begins.
			if _fly_t >= 0 or _out_t >= 0:
				if _fly_t >= 0:
					_hit_wall()
				_finish_flight()
		&"fin_ledge_reveal":
			if _reveal_on:
				_reveal_on = false
				_land_her()
				room.open_cloud_break(2)
				# the fight starts now, exactly as the room began it
				room.desire.enter_ledge(float(FinaleRoom.LEDGE_Y), Vector2(float(FinaleRoom.LEDGE_X0 + 40), float(FinaleRoom.LEDGE_END - 40)), _her_home.x)
				room.cam.set_boss_focus(room.desire, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # Run 16 C: the arena's two-fighter frame (as the room sets it)
				room.cam.frame_boss_y = true
		&"finale_kill":
			_dive_t = -1
			_sink_t = -1
		&"finale_t2":
			_cloud_dir = 0
			_cloud_k = 0.0
			room.cloud_bank(0.0)
