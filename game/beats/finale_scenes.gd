class_name FinaleScenes
extends Node
## Run 16 lane E: the finale's cutscenes as scenes in the one stitched world (docs/design/FINALE_WORLD.md section 4). GG: "it needs to be a
## real cutscene": a scene, never a cut to black. The beat files (data/beats/finale_t1.json, finale_t2.json) hold the camera, the bars, the
## hooks and the marks; this node moves the two of them through the real, connected space on those marks, counted in physics ticks.
## Like FinaleMarks, everything lands on its final state when a beat is skipped; a REFUSED beat (headless, a tape without beats, F2 BEATS
## off) never starts a scene here, so the story runs exactly as it did without one.
##
## C1, entering the Hall (fin_enter, mark "travel"): Desire stands at the far end of the nave with its back to him (x 880, intro_back_idle);
##   he walks in to x 420 while the view leaves him and travels the nave to its back; it turns (intro_turn, FinaleMarks), the view comes
##   back to hold both, the name card, control. The fight starts from where the scene leaves them.
## C2, the Hall to the Cloister through the hole (fin_wall, mark "out", from the tick the wall is open):
##   0-24    it tumbles out through the breach and over the Lip in an arc (tumble_out) and hits the deck at x 1480
##   24-33   it skids to x 1540 (crash_skid); the view has gone through the hole with it
##   33-90   it lies still (downed). From tick 40 the hero walks out of the dark Hall onto the Lip and stops at x 1180
##   90-138  it pushes itself up on its long arms (rise_hunger)
##   138-168 its wings carry it up to its hover over the deck (idle): where the fight will find it
## C3, the Cloister to the Fall over the Edge (fin_over):
##   "drag"   it closes its hands on his line and hauls (drag_pull); the rope reels him along the deck toward it
##   "drop"   the Edge tongue shears at its root (only the tongue: the Cloister stays, above them); they tip off it, apart, it on its back
##            below him (fall_back), in slow motion for C3_TIP_F ticks
##   the tilt the view pans down the cliff into the fall box (the beat's pan, 86 ticks, speeding up); the two of them go down with it and
##            stay in the upper third: their path runs on the same curve as the view's
##   "black"  (the old name; nothing is black) the pan has arrived: the room puts him into the fall, and one tick later this node puts both
##            of them, and the view, exactly where the tilt left them, so the pan becomes the scroll with no cut; the tongue's slab is the
##            first foothold under him

const C2_CRASH: Vector2 = Vector2(1480.0, 400.0)  ## where it hits the deck (FINALE_WORLD.md C2 line 6)
const C2_REST_X: float = 1540.0  ## where its skid ends and it rises
const C2_HERO_X: float = 1180.0  ## where he stops on the Lip
const C2_OUT_F: int = 24
const C2_SKID_F: int = 9
## Run 17 C (the lead: "Desire crawls on the deck for ~8 frames"): no `downed` hold (its 8 drawings are a jumble that read as a crawl);
## from the skid it pushes itself up at once (rise_hunger) and its wings lift it while it rises, so it never drags along the deck.
## He walks out of the dark from tick 40, while it rises: the held wide is the two of them in the storm.
const C2_RISE_AT: int = 33
const C2_RISE_F: int = 48
const C2_LIFT_F: int = 36
const C2_LIFT_AT: int = 57  ## the lift starts halfway through the rise
const C2_WALK_AT: int = 40
const C2_ARC_PX: float = 58.0
const C2_WALK: float = 0.5  ## half stick: he walks out, he does not sprint and skid (pass 1)
const C2_NEAR_PX: float = 100.0  ## left further than this from the hole he is put this far from it while the view is outside (unseen)
const C2_WAIT_F: int = 480  ## with control back on the Lip, the fight starts by itself after this long (8 s) if he does not step down

