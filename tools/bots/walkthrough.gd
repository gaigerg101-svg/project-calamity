extends Node
## Run 17 lead: THE WALKTHROUGH BOT. It runs on every build: god mode, from the SHOWCASE title card to the ending, through the opening, the
## landing room, the Hall, the walk out, the Cloister, the hook, the Fall, the dive, the choice and the ending, with no other cheat and no skip.
## It FAILS when the hero is stuck (no progress for 3 s while he has control), falls out of the world, or a debug-looking text is visible, or
## the ending is never reached. It captures a still every 2 s and a 12 fps strip of every cutscene into --out (stamped by the wrapper with the
## commit), and writes walk_log.json (stages with times, fails, every visible text). The lead looks at every frame.
##
##   python tools/bots/walkthrough.py --build=b1          (the wrapper: commit stamp, the windowed run, the contact sheets)
##
## The fighting is a frozen copy of Run 16's HumanBot (tools/bots/walk_fighter.gd), sharp and sure of every move: coverage, never balance.
## Windowed (it captures), so it needs a real window; godot_slot gives it its own user:// (GG's saves are never touched).

const STILL_EVERY: int = 120
const LEAN_STILL_EVERY: int = 240  ## Run 21 --lean: a still every 4 s (JPEG q90), strips only for --strips=<names>
var open_doors: bool = false  ## Run 25: --opendoors (walkthrough.py --opendoors=1): every Trials room clear on entry
var lean: bool = false
var pad_only: bool = false  ## Run 35 U item 8: --pad: the whole walk through gamepad events
var reader: bool = false  ## Run 30 S (the minute map): --reader reads every story line, still and card at a person's pace (never skips)
var still_every: int = STILL_EVERY
var strip_names: PackedStringArray = PackedStringArray()
const STRIP_EVERY: int = 5
var strip_max: int = 12 * 60  ## a strip stops after 12 s of one cutscene (Run 28 O: --strip_s=<s> for a longer one, e.g. the catch -> offer -> pick)
const STUCK_F: int = 180
const FIGHT_STAGES: Array[StringName] = [&"chamber", &"ledge", &"fall"]
const CUT_STAGES: Array[StringName] = [&"t1", &"t2", &"freeze", &"ending"]
## The story beats that are cutscenes (a 12 fps strip each); the short combat beats (parry stingers, hits) are not
const STORY_BEATS: Array[String] = ["finale_intro", "finale_t1", "finale_t2", "finale_freeze", "finale_kill", "finale_spare", "finale_landing", "fin_ledge_reveal", "opening_awaken", "opening_catch", "opening_push", "awakening", "fall_ground_close", "boss_phase", "finale_clash"]
const DEBUG_WORDS: Array[String] = ["DIVE", "DEBUG", "TODO", "FIXME", "NaN", "null", "placeholder", "PLACEHOLDER", "(wip)", "WIP", "PLAYTEST", "BREAK"]
## Run 18: the hero inside or on top of Desire's drawn body for more than this many ticks in play fails the walk
const OVERLAP_MAX: int = 2
const OVERLAP_PX: int = 40  ## Run 19: this many pixels where his drawn body and Desire's drawn body are both opaque = drawn on it
## Run 18: GG's 11 screenshots after Run 17 (docs/art_ref/gg_playtest_r17/), re-shot at the same spot every build.
## id -> [context prefix, ticks after entering it (fallback), move-id words that trigger it sooner, ticks after that move began]
const GG_SPOTS: Dictionary = {
	"r17_01_hall_lunge": ["finale:chamber", 30 * 60, ["snatch", "lunge", "glide"], 40, -1.0],
	"r17_02_title": ["title:title", 330, [], 0, -1.0],
	"r17_03_sky_opening": ["opening:lesson", 90, [], 0, -1.0],
	"r17_04_landing_room": ["landing", 4 * 60, [], 0, -1.0],
	"r17_05_cloister_overlap": ["finale:ledge", 2 * 60, [], 0, 0.9],
	"r17_06_cloister_box_mark": ["finale:ledge", 330, ["stoop", "rake", "grasp", "scythe", "spit", "shriek", "rain"], 18, 0.7],
	"r17_07_cloister_break": ["finale:finisher", 20, [], 0, -1.0],  ## Run 19: the edge finisher (was the offer stage)
	"r17_08_cloister_chunks": ["finale:ledge", 4 * 60, [], 0, 0.5],
	"r17_09_fall_3000m": ["finale:fall", 6 * 60, [], 0, -1.0],
	"r17_10_fall_1890m": ["finale:fall", 50 * 60, [], 0, 0.2],
	"r17_11_cutscene_ride": ["finale:freeze", 20, [], 0, -1.0],
	## Run 19: GG's 7 screenshots after Run 18 (docs/art_ref/gg_playtest_r18/)
	"r18_01_title": ["title:title", 340, [], 0, -1.0],
	"r18_02_hall_tall_form": ["finale:chamber", 8 * 60, [], 0, 0.97],
	"r18_03_sky_opening": ["opening:lesson", 100, [], 0, -1.0],
	"r18_04_cloister_dead_god": ["finale:ledge", 7 * 60, [], 0, 0.55],
	"r18_05_hero_eye_glow": ["finale:chamber", 9 * 60, [], 0, 0.9],  ## a 1x crop around his head (see _spots), once he has control
	"r18_06_fall_576m": ["finale:fall", 20 * 60, [], 0, 0.3],
	"r18_07_ride_cutscene": ["finale:freeze", 40, [], 0, -1.0],
	## Run 20: GG's screenshot after Run 19 (docs/art_ref/gg_playtest_r19/): the entrance reveal
	"r19_01_entrance_cutscene": ["finale:chamber", 420, [], 0, -1.0],
}
## Run 19 (brief section 8): at least 60 s at DAMAGE x1 at the start of every fight phase, then the build's damage cheat
const X1_TICKS: int = 0  ## GG live 12 Nov 22:25: "use 10x damage remember" (the brief asked 60 s at x1 per phase): x10 throughout
## Placeholder check: a visible flat ColorRect / Polygon2D in the WORLD (not a CanvasLayer UI) bigger than this is a leftover block
const PLACEHOLDER_MIN: float = 10.0
const PLACEHOLDER_OK: Array[String] = ["Fade", "fade", "Flash", "flash", "Letterbox", "letterbox", "Bar", "Hud", "HUD", "Curtain", "curtain", "Black", "Veil", "Sky", "sky", "Tint", "tint", "Dim", "dim", "Shade", "Mark", "mark", "Tele", "tele", "Danger", "danger", "Mask", "mask"]

var driver: bool = false
var out_dir: String = ""
var choice: StringName = &"killed"
var max_ticks: int = 15 * 60 * 60
var dmg_x: float = 1.0  ## --dmg=3: Esc > CHEATS > DAMAGE x (GG: speed up the test runs)
var _trials0: int = 0  ## Run 22: Trials.runs_finished when the walk began
var _tr_left: int = -1  ## Run 22: the Trials' enemies left last tick, and since when (a stall makes the bot flank)
var _tr_since: int = 0
var _flank_dir: int = 1
var _dn0: int = 0  ## Run 22: DamageNumbers.shown_total when the walk began
var _tbot: Node = null  ## Run 23 lead: the Trials fights are played by lane C's real bot (tools/r22/c_trials_bot.gd: Duelist-wait, flank, parry, beam-dash), one instance re-pointed per room
var _tbot_room: int = 0
var _tr_assists: Array[String] = []  ## Run 22: enemies the bot finished by their own die() after 12 s without a kill (reported, never hidden)
var _said_n: int = 0
var join_every: int = 5  ## Run 52 lead: --join_every=1 = the join ring every tick (W's per-tick joins); 5 = Run 27
# R58F begin
var r58f_allow_finale: bool = false  ## Run 58 F: --allow_finale (walkthrough.py --allow_finale=1): a walk may go past the Hall's gate; nobody passes it this run
# R63Z begin
var _r63z_end_wait: int = 0  ## Run 63 Z: ticks waited after the last fight's ending for the card, END OF CHAPTER 1, the credits and the title
var _r63z_card_noted: bool = false
# R63Z end
# R58F end
var stop_at: String = ""  ## Run 52 lead: --stop_at=<ctx prefix>: the walk finishes when it enters a context starting with this (a beat walk's end)
var joins_dir: String = ""  ## Run 27 T: --joins=<dir>: a 12 fps strip of every join (1.5 s before, 2.5 s after) into <dir>/<join>/NNNN.png
var _ring: Array[Image] = []
var _join_name: String = ""
var _join_left: int = 0
var _join_n: int = 0
var _marks_seen: int = 0
var joins_done: Array[String] = []
const JOIN_PRE: int = 30
const JOIN_POST: int = 30
var walk_class: StringName = &""  ## Run 27 T: --class=sword|magic|bow (the spar's pick); Run 46: empty = sword, rotate = the clock rotation


## Run 46 lead (Run 45 LEARNED 2): a walk's class never varies with the clock unless asked: empty -> sword; "rotate" -> the old minute rotation.
static func resolve_class(c: StringName) -> StringName:
	if c == &"":
		return &"sword"
	if c == &"rotate":
		return [&"sword", &"magic", &"bow"][int(Time.get_unix_time_from_system() / 60.0) % 3]
	return c
var start_at: String = "title"  ## --start=landing|finale only to debug the bot itself
var t: int = 0
var ctx: String = ""
var ctx_since: int = 0
var timeline: Array[Dictionary] = []
var fails: Array[String] = []
var texts: Dictionary[String, String] = {}  ## every visible text -> the context it was first seen in
var fighter: WalkFighter = null
var _room_id: int = 0
var _want: Dictionary[StringName, bool] = {}
var _down: Dictionary[StringName, bool] = {}
var _last_pos: Vector2 = Vector2.ZERO
var _last_progress: int = 0
var _last_boss_hp: int = -1
var _stuck_logged: bool = false
const HITCH_MAX_US: int = 400000  ## Run 26: a Trials room's worst frame in a --nocap walk
var _out_f: int = 0
var _strip: String = ""
var _strip_n: int = 0
var _strip_f: int = 0
var _stills: int = 0
var _over_f: int = 0
var _done: bool = false
var _key_f: int = 0
# R60O begin
var _r60o_probe: RefCounted = null  # R60O: --probe=
# R60O end
var _land_stall: int = 0
var _land_x: float = 0.0
var _gap_jump_f: int = 0
var _overlap_f: int = 0
var _overlaps: int = 0
var _spots_done: Dictionary[String, bool] = {}
var _runs0: int = 0
var _bot_us: int = 0  ## microseconds the bot's own checks spent this tick
var _x1_done: Dictionary = {}  ## fight context -> the tick its x1 minute began (-1: over)
var _move_id: String = ""
var _move_t: int = -1
var _move_ctx: String = ""
var _placeholders: Dictionary[String, String] = {}
# R56T begin
var _r56_caps: int = 0
var r56_greys: int = 0  ## Run 56 T: grey blockout pieces seen (the walk_log's "r56_greys"; > 0 = the yard is still a blockout)
var r58t_greys: int = 0  ## Run 58 T: the new tutorial's grey stand-ins seen (the walk_log's "r58t_greys"; > 0 = lane Y's art is not on yet)
# R56T end
var _frame_us: Dictionary = {}  ## context -> Array[int] of frame wall times in us (uncapped run: the real cost)
# R58F begin
var _r58f_slow: Array = []  ## Run 58 F: every frame over 20 ms as [tick, ms, place, heavy] (tools/r58f/frame_table.py: the worst frame at each room's start)
# R60B begin
var _r60b_seen: bool = false  ## Run 60 B: the walk has been in the arena at Cairnspire (its route's end stops the walk)
var _r60b_credits: bool = false
# R60B end
var _r58f_enters: Array = []  ## Run 58 F: [tick, context] at every `enter`
var _r58f_fights: Dictionary = {}  ## Run 58 F (Run 57 lesson 5): boss place -> {"max", "min", "seen"}: the boss's health while the walk was in its arena
# R58F end
var _last_us: int = 0
var _heavy: bool = false
var _drawn_max: Dictionary = {}  ## stage -> the most of Desire's drawn pixels seen inside his body core (-1: unreadable)


