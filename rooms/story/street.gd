class_name StorySpar
extends Node2D
## Run 27 lane S: the spar in the street (docs/goal27/STORY_SLICE.md beats 3-4). Lane W's street space (rooms/story/spaces/street.tscn) is
## instanced under it when it exists (its floor, walls, layers, lights and Marker2Ds); until then a flat floor on a dusk sky.
## Seren (game/npc/seren_spar.gd: the Gilt Duelist's brain, gentle) says spar_start, then three lessons as the opening's drawn key caps,
## each done on its first success: MOVE, ATTACK (one blow on her), PARRY THE GOLD (her gold thrust). She never kills: at 1 HP she stops
## (spar_stop) and the awakening comes anyway. The awakening is the opening's beat (opening_awaken: hush, ignite, release) in place: the
## world stops, his eye lights; then Desire's lines (awaken_1, awaken_pick) and the class pick: three silhouettes, one input picks
## (left/right + attack or jump, or 1/2/3; a tape picks by data: Bridge.tape "class_pick"). Then he stands still and spar_done(class) is
## emitted: lane T's chain closes the ink and goes on (this room never changes scene). Numbers in data/story/spar.json.

signal spar_done(class_key: StringName)
signal awaken_mark(mark: StringName)  ## hush, ignite, release, pick_open, picked (lane T maps the Lullaby's first big hit on ignite)

const SPACE_PATH: String = "res://rooms/story/spaces/street.tscn"
const DATA_PATH: String = "res://data/story/spar.json"
const SEREN_SCENE: String = "res://game/npc/seren_spar.tscn"
const LINES_SCRIPT: String = "res://game/story/story_lines.gd"
const LINES_JSON: String = "res://data/story/lines.json"
const INPUT_LOCK: StringName = &"spar"
const DUSK: Color = Color("2a2238")
const LESSONS: Array[String] = ["drift", "attack", "parry"]  ## the opening's key-cap lessons: MOVE, ATTACK, PARRY
## The awakening beat's marks, ticks from its start (data/beats/opening_awaken.json): the fallback timeline when the beat is refused.
const AWAKEN_MARKS: Array = [[0, &"hush"], [64, &"ignite"], [168, &"release"]]

static var last_pick: StringName = &""  ## the last pick made here (lane T's chain may poll it)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera

var data: Dictionary = {}
var space: Node2D = null
var seren: SerenSpar = null
var keys: OpeningKeyPrompt = OpeningKeyPrompt.new()
var ui: CanvasLayer
var pick_view: ClassPickView = null
var floor_y: float = 320.0
var room_w: float = 800.0
var stage: StringName = &""
var stage_f: int = 0
var lesson: int = -1
var lessons_done: Array[String] = []
var awake: bool = false
var awaken_marks: Array[StringName] = []
var stopped: bool = false  ## she stopped at his 1 HP (spar_stop)
var picked: StringName = &""
var lines_said: Array[String] = []  ## every line asked for, in order (tests)
var _start_x: float = 0.0
var _hits0: int = 0
var _parries0: int = 0
var _beat_live: bool = false
var _aw_f: int = 0
var _fallback_label: Label = null
var _fallback_f: int = 0
var _done_emitted: bool = false