const C1_IT_X: float = 880.0  ## where it stands for the entrance: the far end of the nave, under the rose window
const C1_HERO_X: float = 420.0  ## where his walk in ends: both fit one frame from here
var c1_live: bool = false
var _c1_walking: bool = false

var room: FinaleRoom = null
var c2_t: int = -1  ## ticks since it left the wall (-1: C2 is not running)
var c2_done: bool = false  ## C2 played (or was skipped): Desire is over the deck in plain view, so the old reveal beat is not needed
var _c2_wait: bool = false  ## "out" came before the wall broke: the flight waits for the hole
var _c2_started: bool = false
var _c2_from: Vector2 = Vector2.ZERO
var _walking: bool = false

const C3_TIP_F: int = 26
const C3_TILT_F: int = 86
const C3_HERO_END: Vector2 = Vector2(2976.0, 1070.0)  ## where the room starts him in the fall box (FinaleRoom._enter_box)
const C3_IT_END: Vector2 = Vector2(3126.0, 1150.0)  ## Desire, below him and to the open side
const C3_VIEW_END: Vector2i = Vector2i(3056, 1140)  ## the middle of the view when the tilt arrives (the fall camera's own answer for C3_HERO_END)
var c3_t: int = -1  ## ticks since the tongue sheared (-1: C3 is not running)
var c3_live: bool = false  ## C3 is playing as a scene (the room shears only the tongue then)
var _c3_h0: Vector2 = Vector2.ZERO
var _c3_d0: Vector2 = Vector2.ZERO
var _c3_h1: Vector2 = Vector2.ZERO
var _c3_d1: Vector2 = Vector2.ZERO
var _c3_arrive: int = 0  ## 1: the room has just put him in the box; fix both on the next tick
const C3_KEEP_PX: float = 64.0  ## session 3 (critic B3: "the hero out of frame"): the rope never reels him onto its chest: he is let go this far short of it and stands there, in plain view, through the haul and the break
var _c3_guard: bool = false


static func of(r: FinaleRoom) -> FinaleScenes:
	var s: FinaleScenes = r.get_node_or_null(^"FinaleScenes") as FinaleScenes
	if s == null:
		s = FinaleScenes.new()
		s.name = "FinaleScenes"
		s.room = r
		s.process_physics_priority = -30  # before the hero: a walk it asks for is read on this same tick
		r.add_child(s)
		Beats.finished.connect(s._on_finished)
	return s


func _exit_tree() -> void:
	if Beats.finished.is_connected(_on_finished):
		Beats.finished.disconnect(_on_finished)
	if room != null and is_instance_valid(room.hero):
		room.hero.input.scene_move_x = 0.0


func _place(p: Vector2) -> void:
	var d: DesireFinale = room.desire
	d.set(&"_fx", p.x)
	d.set(&"_fy", p.y)
	d.global_position = p.round()


func _face(dir: int) -> void:
	room.desire.facing = dir
	room.desire.visual.set_flipped(dir < 0)


func _play(clip: StringName, fallback: StringName) -> void:
	var v: DesireVisual = room.desire.visual
	v.play(clip if v.has_anim(clip) else fallback)


## Run 17 C: the first of `clips` the sheet has (lane B names its cutscene clips as it draws them), else `fallback`.
func _play_any(clips: Array[StringName], fallback: StringName) -> void:
	var v: DesireVisual = room.desire.visual
	for c: StringName in clips:
		if v.has_anim(c):
			v.play(c)
			return
	v.play(fallback)


func hover_y() -> float:
	return float(FinaleRoom.LEDGE_Y) - float(room.desire.call(&"_hover_px"))


# ------------------------------------------------------------------ C1
## The entrance has just begun to play: Desire is at the far end of the nave with its back to him BEFORE the first frame (pass 1: it
## stood near him, facing him, for the first 45 ticks and then was gone).
func c1_place() -> void:
	c1_live = true
	_place(Vector2(C1_IT_X, FinaleRoom.FLOOR_Y))
	FinaleMarks.of(room).call(&"_turn_away")


