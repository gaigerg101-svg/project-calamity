extends StorySpar
## Run 28 O, beats 3-4 (docs/goal28/OPENING.md): the town at dusk, PLAYABLE, then the spar with Seren in its square (no cut). He walks in
## from the left (run and jump only), past 2-3 villagers and the Cairnspire notice (each says its line once as he passes), to Seren's
## square; the ring closes and the spar is the tutorial, empty-handed: MOVE, JUMP, COMBO, AIR ATTACK as drawn key caps, each done on
## its first success (lane F's rules: data/story/spar.json "lessons" + SerenSpar.lesson_done when they exist; the fallbacks below
## meanwhile). No parry lesson, no gold, no pick: at his 1 HP she stops ("Enough. Take my hand."), and after the last lesson ink closes
## into the evening. Lane W's town (rooms/story/spaces/town.tscn: HeroSpot = the square, SerenSpot, Villager1-3, Notice) when it lands;
## Run 27's street meanwhile. rooms/story/street.gd (this script's base) is R28 ROUTE OFF, unchanged.

const TOWN_SPACE: String = "res://rooms/story/spaces/town.tscn"
const SPAR_SCRIPT: String = "res://game/npc/seren_spar.gd"
const DEFAULT_LESSONS: Array[String] = ["move", "jump", "combo", "air_attack"]
const NEAR_PX: float = 26.0
const VILLAGERS: Array = [["town_v1", "Villager1", 60.0], ["town_v2", "Villager2", 120.0], ["town_v3", "Villager3", 190.0]]
const END_HOLD_F: int = 40  ## after the last lesson (or her stop) and its line: this long, then the ink

var lessons: Array[String] = []
var villagers: Array[Node2D] = []
var passed: Array[String] = []  ## the town's lines said as he walked (tests)
var ended: bool = false
var _lesson_api: Script = null
var _hits_last: int = 0
var _notice_x: float = 230.0
var _end_f: int = 0
## Run 30 S (R30 FIRST ACT): the town is a walk. Seren goes ahead toward the gate to the training ground, waiting where she stands in
## nobody's way (never on a resident or a door), and the town ends at its right edge with her walking out first (no spar here).
var r30: bool = false
var _r30_out: bool = false
var _r30_out_f: int = 0
var _exit_x: float = 0.0
const R30_LEAD_PX: float = 110.0  ## how far ahead of him she walks
const R30_CLEAR_PX: float = 30.0  ## she never waits closer than this to a resident, the notice or a door


func _ready() -> void:
	if keys != null and not keys.is_inside_tree():
		keys.free()  # the base's default prompt (never added): freed, not orphaned
	keys = StoryKeyPrompt.new()
	super()
	var raw: Variant = data.get("lessons", null)
	if _lesson_api_has(&"lessons"):
		raw = load(SPAR_SCRIPT).call(&"lessons")  # lane F: spar.json "r28".lessons
	lessons.clear()
	if raw is Array and not (raw as Array).is_empty():
		for v: Variant in raw as Array:
			lessons.append(str(v))
	else:
		lessons.assign(DEFAULT_LESSONS)
	if ResourceLoader.exists(SPAR_SCRIPT):
		var s: Script = load(SPAR_SCRIPT) as Script
		for m: Dictionary in s.get_script_method_list():
			if str(m.get("name", "")) == "lesson_done":
				_lesson_api = s
				break
	if StoryInk.up():  # the critic: the iris opens on him (he walks in from the street's left end)
		StoryInk.focus_open = Vector2(clampf(hero.global_position.x, 30.0, 610.0), 290.0)
	if Story.scale28():
		ContactShadow.attach(hero, 16)  # SCALE.md: a contact shadow under every standing figure
		ContactShadow.attach(seren, 16)
	if walk_in:
		for v: Array in VILLAGERS:
			var x: float = _marker_x(StringName(String(v[1])), float(v[2]))
			var n: Node2D = _villager(String(v[1]), x)
			n.set_meta(&"line", String(v[0]))
			villagers.append(n)
		_notice_x = _marker_x(&"Notice", _notice_x)
	r30 = walk_in and Story.route30()
	if r30:
		_exit_x = _marker_x(&"Exit", room_w - 28.0)
		seren.guide_to(seren.global_position.x)
		_r30_lines_f = 50
		_r30_talk()
		# R60O begin
		if R60Scope.opening():
			_r60_town()
		# R60O end
	# R56 begin
	R56Places.apply(self, "town")  # Run 56 lead: the ONE first-minutes hook (lane B's bands, lane T's lessons, lane A's motion), after the space, the hero and the people are built; rows OFF = nothing is added
	# R56 end


