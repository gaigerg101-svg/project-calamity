class_name OpeningFall
extends Node2D
## Run 15 lane D (GG: no sister in the showcase: no sprite, no push, no mention): it opens ALREADY FALLING: a tumble while he wakes (input
## locked for wake_f ticks), then the fall teaches one verb at a time. The Run 13 cliff and stand-in code is kept below but never called.
## Run 13 lane A: the game's opening (docs/design/FINALE.md section 10): a flail, then the fall teaches one verb at a time, each asked for by a piece
## of debris: drift round a line of stones, flare up to a slab, dash through a gap, land and swing at what falls with you, parry a gold ember, and the grapple: it
## reaches... and there is nothing. Black. A hand catches him. The finale's spare mirrors that last shot (the beats opening_catch / finale_spare share the framing).
## The same FallFrame as the finale, with infinite life. Every number and every line of (placeholder) text is in data/fall/opening.json.

const BOX: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const DATA: String = "res://data/fall/opening.json"
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const INPUT_LOCK: StringName = &"opening"
const DRUM_PNG: String = "res://art/props/opening_drum.png"
const ALL_VERBS: Array[StringName] = [&"attack", &"parry", &"grapple", &"dash", &"flare", &"skill"]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera

var data: Dictionary = {}
var frame: FallFrame = FallFrame.new()
var field: FallDebrisField = FallDebrisField.new()
var sky: FallSky = FallSky.new()
var hud: FinaleHud = FinaleHud.new()
var ui: CanvasLayer
var menu: PlaytestMenu
var cliff: StaticBody2D
var sister: Node2D
var stage: StringName = &""
var stage_f: int = 0
var lesson: int = -1
var lessons_done: Array[StringName] = []
var tries: int = 0
var ticks: int = 0
var _line: Array[FallDebris] = []
var _target: FallDebris = null
var _dummy: TurretDummy = null
var _ember: TurretDummy = null
var _hits0: int = 0
var _parries0: int = 0
var _throws0: int = 0
var _stood: bool = false
var _beat_marks: Array = []
var _beat_done: Callable = Callable()
var _beat_id: StringName = &""
var _sister_leaving: bool = false
var reps_done: int = 0  ## Run 15 D: times the lesson in hand was done (data lessons[i].reps)
## Run 16 D (GG's addendum, section 4): the awakening. He wakes tumbling with a dark eye; then the rain stops in the air, his eye lights in the opal
## white-silver with one small sharp pulse, the eye trail streams from it, and play begins. F2 FALL > OPENING AWAKENING (ON); OFF: lit from the start.
const AWAKEN_ROW: StringName = &"r16d_awakening"
var awake: bool = false  ## his eye is lit (tests)
var awaken_marks: Array[StringName] = []  ## the beat's marks as they ran (tests)
var _awaken_at: Vector2 = Vector2.ZERO
## Session 4 (the Build 3 critic: "the body is one frozen drawing" through the hold). The fall loop did advance, but at 3 ticks a drawing the coat's
## billow read as nothing. While he hangs the room sets the loop's drawings itself: each one held HANG_DRAW_F ticks (a slow, heavy billow of the coat
## across his back), and he drifts 1 px up and down (his hair and the trail move against the hanging rain). The same 8 drawings; no new ones.
const HANG_DRAW_F: int = 6
const HANG_BOB_F: int = 30
var hang_f: int = 0  ## ticks he has hung (tests)
var hang_drawings: Dictionary[int, bool] = {}  ## the drawings of the fall loop shown while he hung (tests)