func c1_begin() -> void:
	if Beats.canon(Beats.current()) != &"finale_intro":
		return
	if not c1_live:
		c1_place()
	_c1_walking = true


func _c1_tick() -> void:
	var h: Hero = room.hero
	if h.global_position.x < C1_HERO_X:
		h.input.scene_move_x = C2_WALK
	else:
		h.input.scene_move_x = 0.0
		_c1_walking = false


func _c1_settle() -> void:
	c1_live = false
	_c1_walking = false
	var h: Hero = room.hero
	h.input.scene_move_x = 0.0
	if h.global_position.x < C1_HERO_X - 2.0:
		h.global_position = Vector2(C1_HERO_X, FinaleRoom.FLOOR_Y)
		h.velocity = Vector2.ZERO
	h.facing = 1
	if is_instance_valid(room.desire):
		_place(Vector2(C1_IT_X, FinaleRoom.FLOOR_Y))


# ------------------------------------------------------------------ Run 19 B: drawn shots built ahead (no hitch at a cut)
var _prep_drop: bool = false
var _prep_end: bool = false


func _prepare_shots() -> void:
	if Bridge.playing:
		return
	# built inside cutscenes (their own hitch is hidden there): the drop during the walk out to the Cloister, the ride and the Bottom during
	# the edge's cutscene (or the Fall's start on a checkpoint jump)
	if not _prep_drop and room.stage in [&"walk", &"ledge"] and DropShot.on():
		_prep_drop = true
		DropShot.prepare(get_tree())
	if not _prep_end and room.stage in [&"t2", &"fall"]:
		_prep_end = true
		if RideShot.on():
			RideShot.prepare(get_tree())
		if EndingShot.on():
			EndingShot.prepare(get_tree(), room)


# ------------------------------------------------------------------ C2
## The beat's "out" mark. Only a beat that is really playing starts the scene.
func c2_begin() -> void:
	if c2_t >= 0 or c2_done or Beats.canon(Beats.current()) != &"finale_t1":
		return
	c2_t = 0
	_c2_wait = true
	_c2_started = true