func _ready() -> void:
	data = _load_json(DATA_PATH)
	last_pick = &""
	GameState.door_arrival = &""
	EnemyFx.register_f2()
	var _t0: int = Time.get_ticks_usec()
	_build_space()
	_prof("space", _t0)
	_spot_x = _marker_x(&"HeroSpot", float(data.get("hero_x", 260)))
	walk_in = Story.active and not (Bridge.playing and Bridge.tape.has("skip_lessons"))  # lane T: in BEGIN he walks in out of the home's iris
	hero.position = Vector2(float(data.get("walk_in_x", 10)) if walk_in else _spot_x, floor_y)
	hero.facing = 1
	hero.kill_y = 360.0 + 48.0
	cam.room_rect = Rect2(0.0, 0.0, room_w, 360.0)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(room_w)
	cam.limit_bottom = 360
	# the critic (spar_awaken 0049-0071): the follow camera panned at 13-20 px a 12 fps frame and stopped dead: here it has no look-ahead
	# and moves at most CAM_STEP px a tick, eased by its follow fraction (the street is only 160 px wider than the screen)
	cam.look_ahead_px = 0
	cam.dash_lead_px = 0
	cam.sprint_lead_px = 0
	cam.max_step_x = HomeCamera.max_step() if HomeCamera.on() else CAM_STEP  # Run 34 U: R34 HOME CAMERA FOLLOW (OFF: 1 px a tick, a 6 % ease)
	cam.follow_x = HomeCamera.follow() if HomeCamera.on() else 0.06
	cam.reset()
	if not walk_in:
		_build_ring()
	_t0 = Time.get_ticks_usec()
	seren = (load(SEREN_SCENE) as PackedScene).instantiate() as SerenSpar
	seren.name = "Seren"
	_prepare_seren(seren)
	add_child(seren)
	_prof("seren", _t0)
	move_child(seren, hero.get_index())
	seren.position = Vector2(_marker_x(&"SerenSpot", float(data.get("seren_x", 470))), floor_y)
	ui = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 50
	add_child(ui)
	keys.name = "KeyPrompt"
	keys.avoid = hero
	ui.add_child(keys)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	Beats.finished.connect(_on_beat_finished)
	Beats.marked.connect(_on_beat_marked)
	hero.input.set_lock(INPUT_LOCK, true)
	_set_stage(&"open")


## Before she enters the tree (Run 28 O: the town's spar sets lane F's R28 flag here; Run 27's street sets nothing).
func _prepare_seren(_s: Node) -> void:
	pass


func _exit_tree() -> void:
	if Beats.finished.is_connected(_on_beat_finished):
		Beats.finished.disconnect(_on_beat_finished)
	if Beats.marked.is_connected(_on_beat_marked):
		Beats.marked.disconnect(_on_beat_marked)
	bot_release()
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(INPUT_LOCK, false)
	if Engine.time_scale != 1.0 and not Beats.is_playing():
		Engine.time_scale = 1.0


static var prof: Dictionary = {}  ## the first frame's cost by part, ms (the capture prints it)


static func _prof(part: String, t0: int) -> void:
	prof[part] = float(Time.get_ticks_usec() - t0) / 1000.0