var talk: Talk = null
## Run 30 (talk to the town): each resident's lines, and the notice read on Interact.
const R30_TALK: Dictionary = {"Villager1": ["town_v1", "town_v1b"], "Villager2": ["town_v2", "town_v2b"], "Villager3": ["town_v3", "town_v3b"], "Villager4": ["town_v4"]}


func _r30_talk() -> void:
	talk = Talk.attach(self, hero, func(id: String, who: Node2D) -> void: _say(id, who))
	if villagers.size() < 4:
		var x4: float = _marker_x(&"Villager4", _notice_x + 70.0)
		var n4: Node2D = _villager("Villager4", r30_clear_x(x4) if not space or space.find_child("Villager4", true, false) == null else x4)
		villagers.append(n4)
	for n: Node2D in villagers:
		var ls: Array[String] = []
		ls.assign(R30_TALK.get(String(n.name), []) as Array)
		talk.add(n, ls)
	var notice: Node2D = Node2D.new()
	notice.name = "NoticeSpot"
	add_child(notice)
	notice.global_position = Vector2(_notice_x, floor_y)
	var nl: Array[String] = ["town_notice"]
	talk.add(notice, nl)


var _r30_lines_f: int = -1
var _r30_lines_f_wait: int = 0


## Where Seren may wait: `x` pushed off any resident, the notice and the doors (markers named Door*) by R30_CLEAR_PX.
func r30_clear_x(x: float) -> float:
	var blocks: Array[float] = [_notice_x]
	for n: Node2D in villagers:
		blocks.append(n.global_position.x)
	if space != null:
		for m: Node in space.find_children("Door*", "Node2D", true, false):
			blocks.append((m as Node2D).global_position.x)
	for i: int in 3:
		for b: float in blocks:
			if absf(x - b) < R30_CLEAR_PX:
				x = b + R30_CLEAR_PX  # always forward (toward the gate): she never steps back into his way
	return clampf(x, 0.0, _exit_x - 8.0)


func _town_walk30() -> void:
	if _r30_lines_f > 0:
		_r30_lines_f -= 1
		var sx: float = seren.get_global_transform_with_canvas().origin.x
		var edge: bool = (sx < 64.0 or sx > 520.0 or absf(seren.global_position.x - hero.global_position.x) > 160.0) if StoryScene.leaves_on() else (sx < 40.0 or sx > 600.0)
		if _r30_lines_f == 0 and edge and (_r30_lines_f_wait < 900 or not StoryScene.leaves_on()):  # Run 31 S (GG 02): she says it beside him, not from the screen's edge
			_r30_lines_f_wait += 1
			_r30_lines_f = 1  # (GG live: her line sat jammed at the screen's edge) it waits until she is on screen
		elif _r30_lines_f == 0 and not edge:
			_say("town_seren_1", seren)
		# Run 32 S (person-pace pass: after the 15 s wait her line typed over Old Tam at the screen's edge, Seren off it): she never
		# speaks from off the screen; past the wait the line is simply not said
	if _r30_out:
		_r30_out_f += 1
		seren.guide_to(room_w + 40.0)
		var gone: bool = not StoryScene.leaves_on() or seren.get_global_transform_with_canvas().origin.x > 660.0 or _r30_out_f >= 360
		if _r30_out_f >= 70 and gone and not _done_emitted:  # Run 31 S: the ink waits until she is off the screen
			_done_emitted = true
			var tree: SceneTree = get_tree()
			StoryInk.focus_close = (hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)).round()
			StoryInk.close(tree, 36, func() -> void: Story.next(tree, &"town"), 16)  # a short open on the yard (no wedge over its first frame)
		return
	var hx: float = hero.global_position.x
	if StoryScene.leaves_on() and StoryLines.busy() and StoryLines.current != null and StoryLines.current.speaker == seren:
		seren.guide_to(seren.global_position.x)  # Run 31 S (GG 02): she stands while she talks, so her words stay by her on screen
		return
	seren.guide_to(r30_clear_x(maxf(seren.guide_x if not is_nan(seren.guide_x) else seren.global_position.x, minf(hx + R30_LEAD_PX, _exit_x - 8.0))))
	if hx >= _exit_x - 30.0:
		# R60O begin
		if _r60:
			_r60_exit()
			return
		# R60O end
		_r30_out = true
		hero.input.set_lock(INPUT_LOCK, true)
		hero.input.scene_move_x = 0.55  # he follows her out through the gate


## Lane F's R28 Seren (spar.json "r28".seren: a red dodge tell, never gold, no guard): set before she enters the tree.
func _prepare_seren(s: Node) -> void:
	if &"r28" in s:
		s.set(&"r28", true)


static func _lesson_api_has(m: StringName) -> bool:
	if not ResourceLoader.exists(SPAR_SCRIPT):
		return false
	for d: Dictionary in (load(SPAR_SCRIPT) as Script).get_script_method_list():
		if StringName(str(d.get("name", ""))) == m:
			return true
	return false