# R59T begin: a walk window that loses focus (other Godot windows on the desk) has every pressed action RELEASED by Godot, and a bot that
# presses only on change then stands still (lane F's first10 walk in the yard's MOVE; lane T's in forest:s0). The walk keeps the keys its
# bots held: a snapshot after each frame's physics (_process), restored before the next physics step (SceneTree.physics_frame) once the
# window lost focus in between. Bots still release keys inside their own ticks as before.
var _r59_focus_lost: bool = false
var _r59_held: Array[StringName] = []
var r59_restores: int = 0


func _r59_focus_guard() -> void:
	get_tree().physics_frame.connect(_r59_restore)
	get_window().focus_exited.connect(func() -> void: _r59_focus_lost = true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_r59_focus_lost = true


func _process(_d: float) -> void:
	_r59_held.clear()
	for a: StringName in InputMap.get_actions():
		if not String(a).begins_with("ui_") and Input.is_action_pressed(a):
			_r59_held.append(a)


func _r59_restore() -> void:
	if not _r59_focus_lost:
		return
	_r59_focus_lost = false
	for a: StringName in _r59_held:
		if not Input.is_action_pressed(a):
			Input.action_press(a)
			r59_restores += 1
	if r59_restores > 0:
		print("WALK %.1f R59T focus lost: %d held keys pressed again" % [float(t) / 60.0, r59_restores])


# R59T end
func _ready() -> void:
	# R59T begin
	_r59_focus_guard()
	# R59T end
	if driver:
		_drive_setup()
		return
	# the launcher: makes the driver as a sibling of the scenes (it must outlive every scene change), then opens the title card
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _drive_setup() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--choice="):
			choice = StringName(a.trim_prefix("--choice="))
		elif a.begins_with("--max="):
			max_ticks = int(float(a.trim_prefix("--max=")) * 60.0)
		elif a.begins_with("--dmg="):
			dmg_x = float(a.trim_prefix("--dmg="))
		elif a.begins_with("--start="):
			start_at = a.trim_prefix("--start=")
		# R60O begin
		elif a.begins_with("--probe=") or a.begins_with("--walk_probe="):  # R60O: a read-only probe by path (tools/r60o/probe.gd): attach(walk), tick(scene) each frame  # R62B: --walk_probe= (walkthrough.py's spelling: TestTools owns --probe=<ticks>)
			var ps: Script = load(a.substr(a.find("=") + 1)) as Script
			if ps != null:
				_r60o_probe = ps.new() as RefCounted
				_r60o_probe.call(&"attach", self)
		# R60O end
		elif a == "--reader":
			reader = true
			Story.bot_reads_all = true  # Run 31 S: a person who reads everything talks to everyone
		elif a == "--lean":
			lean = true
			still_every = LEAN_STILL_EVERY
		elif a.begins_with("--strips="):
			strip_names = a.trim_prefix("--strips=").split(",", false)
		elif a == "--opendoors":
			open_doors = true
		elif a.begins_with("--still_ticks="):
			still_every = maxi(1, int(a.trim_prefix("--still_ticks=")))  # Run 29: the whole-sequence strip (30 = 2 fps); after --lean
		elif a.begins_with("--strip_s="):
			strip_max = int(a.trim_prefix("--strip_s=")) * 60
		elif a.begins_with("--join_every="):
			join_every = maxi(1, int(a.trim_prefix("--join_every=")))
		elif a.begins_with("--stop_at="):
			stop_at = a.trim_prefix("--stop_at=")
		elif a.begins_with("--joins="):
			joins_dir = a.trim_prefix("--joins=")
		elif a.begins_with("--story_from="):
			Story.start_step = StringName(a.trim_prefix("--story_from="))  # Run 28 O: begin the R28 story at this step
		elif a.begins_with("--class="):
			walk_class = StringName(a.trim_prefix("--class="))
		# R61B begin
		elif a.begins_with("--skip_rooms="):
			r61b_skip_s = float(a.trim_prefix("--skip_rooms="))  # Run 61 B (F's N9): the SKIP ROOM walk
		# R61B end
		# R56T begin
		elif a == "--novice":
			R56Lessons.novice = true  # Run 56 T (ANSWERS 7b): the scenes' bots press only what a cap has shown for 60 ticks, 21 ticks before each new action
		# R56T end
		# R58F begin
		elif a == "--allow_finale":
			r58f_allow_finale = true  # Run 58 F: the only way a walk goes past the Hall's gate
		# R58F end
		elif a == "--pad":
			pad_only = true  # Run 35 U item 8: every press the bot makes is a gamepad event (PadSim), its aim the right stick
			InputSampler.pad_aim_sim = true
			PadSim.reset()
	# R59 begin
	if not pad_only:
		_r59_mute_real_pads()  # Run 59 lead: a real pad's drift released the bots' keys
	# R59 end
	# R61B begin
	_r61b_death_watch()  # F's R61 DEATH card waits for a press with the tree paused: the watcher presses CONTINUE
	# R61B end
	# Run 27 T: the story (F2 STORY > R27 STORY) plays in every walk, headless or not; the class picked at the spar is the flag's, else a
	# rotation by the clock's minute (sword, magic, bow: a different one each walk)
	Story.headless_on = true
	walk_class = resolve_class(walk_class)  # Run 46 lead: sword unless --class=rotate (Run 45 LEARNED 2)
	Story.bot_class = walk_class
	Story.bot_walk = true  # Run 28 O: the R28 route's playable story scenes walk him themselves
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r19/walk_local")
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("stills"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # with --fixed-fps 60 the run goes as fast as the machine draws
	Engine.max_fps = 0
	CheatsPage.register_f2()
	# R63G begin
	R63Card.walk_press_f = 30  # Run 63 G: a results card gets a real key press at 0.5 s, as a person's would (the walk's frame times stay real)
	# R63G end
	# R60O begin
	F2Tunables.set_value(CheatsPage.GOD, not OS.get_cmdline_user_args().has("--nogod"))  # coverage: god mode  # R60O: --nogod (a person-paced film at real stakes)
	# R60O end
	if open_doors:
		F2Tunables.set_value(CheatsPage.OPEN_DOORS, true)  # Run 25: GG's cheat (a fast look at every room; never the real walk)
	if dmg_x > 1.0:
		F2Tunables.set_value(CheatsPage.DAMAGE_X, dmg_x)  # GG (12 Nov): speed the tests up with the damage cheat
	process_physics_priority = -100  # its inputs are down before the hero's tick, as a key press is
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("spots"))
	Events.boss_move_started.connect(func(_b: Node, id: StringName) -> void:
		_move_id = String(id)
		_move_t = t
		_move_ctx = ctx)
	_runs0 = Showcase.runs_finished
	_trials0 = Trials.runs_finished
	if start_at == "opening":  # Run 18: the sky opening is its own cheat now (GG's spots 03/04): the opening, then the landing room
		get_tree().change_scene_to_file.call_deferred("res://rooms/finale/opening.tscn")
	elif start_at in ["title", "trials", "hall", "continue"]:  # Run 22: the TRIALS walk starts at the title too (the bot picks the entry); Run 24: THE HALL, CONTINUE
		Showcase.title(get_tree())
	elif start_at.begins_with("snow"):  # Run 37 W: the Snow's own walk: JUMP TO a Snow beat (--start=snow = snow_s1), the pieces chain on to the Cairnspire card
		JumpTo.go(get_tree(), "snow_s1" if start_at == "snow" else start_at)
	elif start_at.begins_with("desire_"):  # Run 47 lead: a Desire phase's own walk (JUMP TO desire_1|2|3; the census and the r47 lane check)
		JumpTo.go(get_tree(), start_at)
	elif start_at.begins_with("forest_") or start_at.begins_with("deep_") or start_at in ["sapheart", "climb_out", "awakening", "road", "evening"]:  # Run 52 lead: the Forest beats (lane W's beat walks)
		JumpTo.go(get_tree(), start_at)
	elif start_at.begins_with("wasteland"):  # Run 41 B: the Wasteland's own walk (--start=wasteland = wasteland_w1)
		JumpTo.go(get_tree(), "wasteland_w1" if start_at == "wasteland" else start_at)
	# R60B begin
	elif start_at.begins_with("cairnspire"):  # Run 60 B: the final boss's walk (JUMP TO cairnspire_r59 = the mouth, cairnspire_r59_hall, cairnspire = the card)
		JumpTo.go(get_tree(), start_at)
	# R60B end
	else:  # debugging the bot only: a build's walkthrough always starts at the title
		Showcase.active = true
		Showcase.step = 0 if start_at == "landing" else 1
		Showcase.next(get_tree())


# R59 begin
## Run 59 lead (diag): a real gamepad on the desk (device 0 tonight) streams its sticks' drift (left X 0.02-0.03, below the deadzone) as
## InputEventJoypadMotion; each one matches move_left / move_right and Input sets those actions RELEASED, undoing the bots'
## Input.action_press within a tick (forest:s0: pressed at t=42, released at t=43, stuck 3 s; window focused all along). A key walk drops
## every joypad binding from its own in-memory InputMap (never saved: the walk's settings do not persist); --pad walks keep them (PadSim).
# R61B begin
var r61b_skip_s: float = 0.0  ## Run 61 B (F's N9): --skip_rooms=<s>; 0 = off
var _r61b_skip_since: int = 0
var _r61b_skip_ctx: String = ""
var _r61b_skips: int = 0
var _r61b_skip_ctxs: Array[String] = []
var _r61b_end_wait: int = 0
const R61B_SKIP_SCRIPT: String = "res://game/ui/r61/r61_skip.gd"  ## F's R61Skip (by path: the walk parses without it)
const R61B_MENU_SCRIPT: String = "res://game/ui/r61/r61_menu.gd"  ## F's R61Menu


## Run 61 B (F's N9: "a walk that presses it in every room reaches END OF CHAPTER 1"): in every room (a new context, or the same context
## after the last skip: the yard's lessons share one), after r61b_skip_s seconds, when R61Skip.ok(tree) offers it, the walk presses Esc > SKIP ROOM
## (R61Menu.skip: S's sound, then the skip). The route's end (END OF CHAPTER 1 -> the credits -> the title) ends the walk as ever; the skips
## are notes ("R61B SKIP <ctx>") and R61Skip.log is printed at the end.
func _r61b_skip_tick() -> void:
	if ctx != _r61b_skip_ctx:
		_r61b_skip_ctx = ctx
		_r61b_skip_since = t
	if t - _r61b_skip_since < roundi(r61b_skip_s * 60.0):
		return
	if not ResourceLoader.exists(R61B_SKIP_SCRIPT) or not ResourceLoader.exists(R61B_MENU_SCRIPT):
		if _r61b_skips == 0:
			_fail("--skip_rooms: F's SKIP ROOM is not in this build (%s)" % R61B_SKIP_SCRIPT)
			_r61b_skips = -1
		return
	var sk: Script = load(R61B_SKIP_SCRIPT) as Script
	var done_log: Variant = sk.get(&"log")
	if done_log is Array and not (done_log as Array).is_empty() and String((done_log as Array)[(done_log as Array).size() - 1]) == "end":
		return  # END OF CHAPTER 1 was the last skip: the credits play out
	if not bool(sk.call(&"ok", get_tree())):
		return
	_r61b_skips += 1
	_note("R61B SKIP %d %s at %.1f s" % [_r61b_skips, ctx, float(t) / 60.0])
	if not ctx.begins_with("story:"):  # the yard's eleven lessons share one context: only places count toward a loop
		_r61b_skip_ctxs.append(ctx)
	if _r61b_skip_ctxs.size() >= 8:  # a skip that leads back: the same two rooms over and over is a loop (F's walk, 11:33: forest:s1 <-> s3, 60 skips)
		var tail: Array[String] = _r61b_skip_ctxs.slice(_r61b_skip_ctxs.size() - 8)
		var kinds: Dictionary = {}
		for c8: String in tail:
			kinds[c8] = true
		if kinds.size() <= 2:
			_fail("SKIP ROOM loops between %s (8 skips)" % str(kinds.keys()))
			_finish()
			return
	(load(R61B_MENU_SCRIPT) as Script).call(&"skip", get_tree())
	_r61b_skip_since = t


var _r61b_hook_f: int = 0
var _r61b_hook_noted: bool = false


## Run 61 B (N17): a person's first swing: when the hook ring the Rot Serpent's death lowered hangs in the arena (group r61b_hook_ring), the walk
## walks under it, points at it (the sampler's mouse seam) and presses E; once he has hung on it the ring is done (the road goes on by itself).
## True while it drives him. The walk's notes: "R61B HOOK ring seen / reached at <s>".
func _r61b_hook_tick() -> bool:
	var rn: Node = get_tree().get_first_node_in_group(&"r61b_hook_ring")
	if rn == null or not is_instance_valid(rn) or bool(rn.get(&"reached")):
		if rn != null and is_instance_valid(rn) and bool(rn.get(&"reached")) and not _r61b_hook_noted:
			_r61b_hook_noted = true
			_note("R61B HOOK ring reached at %.1f s (%d ticks after it hung)" % [float(t) / 60.0, _r61b_hook_f])
			for a: StringName in [&"grapple", &"move_left", &"move_right"]:
				Input.action_release(a)
			var hh: Hero = _hero()
			if hh != null:
				hh.input.mouse_override = null
		return false
	var h: Hero = _hero()
	if h == null:
		return false
	var ring: Node2D = rn.get(&"ring") as Node2D
	if ring == null:
		return false
	if _r61b_hook_f == 0:
		_note("R61B HOOK ring seen at %.1f s" % (float(t) / 60.0))
	_r61b_hook_f += 1
	var dx: float = ring.global_position.x - h.global_position.x
	if absf(dx) > 40.0:
		Input.action_release(&"move_left" if dx > 0.0 else &"move_right")
		Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
		return true
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	h.input.mouse_override = ring.global_position
	if _r61b_hook_f % 30 == 10:
		Input.action_press(&"grapple")
	elif _r61b_hook_f % 30 == 14:
		Input.action_release(&"grapple")
	return true


## Run 61 B (F's FEEL > R61 DEATH): a death on the route opens a card that waits for a press with the tree PAUSED (this walk stops ticking then):
## a watcher that runs while paused presses CONTINUE (R61Death.current.choose()) after a person's second on the card. By path: the walk parses
## without F's file. Notes go to the walk's log through `walk`.
const R61B_DEATH_SCRIPT: String = "res://game/ui/r61/r61_death.gd"


class _R61BDeathWatch extends Node:
	var walk: Node = null
	var script_ref: Script = null
	var on_card: int = 0
	var continues: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		if ResourceLoader.exists(R61B_DEATH_SCRIPT):
			script_ref = load(R61B_DEATH_SCRIPT) as Script

	func _process(_d: float) -> void:
		if script_ref == null:
			return
		var cur: Variant = script_ref.get(&"current")
		if cur == null or not is_instance_valid(cur as Object) or StringName(str((cur as Object).get(&"phase"))) != &"card":
			on_card = 0
			return
		on_card += 1
		if on_card == 60:  # a person reads the card for about a second, then CONTINUE (its first entry)
			continues += 1
			if walk != null and walk.has_method(&"_note"):
				walk.call(&"_note", "R61B DEATH card %d: CONTINUE" % continues)
			(cur as Object).call(&"choose")


func _r61b_death_watch() -> void:
	if get_node_or_null(^"R61BDeathWatch") != null:
		return
	var dw: _R61BDeathWatch = _R61BDeathWatch.new()
	dw.name = "R61BDeathWatch"
	dw.walk = self
	add_child(dw)


## The SKIP ROOM walk's verdict: R61Skip.log ends with "end" (the final arena's skip = END OF CHAPTER 1) and the walk never entered the Hall.
func _r61b_skip_verdict() -> void:
	if not ResourceLoader.exists(R61B_SKIP_SCRIPT):
		fails.append("--skip_rooms: F's SKIP ROOM is not in this build")
		return
	var lg: Variant = (load(R61B_SKIP_SCRIPT) as Script).get(&"log")
	var arr: Array = lg as Array if lg is Array else []
	# R63Z begin
	if R63ZLast.row():  # Run 63 Z (the lead, 00:40: GG's words replace "never the Hall"): with STORY > R63 LAST FIGHT ON the skip walk goes through the Hall; its verdict is the chapter's end reached (the credits after END OF CHAPTER 1)
		if not _r60b_credits:
			fails.append("SKIP ROOM walk (R63 LAST FIGHT): the credits never loaded after the last fight (R61Skip.log %s)" % str(arr))
		return
	# R63Z end
	if arr.is_empty() or String(arr[arr.size() - 1]) != "end":
		fails.append("SKIP ROOM walk: never reached END OF CHAPTER 1 (R61Skip.log ends %s)" % (str(arr[arr.size() - 1]) if not arr.is_empty() else "empty"))
	for e: Dictionary in timeline:
		if String(e.get("what", "")).begins_with("enter finale:"):
			fails.append("SKIP ROOM walk: entered the Hall (%s)" % String(e["what"]))
			break
	if not _r60b_credits:
		fails.append("SKIP ROOM walk: the credits never loaded after END OF CHAPTER 1")


func _r61b_skip_report() -> void:
	if r61b_skip_s <= 0.0 or not ResourceLoader.exists(R61B_SKIP_SCRIPT):
		return
	var lg: Variant = (load(R61B_SKIP_SCRIPT) as Script).get(&"log")
	_note("R61B SKIPS %d log=%s" % [_r61b_skips, str(lg)])
# R61B end


func _r59_mute_real_pads() -> void:
	var n: int = 0
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
				n += 1
	print("WALK joypad bindings dropped for a key walk: %d (connected pads: %s)" % [n, str(Input.get_connected_joypads())])


# R59 end
func _physics_process(_delta: float) -> void:
	if not driver or _done:
		return
	t += 1
	var now_us: int = Time.get_ticks_usec()
	# R58F begin
	if _last_us > 0 and t > 2 and now_us - _last_us - _bot_us > 20000:
		_r58f_slow.append([t, snappedf(float(now_us - _last_us - _bot_us) / 1000.0, 0.1), ctx.get_slice(":", 0) + (":" + ctx.get_slice(":", 1) if ctx.contains(":") else ""), _heavy])
	# R58F end
	if _last_us > 0 and t > 2 and not _heavy:
		var key: String = ctx.get_slice(":", 0) + (":" + ctx.get_slice(":", 1) if ctx.contains(":") else "")
		if not _frame_us.has(key):
			_frame_us[key] = [] as Array[int]
		(_frame_us[key] as Array[int]).append(maxi(0, now_us - _last_us - _bot_us))  # an Array is shared, a Packed array would be copied; minus the bot's own pixel reads
	_last_us = now_us
	_bot_us = 0
	# R58F begin
	if t % 30 == 0:
		_r58f_boss_tick()  # this frame is already skipped as heavy (t % 30): its cost is the bot's
	# R58F end
	_heavy = t % 30 == 0 or t % still_every == 0 or _strip != "" or (joins_dir != "" and t % join_every == 0)  # this frame's scans/captures are the bot's cost, not the game's: skip the next delta
	_want.clear()
	var c: String = _context()
	var prev_ctx: String = ctx
	# R56T begin
	while _r56_caps < R56Lessons.cap_log.size():  # Run 56 T: the tick each lesson's cap first shows (the reader grids of rounds 2-3 are cut from it)
		var cl: Array = R56Lessons.cap_log[_r56_caps]
		_note("r56t cap %s t=%d (%s)" % [String(cl[0]), t, String(cl[1])])
		_r56_caps += 1
	# R56T end
	if c != ctx:
		_note("enter " + c)
		# R58F begin
		_r58f_enters.append([t, c])  # Run 58 F: tools/r58f/frame_table.py
		# R58F end
		ctx = c
		ctx_since = t
		# R60B begin
		if c.begins_with("cairnspire:") and not _r60b_seen:
			_r60b_seen = true
			var r60b_h: Hero = _hero()
			if r60b_h != null:  # the critic's H1: the hero's real arrival numbers (the balance stage pins these)
				_note("R60B ARRIVAL level=%d xp=%d max_hp=%d hp=%d mana_max=%.0f weapon=%s" % [Loadout.level(), Loadout.xp, r60b_h.max_hp, r60b_h.hp, r60b_h.combat.mana_max, String(r60b_h.combat.weapon)])
		if _r60b_seen and get_tree().current_scene != null and get_tree().current_scene.scene_file_path.contains("credits") and not _r60b_credits:
			_r60b_credits = true
			_note("R60B NOTE credits")  # lane F's R60 FRAME: END OF CHAPTER 1 -> credits -> the title
		if c.begins_with("title") and _r60b_seen and not _done:
			_note("R60B the route's end: the far edge led to %s at %.1f s" % [c, float(t) / 60.0])  # END OF CHAPTER 1 (a BEGIN chain) or the title (a JUMP TO)
			_finish()
			return
		# R60B end
		if stop_at != "" and c.begins_with(stop_at):  # Run 52 lead: a beat walk's end
			_note("stop_at: entered %s at %.1f s" % [c, float(t) / 60.0])
			_finish()
			return
		if reader and (c.begins_with("finale:") or c.begins_with("trials:")):  # the minute map stops at the Hall's gate (never the Desire fight)
			_note("reader: the Hall's gate at %.1f s" % (float(t) / 60.0))
			_finish()
			return
		if (start_at.begins_with("snow") or start_at.begins_with("wasteland")) and c == "forest:card":  # Run 37 W: the Snow walk ends on the card it leads to
			_note("the Snow walk reached the Cairnspire card at %.1f s" % (float(t) / 60.0))
			_finish()
			return
		if start_at in ["title", "continue"] and c.begins_with("finale:"):  # Run 33 P: BEGIN / CONTINUE stop at the Hall's gate (never the Desire fight)
			_note("the Hall's gate reached at %.1f s: the BEGIN walk stops here" % (float(t) / 60.0))
			_finish()
			return
		# R58F begin
		if c.begins_with("finale:") and not r58f_allow_finale:  # Run 58 F (the lead, 14:04): EVERY walk stops at the Hall's gate, whatever its --start (twice in Run 58 a walk from a JUMP TO played on into Desire's fight); only --allow_finale=1 goes on
			_note("the Hall's gate reached at %.1f s: the walk stops here (no --allow_finale)" % (float(t) / 60.0))
			_finish()
			return
		# R58F end
		if X1_TICKS > 0 and c in ["finale:chamber", "finale:ledge", "finale:fall"] and not _x1_done.has(c):
			_x1_done[c] = t
			F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
			_note("x1 for %d s in %s" % [X1_TICKS / 60, c])
		_last_progress = t
		_stuck_logged = false
	_joins_tick(prev_ctx)
	while _said_n < StoryLines.said.size():  # Run 27 T: every story line in the log (the door lines, the chair line, the endings)
		_note("line " + StoryLines.said[_said_n])
		# R57S begin
		if String(StoryLines.said[_said_n]).begins_with("wl_") or String(StoryLines.said[_said_n]).begins_with("hook_"):
			_r57_line_shots[String(StoryLines.said[_said_n])] = 0  # Run 57 S: each Wasteland line / hook in place, one picture when it shows (the APPROVE grid)
		# R57S end
		_said_n += 1
	# R57S begin
	if ctx != _r57_ctx:  # Run 57 S (Block C): what is in his hand at each story / Forest arrival (the pick's weapon put away and back)
		_r57_ctx = ctx
		var r57_h: Hero = _hero()
		if r57_h != null and r57_h.combat != null and (ctx.begins_with("story:") or ctx == "forest:s0" or ctx == "forest:s1"):
			_note("hand %s weapon=%s unarmed=%s mana=%.0f/%.0f awake=%s" % [ctx, r57_h.combat.weapon, EmptyHands.story_unarmed(), r57_h.combat.mana, r57_h.combat.mana_max, Story.awake])
	if _r57_hook_n > StoryHook.log.size():
		_r57_hook_n = 0  # a new BEGIN reset the hooks' log
	while _r57_hook_n < StoryHook.log.size():  # Run 57 S: every partner hook the route calls (an empty line key: the walk shows it was reached)
		if not String(StoryHook.log[_r57_hook_n]).contains(":"):
			_note("hook " + StoryHook.log[_r57_hook_n])
		_r57_hook_n += 1
	var r57_l: StoryLines = StoryLines.current if StoryLines.busy() else null
	for r57_k: int in 2:
		if r57_l != null and is_instance_valid(r57_l) and r57_l.visible and _r57_line_shots.get(r57_l.id, 1) == 0 and r57_l.shown >= mini(r57_l.full.length(), R57_LINE_SHOT_LETTERS):
			_r57_line_shots[r57_l.id] = t
			DirAccess.make_dir_recursive_absolute(out_dir.path_join("lines"))
			_grab(out_dir.path_join("lines/%s.png" % r57_l.id))
		r57_l = r57_l._after if r57_l != null and is_instance_valid(r57_l) else null
	# R57S end
	var scene: Node = get_tree().current_scene
	# R60O begin
	if _r60o_probe != null:
		_r60o_probe.call(&"tick", scene)  # R60O
	# R60O end
	# R61B begin
	if r61b_skip_s > 0.0:
		_r61b_skip_tick()  # Run 61 B (F's N9): --skip_rooms=<s>: Esc > SKIP ROOM after <s> s in every room
	var r61b_hooking: bool = _r61b_hook_tick()  # Run 61 B (N17): the grapple's first swing onto the ring the Rot Serpent's death lowered (WORLD > R61 ROUTE)
	# R61B end
	# R63K begin
	_r63k_weapon_plan(scene)  # Run 63 K (the lead's concession list): with SKILLS > R63 THREE WEAPONS ON the walk holds each weapon in some area
	# R63K end
	if scene is ShowcaseTitle and _key_f == 0:  # the bot picks its entry (up / down does this for a player): Run 22 TRIALS; Run 24 BEGIN = the whole game, THE HALL, CONTINUE
		var want: String = {"trials": "TRIALS", "hall": "THE HALL", "continue": ShowcaseTitle.CONTINUE}.get(start_at, "BEGIN")
		var ti: ShowcaseTitle = scene as ShowcaseTitle
		# R59T begin: UI > R59 TITLE's menu (NEW GAME, CONTINUE, SETTINGS, THE LAB, QUIT): BEGIN is NEW GAME there; THE HALL / TRIALS show only
		# with TEST MODE (the walk turns it on, as a tester does on the title)
		if ti.shown.has("NEW GAME") and not ti.shown.has("BEGIN"):
			if want == "BEGIN":
				want = "NEW GAME"
			elif not ti.shown.has(want) and not Loadout.test_mode:
				Loadout.test_mode = true
				ti.r59_refresh()
		# R59T end
		ti.entry = maxi(0, ti.shown.find(want))
		if ti.shown.find(want) < 0:
			_fail("the title has no %s entry (shown: %s)" % [want, str(ti.shown)])
	if scene is ShowcaseTitle:
		_key_f += 1
		if _key_f >= 360 and _key_f % 150 == 60:  # Run 19: let the title card finish first (GG's title spots are the full card)
			_key(true)
		elif _key_f >= 360 and _key_f % 150 == 62:
			_key(false)
	elif scene is OpeningFall:
		_play_opening(scene as OpeningFall)
	elif scene is FinaleRoom:
		_play_finale(scene as FinaleRoom)
	elif scene != null and scene.scene_file_path.ends_with("landing.tscn"):
		_play_landing(scene)
	elif scene is TrialsRoom:
		_play_trials(scene as TrialsRoom)
	# R60B begin
	elif scene != null and scene.has_method(&"r59_bot_tick"):
		scene.call(&"r59_bot_tick", self)  # Run 60 B (X6): the final boss's arena at Cairnspire plays its own fight (R59Arena; never r57_*)
	# R60B end
	# R61B begin
	elif r61b_hooking:
		pass  # the hook swing drives him this tick (the stills and checks still run)
	# R61B end
	elif WalkForest.tick(self, scene):
		pass
	elif WalkSnow.tick(self, scene):  # Run 37 W: the Snow's SnowBot (tools/bots/walk_snow.gd)
		pass
	elif WalkWasteland.tick(self, scene):  # Run 41 B: the rebuilt Wasteland's bot (tools/r41b/walk_wasteland.gd)
		pass
	elif ctx.begins_with("story:"):
		_play_story(scene)
	elif scene is TrialsResults and t - ctx_since == 150:
		(scene as TrialsResults).dismiss()  # a player reads the card for 2.5 s, then presses a key
	if t - ctx_since == 90 and scene != null:  # the keys card ("press any key to close"): a player presses a key about 1.5 s in
		var h0: Hero = _hero()
		var hud: Node = h0.get_node_or_null(^"HeroHud") if h0 != null else null
		if hud != null and hud.has_method(&"dismiss_card"):
			hud.call(&"dismiss_card")
	if start_at == "opening":
		if ctx == "opening:over" and t - ctx_since == 150:
			get_tree().change_scene_to_file.call_deferred("res://rooms/showcase/landing.tscn")
		elif (ctx == "landing" and t - ctx_since >= 270) or ctx == "movement_lab":
			_note("the opening run ends in the landing room")
			_finish()
	if fighter == null or not fighter.is_physics_processing():
		_apply()
	for k: String in _x1_done.keys():
		if int(_x1_done[k]) >= 0 and t - int(_x1_done[k]) >= X1_TICKS:
			_x1_done[k] = -1
			if dmg_x > 1.0:
				F2Tunables.set_value(CheatsPage.DAMAGE_X, dmg_x)
			_note("x%s again after %d s at x1 in %s" % [dmg_x, X1_TICKS / 60, k])
	if start_at == "trials" and Trials.runs_finished > _trials0 and not _done:  # Run 22: the Trials run is back at the title
		_note("the TRIALS run is back at the title: %s" % str(Trials.stats))
		_finish()
		return
	# R63Z begin
	if r58f_allow_finale and Showcase.runs_finished > _runs0 and not _done and _r63z_end_wait < 3600:  # Run 63 Z (the lead, 04:25): a walk through the last fight logs its end in order: G's results card, END OF CHAPTER 1 (enter chapter_card), the credits (R60B NOTE credits), the title (the route's end): it waits for the title, 60 s at most
		_r63z_end_wait += 1
		if not _r63z_card_noted:
			for r63z_n: Node in get_tree().root.get_children():
				if r63z_n is R63Card:
					_r63z_card_noted = true
					_note("R63Z NOTE results_card")
		if _r63z_end_wait == 3600:
			_note("R63Z NOTE the title never came 60 s after the ending")
		return
	# R63Z end
	# R61B begin
	if r61b_skip_s > 0.0 and Showcase.runs_finished > _runs0 and not _done and not _r60b_credits and _r61b_end_wait < 1200:
		_r61b_end_wait += 1  # the SKIP walk's last skip (END OF CHAPTER 1) counts the run finished before the credits load: wait for them (20 s at most)
		return
	# R61B end
	if Showcase.runs_finished > _runs0 and not _done:  # Run 19: a BEGIN run went back to the title after its ending
		_note("the BEGIN run is back at the title (%s)" % String(Showcase.last_result))
		_finish()
		return
	var b0: int = Time.get_ticks_usec()
	_checks(scene)
	_bot_us += Time.get_ticks_usec() - b0  # Run 19: the drawn-overlap reads cost the bot, not the game (subtracted from the next frame)
	_spots()
	_capture()
	if t >= max_ticks and not _done:
		_fail("never reached the ending in %d s (last: %s)" % [max_ticks / 60, ctx])
		_finish()


# ------------------------------------------------------------------ where are we
func _context() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return "none"
	if scene is ShowcaseTitle:
		return "title:" + String((scene as ShowcaseTitle).card)
	if scene is OpeningFall:
		return "opening:" + String((scene as OpeningFall).stage)
	if scene is FinaleRoom:
		var r: FinaleRoom = scene as FinaleRoom
		var s: String = "finale:" + String(r.stage)
		if r.stage == &"fall" and is_instance_valid(r.desire) and r.desire.state == &"spent":
			s += ":spent"
		return s
	if scene is TrialsRoom:
		var tr: TrialsRoom = scene as TrialsRoom
		return "trials:room%d%s" % [tr.room_i + 1, ":open" if tr.exit_open else ""]
	if scene is TrialsResults:
		return "trials:results"
	# R60B begin
	if scene.has_method(&"r59_walk_context"):
		return String(scene.call(&"r59_walk_context"))  # Run 60 B: cairnspire:<state>[:wait]
	# R60B end
	var fc: String = WalkForest.context(scene)  # Run 28: lane W's Forest and its Cairnspire card
	if fc != "":
		return fc
	var sc: String = WalkSnow.context(scene)  # Run 37 W: the Snow's pieces
	if sc != "":
		return sc
	var wcx: String = WalkWasteland.context(scene)  # Run 41 B: the rebuilt Wasteland
	if wcx != "":
		return wcx
	if Story.active:  # Run 27 T: the story's scenes (stills, home, the spar, the card, the cliff)
		# R57S begin
		if Story.step == &"training" and scene.get(&"r57_waking") == true:
			return "story:training_wake"  # Run 57 S (R57 NO FALL): Desire's waking at the spar's end (--strips=wake films only it)
		# R57S end
		return "story:" + String(Story.step)
	return scene.scene_file_path.get_file().get_basename()


func _cutscene() -> bool:
	if Beats.is_playing() and String(Beats.current()) in STORY_BEATS:
		return true
	var scene: Node = get_tree().current_scene
	if scene is ShowcaseTitle:
		return true  # the title and controls cards: a strip, so the lead sees them
	if scene is FinaleRoom:
		return (scene as FinaleRoom).stage in CUT_STAGES
	if scene is OpeningFall:
		return String((scene as OpeningFall).stage) in ["awaken", "catch", "over", "push", "reach"]
	if Story.active and not (String(Story.step) in ["street", "town", "home", "road"] and Story.route28() or Story.step == &"street"):
		return true  # Run 27 T: the story's cutscenes (the spar is played; R28: home, the town and the road are played too)
	return false


## Run 27 T: the story. The stills and the lines are read like a quick player: each line is let type for a moment, then skipped (Jump);
## the spar room (lane S) is played by its own seam when it has one (bot_tick), else waited through.
func _play_story(scene: Node) -> void:
	var step: String = String(Story.step)
	if (step == "street" or step == "town" or step == "training") and scene != null and scene.has_method(&"bot_tick"):  # Run 30 S: the training ground
		scene.call(&"bot_tick", self)
		return
	if joins_dir != "" or reader:
		return  # a joins walk (or --reader, the minute map) waits through every line and still (the strips show the scenes at a person's pace)
	var skip_every: int = 45
	# R59T begin: Run 59 F (N13): the talk key moves a line on (jump with STORY > R59 TALK KEY OFF)
	if (t - ctx_since) % skip_every == 30:
		_act(TalkKey.action(), true)
	elif (t - ctx_since) % skip_every == 32:
		_act(TalkKey.action(), false)
	# R59T end


func _hero() -> Hero:
	return get_tree().get_first_node_in_group(&"hero") as Hero


# ------------------------------------------------------------------ playing
func _play_opening(r: OpeningFall) -> void:
	var h: Hero = r.hero
	if h == null:
		return
	if String(r.stage) != "lesson":
		return
	var l: Dictionary = r.call(&"_lesson") as Dictionary
	var id: String = String(l.get("id", ""))
	var tgt: Node2D = r.get(&"_target") as Node2D
	if tgt == null or not is_instance_valid(tgt):
		var line: Array = r.get(&"_line") as Array
		for p: Variant in line:
			if p is Node2D and is_instance_valid(p):
				tgt = p as Node2D
				break
	if tgt != null:
		var dx: float = tgt.global_position.x + 24.0 - h.global_position.x
		if absf(dx) > 10.0:
			_walk(1 if dx > 0.0 else -1)
		h.input.mouse_override = tgt.global_position
	match id:
		"dash":
			if t % 30 == 0:
				_want[&"dash"] = true
		"attack", "duel":
			if t % 2 == 0:
				_want[&"attack_a"] = true
			if id == "duel" and t % 24 == 0:
				_want[&"parry"] = true
		"drop":
			if h.is_on_floor():
				_want[&"move_down"] = true
				if t % 20 == 0:
					_want[&"jump"] = true


func _play_landing(scene: Node) -> void:
	var h: Hero = _hero()
	if h == null:
		return
	var goal_x: float = 1300.0
	var goal_y: float = 0.0
	var best: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not e.is_inside_tree() or bool(e.get(&"dead")):
			continue
		var d: float = absf(e.global_position.x - h.global_position.x)
		if d < best:
			best = d
			goal_x = e.global_position.x
			goal_y = e.global_position.y
	var dx: float = goal_x - h.global_position.x
	if absf(dx) > 30.0 or best == INF:
		_walk(1 if dx > 0.0 else -1)
	h.input.mouse_override = Vector2(goal_x, h.global_position.y - 20.0)
	if best < 80.0 and t % 2 == 0:
		_want[&"attack_a"] = true
	if best < 80.0 and t % 40 == 0:
		_want[&"parry"] = true
	if best < 80.0 and goal_y > h.global_position.y + 24.0 and h.is_on_floor() and bool(h.call(&"_on_oneway")):
		_want[&"move_down"] = true  # it is under him (he stands on a one-way platform): Down drops through, but only from the ground state
		_want.erase(&"jump")
		_want.erase(&"attack_a")
		_want.erase(&"parry")
	# a step or a body in the way: jump it (never while he means to drop)
	if absf(h.global_position.x - _land_x) < 1.0:
		_land_stall += 1
	else:
		_land_stall = 0
	_land_x = h.global_position.x
	if _land_stall > 30 and _land_stall % 30 == 1 and not bool(_want.get(&"move_down", false)):
		_want[&"jump"] = true


## Run 22: the Trials: fight the nearest foe like the landing room; when the way on is open, walk to it (the shrine is passed by).
func _play_trials(room: TrialsRoom) -> void:
	if DamageNumbers.shown_total > _dn0:  # Run 22: no damage digits in the Trials (the brief), drawn ones included (not only Labels)
		_fail("damage digits drawn in the Trials (%d) at %s" % [DamageNumbers.shown_total - _dn0, ctx])
		_dn0 = DamageNumbers.shown_total
	if t % 300 == 0:
		var hh: Hero = _hero()
		var who: Array[String] = []
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			if not bool(n.get(&"dead")):
				who.append("%s@%d" % [n.name, int((n as Node2D).global_position.x)])
		_note("trials room %d: wave %d / %d, left %d %s, exit %s, hero %s, stage %s" % [room.room_i + 1, room.wave, room.waves.size(), Trials.enemies_left(), str(who), str(room.exit_open), str(hh.global_position.round()) if hh != null else "-", String(Trials.stage)])
	if room.exit_open and Trials.enemies_left() == 0:
		if _tbot != null and _tbot_room == room.get_instance_id() and int(_tbot.get(&"finished_tick")) < 0:
			return  # Run 23: the Trials bot walks to the door itself
		var h: Hero = _hero()
		if h == null:
			return
		var ex: float = float(room.rd.get("exit_x", room.room_w - 44.0)) + 12.0
		_walk(1 if ex > h.global_position.x else -1)
		if absf(h.global_position.x - _land_x) < 1.0:
			_land_stall += 1
		else:
			_land_stall = 0
		_land_x = h.global_position.x
		if _land_stall > 20 and _land_stall % 20 == 1:
			_want[&"jump"] = true
		return
	# Run 22: an enemy that blocks from the front (the Warded Pilgrim's ward, an Acolyte's ward on an ally) does not die to a stand-and-hit:
	# a player targets the Acolyte first and gets behind the Pilgrim (jump over / dash through). The bot does both.
	var left_now: int = Trials.enemies_left()
	if left_now != _tr_left:
		_tr_left = left_now
		_tr_since = t
	var h2: Hero = _hero()
	if h2 == null:
		return
	if t - _tr_since > 720 and left_now > 0:  # 12 s without a kill: the bot is not a player; finish the nearest blocker by its own death path
		var best: Node = null
		var bd: float = INF
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			if bool(n.get(&"dead")) or not n.has_method(&"die"):
				continue
			var d: float = absf((n as Node2D).global_position.x - h2.global_position.x)
			if d < bd:
				bd = d
				best = n
		if best != null:
			_tr_assists.append("room %d: %s" % [room.room_i + 1, best.name])
			_note("ASSIST (the bot could not beat it in 12 s): %s in room %d" % [best.name, room.room_i + 1])
			best.call(&"die")
			_tr_since = t
			return
	if _trials_bot(room):
		return
	var aco: Node2D = null
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n is HollowAcolyte and not bool(n.get(&"dead")):
			aco = n as Node2D
			break
	if aco != null:
		var dxa: float = aco.global_position.x - h2.global_position.x
		if absf(dxa) > 30.0:
			_walk(1 if dxa > 0.0 else -1)
		h2.input.mouse_override = Vector2(aco.global_position.x, h2.global_position.y - 20.0)
		if absf(dxa) < 80.0 and t % 2 == 0:
			_want[&"attack_a"] = true
		if t % 90 == 0 and h2.is_on_floor():
			_want[&"jump"] = true  # over whatever stands between
		return
	# the Warded Pilgrim: GRAPPLE (E) its ward (the hook point in group grapple_ring): the ward is torn aside and he is open (its own rule)
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var ring: Node2D = n as Node2D
		var owner_p: Node = ring.get_parent() if ring != null else null
		while owner_p != null and not (owner_p is WardedPilgrim):
			owner_p = owner_p.get_parent()
		if owner_p == null or bool(owner_p.get(&"dead")) or absf(ring.global_position.x - h2.global_position.x) > 180.0:
			continue
		if (t - _tr_since) % 150 < 4:
			h2.input.mouse_override = ring.global_position
			_want[&"grapple"] = true
			return
		break
	if t - _tr_since > 180 and left_now > 0:  # 3 s without a kill: flank (over / through to its back), then turn and hit
		var k: int = (t - _tr_since - 180) % 120
		if k == 0:
			_flank_dir = 1 if _nearest_x(h2) > h2.global_position.x else -1
		if k < 40:
			_walk(_flank_dir)
			if k == 1 and h2.is_on_floor():
				_want[&"jump"] = true
			if k == 8:
				_want[&"dash"] = true
			return
	_play_landing(room)


## Run 23 lead (brief: "the Trials mode borrows c_bot's Duelist-wait and flank logic"): lane C's bot plays the room (waves, fights, the exit);
## the walk keeps its own checks and its 12 s ASSIST counter. True while the bot drives (the walk's own fight code is the fallback).
func _trials_bot(room: TrialsRoom) -> bool:
	if _tbot == null:
		var sc: Script = load("res://tools/r22/c_trials_bot.gd") as Script
		if sc == null:
			return false
		_tbot = sc.new() as Node
		_tbot.name = "TrialsBot"
		add_child(_tbot)
		_tbot.call(&"setup", room, 1)
		_tbot_room = room.get_instance_id()
		_note("the Trials bot (tools/r22/c_trials_bot.gd) plays the rooms")
	elif _tbot_room != room.get_instance_id():
		_tbot_room = room.get_instance_id()
		_tbot.set(&"room", room)
		_tbot.set(&"hero", room.hero)
		_tbot.set(&"finished_tick", -1)
	return int(_tbot.get(&"finished_tick")) < 0


func _nearest_x(h: Hero) -> float:
	var best: float = INF
	var bx: float = h.global_position.x
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or bool(e.get(&"dead")):
			continue
		var d: float = absf(e.global_position.x - h.global_position.x)
		if d < best:
			best = d
			bx = e.global_position.x
	return bx


func _play_finale(r: FinaleRoom) -> void:
	if r.get_instance_id() != _room_id:
		_room_id = r.get_instance_id()
		_new_fighter(r)
	var fight: bool = r.stage in [&"chamber", &"ledge"] and not Beats.is_playing()
	if fighter != null:
		if fight and not fighter.is_physics_processing():
			_release_mine()
			fighter.died_tick = -1
			fighter.won_tick = -1
			fighter.set_physics_process(true)
		elif not fight and fighter.is_physics_processing():
			fighter.set_physics_process(false)
			fighter.release_all()
		if fight:
			fighter.died_tick = -1  # god mode: a pit respawn is not the end of the walk
	if fight:
		return
	var h: Hero = r.hero
	match r.stage:
		&"walk":
			_walk(1)
			if absf(h.global_position.x - _land_x) < 0.5 and h.is_on_floor():
				_land_stall += 1
				if _land_stall % 30 == 29:
					_want[&"jump"] = true
			else:
				_land_stall = 0
			_land_x = h.global_position.x
		&"offer":  # Run 18 A (no hooks in phase 2): the Cloister ends on a blow that lands on it at the edge; a chest ring only if one shows
			var ring: Node2D = r.desire.chest_ring
			if ring != null and ring.is_visible_in_tree():
				h.input.mouse_override = ring.global_position
				var dx: float = ring.global_position.x - h.global_position.x
				if absf(dx) > 120.0:
					_walk(1 if dx > 0.0 else -1)
				if t % 24 == 0:
					_want[&"grapple"] = true
			else:
				var dp: Vector2 = r.desire.global_position
				h.input.mouse_override = dp + Vector2(0.0, -30.0)
				var dxe: float = dp.x - h.global_position.x
				if absf(dxe) > 34.0:
					_walk(1 if dxe > 0.0 else -1)
				if absf(dxe) < 70.0 and t % 2 == 0:
					_want[&"attack_a"] = true
		&"fall":  # the fight in the air (its own pursuit: the frozen fighter cannot chase in the air), then the dive into its spent body
			var spent: bool = r.desire.state == &"spent"
			var aim: Vector2 = r.desire.global_position + Vector2(0.0, -30.0)
			h.input.mouse_override = aim
			var dx2: float = r.desire.global_position.x - h.global_position.x
			if absf(dx2) > (6.0 if spent else 40.0):
				_walk(1 if dx2 > 0.0 else -1)
			elif not spent and absf(dx2) < 44.0:
				_walk(-1 if dx2 > 0.0 else 1)  # not inside its body
			if r.desire.global_position.y > h.global_position.y + (0.0 if spent else 30.0):
				_want[&"move_down"] = true
			if not spent:
				if h.global_position.distance_to(r.desire.global_position) < 120.0 and t % 2 == 0:
					_want[&"attack_a"] = true
				if t % 36 == 0:
					_want[&"parry"] = true
				if r.desire.global_position.y < h.global_position.y - 60.0 and t % 50 == 0:
					_want[&"jump"] = true
		&"choose":
			_want[&"attack_a" if choice == &"killed" else &"grapple"] = true
		&"over":
			_over_f += 1
			if _over_f >= 240:
				_note("the ending reached: " + String(r.result))
				_finish()


func _new_fighter(r: FinaleRoom) -> void:
	if fighter != null and is_instance_valid(fighter):
		fighter.release_all()
		fighter.queue_free()
	fighter = WalkFighter.new()
	fighter.name = "WalkFighter"
	fighter.wrong_first = 0.0
	fighter.wrong_later = 0.0
	fighter.wrong_knows = 0.0
	fighter.panic_chance = 0.0
	add_child(fighter)
	fighter.setup(r.hero, r.desire, r, &"parry", 1, true)
	fighter.target_stage = &"walkthrough"  # never "won" before the ending; the walkthrough switches it on and off by stage
	fighter.set_physics_process(false)


# ------------------------------------------------------------------ checks
func _checks(scene: Node) -> void:
	var h: Hero = _hero()
	if h == null or not is_instance_valid(h):
		return
	var p: Vector2 = h.global_position
	if not p.is_finite() or absf(p.x) > 20000.0 or absf(p.y) > 20000.0:
		_fail("out of the world at %s (%s)" % [p, ctx])
		_finish()
		return
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and scene is FinaleRoom:
		var lim: Rect2 = Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)
		if not lim.grow(96.0).has_point(p):
			_out_f += 1
			if _out_f == 60:
				_fail("outside the camera's room for 1 s at %s (%s)" % [p.round(), ctx])
		else:
			_out_f = 0
	# progress: he moves, the context changes, the boss is hurt, or a cutscene / card / beat has the screen
	var boss_hp: int = -1
	if scene is FinaleRoom and is_instance_valid((scene as FinaleRoom).desire):
		boss_hp = (scene as FinaleRoom).desire.health.hp
	var passive: bool = (ctx == "finale:fall" and t - ctx_since < 6 * 60) or _cutscene() or ctx.begins_with("title") or ctx.begins_with("opening") or ctx.ends_with(":choose") or ctx.ends_with(":over") or ctx.ends_with(":offer") or ctx.ends_with(":wait") or ctx == "trials:results" or (ctx.begins_with("trials:room") and t - ctx_since < 90) or not h.input.enabled
	if p.distance_to(_last_pos) > 6.0 or boss_hp != _last_boss_hp or passive:
		_last_pos = p
		_last_boss_hp = boss_hp
		_last_progress = t
		_stuck_logged = false
	elif t - _last_progress >= STUCK_F and not _stuck_logged:
		_stuck_logged = true
		_fail("stuck for 3 s at %s (%s)" % [p.round(), ctx])
		_want[&"jump"] = true
	if t % 30 == 0:
		_scan_text(get_tree().root)
	if t % 60 == 0 and scene != null:
		_scan_placeholders(scene)
	_check_overlap(scene, h)
	_track_holds(scene)


