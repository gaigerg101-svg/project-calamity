extends Node
## Beats (autoload, Run 13 lane C; docs/design/BEATS.md, docs/goal13/R13_CONTRACTS.md section 2): the one player of small cinematic moments.
##   Beats.play(id, ctx = {}) -> bool   false when a rule refused it (nothing happened, no `finished`). ctx maps target names to nodes: {"boss": self}.
##   Beats.is_playing() -> bool, Beats.skip()
##   signal Beats.finished(id, skipped)
## A beat is a list of steps in data/beats/<id>.json (game/beats/beat_book.gd). The nine rules:
##   1. Same steps, same result: everything counts physics ticks; the only randomness is the camera's seeded shake.
##   2. Each beat has a cooldown, and no two beats within GAP_F ticks, except what the last beat `leads_into`.
##   3. Zoom is 1x or 2x, instant: `smash`/`unsmash` show a quarter of the finished picture at exactly 2x (game/camera/smash.gdshader). Camera2D.zoom stays (1, 1).
##   4. Pans go through PixelCamera.beat_pan: eased, whole pixels.
##   5. Jump or Esc skips a scene and lands on its final state: the rest of the list runs at once, with nothing but its lasting effects.
##   6. Hit-stop stays per entity (`freeze` = Actor.add_hitstop on every actor). `slow` sets Engine.time_scale above 0 and drops the physics rate with it: game logic
##      counts ticks, so a tick stays exactly 1/60 s of game time and simply comes less often. Tapes see the same ticks.
##   7. `shake` goes through Juice, the one shake gate.
##   8. A scene never starts while a hostile hit is live, unless it `ends_fight`.
##   9. F2 BEATS: one master OFF, one row per beat.
## Tapes and headless runs: a tape made before Run 13 has no "beats" key and plays with beats off, exactly as it was recorded; a tape with "beats": true plays them.
## Headless runs (tests, bots) have them off unless `headless_on` is set.

signal finished(id: StringName, skipped: bool)
signal started(id: StringName)
signal sound_hook(id: StringName, hook: StringName)  ## Run 14 B: a `hook` step: a sound GG has not picked yet. Nothing plays; the log keeps it (docs/reports/run14/B_SOUND_WANTS.md)
var hook_log: Array[StringName] = []
signal marked(id: StringName, name: StringName)  ## a `mark` step: a moment inside the beat for gameplay to act on. Fires on a skip too, so the final state is always reached

const TAB: String = "BEATS"
const MASTER_ROW: StringName = &"beats_on"
const FULL_ROW: StringName = &"beats_always_full"
const GAP_F: int = 180  ## rule 2: no two beats within this many ticks
const SKIP_GUARD_F: int = 10  ## a scene cannot be skipped in its first ticks (a key mashed as it starts)
const INPUT_LOCK: StringName = &"beat"
const SEEN_PATH: String = "user://beats_seen.cfg"
const BASE_HZ: int = 60
const HAZARD_GROUPS: Array[StringName] = [&"golem_hazard", &"desire_hazard", &"worm_hazard"]
const SMASH_HALF: Vector2i = Vector2i(160, 90)
const SCREEN_HALF: Vector2i = Vector2i(320, 180)
const SMASH_MARGIN: Vector2i = Vector2i(36, 30)  ## a framed fighter stays this far inside the quarter
const SMASH_ALONE_F: int = 8  ## b2 critic: a close-up that leaves the hero out lasts at most this long
const DIP_BUSES: Array[StringName] = [&"Music", &"SFX"]
const FOLLOW_STEP_PX: int = 14  ## the follow camera's top speed, whole pixels a tick
const DIP_RELEASE_F: int = 10  ## a dip comes back over its last ticks

## Run 13 C (last wave): how much weather is left, 0..1, in eighths (rain dies away after a final blow). Weather nodes read it; a new room is back at 1.
var weather_level: float = 1.0
var headless_on: bool = false  ## tests: play beats in a headless run
var persist: bool = true  ## false: the seen list stays in memory (stills, probes)
var book: Dictionary[StringName, Dictionary] = {}
var overlay: BeatOverlay = null
var log: Array[Dictionary] = []  ## every request and what became of it (tests, the report)
var trace: Array[String] = []  ## every step run, with its tick since the beat began (tests: same steps, same result)

var _t: int = 0
var _id: StringName = &""
var _def: Dictionary = {}
var _steps: Array = []
var _ctx: Dictionary = {}
var _pc: int = 0
var _wait: int = 0
var _chase: ChaseShot = null  ## Run 20 C: the drawn chase (finale_t2's closeup "chase"): the beat waits until it has played
var _doors_played: bool = false  ## Run 19 B: this beat's doors shot played (waits marked "unless_doors" are then skipped)
var _began_t: int = 0
var _scene: bool = false
var _freeze_left: int = 0
var _slow_left: int = 0
var _slow_hz: int = BASE_HZ
var _bar_from: int = 0
var _bar_to: int = 0
var _bar_n: int = 0
var _bar_i: int = 0
var _control_off: bool = false
var _iframes_before: bool = false
var _hero_locked: Hero = null
var _release_pending: bool = false
var _skip_prev: bool = false
var _skip_held: int = 0  ## Run 33 S: ticks the skip key has been held in this scene (SkipHold)
var _skip_armed: bool = false  ## the skip key went up once since the scene began
var _smash_target: Variant = null
var _smash_dy: int = 0
var _smash_with_hero: bool = false
var _smash_alone_ok: bool = false  ## an authored intro may leave him out (he is safe, control is off)
var _smash_alone: int = 0  ## ticks the close-up has shown no hero
var _smash_cut: bool = false  ## the smash moved the camera to reach its target
var _smash_cam_was: Variant = null  ## where a beat held the camera before that cut (null: it was following)
var _last_id: StringName = &""
var _last_end_t: int = -100000
var _last_start: Dictionary[StringName, int] = {}
var _seen: Dictionary[StringName, bool] = {}
var _scene_id: int = 0
var _dip_left: int = 0
var _dip_total: int = 0
var _dip_db: float = 0.0
var _dip_base: Dictionary[StringName, float] = {}
var _queued: StringName = &""
var _weather_from: float = 1.0
var _weather_to: float = 1.0
var _weather_n: int = 0
var _weather_i: int = 0
var _follow: Variant = null  ## a node the camera follows for `_follow_left` ticks (the reflected shot)
var _follow_left: int = 0
var _follow_pos: Vector2i = Vector2i.ZERO
var _queued_ctx: Dictionary = {}
var _queued_left: int = 0
## Run 14 lane B: other names for a beat (data/beat_aliases.json). `_asked` is the name the caller used: signals and current() speak it, so a room that
## plays &"fin_wall" hears &"fin_wall" back, and one that plays &"finale_t1" still hears &"finale_t1".
var aliases: Dictionary[StringName, StringName] = {}
var _asked: StringName = &""
var _impact_left: int = 0
var _began_cs: int = 0  ## the scene the beat began in (0: between scenes)
var _hud_hidden: Array[CanvasLayer] = []  ## every HUD layer put aside while the letterbox is on
var _frame2: Variant = null  ## the dual-target frame's other fighter while it holds
var _frame2_left: int = 0
var _frame2_pos: Vector2i = Vector2i.ZERO
## Run 16 lane C (the arenas are bigger than the screen): frame2 options. "lead": "target" keeps the TARGET inside the margins when the two are too
## far apart for one screen (a boss thrown across the hall: the wall it hits must be in shot); "step" is its top speed in px a tick; "margin" the
## side margin. `stretch`: a room adds this many ticks to the NEXT wait step from a mark handler (FinaleMarks: the flight time of a long throw).
var _frame2_lead_target: bool = false
var _frame2_step: int = FOLLOW_STEP_PX
var _frame2_margin: int = FRAME2_MARGIN
var stretch: int = 0
const NO_FLASH_ROW: StringName = &"r14b_no_full_flash"
const FRAME2_MARGIN: int = 72  ## both fighters stay this far inside the screen's sides