func _c2_tick() -> void:
	var d: DesireFinale = room.desire
	if not is_instance_valid(d):
		c2_t = -1
		return
	if _c2_wait:
		if not room.dressing.breached:
			return  # cause before effect: nothing leaves through a wall that is still whole
		_c2_wait = false
		var marks: FinaleMarks = FinaleMarks.of(room)
		marks.set(&"_out_t", -1)  # the old flight along the walk is replaced by this one
		_c2_from = d.global_position
		d.visible = true
		if FinaleTransform.on():
			_face(1)  # Run 20 C (R10): the tall form glides out over the Lip to the deck, still whole (it transforms there)
			_play(&"p1_drift", &"drift")
		else:
			_face(-1)  # blown backward: it still faces him as it goes
			_play(&"tumble_out", &"tumble")
	c2_t += 1
	if FinaleTransform.on():
		_c2_outside_tick(d)
		return
	if c2_t <= C2_OUT_F:
		var u: float = float(c2_t) / float(C2_OUT_F)
		var p: Vector2 = _c2_from.lerp(C2_CRASH, u)
		p.y -= C2_ARC_PX * sin(u * PI)
		_place(p)
		if c2_t == C2_OUT_F:
			_play(&"crash_skid", &"tumble")
			room.cam.add_trauma(&"land", Vector2.DOWN)
	elif c2_t <= C2_OUT_F + C2_SKID_F:
		var k: float = float(c2_t - C2_OUT_F) / float(C2_SKID_F)
		_place(Vector2(lerpf(C2_CRASH.x, C2_REST_X, 1.0 - (1.0 - k) * (1.0 - k)), C2_CRASH.y))
		if c2_t == C2_OUT_F + C2_SKID_F:
			_play(&"rise_hunger", &"idle")
	if c2_t == C2_RISE_AT + C2_RISE_F + 1:
		_play(&"m_idle" if DesireVisual.form_lock_on() else &"idle", &"idle")  # Run 19 B: the Hunger crouches on the deck (the hover was the tall form)
		room.cam.set_boss_focus(d, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # pass 1: the view's way home holds both of them (it was half out of frame)
	if c2_t > C2_LIFT_AT and c2_t <= C2_LIFT_AT + C2_LIFT_F and not DesireVisual.form_lock_on():  # Run 19 B: the monster stays on the deck
		var a: float = float(c2_t - C2_LIFT_AT) / float(C2_LIFT_F)
		_place(Vector2(C2_REST_X, lerpf(C2_CRASH.y, hover_y(), a * a * (3.0 - 2.0 * a))))
	# the hero: out of the dark, onto the Lip
	var h: Hero = room.hero
	if c2_t == C2_WALK_AT:
		var hole_x: float = FinaleRoom.BREACH.position.x
		var view_left: float = room.cam.get_screen_center_position().x - 320.0
		if h.global_position.x < hole_x - C2_NEAR_PX and h.global_position.x < view_left - 12.0:
			h.global_position = Vector2(minf(hole_x - C2_NEAR_PX, view_left - 12.0), FinaleRoom.FLOOR_Y)  # unseen: the view is outside
			h.velocity = Vector2.ZERO
		_walking = true
	if _walking:
		if h.global_position.x < C2_HERO_X:
			h.input.scene_move_x = C2_WALK
		else:
			h.input.scene_move_x = 0.0
			h.facing = 1
			_walking = false
	if c2_t >= maxi(C2_RISE_AT + C2_RISE_F, C2_LIFT_AT + C2_LIFT_F) and not _walking:
		c2_t = -1
		c2_done = true


## Run 20 C (R10): the outside order's C2: the tall form glides out over the Lip and comes down on the deck at C2_REST_X (eased, a gentle
## arc), turns to face the hole, and waits there (its tall idle) while he walks out of the dark onto the Lip; the beat's "transform_out"
## mark then transforms it where it stands.
const C2_GLIDE_F: int = 46


func _c2_outside_tick(d: DesireFinale) -> void:
	if c2_t <= C2_GLIDE_F:
		var u: float = float(c2_t) / float(C2_GLIDE_F)
		var e: float = 1.0 - (1.0 - u) * (1.0 - u)
		var to: Vector2 = Vector2(C2_REST_X, C2_CRASH.y)
		var p: Vector2 = _c2_from.lerp(to, e)
		p.y -= 40.0 * sin(u * PI)
		_place(p)
		if c2_t == C2_GLIDE_F:
			_face(-1)  # it turns back to the hole: to him
			_play(&"p1_idle", &"idle")
	elif FinaleTransform.of(room).deferred:
		# Run 20 C (critic B1: "it waits in one pose ~2 s"): while it waits for him it hovers, a slow 3 px breath (whole pixels)
		_place(Vector2(C2_REST_X, C2_CRASH.y - 3.0 - roundf(3.0 * sin(float(c2_t) * 0.1))))
	var h: Hero = room.hero
	if c2_t == C2_WALK_AT:
		var hole_x: float = FinaleRoom.BREACH.position.x
		var view_left: float = room.cam.get_screen_center_position().x - 320.0
		if h.global_position.x < hole_x - C2_NEAR_PX and h.global_position.x < view_left - 12.0:
			h.global_position = Vector2(minf(hole_x - C2_NEAR_PX, view_left - 12.0), FinaleRoom.FLOOR_Y)
			h.velocity = Vector2.ZERO
		_walking = true
	if _walking:
		if h.global_position.x < C2_HERO_X:
			h.input.scene_move_x = C2_WALK
		else:
			h.input.scene_move_x = 0.0
			h.facing = 1
			_walking = false
	if c2_t >= C2_GLIDE_F and c2_t > C2_WALK_AT and not _walking:
		c2_t = -1
		c2_done = true


## The beat ended (played out or skipped): everything is where the scene leaves it.
func _c2_settle() -> void:
	var d: DesireFinale = room.desire
	var marks: FinaleMarks = FinaleMarks.of(room)
	if not room.dressing.breached:
		marks.call(&"_hit_wall")
	marks.set(&"_fly_t", -1)
	marks.set(&"_out_t", -1)
	c2_t = -1
	_c2_wait = false
	_walking = false
	c2_done = true
	var h: Hero = room.hero
	h.input.scene_move_x = 0.0
	if h.global_position.x < C2_HERO_X - 2.0:
		h.global_position = Vector2(C2_HERO_X, FinaleRoom.FLOOR_Y)
		h.velocity = Vector2.ZERO
	h.facing = 1
	if is_instance_valid(d):
		d.visible = true
		_face(-1)
		var ft: FinaleTransform = room.get_node_or_null(^"FinaleTransform") as FinaleTransform
		if ft != null:
			ft.deferred = false  # Run 20 C (R10): a skipped beat lands transformed (the monster on the deck)
		_play(&"m_idle" if DesireVisual.form_lock_on() else &"idle", &"idle")
		_place(Vector2(C2_REST_X, C2_CRASH.y if DesireVisual.form_lock_on() else hover_y()))  # Run 19 B: the monster crouches on the deck
	room.cam.set_boss_focus(d, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # the walk's view holds both of them from the Lip


# ------------------------------------------------------------------ C3
func c3_playing() -> bool:
	return Beats.canon(Beats.current()) == &"finale_t2"


func c3_start() -> void:
	if c3_playing():
		c3_live = true
		_c3_guard = true
		if ChaseShot.on() and is_instance_valid(room.desire):
			room.desire.visible = false  # Run 20 C: the drawn chase covers the world; its world drawing (frozen under it) is hidden (the Fall shows it again)


func c3_hand() -> void:
	if c3_playing():
		_face(-1 if room.hero.global_position.x < room.desire.global_position.x else 1)
		if FinaleTransform.grab_on() and room.desire.visual.has_anim(&"c3_grab"):
			_c3_grab_begin()  # Run 18 B (GG: no hooks in phase 2): its claw closes on HIM, not on a line
			return
		_play_any([&"hooked_in", &"hand_close_line"], &"idle")  # the hook bites its chest (lane B's hooked_in, Run 17), else its hand on his line


## Run 18 B: the grab. He is taken out of his own physics and hangs from its closing claw (his flail drawings), held at the claw's socket
## every tick, a few px in front of its fingers (never inside its body); the haul then carries both of them to the Edge's lip.
var grab_t: int = -1  ## ticks since the claw closed on him (-1: no grab) (tests)
var _hauling: bool = false
const C3_HAUL_PX: float = 1.5  ## it backs toward the Edge this fast while it hauls
const C3_HOLD_OFF: Vector2 = Vector2(10.0, 30.0)  ## his feet from the claw: in front of it (x, toward him) and below it (his chest in the claw)


func _c3_grab_begin() -> void:
	var h: Hero = room.hero
	if h.state == &"grapple":
		h.grapple.cancel(&"finale")
		h.leave_grapple()
	h.set_physics_process(false)
	h.velocity = Vector2.ZERO
	h._set_move_state(&"push_flail_loop")
	_play(&"c3_grab", &"idle")
	grab_t = 0
	_c3_guard = false


func _c3_grab_tick() -> void:
	var h: Hero = room.hero
	var d: DesireFinale = room.desire
	grab_t += 1
	if _hauling:
		var lip: float = float(FinaleRoom.LEDGE_END) - 30.0
		if d.global_position.x < lip:
			_place(d.global_position + Vector2(C3_HAUL_PX, 0.0))
	var claw: Vector2 = d.visual.socket(&"hand_r")
	var toward: float = signf(h.global_position.x - d.global_position.x) if absf(h.global_position.x - d.global_position.x) > 1.0 else -1.0
	var want: Vector2 = claw + Vector2(toward * C3_HOLD_OFF.x, C3_HOLD_OFF.y)
	var u: float = clampf(float(grab_t) / 8.0, 0.0, 1.0)  # the claw closes in 8 ticks: he is pulled the last px into it, not snapped
	h.global_position = h.global_position.lerp(want, u).round()
	if h.has_method(&"_update_anim"):
		h.call(&"_update_anim")


func _c3_guard_tick() -> void:
	var h: Hero = room.hero
	var d: DesireFinale = room.desire
	if absf(h.global_position.x - d.global_position.x) <= C3_KEEP_PX and h.state == &"grapple":
		h.grapple.cancel(&"finale")
		h.leave_grapple()
		h.velocity = Vector2.ZERO
		h.facing = 1 if d.global_position.x > h.global_position.x else -1
		_c3_guard = false


func c3_drag() -> void:
	if not c3_playing():
		return
	c3_live = true
	var d: DesireFinale = room.desire
	_face(-1 if room.hero.global_position.x < d.global_position.x else 1)
	if grab_t >= 0:
		_hauling = true
		_play(&"c3_haul", &"idle")  # Run 18 B: it backs to the Edge, hauling him by the body
		return
	_play_any([&"hooked_drag", &"drag_pull"], &"idle")  # Run 17: lane B's hooked_drag first (it is dragged by the chest), else drag_pull


## The beat's "drop" mark: from the next tick on this node carries both of them (the room cancels the rope on this same mark).
func c3_tip() -> void:
	if not c3_playing():
		return
	c3_live = true
	c3_t = 0
	grab_t = -1  # Run 18 B: it lets go as the tongue shears; the tip carries both of them apart
	_hauling = false
	# the view may now leave the Cloister downward: its limits take in the shaft and the fall box until the room sets the fall's own
	room._view(Rect2(FinaleRoom.CLOISTER_VIEW.position, Vector2(FinaleRoom.FALL_VIEW.end.x, FinaleRoom.FALL_VIEW.end.y) - FinaleRoom.CLOISTER_VIEW.position))


func _c3_take(h: Hero) -> void:
	h.set_physics_process(false)
	h.velocity = Vector2.ZERO
	h._set_move_state(&"fall_tumble")
	_c3_h0 = h.global_position
	_c3_d0 = room.desire.global_position
	_play(&"fall_back", &"tumble")


func _c3_tick() -> void:
	var h: Hero = room.hero
	var d: DesireFinale = room.desire
	if c3_t == 0:
		_c3_take(h)
	c3_t += 1
	if c3_t <= C3_TIP_F:
		# off the tongue, apart: he drifts out over the void and starts to drop; it goes first, on its back
		var t: float = float(c3_t)
		# pass 1: the rope had reeled him onto its chest and they fell as one lump: it goes first and further, he hangs back above it
		h.global_position = (_c3_h0 + Vector2(-0.5 * t, -0.9 * t + 0.05 * t * t)).round()
		_place(_c3_d0 + Vector2(2.6 * t, 0.13 * t * t))
		_c3_h1 = h.global_position
		_c3_d1 = d.global_position
	elif c3_t <= C3_TIP_F + C3_TILT_F:
		var u: float = float(c3_t - C3_TIP_F) / float(C3_TILT_F)
		var e: float = u * u  # the view's own "in" ease: they hold their place on the screen while the cliff streams up
		h.global_position = _c3_h1.lerp(C3_HERO_END, e).round()
		_place(_c3_d1.lerp(C3_IT_END, e))
	if h.has_method(&"_update_anim"):
		h.call(&"_update_anim")


## One tick after the room put him into the box: both of them and the view are exactly where the tilt left them.
func _c3_land_in_box() -> void:
	var h: Hero = room.hero
	c3_t = -1
	h.set_physics_process(true)
	h.global_position = C3_HERO_END
	h.velocity = Vector2.ZERO
	_place(C3_IT_END)
	_play(&"fall_back", &"tumble")
	room.cam.set(&"_x", C3_VIEW_END.x)
	room.cam.set(&"_y", C3_VIEW_END.y)
	room.field.add_piece(&"slab", Vector2(C3_HERO_END.x - 48.0, C3_HERO_END.y + 60.0), 96)  # the tongue's slab: the first foothold under him


func _c3_settle() -> void:
	grab_t = -1
	_hauling = false
	var played: bool = c3_live and room.stage == &"fall"
	c3_t = -1
	c3_live = false
	_c3_guard = false
	_c3_arrive = 0
	if played and is_instance_valid(room.desire):
		_place(C3_IT_END)  # the fight finds it where the tilt left it (the room's own start point is 200 px away: a pop)
	if is_instance_valid(room.hero) and not room.hero.is_physics_processing() and room.stage != &"ending":
		room.hero.set_physics_process(true)


## Run 17 C (Build 2 critic: "Desire freezes about 2 s" in C2; lane B): its drawing only advances inside its own tick, which some beat
## steps stop. While a finale scene plays, a tick in which Desire did not tick itself advances its drawing here (never during the beat's own
## freeze hold, never twice, never a drawing a MoveRunner drives), so it animates through C1-C4.
const SCENE_BEATS: Array[StringName] = [&"finale_intro", &"finale_t1", &"finale_t2", &"finale_freeze", &"finale_kill", &"finale_spare", &"finale_landing"]
var _last_frame_n: int = -1
var visual_ticks: int = 0  ## tests: ticks this node advanced its drawing


func _keep_animating() -> void:
	var d: DesireFinale = room.desire
	if not is_instance_valid(d):
		return
	var n: int = int(d.get(&"frame_n"))
	var playing: bool = Beats.canon(Beats.current()) in SCENE_BEATS
	var self_ticks: bool = d.visual.form == &"true" and not d.is_physics_processing()  # DesireVisual ticks the true form itself then
	if playing and n == _last_frame_n and d.visible and not d.visual.driven and not self_ticks and int(Beats.get(&"_freeze_left")) <= 0:
		d.visual.tick()
		visual_ticks += 1
	_last_frame_n = n


func _physics_process(_delta: float) -> void:
	if room == null:
		return
	_prepare_shots()
	_keep_animating()
	if _c1_walking:
		_c1_tick()
	if c2_t >= 0:
		_c2_tick()
	if _c3_guard:
		_c3_guard_tick()
	if grab_t >= 0 and c3_t < 0:
		_c3_grab_tick()
	if _c3_arrive > 0:
		_c3_arrive = 0
		_c3_land_in_box()
	elif c3_t >= 0:
		_c3_tick()


func on_mark(id: StringName, mark: StringName) -> void:
	match id:
		&"finale_intro":
			if mark == &"travel":
				c1_begin()
		&"finale_t1":
			match mark:
				&"out":
					c2_begin()
				&"lightning":
					room.sky_lightning()
		&"finale_t2":
			match mark:
				&"start":
					c3_start()
				&"hand":
					c3_hand()
				&"drag":
					c3_drag()
				&"drop":
					c3_tip()
				&"black":
					if c3_live and c3_t >= 0:
						_c3_arrive = 1


func _on_finished(id: StringName, _skipped: bool) -> void:
	if room == null:
		return
	match Beats.canon(id):
		&"finale_intro":
			if c1_live:
				_c1_settle()
		&"finale_t1":
			if _c2_started:
				_c2_started = false
				_c2_settle()
		&"finale_t2":
			if c3_live:
				_c3_settle()