## Run 18/19: the hero is never inside or on top of Desire's drawn body in play (GG's 05_cloister_overlap, 06_fall_576m).
## Run 19 (brief section 7): the check reads DRAWN SILHOUETTES of every sprite type (Sprite2D and AnimatedSprite2D) on both sides: the
## pixels where his drawn body and Desire's drawn body are both opaque, in every phase and form.
func _check_overlap(scene: Node, h: Hero) -> void:
	# R57W begin
	if scene != null and scene.has_method(&"r57_overlap_fail") and h != null:
		var r57_why: String = String(scene.call(&"r57_overlap_fail", h))  # Run 57 W: the new boss's overlap rule (BOSS_DESIGN section 1: hull pixels > 2 ticks, a near leg > half his body > 12 ticks)
		if r57_why != "":
			_fail(r57_why)
		return
	# R57W end
	if not (scene is FinaleRoom) or _cutscene() or Beats.is_playing():
		_overlap_f = 0
		return
	var r: FinaleRoom = scene as FinaleRoom
	if not (r.stage in FIGHT_STAGES) or not is_instance_valid(r.desire) or r.desire.state == &"spent":
		_overlap_f = 0
		return
	var over: bool = false
	var box: Rect2 = Rect2(h.global_position + Vector2(-40.0, -80.0), Vector2(80.0, 90.0))
	var drawn: int = -1
	var near: bool = false
	var any: bool = false
	for e: Array in _drawn_sprites(r.desire, false):  # cheap first: does any of its drawn rects reach his box at all?
		any = true
		if (e[1] as Rect2).intersects(box):
			near = true
			break
	if any and not near:
		drawn = 0
	elif near:
		var hero_mask: Dictionary = _drawn_mask(h, box, true)
		if not hero_mask.is_empty():
			drawn = _drawn_px_in(r.desire, box, hero_mask)
			pass  # the pixel read's time is subtracted from the frame (_bot_us)
	var dk: String = String(r.stage)
	_drawn_max[dk] = maxi(int(_drawn_max.get(dk, -2)), drawn)
	if drawn >= 0:
		over = drawn >= OVERLAP_PX  # Desire's drawn pixels on his drawn pixels, in every phase and form
	elif r.desire.has_method(&"overlaps_hero"):
		over = bool(r.desire.call(&"overlaps_hero"))
	if over:
		_overlap_f += 1
		if _overlap_f == OVERLAP_MAX + 1:
			_overlaps += 1
			if _overlaps <= 5:
				_fail("the hero drawn on Desire's body for > %d ticks at %s (%s, %d px shared)" % [OVERLAP_MAX, h.global_position.round(), ctx, drawn])
				_grab(out_dir.path_join("spots/overlap_%02d.png" % _overlaps))
	else:
		_overlap_f = 0