func _ready() -> void:
	process_physics_priority = -900  # after Bridge (-1000), before every actor
	process_mode = Node.PROCESS_MODE_ALWAYS  # it holds itself while the game is paused; it must still see a room change made from a paused menu
	overlay = BeatOverlay.new()
	overlay.name = "Overlay"
	add_child(overlay)
	book = BeatBook.load_all()
	aliases = BeatBook.load_aliases()
	register_f2()
	_load_seen()
	Events.hero_died.connect(_on_hero_died)  # before the hooks: the beat in progress lands first, then a death scene may start
	var hooks: BeatHooks = BeatHooks.new()
	hooks.name = "Hooks"
	add_child(hooks)
	# R58F begin
	R58Warm.watch(get_tree())  # Run 58 F: the next place's files load on threads while the hero is in this one (a pure fix: no row, no node)
	R58Flow.watch(get_tree())  # Run 58 F: deaths per spot (FEEL > R58 FLOW: the hint plate from a third death); OFF: nothing counted or shown
	# R58F end


func _exit_tree() -> void:
	_slow_left = 0
	_restore_time()


func register_f2() -> void:
	F2Tunables.section_of_tab[TAB] = "WORLD"
	F2Tunables.add_toggle(TAB, MASTER_ROW, "BEATS", "ON (Run 13): small cinematic moments across the game. OFF: none at all", true)
	F2Tunables.add_toggle(TAB, FULL_ROW, "ALWAYS PLAY IN FULL", "ON: a scene you have seen plays in full again. OFF: later visits use the short version, or none", false)
	F2Tunables.add_toggle(TAB, NO_FLASH_ROW, "NO FULL-SCREEN FLASH", "ON (Run 14, GG): a beat's flash step shows as an impact frame (bright shapes white, fighters solid, the scene kept), never a whole white screen. OFF: Run 13's flat flash, 3 ticks at most", true)
	var ids: Array[StringName] = book.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id: StringName in ids:
		var d: Dictionary = book[id]
		F2Tunables.add_toggle(TAB, row_of(id), String(d.get("label", id)), String(d.get("desc", "")), true)


func row_of(id: StringName) -> StringName:
	return StringName("beat_" + String(id))


# ------------------------------------------------------------------ the API
func play(asked: StringName, ctx: Dictionary = {}) -> bool:
	var id: StringName = canon(asked)
	var why: String = refusal(id, ctx)
	_note(asked, why)
	if why != "":
		return false
	if _id != &"":
		_land(true)  # this beat leads into the new one
	_asked = asked
	_start(id, ctx)
	return true


## The beat an id or an alias names.
func canon(id: StringName) -> StringName:
	return aliases.get(id, id) as StringName


## play(), retried each tick for up to `within_f` ticks while only rule 8 or a beat in progress stands in the way.
func play_soon(id: StringName, ctx: Dictionary = {}, within_f: int = 90) -> void:
	if play(id, ctx):
		return
	var last: String = String(log.back().get("result", "")) if not log.is_empty() else ""
	if last == "hostile" or last == "busy":
		_queued = id
		_queued_ctx = ctx
		_queued_left = within_f


func is_playing() -> bool:
	return _id != &""


## A scene holds the fight: bosses wait while this is true.
func scene_playing() -> bool:
	return _id != &"" and _scene and not bool(_def.get("soft", false))


## A soft scene (the idle look) is left gently: straight to its last step, run in real time.
func to_last_step() -> void:
	if _id != &"" and _pc < _steps.size():
		_pc = _steps.size() - 1
		_wait = 0


## The last beat left the zoom up on purpose (`keep`), for the next to take down.
func keeps_smash() -> bool:
	return _last_id != &"" and "smash" in (book.get(_last_id, {}).get("keep", []) as Array)


func current() -> StringName:
	return _asked if _id != &"" and _asked != &"" else _id


func skip() -> void:
	if _id != &"":
		_land(true)


## Stops whatever is playing and clears the screen (a scene ending or the master switch).
func clear() -> void:
	if _id != &"":
		_land(true)
	overlay.clear()
	var cam: PixelCamera = _camera()
	if cam != null:
		cam.beat_end()
	_end_dip()


## "" when `id` may play now, else why not.
func refusal(asked: StringName, ctx: Dictionary = {}) -> String:
	var id: StringName = canon(asked)
	if not book.has(id):
		return "unknown"
	if not _allowed_here():
		return "off_here"
	if not F2Tunables.get_b(MASTER_ROW, true) or not F2Tunables.get_b(row_of(id), true):
		return "off"
	var d: Dictionary = book[id]
	var sampler: bool = bool(ctx.get("sampler", false))
	var scene: bool = String(d.get("kind", "")) == "scene"
	var led: bool = false
	# Run 16 E: a STORY scene ("story": true: the finale's transitions) is never lost to a small beat that happened to fire first (the parry's
	# rings before the wall, the first-latch freeze before the Edge): it takes over from a stinger and ignores the 3 s gap. Without this the
	# room waited 40 ticks and then ran the story with no scene at all: a cut.
	var story: bool = bool(d.get("story", false))
	if _id != &"":
		led = id in (_def.get("leads_into", []) as Array) or bool(_def.get("soft", false))  # a soft scene (the idle look) gives way to anything
		if not led and story and String(_def.get("kind", "")) != "scene":
			led = true
		if not led:
			return "busy"
	else:
		led = _last_id != &"" and id in (book.get(_last_id, {}).get("leads_into", []) as Array)
	if not led and not story and _t - _last_end_t < GAP_F:
		return "gap"
	if not sampler and _last_start.has(id) and _t - _last_start[id] < int(d.get("cooldown", GAP_F)):
		return "cooldown"
	if not sampler and _seen.has(id) and String(d.get("later", "full")) == "none" and not F2Tunables.get_b(FULL_ROW, false):
		return "seen"
	if scene and not bool(d.get("ends_fight", false)) and hostile_live():
		return "hostile"
	return ""