func _build_space() -> void:
	if ResourceLoader.exists(TOWN_SPACE):
		space = (load(TOWN_SPACE) as PackedScene).instantiate() as Node2D
		if space != null:
			space.name = "Space"
			add_child(space)
			move_child(space, 0)
			floor_y = float(space.get_meta(&"floor_y", 320))
			room_w = float(space.get_meta(&"room_w", 1280))
			var rl: Node2D = space.find_child("RingL", true, false) as Node2D
			var rr: Node2D = space.find_child("RingR", true, false) as Node2D
			if rl != null and rr != null:
				data["ring"] = [rl.global_position.x, rr.global_position.x]  # the town's square (lane W's markers), not the street's numbers
			return
	super()


## Lane F's villager drawing (game/npc/villager_<n>.tscn) when it exists, else a stand-in of the same shape.
func _villager(marker: String, x: float) -> Node2D:
	var p: String = "res://game/npc/%s.tscn" % marker.to_lower()
	var n: Node2D = null
	if ResourceLoader.exists(p):
		n = (load(p) as PackedScene).instantiate() as Node2D
	else:
		var si: StoryScene._StandIn = StoryScene._StandIn.new()
		si.tall = 44.0
		si.tint = Color("766c98")
		n = si
	n.name = marker
	add_child(n)
	move_child(n, hero.get_index())
	n.global_position = Vector2(roundf(x), floor_y)
	if Story.scale28():
		ContactShadow.attach(n, 16)
	if n.has_method(&"face"):
		n.call(&"face", -1)
	return n


func _physics_process(d: float) -> void:
	if stage == &"open" and walk_in and not _ring_built:
		stage_f += 1
		_keep_eye_dark()
		_hide_hud()
		_town_walk()
		return
	super(d)
	if stage == &"end":
		_tick_end()


## He walks the street himself (a walk's bot: his own run, locked); each villager and the notice say their line once as he passes.
func _town_walk() -> void:
	hero.input.set_lock(INPUT_LOCK, Story.botting())
	if Story.botting():
		hero.input.scene_move_x = 0.0 if _line_busy() else 0.55
		# R60O begin
		if _r60:
			_r60_bot()
		# R60O end
	var hx: float = hero.global_position.x
	if r30:
		_town_walk30()
		return
	if not _line_busy():
		for n: Node2D in villagers:
			var id: String = str(n.get_meta(&"line", ""))
			if id != "" and not passed.has(id) and absf(hx - n.global_position.x) <= NEAR_PX:
				passed.append(id)
				_say(id, n)
				if n.has_method(&"has_clip") and bool(n.call(&"has_clip", &"gesture")):
					n.call(&"play", &"gesture")  # lane F's villager drawings: their one gesture on their line
				return
		if not passed.has("town_notice") and absf(hx - _notice_x) <= NEAR_PX:
			passed.append("town_notice")
			_say("town_notice", hero)
			return
	if hx >= _spot_x:
		hero.input.scene_move_x = 0.0
		hero.input.set_lock(INPUT_LOCK, true)
		_build_ring()
		stage_f = 0


# ------------------------------------------------------------------ the lessons (empty-handed)
func _next_lesson() -> void:
	lesson += 1
	if lesson >= lessons.size():
		_awaken()
		return
	var id: String = lessons[lesson]
	keys.show_lesson(id)
	_start_x = hero.global_position.x
	_hits0 = seren.hits_taken + seren.blocked_hits
	_hits_last = _hits0
	seren.mode = &"spar" if id == "air_attack" else &"wait"
	_set_stage(&"lesson")


func _lesson_tick() -> void:
	var id: String = lessons[lesson]
	if _lesson_ok(id):
		_lesson_done(id)
		return
	if hero.hp <= 1 and not stopped:
		_spar_stop()
		return
	if stage_f >= int(data.get("lesson_max_f", 900)):
		_lesson_done(id)  # never blocks: shown long enough, on to the next


## Lane F's rule when it exists (SerenSpar.lesson_done(id, hero, spar)), else: MOVE = walked move_px; JUMP = left the floor; COMBO =
## three blows landed on her; AIR ATTACK = a blow landed while in the air.
func _lesson_ok(id: String) -> bool:
	if _lesson_api != null:
		return bool(_lesson_api.call(&"lesson_done", id, hero, self))
	var hits: int = seren.hits_taken + seren.blocked_hits
	var landed: bool = hits > _hits_last
	_hits_last = hits
	match id:
		"move":
			return absf(hero.global_position.x - _start_x) >= float(data.get("move_px", 40))
		"jump":
			return not hero.is_on_floor()
		"combo":
			return hits - _hits0 >= 3
		"air_attack":
			return landed and not hero.is_on_floor()
	return false