var _img_cache: Dictionary = {}
var _hold_sig: String = ""
var _hold_n: int = 0
var _hold_name: String = ""
var _holds: Dictionary = {}  ## stage -> {"max": ticks, "over12": count of holds > 12 ticks, "worst": signature of the longest}
var _hold_hs: int = 0  ## Run 48: the current hold's hit-stop ticks (kept out of _hold_n)
var _hold_dtick: int = -1
var _hs_holds: Dictionary = {}  ## Run 48: stage -> {"max": the longest hold that had hit-stop ticks, all its ticks, "hs": of which frozen, "worst": where}


## Run 19 (critic B1: frame holds were never measured): how long Desire's drawn picture stays the SAME drawing (same image, same frame,
## same flip), per stage. A hold over 12 ticks is logged (authored poses may be long; the report names them). Not a fail.
func _track_holds(scene: Node) -> void:
	var r: FinaleRoom = scene as FinaleRoom
	if r == null or not is_instance_valid(r.desire):
		return
	var parts: PackedStringArray = []
	for e: Array in _drawn_sprites(r.desire, false):
		parts.append("%d:%s:%s" % [(e[0] as Image).get_instance_id(), e[2], e[3]])
	var sig: String = "|".join(parts)
	var stage: String = String(r.stage)
	# Run 48 F (the lead): a tick where Desire is frozen by a landed hit's hit-stop (its Actor tick did not advance while it physics-processes:
	# the census's own test) is not counted in the hold; those ticks are kept apart and reported as "hs holds" (the freeze GG keeps), never hidden.
	var dtick: int = r.desire.tick
	var frozen: bool = dtick == _hold_dtick and r.desire.is_physics_processing()
	_hold_dtick = dtick
	if sig == _hold_sig and sig != "":
		if frozen:
			_hold_hs += 1
		else:
			_hold_n += 1
	else:
		if _hold_n > 0:
			var d: Dictionary = _holds.get(stage, {"max": 0, "over12": 0, "worst": ""}) as Dictionary
			if _hold_n > 12:
				d["over12"] = int(d["over12"]) + 1
			if _hold_n > int(d["max"]):
				d["max"] = _hold_n
				d["worst"] = "%s at %.1f s" % [_hold_name, float(t) / 60.0]
			_holds[stage] = d
		if _hold_hs > 0:
			var dh: Dictionary = _hs_holds.get(stage, {"max": 0, "hs": 0, "worst": ""}) as Dictionary
			if _hold_n + _hold_hs > int(dh["max"]):
				dh["max"] = _hold_n + _hold_hs
				dh["hs"] = _hold_hs
				dh["worst"] = "%s at %.1f s" % [_hold_name, float(t) / 60.0]
			_hs_holds[stage] = dh
		_hold_sig = sig
		_hold_n = 0 if frozen else 1
		_hold_hs = 1 if frozen else 0
		_hold_name = "?"
		var vis: Array[Node] = r.desire.find_children("*", "DesireVisual", true, false)
		if not vis.is_empty():  # critic B2: name the clip and drawing, not a sprite id
			_hold_name = "%s #%d" % [String(vis[0].get(&"anim")), int(vis[0].get(&"drawing"))]