func _allowed_here() -> bool:
	if Bridge.playing:
		return bool(Bridge.tape.get("beats", false))
	if DisplayServer.get_name() == "headless":
		return headless_on
	return true


func _note(id: StringName, why: String) -> void:
	log.append({"id": id, "result": why if why != "" else "played", "tick": _t})
	if Bridge.playing:
		Bridge.event(&"beat", {"id": String(id), "result": why if why != "" else "played", "what": hostile_what() if why == "hostile" else ""})
	if log.size() > 200:
		log.pop_front()


## Rule 8: is anything hostile able to hit the hero right now?
func hostile_live() -> bool:
	return hostile_what() != ""


## What is live (a node path), or "" (tape logs say why a scene waited).
func hostile_what() -> String:
	var tree: SceneTree = get_tree()
	if tree == null:
		return ""
	for g: StringName in HAZARD_GROUPS:
		for n: Node in tree.get_nodes_in_group(g):
			if n.is_queued_for_deletion() or n.get(&"active") == false or (n is CanvasItem and not (n as CanvasItem).visible):
				continue  # a pooled boulder waits in its group, switched off (pass 1 catch: it held the Golem's phase beat back)
			if bool(n.call(&"beat_live")) if n.has_method(&"beat_live") else true:
				return str(n.get_path())
	return _hostile_path(tree.current_scene) if tree.current_scene != null else ""


func _hostile_under(n: Node) -> bool:
	return _hostile_path(n) != ""


func _hostile_path(n: Node) -> String:
	if n is Hitbox and (n as Hitbox).active and (n as Hitbox).team != &"hero":
		return str(n.get_path())
	if n is Projectile and (n as Projectile).active and (n as Projectile).team != &"hero":
		return str(n.get_path())
	for c: Node in n.get_children():
		var p: String = _hostile_path(c)
		if p != "":
			return p
	return ""


# ------------------------------------------------------------------ the player
func _start(id: StringName, ctx: Dictionary) -> void:
	_id = id
	_def = book[id]
	_scene = String(_def.get("kind", "")) == "scene"
	_ctx = ctx
	var seen_it: bool = _seen.has(id) and not bool(ctx.get("sampler", false)) and not F2Tunables.get_b(FULL_ROW, false)
	_steps = (_def.get("short", _def["steps"]) if seen_it and String(_def.get("later", "full")) == "short" else _def["steps"]) as Array
	# R62B begin
	if not seen_it and ctx.has("steps_key") and _def.get(String(ctx["steps_key"]), null) is Array:
		_steps = _def[String(ctx["steps_key"])] as Array  # Run 62 B: a beat's first play may name another step list (Rimefang's entrance with R62 NO DIALOGUE ON: r62_steps); a later visit keeps `short`
	# R62B end
	_pc = 0
	_doors_played = false
	_wait = 0
	_began_t = _t
	var cs0: Node = get_tree().current_scene
	_began_cs = cs0.get_instance_id() if cs0 != null else 0
	_last_start[id] = _t
	_skip_prev = _skip_down()
	_skip_held = 0
	_skip_armed = not _skip_prev
	if not _seen.has(id):
		_seen[id] = true
		_save_seen()
	trace.clear()
	started.emit(_asked if _asked != &"" else id)
	_run_ready_steps()
	if _wait == 0 and _pc >= _steps.size() and not _holding():
		_finish(false)


func _run_ready_steps() -> void:
	while _wait == 0 and _pc < _steps.size():
		var s: Dictionary = _steps[_pc] as Dictionary
		_pc += 1
		trace.append("%d %s" % [_t - _began_t, JSON.stringify(s, "", true)])
		_run(s, false)


## The F2 and pause menus hold a beat where it is, at normal time so the menus run at full speed. The room is watched even then: quit to menu leaves from a paused tree.
func _physics_process(_delta: float) -> void:
	_watch_scene()
	if get_tree().paused:
		_restore_time()
		_hud_back()  # a menu opened over a beat must be seen
		return
	_sync_time()
	tick()


func tick() -> void:
	_t += 1
	if _id != &"" and not F2Tunables.get_b(MASTER_ROW, true):
		clear()
	_tape_plays()
	overlay.tick()
	_tick_hud()
	_tick_dip()
	_tick_weather()
	_tick_follow()
	if _release_pending and not _skip_down():
		_release_pending = false
		_give_control_back()
	if _id == &"":
		_try_queued()
		return
	if _scene and bool(_def.get("soft", false)):
		pass  # the hooks watch every key for a soft scene
	elif _scene and _t - _began_t >= SKIP_GUARD_F:
		var down: bool = _skip_down()
		_skip_armed = _skip_armed or not down
		_skip_held = SkipHold.advance(_skip_held, down and _skip_armed)  # Run 33 S: held 0.6 s (a key held from before the scene never counts)
		# R58F begin
		if R58Scope.flow():
			SkipHold.offer()  # Run 58 F: the scene says it can be skipped (the key cap and HOLD over the fill frame, bottom right)
		# R58F end
		if SkipHold.done(_skip_held):
			_skip_held = 0
			_skip_prev = down
			_land(true)
			return
		_skip_prev = down
	elif _scene:
		_skip_prev = _skip_down()
	_tick_lengths()
	if is_instance_valid(_chase) and not _chase.done and _wait <= 2:
		_wait = 2  # Run 20 C: held while the drawn chase plays (its cuts wait on the music, so its length is not known ahead)
	if _wait > 0:
		_wait -= 1
	_run_ready_steps()
	_update_smash()
	if _wait == 0 and _pc >= _steps.size() and not _holding():
		_finish(false)