static func _load_json(path: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return v as Dictionary if v is Dictionary else {}


# ------------------------------------------------------------------ the place
## Lane W's street (its floor and walls come with it), else a flat floor and two walls on a dusk sky.
func _build_space() -> void:
	floor_y = float(data.get("floor_y", 320))
	room_w = float(data.get("room_w", 800))
	if ResourceLoader.exists(SPACE_PATH):
		space = (load(SPACE_PATH) as PackedScene).instantiate() as Node2D
		if space != null:
			space.name = "Space"
			add_child(space)
			move_child(space, 0)
			floor_y = float(space.get_meta(&"floor_y", floor_y))
			room_w = float(space.get_meta(&"room_w", room_w))
			return
	var bg: CanvasLayer = CanvasLayer.new()
	bg.name = "Sky"
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = DUSK
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(rect)
	add_child(bg)
	var ground: ColorRect = ColorRect.new()
	ground.name = "Ground"
	ground.color = Color("16121f")
	ground.position = Vector2(0.0, floor_y)
	ground.size = Vector2(room_w, 360.0 - floor_y)
	ground.z_index = -5
	add_child(ground)
	_block(Rect2(-160.0, floor_y, room_w + 320.0, 400.0))
	_block(Rect2(-32.0, 0.0, 32.0, 360.0))
	_block(Rect2(room_w, 0.0, 32.0, 360.0))


func _block(r: Rect2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.position + r.size * 0.5
	body.add_child(cs)
	add_child(body)


func _marker_x(n: StringName, fallback: float) -> float:
	if space != null:
		var m: Node2D = space.find_child(String(n), true, false) as Node2D
		if m != null:
			return m.global_position.x
	return fallback


# ------------------------------------------------------------------ the flow
const CAM_STEP: int = 1  ## px a tick at most (<= 5 px a 12 fps frame)
var walk_in: bool = false  ## BEGIN: he walks in from the street's left end before the spar
var _spot_x: float = 260.0
var _ring_built: bool = false


## The spar ring: invisible walls keep the fight in the open street, off the door and the house fronts.
func _build_ring() -> void:
	if _ring_built:
		return
	_ring_built = true
	var ring: Array = data.get("ring", [])
	if ring.size() == 2:
		_block(Rect2(float(ring[0]) - 32.0, 0.0, 32.0, 360.0))
		_block(Rect2(float(ring[1]), 0.0, 32.0, 360.0))


## No HUD in the story's street (home and cliff have none; the beat's own show/hide made it pop at the 2x): hidden every tick.
func _hide_hud() -> void:
	var hud: CanvasItem = hero.get_node_or_null(^"HeroHud") as CanvasItem
	if hud == null:
		var l: CanvasLayer = hero.get_node_or_null(^"HeroHud") as CanvasLayer
		if l != null and l.visible:
			l.visible = false
		return
	if hud.visible:
		hud.visible = false


func _set_stage(s: StringName) -> void:
	stage = s
	stage_f = 0


func _physics_process(_delta: float) -> void:
	stage_f += 1
	_keep_eye_dark()
	_hide_hud()
	_tick_fallback_line()
	match stage:
		&"open":
			if walk_in and not _ring_built:  # his own run in from the left end (InputSampler.scene_move_x), then the ring closes behind him
				hero.input.scene_move_x = 0.55
				if hero.global_position.x >= _spot_x or stage_f > 150:
					hero.input.scene_move_x = 0.0
					_build_ring()
					stage_f = 0
				return
			if stage_f >= int(data.get("start_wait_f", 40)):
				_say("spar_start", seren)
				_set_stage(&"intro")
		&"intro":
			if stage_f >= int(data.get("line_wait_f", 70)) and not _line_busy():
				hero.input.set_lock(INPUT_LOCK, false)
				if Bridge.playing and Bridge.tape.has("skip_lessons"):
					lesson = LESSONS.size()
					_awaken()
				else:
					_next_lesson()
		&"lesson":
			_lesson_tick()
		&"gap":
			if stage_f >= int(data.get("lesson_gap_f", 24)):
				_next_lesson()
		&"stop":
			if stage_f >= int(data.get("stop_hold_f", 80)) and not _line_busy():
				_awaken()
		&"awaken":
			_tick_awaken()
		&"pick":
			_tick_pick()
		&"after":
			var pk: Dictionary = data.get("pick", {}) as Dictionary
			if stage_f == int(pk.get("leave_at_f", 24)) and pick_view != null:
				pick_view.leave()  # the chosen self holds a beat, then all three dither out before the scene closes (T's iris)
			if stage_f >= int(pk.get("after_f", 46)):
				_finish()


## His eye is dark until the power awakens (the opening's rule: the ignite lights it).
func _keep_eye_dark() -> void:
	if awake:
		return
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.lit = false


func _next_lesson() -> void:
	lesson += 1
	if lesson >= LESSONS.size():
		_awaken()
		return
	var id: String = LESSONS[lesson]
	keys.show_lesson(id)
	_start_x = hero.global_position.x
	_hits0 = seren.hits_taken + seren.blocked_hits
	_parries0 = hero.combat.parries
	seren.mode = &"spar" if id == "parry" else &"wait"
	if id == "parry":
		seren.cooldown_f = 20  # the first thrust comes soon after the cap shows
	_set_stage(&"lesson")


func _lesson_tick() -> void:
	var id: String = LESSONS[lesson]
	var ok: bool = false
	match id:
		"drift":
			ok = absf(hero.global_position.x - _start_x) >= float(data.get("move_px", 40))
		"attack":
			ok = seren.hits_taken + seren.blocked_hits > _hits0
		"parry":
			ok = hero.combat.parries > _parries0
	if ok:
		_lesson_done(id)
		return
	if id == "parry" and hero.hp <= 1 and not stopped:
		_spar_stop()
		return
	var cap: int = int(data.get("parry_max_f" if id == "parry" else "lesson_max_f", 900))
	if stage_f >= cap:
		_lesson_done(id)  # never blocks: shown long enough, on to the next


func _lesson_done(id: String) -> void:
	lessons_done.append(id)
	keys.clear()
	if lesson >= LESSONS.size() - 1:
		_awaken()  # the third lesson's success: no cut, the hush stops the world in place
		return
	_set_stage(&"gap")


## At his 1 HP she lowers the blade: "Enough." The awakening follows.
func _spar_stop() -> void:
	stopped = true
	keys.clear()
	seren.stop_spar()
	seren.face_hero()
	seren.pose(&"offer_hand")  # "Enough. Take my hand."
	_say("spar_stop", seren)
	_set_stage(&"stop")


# ------------------------------------------------------------------ the awakening (the opening's beat, in the street)
func _awaken() -> void:
	keys.clear()
	if seren.mode != &"stop":
		seren.stop_spar()
	hero.input.set_lock(INPUT_LOCK, true)
	_aw_f = 0
	_set_stage(&"awaken")
	# R60O begin
	if R60Scope.opening():
		_beat_live = Beats.play(R60_AWAKEN, {"hero": hero})  # the same marks on the same ticks, no 2x close-up (GG T5: "no camera zooms")
		return
	# R60O end
	_beat_live = Beats.play(&"opening_awaken", {"hero": hero})


func _tick_awaken() -> void:
	if not _beat_live:  # refused (a test, a tape without beats): the same marks on the beat's own clock
		for m: Array in AWAKEN_MARKS:
			if _aw_f == int(m[0]):
				_mark(m[1] as StringName)
		if _aw_f >= int((AWAKEN_MARKS.back() as Array)[0]) + 14:
			_open_pick()
	_aw_f += 1


func _on_beat_marked(id: StringName, mark_name: StringName) -> void:
	# R60O begin
	if id == R60_AWAKEN and stage == &"awaken":
		_mark(mark_name)  # the no-zoom copy of the beat (opening_awaken_r60): the same marks
		return
	# R60O end
	if id == &"opening_awaken" and stage == &"awaken":
		_mark(mark_name)


func _on_beat_finished(id: StringName, _skipped: bool) -> void:
	# R60O begin
	if id == R60_AWAKEN and stage == &"awaken":  # the no-zoom copy of the beat: the same last state
		for m: Array in AWAKEN_MARKS:
			_mark(m[1] as StringName)
		_open_pick()
		return
	# R60O end
	if id == &"opening_awaken" and stage == &"awaken":
		for m: Array in AWAKEN_MARKS:  # a skipped beat still reaches its last state
			_mark(m[1] as StringName)
		_open_pick()


func _mark(m: StringName) -> void:
	if awaken_marks.has(m):
		return
	awaken_marks.append(m)
	match m:
		&"hush":
			_hush(true)
			# R60O begin
			if R60Scope.opening() and r60_wow == null:
				var cam: Camera2D = get_viewport().get_camera_2d()
				var cx: float = cam.get_screen_center_position().x if cam != null else hero.global_position.x
				r60_wow = R60Wow.begin(self, hero, floor_y, cx - 320.0, cx + 320.0)  # the wow: the light drops to violet, Desire's drawing beside him
			# R60O end
		&"release":
			_hush(false)  # the world moves again (the opening's release): she breathes en garde while the pick stands
		&"ignite":
			awake = true
			if ResourceLoader.exists(STORY_SCRIPT):
				var ss: Script = load(STORY_SCRIPT) as Script
				if ss != null and &"awake" in ss:
					ss.set(&"awake", true)
			var e: EyeTrail = EyeTrail.of(hero)
			if e != null:
				e.lit = true
				e.still = true
				e.ignite()
			# R60O begin
			if R60Scope.opening():
				R60Wow.ignite_burst(self, hero, e.eye if e != null and e.eye != Vector2.ZERO else Vector2.INF)  # the wow: lane D's opal burst at his eye (pixelfx pick R60D1)
			# R60O end
	awaken_mark.emit(m)


# R60O begin
const R60_AWAKEN: StringName = &"opening_awaken_r60"  ## data/beats/opening_awaken_r60.json: opening_awaken without the smash close-up
var r60_wow: R60Wow = null  ## the waking's drawn moment (rooms/story/r60/r60_wow.gd), STORY > R60 OPENING
# R60O end


## The world stops in place (Seren mid-pose); he stands in it.
func _hush(on: bool) -> void:
	if seren != null:
		seren.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


# ------------------------------------------------------------------ the class pick
func _open_pick() -> void:
	if stage == &"pick" or stage == &"after":
		return
	_set_stage(&"pick")
	hero.velocity = Vector2.ZERO
	pick_view = ClassPickView.new()
	pick_view.name = "ClassPick"
	pick_view.anchor_hero = hero
	pick_view.away_from = seren
	pick_view.ground_y = floor_y
	pick_view.min_x = float(data.get("pick_min_x", 176))  # the critic: off the house's doorway (the left end); past Seren when there is no room
	pick_view.max_x = room_w - 34.0
	add_child(pick_view)  # in the world, on the street with him (the critic: not a menu in the sky), drawn under him and Seren
	move_child(pick_view, mini(hero.get_index(), seren.get_index()))
	_say("awaken_1", hero)
	awaken_mark.emit(&"pick_open")


func _tick_pick() -> void:
	var p: Dictionary = data.get("pick", {}) as Dictionary
	if stage_f == int(p.get("open_f", 30)) * 3:
		_say("awaken_pick", hero)
	if stage_f < int(p.get("min_f", 40)):
		return
	var want: StringName = bot_class()
	if want != &"":
		pass
	elif Bridge.playing and Bridge.tape.has("class_pick"):
		want = StringName(String(Bridge.tape["class_pick"]))
	elif stage_f >= int(p.get("max_f", 1800)) and not Bridge.playing:
		want = pick_view.chosen()  # never blocks: the one under the cursor
	else:
		want = pick_view.read_input()
	if want != &"" and ClassPick.has_class(want):
		choose(want)


## The pick: his starting weapon (ClassPick), the silhouettes go, he stands still; spar_done follows.
func choose(key: StringName) -> void:
	if picked != &"":
		return
	picked = key
	last_pick = key
	# R60S begin
	R60Sfx.play(StringName("class_pick_%s" % String(key)))  # lane S: the pick confirmed (class_pick_sword / _magic / _bow)
	# R60S end
	ClassPick.pick(key)
	if pick_view != null:
		pick_view.confirm(key)
	awaken_mark.emit(&"picked")
	_set_stage(&"after")


func _finish() -> void:
	if _done_emitted:
		return
	_done_emitted = true
	hero.velocity = Vector2.ZERO
	spar_done.emit(picked)


# ------------------------------------------------------------------ the walkthrough's seam (lane T: tools/bots/walkthrough)
const STORY_SCRIPT: String = "res://game/story/story.gd"
var _bot_keys: Dictionary = {}  ## actions the bot holds now


## The class a bot picks (lane T's Story.bot_class, read by path; &"" = a person picks).
static func bot_class() -> StringName:
	if not ResourceLoader.exists(STORY_SCRIPT):
		return &""
	var s: Script = load(STORY_SCRIPT) as Script
	var v: Variant = s.get(&"bot_class") if s != null else null
	return StringName(String(v)) if v != null else &""


func _bot_hold(a: StringName, on: bool) -> void:
	# R59T begin: the bots' keys (the spar's bot): a window that lost focus released every action (a walk stood still): pressed again
	if on and _bot_keys.has(a) and not Input.is_action_pressed(a):
		Input.action_press(a)
	# R59T end
	if on and not _bot_keys.has(a):
		Input.action_press(a)
		_bot_keys[a] = true
	elif not on and _bot_keys.has(a):
		Input.action_release(a)
		_bot_keys.erase(a)


## Called by the walkthrough every tick while this room is current: plays the three lessons the way a player would (walk, one blow, parry
## the gold a few ticks before the thrust lands) and picks bot_class() (else the tape's, else the sword). Deterministic.
func bot_tick(_bot: Node = null) -> void:
	for a: StringName in [&"attack_a", &"parry"]:
		_bot_hold(a, false)  # taps: pressed one tick
	if hero == null or seren == null:
		return
	var dx: float = seren.global_position.x - hero.global_position.x
	match stage:
		&"lesson":
			var id: String = LESSONS[lesson]
			if id == "drift":
				_bot_hold(&"move_right", stage_f < 40)
			elif id == "attack":
				_bot_hold(&"move_right", absf(dx) > 40.0)
				if absf(dx) <= 44.0 and stage_f % 20 == 0:
					_bot_hold(&"attack_a", true)
			elif id == "parry":
				_bot_hold(&"move_right", false)
				_bot_hold(&"move_left", absf(dx) < 46.0 and hero.global_position.x > float((data.get("ring", [150, 700]) as Array)[0]) + 30.0)
				if seren.state == &"tell" and seren.state_f == maxi(int(seren.atk.get("tell_f", 30)), 15) - 6:
					_bot_hold(&"parry", true)
		&"pick":
			_bot_hold(&"move_left", false)
			_bot_hold(&"move_right", false)
			if stage_f >= 90 and picked == &"":
				var k: StringName = bot_class()
				if k == &"" and Bridge.playing and Bridge.tape.has("class_pick"):
					k = StringName(String(Bridge.tape["class_pick"]))
				choose(k if ClassPick.has_class(k) else &"sword")
		_:
			_bot_hold(&"move_left", false)
			_bot_hold(&"move_right", false)


func bot_release() -> void:
	for a: StringName in _bot_keys.keys():
		Input.action_release(a)
	_bot_keys.clear()


# ------------------------------------------------------------------ lines (lane T's StoryLines; a plain label until it lands)
func _say(id: String, speaker: Node2D) -> void:
	lines_said.append(id)
	if ResourceLoader.exists(LINES_SCRIPT):
		var s: Script = load(LINES_SCRIPT) as Script
		if _script_has(s, "say"):
			s.call(&"say", id, speaker)
			return
	_fallback_say(id, speaker)


func _line_busy() -> bool:
	if ResourceLoader.exists(LINES_SCRIPT):
		var s: Script = load(LINES_SCRIPT) as Script
		if _script_has(s, "busy"):
			return bool(s.call(&"busy"))
	return _fallback_f > 0


static func _script_has(s: Script, m: String) -> bool:
	if s == null:
		return false
	for d: Dictionary in s.get_script_method_list():
		if String(d.get("name", "")) == m:
			return true
	return false


func _fallback_say(id: String, speaker: Node2D) -> void:
	var lines: Dictionary = _load_json(LINES_JSON).get("lines", {}) as Dictionary
	var text: String = String((lines.get(id, {}) as Dictionary).get("text", id))
	text = text.replace("{name}", "Wren")
	if _fallback_label == null:
		_fallback_label = Label.new()
		_fallback_label.name = "Line"
		_fallback_label.add_theme_font_override(&"font", DamageNumber.pixel_font())
		_fallback_label.add_theme_font_size_override(&"font_size", 16)
		_fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fallback_label.size = Vector2(320, 16)
		ui.add_child(_fallback_label)
	var desire: bool = speaker == hero
	_fallback_label.add_theme_color_override(&"font_color", Color("d0c8ff") if desire else Color("d9cbb0"))
	_fallback_label.text = text
	_fallback_label.set_meta(&"speaker", speaker)
	_fallback_label.visible = true
	_fallback_f = 72 + 15 * text.split(" ").size()


func _tick_fallback_line() -> void:
	if _fallback_label == null or _fallback_f <= 0:
		return
	_fallback_f -= 1
	var sp: Node2D = _fallback_label.get_meta(&"speaker", null) as Node2D
	if sp != null and is_instance_valid(sp):
		var at: Vector2 = get_viewport().get_canvas_transform() * (sp.global_position + Vector2(0.0, -70.0))
		_fallback_label.position = (at - Vector2(160.0, 8.0)).round().clamp(Vector2(4.0, 24.0), Vector2(640.0 - 324.0, 340.0))
	if _fallback_f <= 0:
		_fallback_label.visible = false