## Every visible drawn sprite under `root` (Sprite2D, AnimatedSprite2D) as [image, world rect, source rect, flip_h, flip_v]; afterimages,
## glows, shadows, trails, reflections and the hero's weapon/effects layers are not a body.
func _drawn_sprites(root: Node, hero_side: bool) -> Array:
	var out: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		var ci: CanvasItem = n as CanvasItem
		if ci == null or not ci.is_visible_in_tree() or ci.modulate.a < 0.5 or ci.self_modulate.a < 0.5:
			continue
		var nm: String = String(n.name).to_lower()
		if nm.contains("after") or nm.contains("glow") or nm.contains("shadow") or nm.contains("trail") or nm.contains("reflect") or nm.contains("ghost") or nm.contains("smear"):
			continue
		if hero_side and (nm.contains("weapon") or nm.contains("sword") or nm.contains("bow") or nm.contains("fx") or nm.contains("arc") or nm.contains("eye") or nm.contains("wing")):
			continue  # his body only
		var tex: Texture2D = null
		var r: Rect2 = Rect2()
		var src: Rect2 = Rect2()
		var fh: bool = false
		var fv: bool = false
		var pos: Vector2 = Vector2.ZERO
		if n is Sprite2D:
			var sp: Sprite2D = n as Sprite2D
			if sp.texture == null:
				continue
			tex = sp.texture
			r = sp.get_rect()
			src = sp.region_rect if sp.region_enabled else Rect2(Vector2.ZERO, sp.texture.get_size())
			if not sp.region_enabled and (sp.hframes > 1 or sp.vframes > 1):
				var fs: Vector2 = sp.texture.get_size() / Vector2(sp.hframes, sp.vframes)
				src = Rect2(Vector2(sp.frame % sp.hframes, sp.frame / sp.hframes) * fs, fs)
			fh = sp.flip_h
			fv = sp.flip_v
			pos = sp.global_position
		elif n is AnimatedSprite2D:
			var asp: AnimatedSprite2D = n as AnimatedSprite2D
			if asp.sprite_frames == null or not asp.sprite_frames.has_animation(asp.animation):
				continue
			tex = asp.sprite_frames.get_frame_texture(asp.animation, asp.frame)
			if tex == null:
				continue
			var sz: Vector2 = tex.get_size()
			var off: Vector2 = asp.offset - (sz / 2.0 if asp.centered else Vector2.ZERO)
			r = Rect2(off, sz)
			src = Rect2(Vector2.ZERO, sz)
			if tex is AtlasTexture:
				src = (tex as AtlasTexture).region
				tex = (tex as AtlasTexture).atlas
			fh = asp.flip_h
			fv = asp.flip_v
			pos = asp.global_position
		else:
			continue
		var gs: Vector2 = (n as Node2D).global_scale
		if gs.x < 0.0:
			fh = not fh  # a parent flipped by scale.x = -1
		var tl: Vector2 = pos + r.position
		if gs.x < 0.0:
			tl = pos - Vector2(r.position.x + r.size.x, -r.position.y)
		var rid: RID = tex.get_rid()
		if not _img_cache.has(rid):
			var im0: Image = tex.get_image()
			if im0 != null and im0.is_compressed():
				im0.decompress()
			_img_cache[rid] = im0
		var im: Image = _img_cache[rid] as Image
		if im == null:
			continue
		out.append([im, Rect2(tl, r.size), src, fh, fv])
	return out