## Tape key "beat_play": [[frame, "id"], ...] plays a beat in full at that frame, in any room (stills, proofs). The boss is the room's `beat_target` or first boss.
func _tape_plays() -> void:
	if not Bridge.playing or not Bridge.tape.has("beat_play"):
		return
	for r: Variant in (Bridge.tape["beat_play"] as Array):
		var row: Array = r as Array
		if int(row[0]) == Bridge.frame:
			var cs: Node = get_tree().current_scene
			if cs != null and cs.has_method(&"fire"):  # the sampler room builds the full context (a stand-in shot, a name)
				cs.call(&"fire", StringName(String(row[1])))
				continue
			var boss: Node = get_tree().get_first_node_in_group(&"beat_target")
			if boss == null:
				boss = get_tree().get_first_node_in_group(&"bosses")
			play(StringName(String(row[1])), {"sampler": true, "boss": boss})


func _try_queued() -> void:
	if _queued == &"":
		return
	_queued_left -= 1
	var id: StringName = _queued
	var ctx: Dictionary = _queued_ctx
	if _queued_left <= 0:
		_queued = &""
		return
	var why: String = refusal(id, ctx)
	if why == "":
		_queued = &""
		play(id, ctx)
	elif why != "hostile" and why != "busy":
		_queued = &""


func _holding() -> bool:
	var cam: PixelCamera = _camera()
	return _freeze_left > 0 or _slow_left > 0 or _bar_i < _bar_n or overlay.flash_f > 0 or overlay.silhouette_f > 0 or _impact_left > 0 or overlay.cloud_f > 0 or _frame2_left > 0 or (cam != null and cam.beat_moving())


func _tick_lengths() -> void:
	if _freeze_left > 0:
		_freeze_left -= 1
	if _slow_left > 0:
		_slow_left -= 1
		if _slow_left == 0:
			_restore_time()
	if _impact_left > 0:
		_impact_left -= 1
	_tick_frame2()
	if _bar_i < _bar_n:
		_bar_i += 1
		overlay.set_bars(_bar_at(_bar_i))


func _bar_at(i: int) -> int:
	return _bar_from + roundi(float(_bar_to - _bar_from) * smoothstep(0.0, 1.0, float(i) / float(maxi(_bar_n, 1))))


## Rule 5: the rest of the list at once, lasting effects only; then every timer is finished.
func _land(skipped: bool) -> void:
	if is_instance_valid(_chase) and not _chase.done:
		_chase.skip()
	while _pc < _steps.size():
		var s: Dictionary = _steps[_pc] as Dictionary
		_pc += 1
		_run(s, true)
	_wait = 0
	_freeze_left = 0
	_slow_left = 0
	_restore_time()
	if _bar_i < _bar_n:
		_bar_i = _bar_n
		overlay.set_bars(_bar_to)
	overlay.flash_f = 0
	overlay.silhouette_f = 0
	overlay.ring_f = 0
	overlay.vignette_f = 0
	overlay.cloud_f = 0
	overlay._cloud_fighters()
	_impact_left = 0
	_frame2_left = 0
	overlay.panel_f = 0
	overlay.panel_id = ""
	var cam: PixelCamera = _camera()
	if cam != null and cam.beat_moving():
		cam.beat_land()
	_finish(skipped)


func _finish(skipped: bool) -> void:
	var id: StringName = _id
	var keep: Array = _def.get("keep", [])
	stretch = 0
	_restore_time()
	if not ("letterbox" in keep) and overlay.bars_px > 0:
		_bar_n = 0
		_bar_i = 0
		overlay.set_bars(0)
	if not ("smash" in keep):
		_end_smash()
	_frame2_left = 0
	var cam0: PixelCamera = _camera()
	if cam0 != null:
		cam0.beat_ease = &"inout"
	if not ("pan" in keep):
		var cam: PixelCamera = _camera()
		if cam != null:
			cam.beat_end()
	if _control_off and not ("control" in keep):
		if skipped and _skip_down():
			_release_pending = true  # do not turn the skip key into a jump
		else:
			_give_control_back()
	var asked: StringName = _asked if _asked != &"" else id
	_asked = &""
	_id = &""
	_def = {}
	_steps = []
	_last_id = id
	_last_end_t = _t
	finished.emit(asked, skipped)