func _ready() -> void:
	OpeningMusic.attach(self)  # Run 19 lane C: the Lullaby (the main motif) under the first fall; the catch lands on its first big hit
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary
	GameState.door_arrival = &""
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "SkyLayer"
	l.layer = -90
	add_child(l)
	sky.box = Rect2(0.0, 0.0, 640.0, 360.0)
	sky.speed = 0.3
	sky.paused = true
	var dark: ColorRect = ColorRect.new()  # Run 15 D (critic b2: the sky was mid-lavender bands): a plain dark sky; the streaks, speed lines and rain are the motion
	dark.name = "DarkSky"
	dark.color = Color(String(data.get("sky_color", "#100d18")))
	dark.size = Vector2(640.0, 360.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.z_index = -60  # under the sky node (z -50) and its weather: the rain and streaks draw over it
	l.add_child(dark)
	if ArenaStack.art_on():  # Run 22 lead (RETIRE_LIST R22-L1): the storm sky always; F2 FALL > OPENING STORM SKY retired (GG 13 Nov); OFF here = ARENA ART off
		_build_storm_sky(l)
	else:
		var bd: IntroBackdrop = IntroBackdrop.make("res://art/arenas/opening/sky.png", &"opening")  # Run 17 C: mock-up 01's academy at night, dim (F2 ARENA ART)
		bd.field = field
		bd.z_index = -55  # over the dark sky (-60), under the sky node and its rain (-50)
		l.add_child(bd)
	sky.bands_on = not bool(data.get("dark_sky", true))
	l.add_child(sky)
	field.name = "Debris"
	field.box = BOX
	field.hero = hero
	field.load_file(DATA, 7)
	field.paused = true
	add_child(field)
	move_child(field, hero.get_index())
	frame.name = "FallFrame"
	add_child(frame)
	cam.room_rect = BOX
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 640
	cam.limit_bottom = 360
	hero.position = Vector2(320.0, 110.0)
	hero.facing = 1
	cam.reset()
	ui = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 50
	add_child(ui)
	hud.name = "Hud"
	hud.avoid = hero  # Run 19 C: the lesson prompts stand clear of his drawing
	ui.add_child(hud)
	keys.name = "KeyPrompt"
	keys.avoid = hero
	ui.add_child(keys)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	var fl: FinaleLight = FinaleLight.attach(self)  # lane D: the opening's dawn sky, his key light and rim
	if fl != null and fl.rig != null:
		fl.key_scale = 0.35  # his own colours first: at full strength the key and the lift washed him pale against the dawn (opening_sheet)
		fl.rig.lift = 0.0
		fl.rig.hero_outline = 0.35
	hero.relics.set_on(&"line", true)
	F2Tunables.add_toggle("FALL", AWAKEN_ROW, "OPENING AWAKENING", "ON (Run 16, GG): in the opening fall his eye is dark until his power awakens: the rain stops in the air, the eye lights white-silver with one small sharp pulse, the eye trail streams from it (3.4 s, bars, an instant 2x on his head, skippable). OFF: his eye is lit from the start and the fall goes straight to the first lesson", true)
	Beats.finished.connect(_on_beat_finished)
	Beats.marked.connect(_on_beat_marked)
	_preload()
	_set_stage(&"open")
	if story_fall():  # Run 27 T (critic pass 3, cliff__fall 0030): set the story's fall up NOW, so its first drawn frame is already the drop
		StoryScene.hide_hud(hero)  # (one frame of the playable fall showed: the HUD, him standing at the default spot)
		stage_f = 1
		_open_falling()


func _exit_tree() -> void:
	if Beats.finished.is_connected(_on_beat_finished):
		Beats.finished.disconnect(_on_beat_finished)
	if Beats.marked.is_connected(_on_beat_marked):
		Beats.marked.disconnect(_on_beat_marked)


func _set_stage(s: StringName) -> void:
	stage = s
	stage_f = 0


func _build_cliff() -> void:
	cliff = StaticBody2D.new()
	cliff.name = "Cliff"
	cliff.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(200.0, 240.0)
	cs.shape = rs
	cs.position = Vector2(80.0, 240.0)
	cliff.add_child(cs)
	var c: ColorRect = ColorRect.new()
	c.color = FallDebris.STONE
	c.position = Vector2(-20.0, 120.0)
	c.size = Vector2(200.0, 240.0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cliff.add_child(c)
	var top: ColorRect = ColorRect.new()
	top.color = FallDebris.STONE_HI
	top.position = Vector2(-20.0, 120.0)
	top.size = Vector2(200.0, 1.0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cliff.add_child(top)
	add_child(cliff)
	var st: SisterStandIn = SisterStandIn.new()
	st.name = "TheSister"  # the sister: a stand-in from his own drawings, re-dyed, until hers exist
	st.position = Vector2(112.0, 120.0)
	st.facing = 1
	sister = st
	add_child(sister)


# ------------------------------------------------------------------ beats (a refused beat runs its marks at once)
func _beat(id: StringName, marks: Array, done: Callable) -> void:
	_beat_id = id
	_beat_marks = marks.duplicate()
	_beat_done = done
	_beat_ctx = {"hero": hero}
	if not Beats.play(id, _beat_ctx):
		_beat_retry()


func _flush() -> void:
	var marks: Array = _beat_marks
	var done: Callable = _beat_done
	_beat_id = &""
	_beat_marks = []
	_beat_done = Callable()
	for m: Array in marks:
		(m[1] as Callable).call()
	if done.is_valid():
		done.call()


func _on_beat_marked(id: StringName, mark_name: StringName) -> void:
	if id != _beat_id:
		return
	for i: int in _beat_marks.size():
		var m: Array = _beat_marks[i]
		if m[0] == mark_name:
			_beat_marks.remove_at(i)
			(m[1] as Callable).call()
			return


func _on_beat_finished(id: StringName, _skipped: bool) -> void:
	if id == _beat_id:
		_flush()


# ------------------------------------------------------------------ the opening: already falling
## Run 15 D: the first tick: he is in the air, the world is already rising past him; a tumble (the fall chain's fall_tumble) while he wakes.
func _open_falling() -> void:
	hero.velocity = Vector2(0.0, 0.0)
	hero.set_state(&"air")
	frame.attach(hero, BOX)
	frame.infinite_life = true
	for v: StringName in ALL_VERBS:
		frame.off_verbs[v] = true
	field.paused = false
	sky.paused = false
	hero.input.set_lock(INPUT_LOCK, true)
	if story_fall():
		_open_story()
		return
	frame.hold_clip(&"fall_tumble", int(data.get("wake_f", 70)))


# ------------------------------------------------------------------ Run 27 T: the fall after the story (the cliff dropped him in)
## True when the story ran before this fall (Story.ran): steering only (no awakening: it happened in the spar; no lessons: Seren taught them),
## his eye already lit, then the reach and the hand catch as before. data/fall/opening.json "story_steer_f": how long he steers.
const STORY_SCROLL_PX: int = 2  ## extra px a tick the sky scrolls while he steers (the story's fall has no lessons' stones to pass)


func story_fall() -> bool:
	return Story.ran


func _open_story() -> void:
	awake = true
	StoryScene.hide_hud(hero)  # the cliff had none: no pop at the cut (the critic, cliff__fall/0018); the Yard's hero has his
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.lit = true
	if Story.drop_at != Vector2.INF:  # where he was on the cliff's last frame (the same screen spot: the sky is the same picture)
		hero.position = Story.drop_at
		hero.velocity = Story.drop_v
	frame.hold_clip(&"fall_tumble", int(data.get("story_steer_f", 330)))  # he tumbles through the storm (the critic: one held drawing read as hovering)
	hero.input.set_lock(INPUT_LOCK, false)  # steering: every verb but moving stays off (frame.off_verbs)
	_set_stage(&"steer")


# ------------------------------------------------------------------ Run 16 D: the awakening
static func awakening_on() -> bool:
	return F2Tunables.get_b(AWAKEN_ROW, true)


## While he tumbles asleep his eye is dark (called every tick until it lights: the trail node arrives a tick after him).
func _keep_eye_dark() -> void:
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null and not awake and awakening_on():
		e.lit = false


func _awaken() -> void:
	_set_stage(&"awaken")
	_awaken_at = hero.global_position
	process_physics_priority = 10  # after the hero's own tick: the room holds him still last
	_beat(&"opening_awaken", [[&"hush", _awaken_hush], [&"ignite", _awaken_ignite], [&"release", _awaken_release]], _awaken_done)


## The rain, the streaks and the stones stop in the air; he hangs limp.
func _awaken_hush() -> void:
	awaken_marks.append(&"hush")
	field.paused = true
	sky.paused = true
	frame.hold_clip(&"fall_idle", 600)  # session 3 (the critic: one frozen drawing for 105 ticks): his looping fall pose, so his coat and hair move while the rain hangs


## While he hangs (hush to release): the fall loop's drawings one by one, slowly, and a 1 px drift. Runs after his own tick (priority 10).
func _hang_pose() -> void:
	if not awaken_marks.has(&"hush") or awaken_marks.has(&"release"):
		return
	hang_f += 1
	var v: HeroVisual = hero.visual
	if v == null or v.sprite == null or v.sprite.sprite_frames == null or not v.sprite.sprite_frames.has_animation(&"fall_idle") or not v.has_method(&"_show_loco"):
		return
	var n: int = maxi(v.sprite.sprite_frames.get_frame_count(&"fall_idle"), 1)
	var k: int = (hang_f / HANG_DRAW_F) % n
	v.call(&"_show_loco", &"fall_idle", k)
	hang_drawings[k] = true
	if (hang_f / HANG_BOB_F) % 2 == 1:
		hero.global_position = _awaken_at + Vector2(0.0, -1.0)


## His eye lights: the pulse, the trail, and he rights himself.
func _awaken_ignite() -> void:
	awaken_marks.append(&"ignite")
	awake = true
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = sky.paused  # while the rain hangs, the trail streams back off his eye; when it falls again the trail whips up with his fall
		e.ignite()


func _awaken_release() -> void:
	awaken_marks.append(&"release")
	field.paused = false
	sky.paused = false
	frame.hold_clip(&"fall_idle", 1)  # the same pose he falls in: straight back into play
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = false


func _awaken_done() -> void:
	if not awake:
		_awaken_ignite()
	if not awaken_marks.has(&"release"):
		frame.hold_clip(&"fall_idle", 1)
	field.paused = false
	sky.paused = false
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		e.still = false
	process_physics_priority = 0
	hero.input.set_lock(INPUT_LOCK, false)
	_next_lesson()


# ------------------------------------------------------------------ the push (Run 13; unused since Run 15: no sister)
func _push() -> void:
	(sister as SisterStandIn).shove()  # her arm out as he goes over; she stays on the cliff as it scrolls away
	cliff.collision_layer = 0  # he is off it; the cliff and the sister scroll away above him, seen, not touched
	_sister_leaving = true
	hero.velocity = Vector2(170.0, -120.0)
	hero.set_state(&"air")
	frame.attach(hero, BOX)
	frame.infinite_life = true
	for v: StringName in ALL_VERBS:
		frame.off_verbs[v] = true
	field.paused = false
	sky.paused = false
	frame.hold_clip(&"push_flail", int(data.get("flail_f", 60)) + 30)
	_set_stage(&"flail")


func _next_lesson() -> void:
	lesson += 1
	tries = 0
	reps_done = 0
	var ls: Array = data.get("lessons", []) as Array
	if lesson >= ls.size():
		_set_stage(&"done")
		return
	_start_lesson()


func _lesson() -> Dictionary:
	return (data.get("lessons", []) as Array)[lesson] as Dictionary


func _start_lesson() -> void:
	var l: Dictionary = _lesson()
	var verb: StringName = StringName(String(l.get("verb", "")))
	if verb != &"":
		frame.off_verbs.erase(verb)
	_show_prompt(String(l.get("id", "")), String(l.get("prompt", "")))
	_line.clear()
	_target = null
	_stood = false
	_set_stage(&"lesson")
	match String(l["id"]):
		"drift", "dash":
			_spawn_line(float(l.get("gap_x", 320)), float(l.get("gap_w", 96)))
			if String(l["id"]) == "dash":
				hero.global_position.x = clampf(hero.global_position.x, 380.0, 600.0)  # the gap is far: only a dash gets there in time
		"flare":
			_target = field.add_piece(&"slab", Vector2(clampf(hero.global_position.x - 48.0, 40.0, 504.0), BOX.end.y + 8.0), 96)
		"attack":
			var aw: int = _island_w(0, 140)
			_target = field.add_piece(&"slab", Vector2(clampf(hero.global_position.x - 70.0, 40.0, 460.0), BOX.end.y + 8.0), aw)
			_target.set_meta(&"r21_island", 0)
			_skin_now(_target)
			_dummy = TurretDummy.new()
			_dummy.name = "Falling"
			_dummy.enabled = false
			_dummy.skin = load(DRUM_PNG) as Texture2D  # Run 18 C Step 0: a broken column drum, not the purple placeholder box
			_dummy.position = Vector2(float(aw) - 30.0, 0.0)
			_target.add_child(_dummy)
			_hits0 = 0
		"drop":  # Run 15 D: a wide slab under him; stand on it, then Down drops him through
			_target = field.add_piece(&"slab", Vector2(clampf(hero.global_position.x - 150.0, 20.0, 320.0), BOX.end.y + 8.0), 300)
		"duel":  # Run 15 D: the last piece before the reach: a wide slab with a thrall at each end (parry one, then the other)
			_target = field.add_piece(&"slab", Vector2(clampf(hero.global_position.x - 130.0, 20.0, 360.0), BOX.end.y + 8.0), 260)
			_duel.clear()
			for dx: float in [24.0, 236.0]:
				var t: IchorEnemy = (load(THRALL_SCENE) as PackedScene).instantiate() as IchorEnemy
				t.name = "DuelThrall"
				add_child(t)
				move_child(t, hero.get_index())
				t.global_position = Vector2(_target.global_position.x + dx, _target.top_y() - 1.0)
				_duel.append(t)
			_parries0 = hero.combat.parries
		"parry":
			if bool(data.get("parry_thrall", true)) and ResourceLoader.exists(THRALL_SCENE):
				_spawn_thrall()  # Run 15 D: an Ichor Thrall on a slab teaches it (its arm draws back, the censer glints gold)
				_parries0 = hero.combat.parries
				return
			_ember = TurretDummy.new()
			_ember.name = "Ember"
			_ember.pattern = [&"gold"]
			_ember.period_f = 100
			_ember.skin = load(DRUM_PNG) as Texture2D
			_ember.speed_px_f = 2
			_ember.position = Vector2(620.0 if hero.global_position.x < 320.0 else 20.0, hero.global_position.y + 20.0)
			_ember.facing = -1 if hero.global_position.x < 320.0 else 1
			add_child(_ember)
			_parries0 = hero.combat.parries
		"grapple":
			_throws0 = hero.grapple.throws


## Run 15 D: the parry lesson's teacher: a slab rises under him with an Ichor Thrall standing on it (a room child: the slab carries it).
const THRALL_SCENE: String = "res://game/enemies/ichor_thrall/ichor_thrall.tscn"
var _thrall: IchorEnemy = null
var _duel: Array[IchorEnemy] = []


func _spawn_thrall() -> void:
	var pw: int = _island_w(1, 140)
	_target = field.add_piece(&"slab", Vector2(clampf(hero.global_position.x - 70.0, 40.0, 460.0), BOX.end.y + 8.0), pw)
	_target.set_meta(&"r21_island", 1)
	_skin_now(_target)
	_thrall = (load(THRALL_SCENE) as PackedScene).instantiate() as IchorEnemy
	_thrall.name = "Thrall"
	add_child(_thrall)
	move_child(_thrall, hero.get_index())
	_thrall.global_position = Vector2(_target.global_position.x + float(pw) - 30.0, _target.top_y() - 1.0)


## A line of solid stones across the box with one gap.
func _spawn_line(gap_x: float, gap_w: float) -> void:
	var x: float = 0.0
	var reach: float = float(data.get("line_reach_px", 1000000.0))  # Run 17 C (GG: too many platforms): only stones this near the gap
	while x < BOX.end.x:
		if x + 48.0 < gap_x - gap_w * 0.5 - reach or x > gap_x + gap_w * 0.5 + reach:
			x += 48.0
			continue
		if x + 48.0 > gap_x - gap_w * 0.5 and x < gap_x + gap_w * 0.5:
			x = gap_x + gap_w * 0.5
			continue
		_line.append(field.add_piece(&"block", Vector2(x, BOX.end.y + 8.0)))
		x += 48.0


func _lesson_tick() -> void:
	var l: Dictionary = _lesson()
	match String(l["id"]):
		"drift", "dash":
			for p: FallDebris in _line:
				if is_instance_valid(p) and hero.is_on_floor() and hero._floor_collider == p:
					_stood = true
			var all_above: bool = true
			for p: FallDebris in _line:
				if is_instance_valid(p) and p.top_y() + float(p.size.y) > hero.global_position.y - Hero.BODY_H:
					all_above = false
			if all_above:
				_finish(not _stood)
		"flare":
			if is_instance_valid(_target) and hero.is_on_floor() and hero._floor_collider == _target:
				_finish(true)
			elif not is_instance_valid(_target) or _target.gone:
				_finish(false)
		"attack":
			if is_instance_valid(_dummy) and _dummy.hits_taken > _hits0 and is_instance_valid(_target) and _target.top_y() < BOX.end.y - 8.0:
				_finish(true)
			elif not is_instance_valid(_target) or _target.gone:
				_finish(false)
		"drop":
			if is_instance_valid(_target) and hero.is_on_floor() and hero._floor_collider == _target:
				_stood = true
			if _stood and is_instance_valid(_target) and hero.global_position.y > _target.top_y() + 24.0:
				_finish(true)  # stood on it, then went down through it
			elif not is_instance_valid(_target) or _target.gone or _target.top_y() < BOX.position.y + 70.0:
				_finish(false)  # rode it up (or missed it)
		"duel":
			var alive: int = 0
			for t: IchorEnemy in _duel:
				if is_instance_valid(t) and not t.dead:
					alive += 1
			if alive == 0 or hero.combat.parries >= _parries0 + 2:
				_finish(true)  # both down, or both parried (the slab is in view for under 3 s: parrying each is the lesson)
			elif not is_instance_valid(_target) or _target.gone or _target.top_y() < BOX.position.y + 40.0:
				for t: IchorEnemy in _duel:
					if is_instance_valid(t):
						t.queue_free()
				_finish(false)
		"parry":
			if hero.combat.parries > _parries0:
				if is_instance_valid(_ember):
					_ember.queue_free()
				_finish(true)  # the thrall stays (kneeling, x3): finish it or fall past it
			elif is_instance_valid(_thrall) and is_instance_valid(_target) and (_target.gone or _thrall.global_position.y < BOX.position.y - 40.0):
				_thrall.queue_free()
				_finish(false)
		"grapple":
			if hero.grapple.throws > _throws0:
				_set_stage(&"reach")


## The lesson is learned (or, after two tries, shown enough: the opening never blocks).
func _finish(ok: bool) -> void:
	if ok and reps_done + 1 < int(_lesson().get("reps", 1)):
		reps_done += 1  # Run 15 D: learned once; again (a new piece), so it sticks (the measured bot run was 12 s with one of each)
		_start_lesson()
		return
	if not ok and tries < int(data.get("retries", 2)):  # Run 17 C (GG): no retries in the short opening
		tries += 1
		_start_lesson()
		return
	lessons_done.append(StringName(String(_lesson()["id"])))
	_show_prompt("", "")
	_set_stage(&"between")


func _reach() -> void:
	# it reaches... and there is nothing. Black. A hand catches him.
	_show_prompt("", "")
	field.paused = true
	sky.paused = true
	hero.input.set_lock(INPUT_LOCK, true)
	_set_stage(&"catch")
	_place_catch_hook()
	_beat(&"opening_catch", [[&"catch", func() -> void: hero._set_move_state(&"reach_out")]], _on_catch_beat_done)


## The catch beat (camera, lane B) and Desire's catch clip run side by side; the end card waits for both.
func _on_catch_beat_done() -> void:
	_catch_beat_done = true
	_maybe_end()


func _maybe_end() -> void:
	if stage == &"catch" and _catch_beat_done and (desire == null or _catch_t >= _catch_len() + int(data.get("catch_hold_f", 45))):
		_end()


## Run 15 D: the placeholder for Desire's catch (lane C delivers the art: her new direction, THE HUNGER). A marker just above his reaching
## hand, named for it; lane C hangs her catch drawing on it (or replaces it). Emits catch_hook_placed so her art can attach without editing here.
signal catch_hook_placed(hook: Node2D)
var catch_hook: Node2D = null


func _place_catch_hook() -> void:
	catch_hook = Marker2D.new()
	catch_hook.name = "DesireCatchHook"
	catch_hook.set_meta(&"owner_lane", "C: Desire's catch art (THE HUNGER)")
	add_child(catch_hook)
	catch_hook.global_position = hero.global_position + Vector2(float(hero.facing) * 6.0, -Hero.BODY_H - 18.0)
	catch_hook_placed.emit(catch_hook)
	_start_desire_catch()


# ------------------------------------------------------------------ Run 15 D: Desire's catch (lane C's clip `catch`: catch_a 8 ticks, catch_b 8,
# catch 14; the `cradle` socket on every drawing). She rises under him from below-behind; he keeps falling toward her open hands through
# catch_a / catch_b, then from the clip's tick CATCH_SNAP_TICK he lies in the cradle and is held there (catch_hold_f ticks after the clip),
# then the end card. The finale's spare plays the same clip flipped: same framing, mirrored.
const CATCH_SNAP_TICK: int = 16
const CATCH_CRADLE: Vector2 = Vector2(51.0, -78.0)  ## the cradle from her feet in the `catch` drawing (lane C)
var desire: DesireVisual = null
var _catch_t: int = -1
var _catch_from: Vector2 = Vector2.ZERO
var _catch_beat_done: bool = false


func _catch_len() -> int:
	return desire.anim_ticks(&"catch") if desire != null else 0


func _start_desire_catch() -> void:
	var d: DesireVisual = DesireVisual.new()
	d.name = "DesireCatch"
	add_child(d)
	if not d.has_anim(&"catch"):
		d.queue_free()  # no catch art on this branch: the beat alone (the Run 13 black)
		return
	desire = d
	move_child(desire, hero.get_index())  # behind him: he lies in her hands
	var side: int = -hero.facing  # she comes from behind him, reaching the way he faces
	desire.set_flipped(side > 0)
	var drop: float = float(data.get("catch_drop_px", 24))
	var rest: Vector2 = Vector2(0.0, float(data.get("catch_rest_dy", 10)))
	var cradle_off: Vector2 = Vector2(-CATCH_CRADLE.x if desire.flipped else CATCH_CRADLE.x, CATCH_CRADLE.y)
	var feet: Vector2 = hero.global_position + Vector2(0.0, drop) - rest - cradle_off
	feet.x = clampf(feet.x, 70.0, BOX.end.x - 70.0)
	feet.y = minf(feet.y, BOX.end.y + 8.0)
	desire.global_position = feet.round()
	desire.play(&"catch")
	_catch_from = hero.global_position
	_catch_t = 0
	process_physics_priority = 10  # after the hero's own tick: the room places him last


## Each tick of the catch: her clip runs; he falls toward the cradle, then is held in it.
func _tick_desire_catch() -> void:
	if desire == null or _catch_t < 0:
		return
	desire.tick()
	_catch_t += 1
	var rest: Vector2 = Vector2(0.0, float(data.get("catch_rest_dy", 10)))
	var to: Vector2 = desire.socket(&"cradle") + rest
	hero.velocity = Vector2.ZERO
	if _catch_t < CATCH_SNAP_TICK:
		var k: float = float(_catch_t) / float(CATCH_SNAP_TICK)
		hero.global_position = _catch_from.lerp(to, k * k).round()  # still falling, faster, into her hands
	else:
		if _catch_t == CATCH_SNAP_TICK:
			hero._set_move_state(&"fall_reel")  # limp in her hands (the fall chain's drawing)
		hero.global_position = to.round()
	_maybe_end()


func _end() -> void:
	frame.detach()
	hero.set_physics_process(false)
	var hh: CanvasLayer = hero.get_node_or_null(^"HeroHud") as CanvasLayer
	if hh != null and Chain.active:
		hh.visible = false  # Run 27 T: the end card is a cutscene: no bars under the ink (the closing ink dotted the health bar)
	hud.end_card(String(data.get("end_text", "")))
	_set_stage(&"over")


func _physics_process(_delta: float) -> void:
	ticks += 1
	_tick_storm_sky()
	_beat_retry_tick()
	stage_f += 1
	if _sister_leaving and is_instance_valid(sister) and is_instance_valid(cliff):
		sister.position.y -= 3.0  # the cliff and the sister fall away above him with the world
		cliff.position.y -= 3.0
		if cliff.position.y < -380.0:
			sister.queue_free()
			cliff.queue_free()
			_sister_leaving = false
	if stage == &"catch":
		_tick_desire_catch()
	match stage:
		&"open":
			if stage_f == 1:
				_open_falling()
			_keep_eye_dark()
			if stage_f >= int(data.get("wake_f", 70)):
				var staged: bool = Bridge.playing and (Bridge.tape.has("skip_lessons") or Bridge.tape.has("lesson_from"))
				if awakening_on() and not staged:
					_awaken()  # Run 16 D: the room keeps his input locked through the beat; _awaken_done gives it back and starts the lessons
					return
				hero.input.set_lock(INPUT_LOCK, false)
				awake = true
				var lit: EyeTrail = EyeTrail.of(hero)
				if lit != null:
					lit.lit = true
				if Bridge.playing and Bridge.tape.has("skip_lessons"):
					_set_stage(&"done")  # captures of the catch alone
				elif Bridge.playing and Bridge.tape.has("lesson_from"):
					lesson = int(Bridge.tape["lesson_from"]) - 1  # captures of one lesson
					_next_lesson()
				else:
					_next_lesson()
		&"steer":
			field.scrolled += STORY_SCROLL_PX  # the storm rushes past (the sky layers read the field's scroll): no hover
			if stage_f == int(data.get("story_steer_f", 330)) - 50:
				Music.cue(&"hand_close")  # the hand closing: near-silence on the next downbeat, then the catch's big hit
			if stage_f >= int(data.get("story_steer_f", 330)):
				_set_stage(&"done")
		&"awaken":
			_keep_eye_dark()
			hero.velocity = Vector2.ZERO  # the world holds its breath: he hangs where he was
			hero.global_position = _awaken_at
			_hang_pose()
		&"ledge":
			if stage_f == 1:
				hero.input.set_lock(INPUT_LOCK, true)
			if stage_f >= int(data.get("push_wait_f", 70)):
				_set_stage(&"push")
				_beat(&"opening_push", [[&"push", _push]], func() -> void: hero.input.set_lock(INPUT_LOCK, false))
		&"flail":
			if stage_f >= int(data.get("flail_f", 60)):
				hero.input.set_lock(INPUT_LOCK, false)
				_next_lesson()
		&"lesson":
			_lesson_tick()
			if stage == &"lesson" and stage_f >= int(data.get("lesson_max_f", 480)):
				_finish(false)  # shown, not learned: try again, at most twice, then on (the opening never blocks)
		&"between":
			if stage_f >= int(data.get("between_f", 50)):
				_next_lesson()
		&"reach":
			if stage_f >= 14:
				_reach()
		&"done":
			_reach()
		&"over":
			if stage_f >= 240 and hero.input.pressed(&"interact"):  # Run 18 C: the opening is its own cheat; it never jumps to the school
				get_tree().change_scene_to_file.call_deferred(LAB_SCENE)
			hero.input.sample()

## A beat refused because another is playing (a parry stinger on the very blow) is tried again for a few ticks; then the story goes on without it.
var _beat_ctx: Dictionary = {}
var _beat_wait: int = -1


func _beat_retry() -> void:
	var why: String = String(Beats.log.back().get("result", "")) if not Beats.log.is_empty() else ""
	if why == "busy" or why == "hostile" or why == "gap":
		_beat_wait = 40
	else:
		_flush()


func _beat_retry_tick() -> void:
	if _beat_wait < 0 or _beat_id == &"":
		return
	_beat_wait -= 1
	if Beats.current() == _beat_id:
		_beat_wait = -1
	elif Beats.play(_beat_id, _beat_ctx):
		_beat_wait = -1
	elif _beat_wait <= 0:
		_beat_wait = -1
		_flush()


# ------------------------------------------------------------------ Run 21 lane B (P1, P2): the storm sky, the island footholds, the key caps
const SKY_DIR: String = "res://art/arenas/opening/r21/"
const FAR_RATE: float = 0.015  ## of the debris field's scroll (px): the far sky barely moves, the near cloud rushes past
const MID_RATE: float = 0.08
const NEAR_RATE: float = 0.3
const PIECE_TOP: int = 4  ## rows each foothold picture keeps above its standing row (tools/r21/b_opening_sky.py TOPPAD)
const ISLANDS: int = 3
const ISLETS: int = 5
var keys: OpeningKeyPrompt = OpeningKeyPrompt.new()
var sky_layers: Dictionary[StringName, Sprite2D] = {}  ## far, mid, near, near2 (tests)
var _near_h: int = 720
var skinned: int = 0  ## debris pieces drawn as islands (tests)
var _islet_n: int = 0


func _show_prompt(id: String, text: String) -> void:
	if id == "" or OpeningKeyPrompt.LESSONS.has(id):  # Run 22 lead (R22-L2): the key caps always; F2 FALL > OPENING KEY CAPS retired
		hud.prompt("")
		if id == "":
			keys.clear()
		else:
			keys.show_lesson(id)
		return
	keys.clear()
	hud.prompt(text)


func _sprite(layer: CanvasLayer, n: StringName, file: String, z: int) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "Sky_" + String(n)
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = load(SKY_DIR + file) as Texture2D if ResourceLoader.exists(SKY_DIR + file) else null
	sp.z_index = z
	layer.add_child(sp)
	sky_layers[n] = sp
	return sp


## The three layers in the sky's canvas layer: over the dark sky (-60), under the sky node and its rain (-50).
func _build_storm_sky(l: CanvasLayer) -> void:
	_sprite(l, &"far", "far.png", -58)
	_sprite(l, &"mid", "mid.png", -57)
	var n: Sprite2D = _sprite(l, &"near", "near.png", -56)
	_sprite(l, &"near2", "near.png", -56)
	if n.texture != null:
		_near_h = n.texture.get_height()


## Each tick: the layers follow the fall (whole pixels), and every new debris piece is drawn as rock.
func _tick_storm_sky() -> void:
	if sky_layers.is_empty():
		return
	var s: float = float(field.scrolled)
	var f: Sprite2D = sky_layers[&"far"]
	if f.texture != null:
		f.position = Vector2(0.0, -roundf(clampf(s * FAR_RATE, 0.0, float(f.texture.get_height()) - 360.0)))
	var m: Sprite2D = sky_layers[&"mid"]
	if m.texture != null:
		m.position = Vector2(0.0, -roundf(clampf(s * MID_RATE, 0.0, float(m.texture.get_height()) - 360.0)))
	var off: float = float(posmod(int(s * NEAR_RATE), _near_h))
	sky_layers[&"near"].position = Vector2(0.0, -off)
	sky_layers[&"near2"].position = Vector2(0.0, float(_near_h) - off)
	for c: Node in field.get_children():
		var p: FallDebris = c as FallDebris
		if p == null:
			continue
		if not p.has_meta(&"r21_skin"):
			_skin(p)
		var sk: Sprite2D = p.get_meta(&"r21_skin", null) as Sprite2D
		if sk != null and is_instance_valid(sk):
			sk.visible = not p.gone


## The island picture for a lesson's foothold: its width (the foothold is sized to the island's top, never stretched).
func _island_w(k: int, fallback: int) -> int:
	if sky_layers.is_empty():
		return fallback
	var path: String = SKY_DIR + "pieces/island_%d.png" % posmod(k, ISLANDS)
	return (load(path) as Texture2D).get_width() if ResourceLoader.exists(path) else fallback


func _skin_now(p: FallDebris) -> void:
	if not sky_layers.is_empty() and not p.has_meta(&"r21_skin"):
		_skin(p)


## A block becomes a small floating islet, a lesson slab its island; the piece's own drawing is hidden (self_modulate alpha 0) and the
## picture drawn behind its children (the drum, the ring). Pieces with no picture of their size keep their own drawing.
func _skin(p: FallDebris) -> void:
	p.set_meta(&"r21_skin", null)
	var path: String = ""
	if p.kind == &"block":
		path = SKY_DIR + "pieces/islet_%d.png" % posmod(_islet_n, ISLETS)  # in turn: two neighbours never alike
		_islet_n += 1
	elif p.kind == &"slab" and p.has_meta(&"r21_island"):
		path = SKY_DIR + "pieces/island_%d.png" % posmod(int(p.get_meta(&"r21_island")), ISLANDS)
	if path == "" or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	if p.kind != &"block" and tex.get_width() != p.size.x:
		return  # a lesson's foothold is sized to its island; a 48 px stone takes an islet of any width, centred on it
	var sk: Sprite2D = Sprite2D.new()
	sk.name = "IslandSkin"
	sk.centered = false
	sk.texture = tex
	sk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sk.position = Vector2(float((p.size.x - tex.get_width()) / 2), -float(PIECE_TOP))
	sk.show_behind_parent = true
	p.add_child(sk)
	p.move_child(sk, 0)
	p.self_modulate = Color(1.0, 1.0, 1.0, 0.0)  # alpha 0: the piece's own stone is not drawn (its children are)
	p.set_meta(&"r21_skin", sk)
	skinned += 1


## Run 21 B (the lead's frame-time pass: one 76 ms frame at ~9.2 s, a lesson starting): what a lesson first loads is loaded here, before
## the fall: the Thrall's scene and its sheet (EnemyArt builds every drawing's frame / flash / aura texture on first use), the drum,
## the island pictures. Held in _warm so the cache keeps them.
var _warm: Array[Resource] = []
var _warm_art: EnemyArt = null


func _preload() -> void:
	for path: String in [THRALL_SCENE, DRUM_PNG]:
		if ResourceLoader.exists(path):
			_warm.append(load(path))
	_warm_art = EnemyArt.get_for(&"ichor_thrall", Color.WHITE)
	for k: int in ISLANDS:
		var ip: String = SKY_DIR + "pieces/island_%d.png" % k
		if ResourceLoader.exists(ip):
			_warm.append(load(ip))
	for k2: int in ISLETS:
		var bp: String = SKY_DIR + "pieces/islet_%d.png" % k2
		if ResourceLoader.exists(bp):
			_warm.append(load(bp))