func _opaque(e: Array, x: int, y: int) -> bool:
	var im: Image = e[0] as Image
	var w: Rect2 = e[1] as Rect2
	var src: Rect2 = e[2] as Rect2
	var lx: int = x - int(w.position.x)
	if bool(e[3]):
		lx = int(w.size.x) - 1 - lx
	var ly: int = y - int(w.position.y)
	if bool(e[4]):
		ly = int(w.size.y) - 1 - ly
	if lx < 0 or ly < 0 or lx >= int(w.size.x) or ly >= int(w.size.y):
		return false
	var px: int = int(src.position.x) + lx
	var py: int = int(src.position.y) + ly
	return px >= 0 and py >= 0 and px < im.get_width() and py < im.get_height() and im.get_pixel(px, py).a > 0.5


## The hero's drawn body pixels inside `box` as a set {Vector2i: true}; empty when nothing could be read.
func _drawn_mask(root: Node, box: Rect2, hero_side: bool) -> Dictionary:
	var m: Dictionary = {}
	for e: Array in _drawn_sprites(root, hero_side):
		var w: Rect2 = e[1] as Rect2
		if not w.intersects(box):
			continue
		var cut: Rect2 = w.intersection(box)
		for y: int in range(int(cut.position.y), int(cut.end.y)):
			for x: int in range(int(cut.position.x), int(cut.end.x)):
				if _opaque(e, x, y):
					m[Vector2i(x, y)] = true
	return m