# ------------------------------------------------------------------ the steps
func _run(s: Dictionary, instant: bool) -> void:
	# Run 20 C: a step may belong to one side of an F2 switch (finale_t2 holds the chase and the old edge + drag in one file)
	if s.has("if_f2") and not F2Tunables.get_b(StringName(String(s["if_f2"])), true):
		return
	if s.has("unless_f2") and F2Tunables.get_b(StringName(String(s["unless_f2"])), true):
		return
	var f: int = int(s.get("f", 0))
	match String(s.get("op", "")):
		"wait_song":
			# Run 19 B: wait until the song (the conductor's position) reaches `s` seconds, at most `max_f` ticks; without a playing conductor (or
			# MUSIC SYNC off) a plain wait of `f`. The entrance's card lands on the theme's first big hit this way.
			if not instant:
				_wait = maxi(0, _song_wait(float(s.get("s", 0.0)), int(s.get("max_f", 240)), f))
		"wait_beat":
			# Run 19 B: wait for the music's next beat (or downbeat): a cut on the beat. 0 without a conductor.
			if not instant:
				_wait = _beat_wait(bool(s.get("downbeat", false)))
		"wait":
			if not instant and bool(s.get("unless_doors", false)) and _doors_played:
				pass  # Run 19 B: the doors shot already held this moment (the card keeps its hit)
			elif not instant:
				_wait = f + stretch  # Run 16 C: a room may lengthen the next wait from a mark (a throw across a 1120 px hall takes longer than across a 608 px one)
				if stretch > 0 and _frame2_left > 0:
					_frame2_left += stretch
			stretch = 0
		"freeze":
			if not instant:
				_freeze(mini(f, BeatBook.FREEZE_CAP))
		"slow":
			if not instant:
				_slow(float(s.get("scale", 0.5)), f)
		"letterbox":
			_letterbox(int(s.get("px", 0)), 0 if instant else int(s.get("in_f", 0)))
		"pan":
			_pan(s, instant)
		"smash":
			if not instant:
				_smash(s.get("target", "hero"), int(s.get("dy", 0)), bool(s.get("with_hero", false)), bool(s.get("alone_ok", false)))
		"unsmash":
			_end_smash()
		"shake":
			if not instant:
				Juice.shake(int(s.get("px", 0)), f, 0.75, StringName("beat_" + String(_id)))
		"flash":
			if not instant and F2Tunables.get_b(NO_FLASH_ROW, true):
				_impact(clampi(f, 2, 3))  # Run 14 (GG): never a whole white screen
			elif not instant:
				overlay.flash(BeatBook.COLOURS.get(String(s.get("colour", "white")), BeatOverlay.CREAM) as Color, f)
		"aura":
			if not instant and bool(s.get("on", true)):
				_fx(&"beat_aura_burst", "hero", 0)  # the sheet's pivot is at his feet
		"dip":
			if not instant:
				_dip(float(s.get("db", -12.0)), f)
		"cue":
			Music.cue(StringName(String(s.get("id", ""))))
		"panel":
			if not instant:
				overlay.panel(String(s.get("id", "")), f)
		"card":
			var text: String = String(s.get("text", ""))
			overlay.card(String(_ctx.get("text", "")) if text == "$text" else text, int(s.get("f", 150)))
		"rings":
			if not instant:
				_fx(StringName(String(s.get("fx", "beat_rings"))), s.get("target", "hero"), int(s.get("dy", -24)))
		"fx":
			if not instant:
				_fx(StringName(String(s.get("id", ""))), s.get("target", "hero"), int(s.get("dy", 0)))
		"sound":
			if not instant:
				SoundCues.play(get_tree(), StringName(String(s.get("id", ""))))
		"edge":
			if not instant:
				overlay.edge(f)
		"mark":
			marked.emit(_asked if _asked != &"" else _id, StringName(String(s.get("name", ""))))
		# ---- Run 14 lane B: the camera kit (docs/design/BEATS.md)
		"hook":
			if not instant:
				hook_log.append(StringName(String(s.get("id", ""))))
				if hook_log.size() > 64:
					hook_log.pop_front()
				sound_hook.emit(_asked if _asked != &"" else _id, StringName(String(s.get("id", ""))))
		"trauma":
			if not instant:
				_trauma(s)
		"impact":
			if not instant:
				_impact(clampi(f, 2, 4))
		"ring":
			if not instant:
				_ring(s)
		"vignette":
			if not instant:
				overlay.vignette(f if f > 0 else int((PixelCamera.kit().get("vignette", {}) as Dictionary).get("f", 36)))
		"cloud":
			if not instant:
				overlay.cloud(int(s.get("rise", 14)), int(s.get("hold", 8)), int(s.get("open", 16)), _silhouette_nodes)
		"frame2":
			if not instant:
				_frame2_lead_target = String(s.get("lead", "hero")) == "target"
				_frame2_step = int(s.get("step", FOLLOW_STEP_PX))
				_frame2_margin = int(s.get("margin", FRAME2_MARGIN))
				_start_frame2(s.get("target", "boss"), f, int(s.get("in_f", 12)))
		"cut":
			_frame2_left = 0  # Run 20 C: a cut ends the two-target follow (a stretched frame2 pulled the exit cut back to the wall)
			_pan({"target": s.get("target", "hero"), "dx": s.get("dx", 0), "dy": s.get("dy", 0), "free": s.get("free", false), "f": 0}, true)
		"snap":
			var camx: PixelCamera = _camera()
			if camx != null:
				camx.beat_end()
		"closeup":
			if not instant:
				var cid: StringName = StringName(String(s.get("id", "")))
				if cid == &"chase":
					_chase = ChaseShot.play(get_tree())  # Run 20 C (GG R2): both run to the right, then the leap; the beat waits for it
					if _chase != null and bool(s.get("hold", false)):
						_wait = 2
				elif cid == &"drop":
					DropShot.play(get_tree(), f)  # Run 19 B: the drop into the Fall, drawn over the world's tilt
				elif cid == &"doors":
					# Run 19 B: the entrance's doors in the rain (lane C's painted threshold): the beat waits for it only when it plays
					if EntranceDoorsShot.play(get_tree(), f) != null:
						_doors_played = true
						if bool(s.get("hold", false)):
							_wait = f
				else:
					HandCatchShot.show_shot(get_tree(), cid, f)  # Run 18 B: a cut to a drawn close-up and back (the hand catch)
		"silhouette":
			if not instant and F2Tunables.get_b(&"r12c_impact_frames", false):  # Run 18 B (GG): the black-and-white frame is gone from every beat
				overlay.silhouette(f, _silhouette_nodes(), bool(s.get("inverse", false)))
		"weather":
			_weather(float(s.get("to", 0.0)), 0 if instant else f)
		"follow":
			if not instant:
				_start_follow(s.get("target", "shot"), f, int(s.get("dy", 0)), bool(s.get("free", false)))
		"control":
			if bool(s.get("on", true)):
				_give_control_back()
			else:
				_take_control()


## Run 19 B: ticks until the conductor's song reaches `at_s` (capped at `max_f`); `fallback` when no song is playing in sync.
func _song_wait(at_s: float, max_f: int, fallback: int) -> int:
	var m: Node = get_tree().root.get_node_or_null(^"Music") if is_inside_tree() else null
	if m == null or not m.has_method(&"song_pos_s") or not m.has_method(&"conductor_playing") or not bool(m.call(&"conductor_playing")):
		return fallback
	if m.has_method(&"sync_enabled") and not bool(m.call(&"sync_enabled")):
		return fallback
	return clampi(int(roundf((at_s - float(m.call(&"song_pos_s"))) * 60.0)), 0, max_f)


## Run 19 B: ticks to the music's next beat or downbeat (0 without a conductor).
func _beat_wait(downbeat: bool) -> int:
	var m: Node = get_tree().root.get_node_or_null(^"Music") if is_inside_tree() else null
	if m == null:
		return 0
	var fn: StringName = &"ticks_to_next_downbeat" if downbeat else &"ticks_to_next_beat"
	return maxi(0, int(m.call(fn))) if m.has_method(fn) else 0


## A blow: trauma from a profile of data/camera_kit.json, kicked along `dir` ([x, y]), or away from `from` (a target the blow comes from: a blow
## from the left kicks the view right).
func _trauma(s: Dictionary) -> void:
	var cam: PixelCamera = _camera()
	if cam == null:
		return
	var dir: Vector2 = Vector2.ZERO
	if s.has("dir"):
		dir = Vector2(float((s["dir"] as Array)[0]), float((s["dir"] as Array)[1]))
	elif s.has("from"):
		var at: Variant = _point(s["from"])
		var h: Variant = _hero_chest()
		if at != null and h != null:
			dir = Vector2(h as Vector2i) - (at as Vector2)
	elif s.has("toward"):
		var to: Variant = _point(s["toward"])
		var h2: Variant = _hero_chest()
		if to != null and h2 != null:
			dir = (to as Vector2) - Vector2(h2 as Vector2i)
	cam.add_trauma(StringName(String(s.get("profile", "heavy"))), dir, float(s.get("amount", -1.0)))