func _lesson_done(id: String) -> void:
	lessons_done.append(id)
	keys.clear()
	if lesson >= lessons.size() - 1:
		_awaken()
		return
	_set_stage(&"gap")


## R28: no awakening here (it is the fall's): the spar ends, she lowers the blade, ink into the evening.
func _awaken() -> void:
	if ended:
		return
	ended = true
	keys.clear()
	if seren != null and seren.mode != &"stop":
		seren.stop_spar()
	hero.input.set_lock(INPUT_LOCK, true)
	hero.input.scene_move_x = 0.0
	if not stopped:
		seren.face_hero()
		seren.pose(&"offer_hand")
		_say("spar_stop", seren)
	_end_f = 0
	_set_stage(&"end")


func _tick_end() -> void:
	_end_f += 1
	if not StoryLines.typed() and _end_f < 600:  # (the critic: ~1.7 s frozen under her line: close once it is typed + a short beat)
		return
	if _end_f < END_HOLD_F or _done_emitted:
		return
	_done_emitted = true
	var tree: SceneTree = get_tree()
	StoryInk.focus_close = (hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)).round()  # on him
	StoryInk.close(tree, 48, func() -> void: Story.next(tree, &"town"), 40)


## The walkthrough's seam (every tick while the town is current): the four lessons the way a player does them. Deterministic.
func bot_tick(_bot: Node = null) -> void:
	for a: StringName in [&"attack_a", &"jump"]:
		_bot_hold(a, false)  # taps: pressed one tick
	if hero == null or seren == null or stage != &"lesson" or lesson < 0 or lesson >= lessons.size():
		_bot_hold(&"move_left", false)
		_bot_hold(&"move_right", false)
		return
	var dx: float = seren.global_position.x - hero.global_position.x
	var toward: StringName = &"move_right" if dx > 0.0 else &"move_left"
	var away: StringName = &"move_left" if dx > 0.0 else &"move_right"
	_bot_hold(away, false)
	match lessons[lesson]:
		"move":
			_bot_hold(toward, true)  # until the lesson is done (the walk's stuck check: never stand still in a lesson)
		"jump":
			_bot_hold(toward, false)
			if stage_f % 30 == 10:
				_bot_hold(&"jump", true)
		"combo":
			_bot_hold(toward, absf(dx) > 34.0)
			if absf(dx) <= 40.0 and stage_f % 14 == 0:
				_bot_hold(&"attack_a", true)
		"air_attack":
			_bot_hold(toward, absf(dx) > 30.0)
			if absf(dx) <= 46.0:
				if hero.is_on_floor() and stage_f % 40 == 0:
					_bot_hold(&"jump", true)
				elif not hero.is_on_floor() and stage_f % 6 == 0:
					_bot_hold(&"attack_a", true)


# R60O begin
## Run 60 O (STORY > R60 OPENING, docs/goal60/OPENING_PAPER.md section 1; the lead's ruling 1): the town is a walk-through he is never frozen
## in: Seren's `town_seren_1` is on Q beside her (opt-in, like every resident and the notice), and at the gate the ink closes on him as he walks
## out (no lock, no wait for her to leave the screen). A walk's bot holds the way at a person's full run and reads nothing unless it is the
## reader walk (Story.bot_reads_all). OFF = the Run 59 town exactly. Lines: docs/goal60/LINES_MOVED.md.
var _r60: bool = false
var _r60_f: int = 0


func _r60_town() -> void:
	_r60 = true
	R60Chevron.show_over.call_deferred(hero)  # the readers: "which of the tiny figures is ME?" (3 s, opal)
	_r30_lines_f = -1  # her line is not said by itself
	if talk != null and seren != null:
		var sl: Array[String] = ["town_seren_1"]
		talk.add(seren, sl)


func _r60_bot() -> void:
	_r60_f += 1
	if _r60_f % 30 == 1:
		for c: Node in get_children():
			if c is Talk:
				(c as Talk).set_physics_process(Story.bot_reads_all)
	if not Story.bot_reads_all:
		hero.input.scene_move_x = 0.0 if _r60_f < 15 else 1.0  # a person's 250 ms, then the way to the gate at a run


func _r60_exit() -> void:
	if _done_emitted:
		return
	_done_emitted = true
	if StoryLines.busy():
		StoryLines.skip()  # an opt-in line he walks away from ends at the gate (never a wait)
	hero.input.set_lock(INPUT_LOCK, true)
	hero.input.scene_move_x = 1.0
	var tree: SceneTree = get_tree()
	StoryInk.focus_close = (hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)).round()
	StoryInk.close(tree, 24, func() -> void: Story.next(tree, &"town"), 16)
# R60O end