## Opaque pixels of Desire's drawn sprites inside `box` that are also in `mask` (his drawn body); -1 when nothing could be read.
func _drawn_px_in(root: Node, box: Rect2, mask: Dictionary = {}) -> int:
	var total: int = -1
	var seen: Dictionary = {}
	for e: Array in _drawn_sprites(root, false):
		var w: Rect2 = e[1] as Rect2
		if total < 0:
			total = 0
		if not w.intersects(box):
			continue
		var cut: Rect2 = w.intersection(box)
		for y: int in range(int(cut.position.y), int(cut.end.y)):
			for x: int in range(int(cut.position.x), int(cut.end.x)):
				var k: Vector2i = Vector2i(x, y)
				if seen.has(k) or (not mask.is_empty() and not mask.has(k)):
					continue
				if _opaque(e, x, y):
					seen[k] = true
					total += 1
	return total


## Run 18: a flat block left in the world (GG's purple box, grey block, floating plank were placeholders).
func _scan_placeholders(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer:
			continue  # UI and overlays
		if c is CanvasItem and not (c as CanvasItem).is_visible_in_tree():
			continue
		# R56T begin
		if c.has_meta(&"r56_grey"):  # Run 56 T: the Mill Yard's grey blockout (a stage under WORLD > R56 TUTORIAL, which stays OFF while any grey shows): counted, never a fail
			r56_greys += 1
			continue
		# R56T end
		# R58T begin
		if c.is_in_group(&"r58t_grey"):  # Run 58 T: the new tutorial's grey stand-ins: counted in the log's r58t_greys only while they DRAW (lane Y hides them by self_modulate), never a fail
			var ci: CanvasItem = c as CanvasItem
			if ci != null and ci.self_modulate.a > 0.01 and ci.modulate.a > 0.01:
				r58t_greys += 1
			continue
		# R58T end
		var sz: Vector2 = Vector2.ZERO
		if c is CanvasItem and (c as CanvasItem).material != null:
			pass  # a shader-drawn quad (light shafts, fog, pools: lane C's dither light), not a flat block
		elif c is ColorRect:
			sz = (c as ColorRect).size
		elif c is Polygon2D and (c as Polygon2D).texture == null:
			var pts: PackedVector2Array = (c as Polygon2D).polygon
			if pts.size() >= 3:
				var bb: Rect2 = Rect2(pts[0], Vector2.ZERO)
				for q: Vector2 in pts:
					bb = bb.expand(q)
				sz = bb.size
		if sz.x >= PLACEHOLDER_MIN and sz.y >= PLACEHOLDER_MIN:
			var path: String = String(c.get_path())
			var ok: bool = false
			for w: String in PLACEHOLDER_OK:
				if path.contains(w):
					ok = true
					break
			if not ok and not _placeholders.has(path):
				_placeholders[path] = "%s %dx%d" % [ctx, int(sz.x), int(sz.y)]
				_fail("placeholder-looking flat block: %s %dx%d (%s)" % [path, int(sz.x), int(sz.y), ctx])
		_scan_placeholders(c)


## Run 18: GG's 11 spots, re-shot at the same moment every build (once each).
func _spots() -> void:
	for id: String in GG_SPOTS:
		if _spots_done.has(id):
			continue
		var sp: Array = GG_SPOTS[id] as Array
		var pre: String = String(sp[0])
		if not ctx.begins_with(pre):
			continue
		var take: bool = t - ctx_since >= int(sp[1])
		var hp_at: float = float(sp[4]) if sp.size() > 4 else -1.0
		if not take and hp_at > 0.0:  # x10 damage makes fights short: a spot also fires once its health share is down to hp_at
			var room: FinaleRoom = get_tree().current_scene as FinaleRoom
			if room != null and is_instance_valid(room.desire) and room.desire.has_method(&"hp_ratio") and float(room.desire.call(&"hp_ratio")) <= hp_at:
				take = true
		var words: Array = sp[2] as Array
		if not take and _move_t >= 0 and _move_ctx.begins_with(pre) and t - _move_t == int(sp[3]):
			for w: Variant in words:
				if _move_id.to_lower().contains(String(w)):
					take = true
					break
		if take:
			_spots_done[id] = true
			_grab(out_dir.path_join("spots/%s.png" % id))
			if id.contains("eye_glow"):
				_crop_hero(out_dir.path_join("spots/%s.png" % id))
			_note("GG spot " + id)


func _scan_text(n: Node) -> void:
	for c: Node in n.get_children():
		var s: String = ""
		if c is Label and (c as Label).is_visible_in_tree():
			s = (c as Label).text
		elif c is RichTextLabel and (c as RichTextLabel).is_visible_in_tree():
			s = (c as RichTextLabel).get_parsed_text()
		s = s.strip_edges()
		if s.ends_with(" M") and s.trim_suffix(" M").is_valid_int():
			s = "<depth> M"
		if s != "" and not texts.has(s):
			texts[s] = ctx
			for w: String in DEBUG_WORDS:
				if s.contains(w):
					_fail("debug-looking text on screen: '%s' (%s, %s)" % [s, ctx, c.get_path()])
			if s.is_valid_int() and String(c.get_path()).to_lower().contains("damage"):
				_fail("a damage digit on screen: '%s' (%s, %s)" % [s, ctx, c.get_path()])  # Run 19 (critic B1: an "8" over an enemy in the opening)
			if s.begins_with("-") and s.trim_prefix("-").is_valid_int():
				_fail("a damage number on screen: '%s' (%s, %s)" % [s, ctx, c.get_path()])  # Run 18: no damage digits beside the boss bar
		_scan_text(c)


func _fail(s: String) -> void:
	fails.append("%.1f s: %s" % [float(t) / 60.0, s])
	_note("FAIL " + s)


func _note(s: String) -> void:
	timeline.append({"t": snappedf(float(t) / 60.0, 0.1), "what": s})
	print("WALK %.1f %s" % [float(t) / 60.0, s])


# ------------------------------------------------------------------ captures
## Run 27 T: the join name for a change of context (or a scene's own mark: Story.marks), "" for none.
func _join_of(a: String, b: String) -> String:
	var short: Callable = func(c: String) -> String:
		return c.replace("story:", "").replace("title:", "title_").replace("trials:", "").replace(":open", "").split(":")[0]
	if a == "" or b == "" or a == b or b == "title:go":
		return ""
	if a.begins_with("opening") and b.begins_with("opening"):
		return ""
	if a.begins_with("finale") and b.begins_with("finale") and not b.ends_with("over"):
		return ""
	if a.begins_with("trials:room") and b.begins_with("trials:room") and a.trim_suffix(":open") == b:
		return ""
	return "%s__%s" % [String(short.call(a)), String(short.call(b))]


func _joins_tick(prev_ctx: String) -> void:
	if joins_dir == "" or OS.get_cmdline_user_args().has("--nocap"):
		return
	var name_: String = _join_of(prev_ctx, ctx) if prev_ctx != ctx else ""
	if name_ == "" and Story.marks.size() > _marks_seen:
		name_ = Story.marks[Story.marks.size() - 1]
	_marks_seen = Story.marks.size()
	if name_ != "" and _join_left <= 0:
		_join_name = name_
		_join_left = JOIN_POST * 5 / join_every  # Run 52: the same seconds at any ring rate
		_join_n = 0
		var dir: String = joins_dir.path_join(_join_name)
		if joins_done.has(_join_name):
			dir += "_%d" % joins_done.size()
			_join_name = dir.get_file()
		joins_done.append(_join_name)
		DirAccess.make_dir_recursive_absolute(dir)
		for im: Image in _ring:
			im.save_png(dir.path_join("%04d.png" % _join_n))
			_join_n += 1
		_ring.clear()
	if t % join_every != 0:
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	if _join_left > 0:
		img.save_png(joins_dir.path_join(_join_name).path_join("%04d.png" % _join_n))
		_join_n += 1
		_join_left -= 1
	else:
		_ring.append(img)
		if _ring.size() > JOIN_PRE * 5 / join_every:
			_ring.pop_front()


func _capture() -> void:
	var cut: bool = _cutscene()
	var name_: String = ctx.replace(":", "_")
	if cut and lean and not _strip_wanted(name_):
		cut = false
	if cut:
		if _strip != name_:
			_strip = name_
			_strip_n += 1
			_strip_f = 0
			DirAccess.make_dir_recursive_absolute(out_dir.path_join("strip_%02d_%s" % [_strip_n, name_]))
		if _strip_f < strip_max and _strip_f % STRIP_EVERY == 0:
			_grab(out_dir.path_join("strip_%02d_%s/%04d.%s" % [_strip_n, name_, _strip_f, "jpg" if lean else "png"]))
		_strip_f += 1
	else:
		_strip = ""
	if t % still_every == 0:
		_stills += 1
		_grab(out_dir.path_join(("stills/%04d_%s.%s" % [t / 60, name_, "jpg" if lean else "png"]) if still_every >= 60 else ("stills/%06d_%s.%s" % [t, name_, "jpg" if lean else "png"])))


## Run 21 --lean: a cutscene gets a strip only when its context matches one of --strips=<names> (substring)
func _strip_wanted(name_: String) -> bool:
	for n: String in strip_names:
		if name_.contains(n):
			return true
	return false


func _grab(path: String) -> void:
	if OS.get_cmdline_user_args().has("--nocap"):
		return  # Run 19 C: the conductor's real-audio sync run (captures stretch frames; the log is the proof, not the pictures)
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (see post_grade)
	img.convert(Image.FORMAT_RGB8)
	if path.ends_with(".jpg"):
		img.save_jpg(path, 0.9)  # Run 21 --lean
	else:
		img.save_png(path)


## GG's 05_hero_eye_glow is a close-up: the spot keeps a 96x96 1x crop around his head (the wrapper scales it up with nearest).
func _crop_hero(path: String) -> void:
	var h: Hero = _hero()
	var img: Image = Image.load_from_file(path)
	if h == null or img == null:
		return
	var sp: Vector2 = get_viewport().get_canvas_transform() * h.global_position
	var r: Rect2i = Rect2i(int(sp.x) - 48, int(sp.y) - 80, 96, 96).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x > 8 and r.size.y > 8:
		img.get_region(r).save_png(path)


# ------------------------------------------------------------------ the input seam
func _walk(dir: int) -> void:
	_want[&"move_right" if dir > 0 else &"move_left"] = true
	var h: Hero = _hero()
	if h != null and h.is_on_floor() and _gap_ahead(h, dir):
		_want[&"jump"] = true  # the floor ends ahead: jump the gap (held for a full jump)
		_gap_jump_f = 14
	if _gap_jump_f > 0:
		_gap_jump_f -= 1
		_want[&"jump"] = true


## No floor 28 px ahead of his feet (a ray 40 px down): a gap or a ledge's edge.
func _gap_ahead(h: Hero, dir: int) -> bool:
	var from: Vector2 = h.global_position + Vector2(float(dir) * 28.0, -4.0)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 40.0), h.collision_mask)
	q.exclude = [h.get_rid()]
	return h.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Run 35 U item 8: one press or release of an action: the action itself, or (--pad) its gamepad binding as a real joypad event.