## The impact frame (2-4 ticks): bright shapes white, every fighter one solid outlined shape, the rest of the scene kept as it is (Juice draws it).
func _impact(f: int) -> void:
	_impact_left = f
	if not F2Tunables.get_b(&"r12c_impact_frames", false):
		return  # Run 18 B (brief, GG): no black-and-white impact frame in any beat; the beat keeps its timing (the hold), only the frame is gone
	Juice._last_impact = -100000  # an authored frame is never refused by the spam gate
	Juice.impact_frame(f, 1.0, &"beat")


func _ring(s: Dictionary) -> void:
	var at: Variant = _point(s.get("target", "hero"))
	var cam: PixelCamera = _camera()
	if at == null or cam == null:
		return
	var k: Dictionary = PixelCamera.kit().get("ring", {}) as Dictionary
	var screen: Vector2 = (at as Vector2) + Vector2(0, float(s.get("dy", -24))) - Vector2(cam.base_pos() - SCREEN_HALF)
	overlay.ring(screen, int(s.get("f", k.get("f", 22))), float(s.get("radius", k.get("max_radius", 150))))


## The dual-target frame: for `f` ticks the view holds the hero and `target` both on screen (their midpoint; when they are too far apart for one
## screen the hero wins and the target shows as much as fits), moving at most FOLLOW_STEP_PX a tick after an eased move in.
func _start_frame2(target: Variant, f: int, in_f: int) -> void:
	var cam: PixelCamera = _camera()
	if cam == null or _frame2_goal(target) == null:
		return
	_frame2 = target
	_frame2_left = maxi(f, 1)
	_frame2_pos = _frame2_goal(target) as Vector2i
	cam.beat_pan(_frame2_pos, in_f)


func _frame2_goal(target: Variant) -> Variant:
	var at: Variant = _point(target)
	var hc: Variant = _hero_chest()
	if at == null or hc == null:
		return null
	var h: Vector2i = hc as Vector2i
	var b: Vector2i = Vector2i((at as Vector2).round())
	var mid: Vector2i = (h + b) / 2
	var reach: int = SCREEN_HALF.x - _frame2_margin
	if _frame2_lead_target:
		mid.x = clampi(mid.x, b.x - reach, b.x + reach)  # Run 16 C ("lead": "target"): the target stays inside the margins; the hero shows as far as he fits
		mid.y = clampi(mid.y, b.y - (SCREEN_HALF.y - 60), b.y + (SCREEN_HALF.y - 60))
		return mid
	mid.x = clampi(mid.x, h.x - reach, h.x + reach)  # the hero always stays inside the margins
	mid.y = clampi(mid.y, h.y - (SCREEN_HALF.y - 60), h.y + (SCREEN_HALF.y - 60))
	return mid


func _tick_frame2() -> void:
	if _frame2_left <= 0:
		return
	_frame2_left -= 1
	var cam: PixelCamera = _camera()
	var g: Variant = _frame2_goal(_frame2)
	if cam == null or g == null or cam.beat_moving():
		return
	var d: Vector2i = (g as Vector2i) - _frame2_pos
	_frame2_pos += Vector2i(clampi(d.x, -_frame2_step, _frame2_step), clampi(d.y, -_frame2_step, _frame2_step))
	cam.beat_pan(_frame2_pos, 0)


## Run 14 B (critic: the coin counter stayed on top of the bar): while the letterbox is on, every HUD layer of the room (canvas layers 40 to 54: the
## hero HUD, the boss bar, counters, text) steps aside; they come back exactly as they were when the bars are gone.
func _tick_hud() -> void:
	if overlay.bars_px > 0 and _hud_hidden.is_empty():
		var cs: Node = get_tree().current_scene
		if cs == null:
			return
		for n: Node in cs.find_children("*", "CanvasLayer", true, false):
			var l: CanvasLayer = n as CanvasLayer
			if l.layer >= 40 and l.layer < BeatOverlay.OVER_LAYER and l.visible and not l.is_in_group(&"beat_keep"):  # Run 15: a layer IN the shot (the T4 cloud) stays
				l.visible = false
				_hud_hidden.append(l)
	elif overlay.bars_px <= 0 and not _hud_hidden.is_empty():
		_hud_back()


func _hud_back() -> void:
	for l: CanvasLayer in _hud_hidden:
		if is_instance_valid(l):
			l.visible = true
	_hud_hidden.clear()


func _freeze(f: int) -> void:
	_freeze_left = maxi(_freeze_left, f)
	var seen: Dictionary[int, bool] = {}
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var a: Node = (n as Hurtbox).actor
		if a is Actor and not seen.has(a.get_instance_id()):
			seen[a.get_instance_id()] = true
			(a as Actor).add_hitstop(f)
	var h: Hero = _hero()
	if h != null and not seen.has(h.get_instance_id()):
		h.add_hitstop(f)


## Rule 6. A tick stays 1/60 s of game time: `time_scale` x the physics rate = 60 exactly, whole ticks per second.
func _slow(scale: float, f: int) -> void:
	var hz: int = clampi(roundi(float(BASE_HZ) * scale), 6, BASE_HZ)
	_slow_left = maxi(_slow_left, f)
	_slow_hz = hz
	_sync_time()


## Every tick: time is slow exactly while a slow step runs, whatever else happened.
func _sync_time() -> void:
	if _slow_left <= 0:
		_restore_time()
		return
	Engine.physics_ticks_per_second = _slow_hz
	Engine.time_scale = float(_slow_hz) / float(BASE_HZ)


func _restore_time() -> void:
	if Engine.physics_ticks_per_second != BASE_HZ:
		Engine.physics_ticks_per_second = BASE_HZ
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0


func _letterbox(px: int, in_f: int) -> void:
	_bar_from = overlay.bars_px
	_bar_to = px
	_bar_n = in_f
	_bar_i = 0
	if in_f <= 0:
		overlay.set_bars(px)


func _pan(s: Dictionary, instant: bool) -> void:
	var cam: PixelCamera = _camera()
	if cam == null:
		return
	var f: int = 0 if instant else int(s.get("f", 0))
	var target: Variant = s.get("target", "hero")
	cam.beat_ease = StringName(String(s.get("ease", "inout")))
	if target is String and String(target) == "home":
		if f <= 0:
			cam.beat_end()
		else:
			cam.beat_pan_home(f)
		return
	var at: Variant = _point(target)
	if at == null:
		return
	cam.beat_pan(Vector2i((at as Vector2).round()) + Vector2i(int(s.get("dx", 0)), int(s.get("dy", 0))), f, bool(s.get("free", false)))


func _smash(target: Variant, dy: int, with_hero: bool = false, alone_ok: bool = false) -> void:
	_smash_target = target
	_smash_dy = dy
	_smash_with_hero = with_hero
	_smash_alone_ok = alone_ok or (target is String and String(target) == "hero")
	_smash_alone = 0
	var cam: PixelCamera = _camera()
	var at: Variant = _point(target)
	if cam != null and at != null:
		var p: Vector2i = Vector2i((at as Vector2).round()) + Vector2i(0, dy)
		var hc: Variant = _hero_chest()
		if with_hero and hc != null:
			if absi((hc as Vector2i).x - p.x) <= SCREEN_HALF.x - 2 * SMASH_MARGIN.x and absi((hc as Vector2i).y - p.y) <= SCREEN_HALF.y - 2 * SMASH_MARGIN.y:
				p = (p + (hc as Vector2i)) / 2  # both fit in the quarter: frame the two of them
			else:
				# pass 2 (finale_t2 stills): too far apart for one quarter. An 8-tick cut to her and back read as a glitch, so there is no close-up at all
				_smash_target = null
				trace.append("%d smash skipped: the hero would be out of shot" % (_t - _began_t))
				return
		if not Rect2i(SMASH_HALF, SCREEN_HALF).has_point(p - cam.base_pos() + SCREEN_HALF):
			# pass 1 catch: the Golem stood at the screen's edge and the zoom showed a quarter of empty sky. The zoom is a cut, so the camera may cut with it:
			# it jumps to the target under the zoom and back when the zoom ends
			_smash_cam_was = cam.base_pos() if cam.beat_holding() else null
			_smash_cut = true
			cam.beat_pan(p, 0)
	_update_smash()


func _end_smash() -> void:
	_smash_target = null
	overlay.set_smash(false, Vector2i.ZERO)
	if not _smash_cut:
		return
	_smash_cut = false
	var cam: PixelCamera = _camera()
	if cam == null:
		return
	if _smash_cam_was == null:
		cam.beat_end()
	else:
		cam.beat_pan(_smash_cam_was as Vector2i, 0)


## The quarter shown, in whole pixels, follows its target on the picture; the shake stays visible because the target is measured from the camera without the shake.
func _update_smash() -> void:
	if _smash_target == null:
		return
	var cam: PixelCamera = _camera()
	var at: Variant = _point(_smash_target)
	if cam == null or at == null:
		overlay.set_smash(true, overlay.smash_origin)
		return
	var base: Vector2i = cam.base_pos() - SCREEN_HALF
	var screen: Vector2i = Vector2i((at as Vector2).round()) + Vector2i(0, _smash_dy) - base
	var origin: Vector2i = screen - SMASH_HALF
	var hc: Variant = _hero_chest()
	var hs: Vector2i = (hc as Vector2i) - base if hc != null else screen
	if _smash_with_hero and hc != null:
		# b2 critic: a close-up on the boss cut him out. Slide the quarter so both stand inside it, when they can
		var lo: Vector2i = Vector2i(maxi(screen.x, hs.x), maxi(screen.y, hs.y)) - SCREEN_HALF + SMASH_MARGIN
		var hi: Vector2i = Vector2i(mini(screen.x, hs.x), mini(screen.y, hs.y)) - SMASH_MARGIN
		if lo.x <= hi.x:
			origin.x = clampi(origin.x, lo.x, hi.x)
		if lo.y <= hi.y:
			origin.y = clampi(origin.y, lo.y, hi.y)
	origin = origin.clamp(Vector2i.ZERO, SCREEN_HALF)
	overlay.set_smash(true, origin)
	# ... and when he is still out of the quarter, the close-up is short: it ends by itself after SMASH_ALONE_F ticks
	if not _smash_alone_ok and hc != null and not Rect2i(origin + Vector2i(8, 8), SCREEN_HALF - Vector2i(16, 16)).has_point(hs):
		_smash_alone += 1
		if _smash_alone > SMASH_ALONE_F:
			_end_smash()


## The hero's chest in world pixels, or null.
func _hero_chest() -> Variant:
	var h: Hero = _hero()
	if h == null:
		return null
	return Vector2i(h.global_position.round()) + Vector2i(0, -24)


func _take_control() -> void:
	var h: Hero = _hero()
	if h == null or _control_off:
		return
	_control_off = true
	_hero_locked = h
	h.input.set_lock(INPUT_LOCK, true)
	_iframes_before = h.extra_iframes
	h.extra_iframes = true
	_show_hud(h, false)


func _give_control_back() -> void:
	if not _control_off:
		return
	_control_off = false
	if is_instance_valid(_hero_locked):
		_hero_locked.input.set_lock(INPUT_LOCK, false)
		_hero_locked.extra_iframes = _iframes_before
		_show_hud(_hero_locked, true)
	_hero_locked = null


## A scene is a clean picture: the HUD steps aside while it holds control.
func _show_hud(h: Hero, on: bool) -> void:
	var hud: CanvasLayer = h.get_node_or_null(^"HeroHud") as CanvasLayer
	if hud != null:
		hud.visible = on


func _fx(id: StringName, target: Variant, dy: int) -> void:
	var at: Variant = _point(target)
	if at == null or not FxSpawner.has_fx(id):
		return
	var h: Hero = _hero()
	var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, (at as Vector2) + Vector2(0, dy), h.facing if h != null else 1)
	if s != null:
		s.z_index = -1  # effects stay behind the hero


## Rain dies away: the weather level steps to `to` over `f` ticks, in eighths (each weather node thins its own drops by it).
func _weather(to: float, f: int) -> void:
	_weather_from = weather_level
	_weather_to = clampf(to, 0.0, 1.0)
	_weather_n = f
	_weather_i = 0
	if f <= 0:
		weather_level = _weather_to


func _tick_weather() -> void:
	if _weather_i >= _weather_n:
		return
	_weather_i += 1
	var k: float = float(_weather_i) / float(_weather_n)
	weather_level = roundf(lerpf(_weather_from, _weather_to, k) * 8.0) / 8.0


## The camera follows a node (the reflected shot) in whole pixels, at most FOLLOW_STEP_PX a tick, and stays where it ended when the node is gone.
var _follow_dy: int = 0  ## Run 14 B: the view sits this far below the target (a fall: he stays in the upper third)
var _follow_free: bool = false