func _act(a: StringName, on: bool) -> void:
	if pad_only:
		if not PadSim.set_action(a, on):
			push_warning("PAD WALK: action %s has no gamepad binding" % a)
		return
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func _key(down: bool) -> void:
	if pad_only:  # the title's Enter is the pad's A (jump)
		_act(&"jump", down)
		return
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_ENTER
	e.physical_keycode = KEY_ENTER
	e.pressed = down
	Input.parse_input_event(e)


func _apply() -> void:
	for a: StringName in WalkFighter.ACTIONS:
		var on: bool = bool(_want.get(a, false))
		var was: bool = bool(_down.get(a, false))
		if on and not was:
			_act(a, true)
		elif was and not on:
			_act(a, false)
		_down[a] = on


func _release_mine() -> void:
	for a: StringName in _down.keys():
		if bool(_down[a]):
			_act(a, false)
	_down.clear()


func _finish() -> void:
	if _done:
		return
	_done = true
	_release_mine()
	# R61B begin
	_r61b_skip_report()
	# R61B end
	if pad_only:
		print("WALK pad-only: %d gamepad events sent, actions without a pad binding: %s, pad prompts on: %s" % [PadSim.sent, PadSim.missing, InputPrompts.pad()])  # Run 35 U item 8
	var perf: Dictionary = {}
	for k: String in _frame_us:
		var a: Array[int] = (_frame_us[k] as Array[int]).duplicate()
		if a.size() < 30:
			continue
		a.sort()
		var sum: int = 0
		for v: int in a:
			sum += v
		perf[k] = {"frames": a.size(), "mean_ms": snappedf(float(sum) / a.size() / 1000.0, 0.01), "p95_ms": snappedf(a[int(a.size() * 0.95)] / 1000.0, 0.01), "max_ms": snappedf(a[a.size() - 1] / 1000.0, 0.01)}
		# Run 26 (the brief, L3; Run 25 lesson 3): a Trials room's worst frame > 400 ms in a capture-free walk is a FAIL (a hitch GG feels)
		if k.begins_with("trials:room") and OS.get_cmdline_user_args().has("--nocap") and a[a.size() - 1] > HITCH_MAX_US:
			_fail("a %d ms frame in %s (> %d ms)" % [a[a.size() - 1] / 1000, k, HITCH_MAX_US / 1000])
	# R58F begin
	for k: String in _r58f_fights:  # Run 57 lesson 5 (lane F item 4): a boss walk fails unless its notes show the fight
		var fd: Dictionary = _r58f_fights[k]
		var share: float = float(fd["min"]) / maxf(1.0, float(fd["max"]))
		_note("R58F FOUGHT %s health %d of %d (%d %%) over %d looks" % [k, int(fd["min"]), int(fd["max"]), roundi(share * 100.0), int(fd["seen"])])
	# R61B begin
	if r61b_skip_s > 0.0:  # the SKIP ROOM walk skips every boss by design: its verdict is its own end (END OF CHAPTER 1, never the Hall)
		_r61b_skip_verdict()
		_r58f_fights.clear()
	# R61B end
	for v: String in r58f_verdicts(_r58f_fights):
		fails.append(v)
	# R58F end
	# R60B begin
	if _r60b_seen and r61b_skip_s <= 0.0:  # X6 (the lead, 03:33)  # R61B: not the SKIP ROOM walk (its arenas are skipped): a walk that entered the arena at Cairnspire must show the route's end: the corridor, the side door seen and not taken, the far edge
		var r60b_said: String = ""
		for e: Dictionary in timeline:
			r60b_said += String(e["what"]) + "
"
		for want: String in ["R60B NOTE fight_ended", "R60B NOTE corridor", "R60B NOTE side_door_seen", "R60B NOTE end_of_chapter"]:
			if not r60b_said.contains(want):
				fails.append("the route's end at Cairnspire not shown: no '%s' in the walk's notes" % want)
	# R60B end
	# R62T begin
	_note("R62T LINES %d drawn (%s), %d held by NO DIALOGUE" % [R62Lines.count(), str(R62Lines.kinds()), R62Lines.held.size()])  # Run 62 T (D1): the line detector
	if R62Lines.no_dialogue() and R62Lines.count() > 0:
		fails.append("%d lines of talk drawn with R62 NO DIALOGUE ON (first: %s)" % [R62Lines.count(), R62Lines.log[0]])
	# R62T end
	var log: Dictionary = {"desire_holds": _holds, "desire_hs_holds": _hs_holds, "perf_uncapped_incl_captures": perf,"drawn_px_max": _drawn_max, "result": "PASS" if fails.is_empty() else "FAIL", "seconds": snappedf(float(t) / 60.0, 0.1), "fails": fails, "timeline": timeline, "texts": texts, "stills": _stills, "strips": _strip_n, "choice": String(choice), "overlaps": _overlaps, "placeholders": _placeholders, "spots": _spots_done.keys(), "trials_assists": _tr_assists}
	# R58F begin
	log["r58f_slow"] = _r58f_slow
	log["r58f_enters"] = _r58f_enters
	# R58F end
	# R58T begin
	log["r58t_greys"] = r58t_greys
	# R58T end
	# R56T begin
	if R56Lessons.cap_log.size() > 0 or r56_greys > 0 or not R56Lessons.funnel.is_empty():
		log["r56t"] = {"greys": r56_greys, "novice": R56Lessons.novice, "funnel": R56Lessons.funnel, "events": R56Lessons.events}
	# R56T end
	# R60M begin
	if Music.ost != null:
		log["r60m_music"] = Music.ost.walk_report()  # Run 60 M: every track switch, zone and the director's frame cost (tools/r60m/track_check.py reads it)
	# R60M end
	var f: FileAccess = FileAccess.open(out_dir.path_join("walk_log.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(log, " "))
		f.close()
	print("WALK_RESULT " + JSON.stringify({"result": log["result"], "seconds": log["seconds"], "fails": fails.size()}))
	get_tree().quit(0 if fails.is_empty() else 2)
# R57S begin


const R57_LINE_SHOT_LETTERS: int = 28  ## Run 57 S: a line's picture once this many letters show (or all of a shorter one)
var _r57_line_shots: Dictionary = {}  ## line id -> the tick its picture is taken
var _r57_hook_n: int = 0  ## Run 57 S: StoryHook.log entries already noted
var _r57_ctx: String = ""  ## Run 57 S: the last context the hand note was taken for
# R57S end
# R58F begin

const R58F_FOUGHT_SHARE: float = 0.5  ## Run 58 F: a boss whose arena the walk was in must have lost half its health (a kill, a spare after the fight)


## One look at a boss's health, filed under its room (the scene path): min, max and looks.
static func r58f_file(fights: Dictionary, room: String, hp: int, max_hp: int) -> void:
	var fd: Dictionary = fights.get(room, {"max": max_hp, "min": hp, "seen": 0}) as Dictionary
	fd["min"] = mini(int(fd["min"]), maxi(0, hp))
	fd["max"] = maxi(int(fd["max"]), max_hp)
	fd["seen"] = int(fd["seen"]) + 1
	fights[room] = fd


## The fails: each boss room whose boss never lost R58F_FOUGHT_SHARE of its health (never the finale's).
static func r58f_verdicts(fights: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in fights:
		var fd: Dictionary = fights[k]
		var share: float = float(fd["min"]) / maxf(1.0, float(fd["max"]))
		if share > R58F_FOUGHT_SHARE and not k.contains("/finale/"):
			out.append("boss not fought: %s (its health never under %d %%: %d of %d)" % [k, roundi(R58F_FOUGHT_SHARE * 100.0), int(fd["min"]), int(fd["max"])])
	return out


## Every 30 ticks: the health of the boss each BossBar in the current scene shows, kept per boss place (the walk's context, two slices).
func _r58f_boss_tick() -> void:
	var sc: Node = get_tree().current_scene
	if sc == null or ctx.begins_with("finale"):
		return
	var stack: Array[Node] = [sc]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if not (n is BossBar):
			continue
		var boss: Node = (n as BossBar).boss
		if boss == null or not is_instance_valid(boss) or not (boss.get(&"health") is Health):
			continue
		var hl: Health = boss.get(&"health") as Health
		r58f_file(_r58f_fights, sc.scene_file_path, hl.hp, hl.max_hp)  # filed under the boss's own ROOM (its scene), never the walk's context: a look can land while ctx still names the room before (Build 1: "forest:s5 330 of 330 over 1 looks")
# R58F end


# R63K begin
## Run 63 K (the lead's concession list, docs/goal63/CONCESSIONS.md): every walk tool held the sword only. With SKILLS > R63 THREE WEAPONS ON the walk
## switches (HeroCombat.select_weapon: what keys 1 / 2 / 3 call) on each new scene to its area's weapon, so the whole route holds each weapon at least
## once: the bow in the Forest (a bow walk passed the Forest in Run 62), magic in the Deep and at Cairnspire, the sword in the Snow and the Wasteland (the
## bow walk's six ASSISTs were there). --weapon_plan=<area>:<weapon>,... overrides it. Each switch is a walk note "r63k weapon <scene> <weapon>".
const R63K_PLAN: Dictionary = {"deep": &"arcanum", "forest": &"sagitta", "snow": &"ferrum", "wasteland": &"ferrum", "cairnspire": &"arcanum", "boss": &"arcanum"}
var _r63k_scene_id: int = 0
var _r63k_plan: Dictionary = {}


func _r63k_weapon_plan(scene: Node) -> void:
	if scene == null or scene.get_instance_id() == _r63k_scene_id:
		return
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null or h.combat == null:
		return
	_r63k_scene_id = scene.get_instance_id()
	if _r63k_plan.is_empty():
		_r63k_plan = R63K_PLAN.duplicate()
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--weapon_plan="):
				_r63k_plan.clear()
				for kv: String in a.trim_prefix("--weapon_plan=").split(",", false):
					var p: PackedStringArray = kv.split(":")
					if p.size() == 2:
						_r63k_plan[p[0]] = StringName(p[1])
	var f: String = scene.scene_file_path
	var want: StringName = &""
	for k: String in ["deep", "forest", "snow", "wasteland", "cairnspire", "boss"]:  # "deep" before "forest": rooms/forest/deep*
		if f.contains("/%s" % k):
			want = _r63k_plan.get(k, &"") as StringName
			break
	if R63Weapons.on() and want != &"" and want != h.combat.weapon and Progression.unlocked(want):
		h.combat.select_weapon(want)
		_note("r63k weapon %s %s" % [f.get_file(), String(want)])
	_note("r63k hand %s weapon=%s" % [f.get_file(), String(h.combat.weapon)])
# R63K end