func _start_follow(target: Variant, f: int, dy: int = 0, free: bool = false) -> void:
	var cam: PixelCamera = _camera()
	if cam == null:
		return
	_follow = target
	_follow_left = f
	_follow_dy = dy
	_follow_free = free
	_follow_pos = cam.base_pos()
	cam.beat_pan(_follow_pos, 0, free)


func _tick_follow() -> void:
	if _follow_left <= 0:
		return
	_follow_left -= 1
	var cam: PixelCamera = _camera()
	var at: Variant = _point(_follow)
	if cam == null or at == null:
		return
	var d: Vector2i = Vector2i((at as Vector2).round()) + Vector2i(0, _follow_dy) - _follow_pos
	_follow_pos += Vector2i(clampi(d.x, -FOLLOW_STEP_PX, FOLLOW_STEP_PX), clampi(d.y, -FOLLOW_STEP_PX, FOLLOW_STEP_PX))
	cam.beat_pan(_follow_pos, 0, _follow_free)


## Every drawing of every fighter on screen (the hero, the bosses, the enemies), for the silhouette frame.
func _silhouette_nodes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var actors: Array[Node] = []
	var h: Hero = _hero()
	if h != null:
		actors.append(h)
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var a: Node = (n as Hurtbox).actor
		if a != null and not (a in actors):
			actors.append(a)
	for k: Variant in _ctx.keys():
		var n: Variant = _ctx[k]
		if n is Node and is_instance_valid(n) and not (n in actors):
			actors.append(n as Node)
	for a: Node in actors:
		_sprites_under(a, out)
	return out


func _sprites_under(n: Node, out: Array[Node2D]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Sprite2D or n is AnimatedSprite2D:
		out.append(n as Node2D)
	for c: Node in n.get_children():
		_sprites_under(c, out)


func _dip(db: float, f: int) -> void:
	_end_dip()
	_dip_db = db
	_dip_left = f
	_dip_total = f
	for b: StringName in DIP_BUSES:
		var i: int = AudioServer.get_bus_index(b)
		if i >= 0:
			_dip_base[b] = AudioServer.get_bus_volume_db(i)
			AudioServer.set_bus_volume_db(i, _dip_base[b] + dip_db_for(b, db))


## Run 21 C (GG: music under every cutscene): with F2 MUSIC > R21 MUSIC UNDER EVERY CUTSCENE on, a beat's dip leaves the Music bus alone
## (the freeze's -60 dB went silent; the intro's -12 dB stacked on the conductor's cut to -24 dB): the conductor owns the music's ducks
## (every cut stops at the cutscene floor, -12 dB). The SFX bus keeps the authored dip.
static func dip_db_for(bus: StringName, db: float) -> float:
	if bus == &"Music" and Music.r21_on():
		return 0.0
	return db


func _tick_dip() -> void:
	if _dip_left <= 0:
		return
	_dip_left -= 1
	if _dip_left == 0:
		_end_dip()
	elif _dip_left < DIP_RELEASE_F:
		var k: float = float(_dip_left) / float(DIP_RELEASE_F)
		for b: StringName in _dip_base.keys():
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), _dip_base[b] + dip_db_for(b, _dip_db) * k)


func _end_dip() -> void:
	_dip_left = 0
	for b: StringName in _dip_base.keys():
		var i: int = AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, _dip_base[b])
	_dip_base.clear()


# ------------------------------------------------------------------ helpers
func _hero() -> Hero:
	return get_tree().get_first_node_in_group(&"hero") as Hero


func _camera() -> PixelCamera:
	return get_tree().root.get_camera_2d() as PixelCamera


## A target as a world point: "hero", a ctx name, [x, y], or null when it is gone.
func _point(t: Variant) -> Variant:
	if t is Array:
		return Vector2(float((t as Array)[0]), float((t as Array)[1]))
	if t is String:
		var name_: String = t as String
		var n: Variant = _hero() if name_ == "hero" else _ctx.get(name_, null)
		if n is Vector2:
			return n
		# Run 15 (GG's log 21:22): `is` on a freed target errors, so check validity first (typeof is safe on a freed object)
		if typeof(n) == TYPE_OBJECT and not is_instance_valid(n):
			return null
		if n is Node2D:
			return (n as Node2D).call(&"beat_focus") if (n as Node2D).has_method(&"beat_focus") else (n as Node2D).global_position
	return null


func _skip_down() -> bool:
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): a scene's hold is on the talk key (interact as bound, or Enter) and Esc; Space never skips
		return TalkKey.down() or Input.is_action_pressed(&"pause")
	# R59F end
	return Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"pause")


## Death: the beat in progress lands at once (a death scene may then follow it).
func _on_hero_died(_pos: Vector2) -> void:
	if _id != &"":
		_land(true)
	_slow_left = 0
	_restore_time()


## A door or a restart in the middle of a beat: no beat survives its room.
func _watch_scene() -> void:
	var cs: Node = get_tree().current_scene
	var now: int = cs.get_instance_id() if cs != null else 0
	if now == _scene_id:
		return
	_scene_id = now
	_queued = &""
	if _id != &"" and _began_t == _t and (_began_cs == now or _began_cs == 0):
		# Run 14 B: a beat the NEW room started in its _ready (the finale's entrance) began after the last tick: it belongs to this room. Landing it here
		# is why the Chamber entrance never played (no bars, HUD on, her attacking).
		return
	if _id != &"":
		_land(true)
	if _control_off or _release_pending:
		_release_pending = false
		_give_control_back()
	_slow_left = 0
	_restore_time()
	overlay.clear()
	_hud_back()
	_impact_left = 0
	_frame2_left = 0
	_end_dip()
	weather_level = 1.0  # a new room has its weather back
	_weather_n = 0
	_follow_left = 0


func _load_seen() -> void:
	if not _disk_ok():
		return
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SEEN_PATH) != OK:
		return
	for k: String in cf.get_section_keys("seen") if cf.has_section("seen") else PackedStringArray():
		_seen[StringName(k)] = true


func _save_seen() -> void:
	if not _disk_ok():
		return
	var cf: ConfigFile = ConfigFile.new()
	for k: StringName in _seen.keys():
		cf.set_value("seen", String(k), true)
	cf.save(SEEN_PATH)


func _disk_ok() -> bool:
	return persist and DisplayServer.get_name() != "headless" and not Bridge.playing


## Tests: forget everything.
func reset_for_test() -> void:
	clear()
	_restore_time()
	_t = 0
	_last_id = &""
	_last_end_t = -100000
	_last_start.clear()
	_seen.clear()
	_queued = &""
	log.clear()
	trace.clear()
	_release_pending = false
	_control_off = false
	_hero_locked = null
