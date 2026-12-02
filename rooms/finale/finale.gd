class_name FinaleRoom
extends Node2D
## Run 13 lane A: Desire's finale, end to end (docs/design/FINALE.md). One scene, three spaces, placeholder tiles:
##   the Chamber (Run 16: 1120 x 480, wider and taller than the screen, the camera frames both fighters; Run 15: 608 x 272), a hole in its back wall, a short walk up a ramp in the rain, the Ledge (1040 px, 5 sections that crumble), and the Fall
##   (a fixed box the size of the screen, far away in the world, with FallFrame on the hero).
## `stage`: chamber, t1, walk, ledge, t2, fall, freeze, choose, ending, over. The transitions are beats (Beats.play); when a beat is refused (headless, a tape, F2 BEATS
## off) its marks run at once, so the story never depends on one. A death restarts the phase with the beats skipped. Esc > CHEATS can start from any checkpoint.
## Every phase ends with the verb it tested: a parry, a grapple, your choice.

## Run 16 C (GG: "the arenas should be huge"): the Chamber is 1120 x 480 of play space (was 608 x 272), wider and taller than the screen; the camera
## follows and frames both fighters at 1x. The view holds the hall and its shell: walls at x 0-16 and 1136-1152, 28 px of ceiling, 60 px of floor.
const CHAMBER_SIZE: Vector2i = Vector2i(1120, 480)
const CHAMBER_VIEW: Rect2 = Rect2(0.0, -204.0, 1152.0, 568.0)
## Run 16 C, session 2: the finale is ONE place (lane E's docs/design/FINALE_WORLD.md, section 2.1: the table there is the contract). Everything
## goes down: the Hall, the breach in its east wall, the Lip and two rubble steps down, the Cloister's deck one storey lower, the Edge tongue at
## its east end, and the fall box physically under the Edge. No ramp up any more, and nothing "far away in the world".
const BREACH: Rect2 = Rect2(1136.0, 176.0, 16.0, 128.0)  ## the hole in the Hall's east wall: the ONE rect both layer stacks and the wall's tiles read
const LIP_END: int = 1248  ## the Hall's floor carried 96 px outside as a broken sill (x 1152..1248, floor y 304)
const STEP_A_END: int = 1296  ## rubble step A: x 1248..1296, top y 336
const STEP_A_Y: int = 336
const STEP_B_Y: int = 368  ## rubble step B: x 1296..1344, top y 368; then the deck at y 400
const CLOISTER_VIEW: Rect2 = Rect2(1136.0, -108.0, 1808.0, 588.0)  ## the Cloister's camera limits. Run 18 C (GG 07: "the walkway ends in empty sky"): the right limit is the Edge's tip (x 2944), so in the fight the walkway never ends inside the view (C3 pans past it on its own)
const OUTSIDE_VIEW: Rect2 = Rect2(0.0, -204.0, 3040.0, 684.0)  ## the Hall and the Cloister together: the walk out through the breach
const TELL_HOLD_F: int = 60  ## the camera's tighter two-fighter frame lasts this long when the contract has no tell_ticks for the move
const FALL_BOX: Rect2 = Rect2(2736.0, 960.0, 960.0, 480.0)  ## under the Edge; taller and wider than the screen on purpose (the camera leads the fall)
const FALL_VIEW: Rect2 = Rect2(2640.0, 960.0, 1056.0, 480.0)  ## the fall's camera limits before the turn: 96 px of cliff on the left
const FALL_VIEW_TURNED: Rect2 = Rect2(2736.0, 960.0, 960.0, 480.0)  ## ... and after it
const GROUND_Y: float = 1376.0  ## the Bottom's ground line: 64 px over the box's bottom
const BOTTOM_PNG: String = "res://art/arenas/fall/ground/bottom.png"
const BOTTOM_AT: Vector2 = Vector2(2460.0, 815.0)  ## Run 17 C: mock-up 06's picture (1184 x 662); its shore line lands on GROUND_Y
const BOTTOM_HERO_DX: float = 740.0  ## the picture's left edge this far west of his landing x: 06's sun 160 px to his right, the statue's head past it
const TILE: int = 16
const FLOOR_Y: float = 304.0
const LEDGE_X0: int = 1344
const LEDGE_Y: int = 400
const DECK_H: int = 32  ## the deck is a 32 px slab
const SECTION_W: int = 232  ## six sections of deck ...
const EDGE_W: int = 208  ## ... and the Edge: the last 208 px, the tongue that breaks at its root
const SECTIONS: int = 7
const EDGE_X0: int = LEDGE_X0 + SECTION_W * (SECTIONS - 1)  ## 2736: the tongue's root = the cliff's plane = the fall box's left edge
const LEDGE_END: int = EDGE_X0 + EDGE_W  ## 2944
## Run 15 A (GG: "the room for the Desire fight is WAY too small!"): the Chamber's inside, in tiles: x 1-38 (608 px), rows 2-18 (272 px over the floor)
const CH_X0: int = 1
const CH_X1: int = 70  ## Run 16 C: tiles 1-70 = 1120 px (was 1-38)
const CH_Y0: int = -11  ## Run 16 C: rows -11..18 = 480 px over the floor (was rows 2-18); the rows above 0 are set straight on the layer
const SHELL_TOP: int = CH_Y0 - 2  ## two tiles of ceiling
const HERO_START_X: float = 128.0
const HER_START_X: float = 488.0
const WALK_X0: float = 1148.0 ## where the walk's rain and framing start to grow (just inside the hole)
const INPUT_LOCK: StringName = &"finale"
const RESTART_F: int = 110  ## Run 15's restart delay (kept for the old pin)
const RETRY_F: float = 66.0  ## Run 16 A: the default of F2 FINALE > RETRY DELAY (GG: a short, sharp death beat, then straight back in)
const CHOICE_LOCK_F: int = 45
const CHOICE_HOLD_F: int = 30
const PIT_ROW: StringName = &"finale_pit_hurts"
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const OPENING_SCENE: String = "res://rooms/finale/opening.tscn"

## Where the next load starts: 1 Chamber, 2 Ledge, 3 Fall. Set by a death (with skip_beats) and by Esc > CHEATS.
static var start_checkpoint: int = 1
static var skip_beats: bool = false
static var retry_pending: bool = false  ## Run 16 A: this load is a retry after a death: Events.finale_retry(phase, true) once the phase is live

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var desire: DesireFinale
var frame: FallFrame = FallFrame.new()
var field: FallDebrisField = FallDebrisField.new()
var sky: FallSky = FallSky.new()
var hud: FinaleHud = FinaleHud.new()
var dressing: ChamberDressing = ChamberDressing.new()
var arena: ArenaStack = null  ## Run 16 C: the Chamber's layer stack (game/world/arena/arena_stack.gd)
var arena_ledge: ArenaStack = null  ## ... the Cloister's ...
var arena_fall: ArenaStack = null  ## ... and the Fall's (its cliff strip is `timeline`)
var timeline: FallTimeline = null  ## Run 16 C: the fall's backdrop as a depth timeline, and the turn (game/world/arena/fall_timeline.gd)
var colour: ColourScript = null  ## Run 16 C: the colour script (data/colour_script.json): grade, key, sky and fog per phase and stage
var cliff_face: TextureRect = null  ## the spine under the Cloister (plain rock; hidden in the fall, where the timeline's strip streams)
var breached: bool = false  ## the hole in the Hall's east wall is open
var backdrop: FinaleBackdrop = FinaleBackdrop.new()  ## Run 14: the painted Ledge and Fall (rooms/finale/finale_backdrop.gd)
var cover: FinaleCloudCover = FinaleCloudCover.new()  ## Run 14: the cloud bank that hides the cut into the fall
var ledge_gap_max: float = 0.0  ## Run 14: the widest gap between him and her on the Ledge (px), and ...
var ledge_ticks: int = 0
var ledge_far_ticks: int = 0  ## ... ticks she was further than 140 px (the bot and the test read these) ...
var ledge_unseen_ticks: int = 0  ## ... and ticks her body was outside the frame
var dim: CanvasModulate = CanvasModulate.new()
var bar: BossBar
var menu: PlaytestMenu
var ui: CanvasLayer
var solid: TileMapLayer
var back_wall: Sprite2D = null  ## Run 16 C s4: the Hall's back wall (the breach cuts its hole out of this picture)
var breach_view: BreachView = null  ## Run 16 C s4: the one breach, face-on from both sides
var stone: ChamberDressing.StoneShell  ## Run 15 A: the plain dark stone room over the hidden tiles
var mask: ColorRect
var back_gate: StaticBody2D
var hall_set: HallSet = null
var bottom_pic: Sprite2D = null  ## Run 17 C: the Bottom's picture (mock-up 06), from the landing on  ## Run 17 C: the Hall's play layer (balconies, chandeliers, pews, lectern, paper)
var rain_host: FallSky.WeatherHost = null  ## Run 17 C: where the rain draws (the room's canvas, z RAIN_Z)
const RAIN_Z: int = -5  ## in front of every background: the arena's plates (-13..-11), the fall's clouds and cliff strip (-11..-7), the deck (-6); behind the footholds (-2), Desire (-1) and him
const DEBRIS_Z: int = -2  ## Run 17 C (the lead: "a foothold draws IN FRONT of Desire"): the fall's footholds and debris sit under Desire (-1) and under him (0), over every background
var cliff_gate: StaticBody2D
var sections: Array[LedgeSection] = []
var stage: StringName = &""
var stage_f: int = 0
var checkpoint: int = 1
var depth_m: int = 3000
var result: StringName = &""
var hold_attack_f: int = 0
var hold_grapple_f: int = 0
var ticks: int = 0
var stage_ticks: Dictionary[StringName, int] = {}  ## ticks spent per stage (the bot's phase lengths)
var _dead_f: int = -1
var _beat_id: StringName = &""
var _beat_marks: Array = []
var _beat_done: Callable = Callable()
var _gale_f: int = 0


func _ready() -> void:
	var arrived_by_door: bool = GameState.door_arrival != &""
	if arrived_by_door:
		FinaleRoom.start_checkpoint = 1
		FinaleRoom.skip_beats = false
	GameState.door_arrival = &""
	_void()
	_build_chamber()
	_build_ledge()
	_build_sky_and_debris()
	_build_arenas()
	_build_desire()
	_build_ui()
	BeginRun.attach(self)  # Run 19 lane C: GG's song by stage (the conductor) and, in a BEGIN run, back to the title after the end card
	if DesireGallery.phase > 0:  # Run 19 A: Esc > CHEATS > ATTACK GALLERY
		var g: DesireGallery = DesireGallery.new()
		g.room = self
		add_child(g)
	FinaleLight.attach(self)  # lane D: his key light, rim and outline; the chamber window and floor mirror; the ledge sky; the fall's night sky (F2 LIGHT > FINALE LIGHT)
	RelicSet.apply_live_defaults(hero)
	hero.relics.set_on(&"line", true)  # GG: grapple, parry and shooting stay; the finale always has the hook
	hero.relics.set_on(&"sigh", true)
	Events.hero_died.connect(_on_hero_died)
	Events.hero_respawned.connect(_on_hero_respawned)
	Events.hero_hazard.connect(_on_hero_hazard)
	F2Tunables.add_toggle(DesireMoves.TAB, PIT_ROW, "LEDGE PIT HURTS", "OFF (Run 13, lead for GG: more freedom, more about movement): falling into a crumbled gap only puts him back on the floor, with a short safe time. ON: it also costs one hit (the lab's hazard rule)", false)
	Beats.finished.connect(_on_beat_finished)
	Beats.marked.connect(_on_beat_marked)
	Events.boss_move_started.connect(_on_boss_move_started)
	if Bridge.playing and Bridge.tape.has("finale_checkpoint"):
		FinaleRoom.start_checkpoint = int(Bridge.tape["finale_checkpoint"])
		FinaleRoom.skip_beats = not bool(Bridge.tape.get("beats", false))
	checkpoint = FinaleRoom.start_checkpoint
	var skip: bool = FinaleRoom.skip_beats
	FinaleRoom.skip_beats = false
	match checkpoint:
		2:
			_begin_ledge(true)
		3:
			_begin_fall()
			FinaleScenes.of(self)  # Run 19 B: a Fall start (a retry, a checkpoint) prepares the drawn ride and endings in the load (no hitch at the freeze)
		_:
			_begin_chamber(skip)
	# R63Z begin
	R63ZLast.keep(self, hero)  # Z1 (STORY > R63 LAST FIGHT, he came through the Headmaster's door): this load forces the kit and starts him at the phase's entry HP, not whole
	# R63Z end
	if not F2Tunables.has(&"finale_retry_f"):
		F2Tunables.add_number("FINALE", &"finale_retry_f", "RETRY DELAY (ticks)", "Run 16: after a death in the finale the phase starts again this many ticks later (66: lane D's death lid shuts by tick 16, then about a second of dark and the reload)", 30.0, 240.0, 2.0, RETRY_F)
	if FinaleRoom.retry_pending:
		FinaleRoom.retry_pending = false
		Events.finale_retry.emit.call_deferred(FinaleRoom.phase_name(checkpoint), true)  # the phase is live again
	if Bridge.playing and bool(Bridge.tape.get("finale_spent", false)):
		desire.health.hp = 1
		desire.begin_spent()  # tapes: straight to the end of the fall (the dive, the freeze, the choice)


func _exit_tree() -> void:
	if Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.disconnect(_on_hero_died)
	if Events.hero_respawned.is_connected(_on_hero_respawned):
		Events.hero_respawned.disconnect(_on_hero_respawned)
	if Events.hero_hazard.is_connected(_on_hero_hazard):
		Events.hero_hazard.disconnect(_on_hero_hazard)
	if Beats.finished.is_connected(_on_beat_finished):
		Beats.finished.disconnect(_on_beat_finished)
	if Beats.marked.is_connected(_on_beat_marked):
		Beats.marked.disconnect(_on_beat_marked)
	if Events.boss_move_started.is_connected(_on_boss_move_started):
		Events.boss_move_started.disconnect(_on_boss_move_started)


func _set_stage(s: StringName) -> void:
	if s in CUT_STAGES and _phase_end_st != &"" and not (stage in CUT_STAGES):
		transition_log.append({"from": String(_phase_end_st), "to": String(s), "dead_tick": desire.phase_over_tick, "cut_tick": Engine.get_physics_frames(),
			"lead_f": Engine.get_physics_frames() - desire.phase_over_tick, "auto": _finisher_auto})
		_phase_end_st = &""
	stage = s
	stage_f = 0


# ------------------------------------------------------------------ Run 19 A: the phase ends -> the next cutscene, at once, never stuck
const CUT_STAGES: Array[StringName] = [&"t1", &"t2", &"freeze"]  ## the cutscene stages a phase end leads to (the stress test's "started")
var transition_log: Array[Dictionary] = []  ## {from, to, dead_tick, cut_tick, lead_f, auto} (tools/r19/transition_stress.gd)
var _phase_end_st: StringName = &""
var _phase_end_f: int = -1
var _finisher_auto: bool = false
var finisher_prompt_tick: int = -1


## Desire's health is gone (DesireFinale.end_phase has already cleared its side). His side: no hit can land, no attack or hurt state holds
## him, no grapple, no death beat pending (the kill wins a same-tick death), no camera shake left over. The Cloister's edge finisher shows
## its prompt NOW (it plays itself after EDGE FINISHER AUTO); the Hall and the Fall start their cutscene END LEAD ticks after the blow.
func _on_phase_over(st: StringName) -> void:
	_phase_end_st = st
	_phase_end_f = 0
	_finisher_auto = false
	_hero_safe()
	DesireShot.clear_all(get_tree())
	if st == &"ledge":
		desire._fy = desire.floor_y
		desire._fx = clampf(desire._fx, float(LEDGE_X0 + 40), float(LEDGE_END - 40))
		desire._snap()
		_set_stage(&"finisher")
		open_cloud_break(2)
		hud.prompt("ATTACK  " + FinaleRoom.key_name(&"attack_a"))  # Run 19 A (brief: "the prompts show their buttons plainly")
		finisher_prompt_tick = Engine.get_physics_frames()
		_finisher_bar(true, 1.0)


## The first key (or button) bound to `action`, in the controls rows' short names ("MOUSE L", "J", "PAD X").
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev: InputEvent in InputMap.action_get_events(action):
		var n: String = InputNames.short(ev)
		if n != "":
			return n
	return ""


## The finisher's 2 s, shown as a thin bar under its prompt that runs down (it plays itself when the bar is empty).
var _fin_bg: ColorRect = null
var _fin_fill: ColorRect = null


func _finisher_bar(on: bool, k: float) -> void:
	if _fin_bg == null:
		if not on or ui == null:
			return
		_fin_bg = ColorRect.new()
		_fin_bg.name = "FinisherTime"
		_fin_bg.color = Color("5c4a8a")
		_fin_bg.position = Vector2(288.0, 114.0)
		_fin_bg.size = Vector2(64.0, 3.0)
		_fin_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fin_fill = ColorRect.new()
		_fin_fill.color = Color("f8f2e0")
		_fin_fill.size = Vector2(64.0, 3.0)
		_fin_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fin_bg.add_child(_fin_fill)
		ui.add_child(_fin_bg)
	_fin_bg.visible = on
	_fin_fill.size.x = roundf(64.0 * clampf(k, 0.0, 1.0))


func _hero_safe() -> void:
	hero.extra_iframes = true
	_dead_f = -1
	if hero.hp <= 0:
		# R63Z begin
		hero.hp = hero.max_hp if R63ZLast.heals_between() else R63ZLast.revive_hp(hero.max_hp)  # Z1: the kill wins a same-tick death at the floor, not whole
		# R63Z end
	hero.combat.interrupt()
	hero.grapple.cancel(&"finale")
	if hero.state == &"grapple":
		hero.leave_grapple()
	if hero.state in [&"hurt", &"stagger", &"dead", &"death"]:
		hero.set_state(&"idle" if hero.is_on_floor() else &"air")
	cam.clear_trauma()


func _phase_end_tick() -> void:
	if _phase_end_f < 0:
		return
	_phase_end_f += 1
	if hero.hp <= 0:
		# R63Z begin
		hero.hp = hero.max_hp if R63ZLast.heals_between() else R63ZLast.revive_hp(hero.max_hp)  # Z1: as in _hero_safe
		# R63Z end
	hero.extra_iframes = true
	_dead_f = -1
	var lead: int = int(F2Tunables.get_f(&"r19_end_lead_f", 28.0))
	match _phase_end_st:
		&"chamber":
			if _phase_end_f >= lead and stage == &"chamber":
				_phase_end_f = -1
				desire.last_gift_on = false
				_on_last_gift_parried()
		&"fall":
			if _phase_end_f >= lead and stage == &"fall":
				_phase_end_f = -1
				desire.begin_spent()
				_begin_freeze()
		&"ledge":
			# the finisher: his first attack press after the freeze (or holding it through) drives it; or it plays itself
			var struck: bool = _phase_end_f >= int(F2Tunables.get_f(&"r19_end_slow_f", 24.0)) and (hero.input.buffered(&"attack_a", 8) or hero.input.held(&"attack_a"))
			var auto: bool = _phase_end_f >= int(F2Tunables.get_f(&"r19_edge_auto_f", 120.0))
			_finisher_bar(true, 1.0 - float(_phase_end_f) / maxf(1.0, F2Tunables.get_f(&"r19_edge_auto_f", 120.0)))
			if (struck or auto) and stage == &"finisher":
				_finisher_bar(false, 0.0)
				_phase_end_f = -1
				_finisher_auto = auto and not struck
				hud.prompt("")
				_start_t2()
		_:
			_phase_end_f = -1


# ------------------------------------------------------------------ building
func _void() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "Void"
	l.layer = -100
	add_child(l)
	var r: ColorRect = ColorRect.new()
	r.color = Color("0b0912")
	r.size = Vector2(640, 360)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(r)


func _build_chamber() -> void:
	# Run 16 C, session 2: the Hall's shell, and east of it the Lip and the two rubble steps DOWN to the Cloister's deck (FINALE_WORLD.md 2.1).
	# The stone goes down to y 496, under the lowest camera limit (480), so no view ever sees under the Hall.
	var cols: int = LEDGE_X0 / TILE
	var rows: PackedStringArray = PackedStringArray()
	for y: int in 31:
		var line: String = ""
		for x: int in cols:
			var c: String = "."
			var in_shell: bool = x >= CH_X0 - 1 and x <= CH_X1 + 1
			var inside: bool = x >= CH_X0 and x <= CH_X1 and y >= CH_Y0 and y <= 18
			if in_shell and not inside:
				c = "#"
			elif not in_shell:
				var top: int = int(FLOOR_Y)  # the Lip
				if x * TILE >= STEP_A_END:
					top = STEP_B_Y
				elif x * TILE >= LIP_END:
					top = STEP_A_Y
				if y * TILE >= top:
					c = "#"
			line += c
		rows.append(line)
	var built: Dictionary = RoomKit.build(self, rows, hero)
	solid = built["solid"] as TileMapLayer
	for y: int in range(SHELL_TOP, 0):  # Run 16 C: the hall above row 0 (the kit's rows start at 0): side walls and two tiles of ceiling
		for x: int in range(CH_X0 - 1, CH_X1 + 2):
			if x < CH_X0 or x > CH_X1 or y < CH_Y0:
				solid.set_cell(Vector2i(x, y), 0, RoomKit.SOLID)
	solid.self_modulate = Color(1.0, 1.0, 1.0, 0.0)  # Run 15 A: the lab tiles stay for collision only; the StoneShell draws the room
	stone = ChamberDressing.StoneShell.new()
	stone.name = "StoneShell"
	stone.layer = solid
	add_child(stone)
	move_child(stone, solid.get_index() + 1)
	var wall: Sprite2D = Sprite2D.new()
	wall.name = "BackWall"
	wall.centered = false
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall.texture = FinaleBackdrop.load_png("chamber_wall") if FinaleBackdrop.painted() else ChamberDressing.plain_back_wall()  # Run 15 A (critic B2: the plain wall stopped at 368 px): the whole hall
	wall.position = Vector2(float(CH_X0 * TILE), float(CH_Y0 * TILE))
	back_wall = wall
	wall.z_index = ArenaStack.BACK_WALL_Z  # Run 16 C: behind the arena's back layers (z -13..-11), which are behind Desire (z -1), the wings (z -3) and the doors (z -4)
	add_child(wall)
	move_child(wall, 0)
	ArenaStack.rescan()
	arena = ArenaStack.make(self, &"chamber", CHAMBER_VIEW, cam)  # Run 16 C: the layer stack GG's paintings drop into (grey plates behind F2 ARENA BLOCKOUT, default OFF)
	arena.stage_set.connect(_on_arena_stage)
	dressing.name = "Dressing"
	dressing.position = Vector2(float(CH_X0 * TILE), float(CH_Y0 * TILE))
	add_child(dressing)
	move_child(dressing, 1)
	dressing.build_into(self, solid)
	HallSet.register_f2()
	RideShot.register_f2()  # Run 19 lane B
	EndingShot.register_f2()
	DropShot.register_f2()
	DebrisWipe.register_f2()
	hall_set = HallSet.new()  # Run 17 C: the Hall's balconies, chandeliers, pews, lectern and paper (rooms/finale/hall_set.gd)
	hall_set.name = "HallSet"
	hall_set.hero = hero
	hall_set.floor_sprite = dressing.floor_sprite
	hall_set.dressing = dressing
	hall_set.arena = arena
	add_child(hall_set)
	move_child(hall_set, dressing.get_index() + 1)
	dim.name = "Dim"
	dim.color = Color.WHITE
	add_child(dim)
	mask = ColorRect.new()
	mask.name = "OutsideMask"
	mask.color = Color("0b0912")
	mask.position = Vector2(float((CH_X1 + 2) * TILE), CHAMBER_VIEW.position.y - 40.0)  # right behind the hall's east wall, as tall as the hall's view
	mask.size = Vector2(260, CHAMBER_VIEW.size.y + 100.0)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.z_index = 20
	add_child(mask)


## Run 16 C: the play space of the phase now, world px (lane A's brain reads the arena from the room; nothing is hard-coded).
func arena_rect() -> Rect2:
	if stage in [&"fall", &"freeze", &"choose", &"ending", &"over"]:
		return FALL_BOX
	if stage in [&"walk", &"ledge", &"offer", &"t2"]:
		return Rect2(float(LEDGE_X0), float(LEDGE_Y) - 480.0, float(LEDGE_END - LEDGE_X0), 480.0)  # the Cloister: 1344, -80, 1600, 480
	return Rect2(float(CH_X0 * TILE), FLOOR_Y - float(CHAMBER_SIZE.y), float(CHAMBER_SIZE.x), float(CHAMBER_SIZE.y))


## The inside face of the Chamber's east wall, the one Desire is thrown through (world px).
func wall_face_x() -> float:
	return float((CH_X1 + 1) * TILE)


## The arena reached a stage (Events.boss_stage_changed): the plain room shows it too: the east wall cracks further (the cracks never close).
func _on_arena_stage(n: int) -> void:
	if hall_set != null:
		hall_set.set_stage(n, arena.transition_f <= 0)  # Run 17 C: paper, pews, the chandelier and the upper tier follow the Hall's stage
	if stage == &"chamber" or stage == &"t1" or stage == &"":
		var want: Array[int] = [0, 2, 4, ChamberDressing.CRACKS.size()]
		dressing.cracks = maxi(dressing.cracks, want[clampi(n, 0, 3)])


## Run 17 C (session 5, the lead; mock-ups 04/11): the Cloister's storm worsens with its health: the rain slants harder in the wind and
## lightning comes more often (the bell tower cracks at s1 and loses its bell at s2: art/arenas/ledge/s1, s2).
const LEDGE_TILT: Array[int] = [0, 1, 2, 1]
const LEDGE_STORM: Array[float] = [1.0, 1.8, 2.6, 1.0]


func _on_ledge_stage(n: int) -> void:
	var k: int = clampi(n, 0, 3)
	if _gale_f <= 0:
		sky.tilt = LEDGE_TILT[k]
	var fl: Node = get_node_or_null(^"FinaleLight")
	if fl != null:
		fl.set(&"storm_boost", LEDGE_STORM[k])


## A move's tell began (lane A): the camera holds both fighters in a tighter frame while it lasts.
func _on_boss_move_started(boss: Node, move_id: StringName) -> void:
	if boss == desire and cam.focus == desire:
		cam.tell_hold(FinaleRoom.tell_ticks_of(move_id))


static var _tell_ticks: Dictionary[StringName, int] = {}


## How long a move's tell lasts, from the contract (data/bosses/desire_moves.json, `tell_ticks`, variants included), plus 6 ticks so the frame
## holds through the blow's first tick. A move the contract does not know: TELL_HOLD_F.
static func tell_ticks_of(move_id: StringName) -> int:
	if _tell_ticks.is_empty():
		_tell_ticks[&""] = TELL_HOLD_F
		var f: FileAccess = FileAccess.open("res://data/bosses/desire_moves.json", FileAccess.READ)
		var v: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if v is Dictionary:
			for m: Variant in ((v as Dictionary).get("moves", []) as Array):
				var row: Dictionary = m as Dictionary
				if row.has("id") and row.has("tell_ticks"):
					_tell_ticks[StringName(String(row["id"]))] = int(row["tell_ticks"]) + 6
				for var_row: Variant in (row.get("variants", []) as Array):
					if var_row is Dictionary and (var_row as Dictionary).has("id") and (var_row as Dictionary).has("tell_ticks"):
						_tell_ticks[StringName(String((var_row as Dictionary)["id"]))] = int((var_row as Dictionary)["tell_ticks"]) + 6
	return int(_tell_ticks.get(move_id, TELL_HOLD_F))


## Run 16 C, session 2: the Cloister's and the Fall's layer stacks, the Fall's depth timeline and the colour script (after the rooms are built).
func _build_arenas() -> void:
	arena_ledge = ArenaStack.make(self, &"ledge", CLOISTER_VIEW, cam)
	arena_ledge.stage_set.connect(_on_ledge_stage)
	arena_fall = ArenaStack.make(self, &"fall", FALL_VIEW, cam)
	timeline = FallTimeline.new()
	timeline.name = "FallTimeline"
	timeline.box = FALL_BOX
	timeline.cliff_x = float(EDGE_X0)  # the cliff's plane = the Edge's root = the box's left edge
	timeline.top_y = float(LEDGE_Y + DECK_H)  # band 1 is pinned right under the deck
	timeline.view_left = FALL_BOX.position.x  # Run 18 C (the lead, walk m3: "the cliff strip at the screen's left edge reads exactly like GG's 09"): the fight's view never shows the cliff; the C3 tilt passes down its face
	timeline.far_layer = arena_fall.layers[&"far"]
	add_child(timeline)
	colour = ColourScript.new()
	colour.name = "ColourScript"
	colour.stacks = {&"chamber": arena, &"ledge": arena_ledge, &"fall": arena_fall}
	colour.timeline = timeline
	add_child(colour)
	for ph: StringName in [&"fall", &"ledge", &"chamber"]:  # every space starts in its s0 colours (they are all in one world: a neighbour can be in shot)
		colour.set_state(ph, 0, true)


## The hole in the back wall: tiles out, the outside shows.
func _break_wall() -> void:
	for y: int in range(int(BREACH.position.y) / TILE, int(BREACH.end.y) / TILE):  # the BREACH rect: 128 px tall at floor level (was 64)
		for x: int in range(int(BREACH.position.x) / TILE, int(BREACH.end.x) / TILE):
			solid.erase_cell(Vector2i(x, y))
	breached = true
	if is_instance_valid(stone):
		stone.ragged = BREACH  # Run 16 C s3: the opening's broken edge, one outline for both sides
		stone.queue_redraw()
	if is_instance_valid(mask):
		mask.queue_free()
		mask = null
	dressing.breach()
	if hall_set != null:
		hall_set.breach(stage != &"t1")
	if arena != null:
		arena.set_stage(ArenaStack.LAST_STAGE, stage != &"t1")  # Run 16 C: the phase is won: the arena's last stage, with its transition when the wall bursts in play
		arena.cut_east(float(BreachView.min_x()))  # the Hall's plates end where the hole in the back wall begins: through it you see the outside
		if ArenaStack.art_on():
			arena.cut_rows(float(BreachView.TOP), BreachView.LEFT)  # Run 17 C: ... but only inside the hole's own ragged outline
	if breach_view == null:
		breach_view = BreachView.new()
		breach_view.name = "BreachView"
		add_child(breach_view)
		breach_view.setup(back_wall, hero, arena)
	if colour != null:
		colour.set_state(&"chamber", ArenaStack.LAST_STAGE, stage != &"t1")
		colour.set_state(&"ledge", 0, true)  # from here on the stage signals are the Cloister's


## A tiled stretch of the cliff's rock and foundations (assets/finale/ledge_rock.png), 1 image pixel = 1 game pixel.
func _rock(r: Rect2) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = FinaleBackdrop.load_png("ledge_rock")
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _build_ledge() -> void:
	# Run 16 C, session 2 (FINALE_WORLD.md 2.1): the spine: everything west of the Edge's root below the deck is cliff, down past the fall box's
	# bottom, so the pan over the Edge travels down real rock. Under the Edge tongue (x 2736..2944) there is nothing: the void.
	cliff_face = _rock(Rect2(float(LEDGE_X0), float(LEDGE_Y + DECK_H), float(EDGE_X0 - LEDGE_X0), FALL_BOX.end.y + 80.0 - float(LEDGE_Y + DECK_H)))
	cliff_face.name = "CliffFace"
	cliff_face.z_index = -7
	add_child(cliff_face)
	for i: int in SECTIONS:
		var s: LedgeSection = LedgeSection.new()
		s.name = "Section%d" % i
		s.size = Vector2i(EDGE_W if i == SECTIONS - 1 else SECTION_W, DECK_H)  # six sections of deck and the Edge, each a 32 px slab
		s.position = Vector2(float(LEDGE_X0 + i * SECTION_W), float(LEDGE_Y))
		s.broken_rail = i == 1 or i == 4
		s.rope = i == ROPE_SECTION  # Run 17 C (16, 04): the gap in the middle with its rope bridge
		s.lantern_x = LANTERN_X[i]
		add_child(s)
		move_child(s, hero.get_index())
		sections.append(s)
		s.fell.connect(_on_section_fell)
		if i in PLINTH_AT:
			_plinth(s, int(PLINTH_AT[i]))
	_buttress()
	back_gate = _gate(BREACH.position.x)  # Run 17 C (Step 0, GG's "weird wall that gets you stuck"): in the breach itself, not on rubble step B (x 1328), so the Lip and both steps are open ground and a retry on the Lip can always walk down to the deck
	cliff_gate = _gate(float(LEDGE_END))
	back_gate.process_mode = Node.PROCESS_MODE_DISABLED
	# Run 18 A (brief: "close the breach sill: once you're on the deck, it's out of reach"; Run 17's Cloister was too easy from the sill): a
	# wall at the foot of rubble step B, armed once he stands on the deck (a retry on the Lip reloads the room with it open)
	sill_gate = _gate(float(LEDGE_X0) - 16.0)
	sill_gate.name = "SillGate"
	sill_gate.process_mode = Node.PROCESS_MODE_DISABLED


## Run 17 C: the Cloister's play pieces (mock-ups 16, 04, 11). Each one is a way out of something, never a wall:
## the rope bridge (section 3) and the bridges a crumbled stretch leaves (one-way: walk over, Down drops through);
## the statues' plinths on sections 4 and 5 (one-way, 26 px: a step up over a low sweep); the broken flying buttress at the west end
## with its ring (grapple E and hang over the deck); the lanterns are dressing.
const ROPE_SECTION: int = 3
const LANTERN_X: Array[int] = [40, -1, 120, -1, 40, 200, 60]
const PLINTH_AT: Dictionary = {4: 110, 5: 116}
const PLINTH_H: float = 26.0
const BUTTRESS_AT: Vector2 = Vector2(1152.0, 120.0)  ## the buttress picture's top-left (420 x 170); its ring hangs at +(394, 158)
const BUTTRESS_RING: Vector2 = Vector2(394.0, 158.0)
var bridges: Array[LedgeSection.RopeBridge] = []
var buttress_hook: Node2D = null
var sill_gate: StaticBody2D = null  ## Run 18 A: shuts the breach sill off once he is on the deck


func _plinth(s: LedgeSection, at: int) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Plinth"
	body.collision_layer = Actor.L_ONEWAY
	body.collision_mask = 0
	body.add_to_group(&"oneway")
	body.position = Vector2(float(at) - 12.0, -PLINTH_H)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(24.0, 6.0)
	cs.shape = rs
	cs.position = Vector2(12.0, 3.0)
	cs.one_way_collision = true
	body.add_child(cs)
	var pic: Sprite2D = Sprite2D.new()
	pic.centered = false
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.texture = LedgeSection.piece("plinth")
	pic.position = Vector2(0.0, PLINTH_H - 82.0)
	pic.z_as_relative = false
	pic.z_index = -7  # behind the deck's front (-6): the statue stands on the walkway, behind the fighters
	body.add_child(pic)
	s.add_child(body)


func _buttress() -> void:
	var b: Sprite2D = Sprite2D.new()
	b.name = "Buttress"
	b.centered = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.texture = LedgeSection.piece("buttress")
	b.position = BUTTRESS_AT
	b.z_index = -8
	b.visible = false  # Run 19 C (the B1 critic: "a flat grey beam across the top"): gone
	add_child(b)
	# Run 18 A (GG: "no hooks anywhere" in phase 2): the buttress keeps its picture, never its ring


## A crumbled stretch (in the fight, not the Edge's break in C3) leaves its planks: a rope bridge where the slab was.
func _on_section_fell(s: LedgeSection) -> void:
	var i: int = sections.find(s)
	if i < 0 or i == SECTIONS - 1 or not (stage == &"ledge" or stage == &"offer"):
		return
	s.bridged = true
	var rb: LedgeSection.RopeBridge = LedgeSection.RopeBridge.new()
	rb.name = "RopeBridge%d" % i
	rb.w = s.size.x
	rb.position = Vector2(float(LEDGE_X0 + i * SECTION_W), float(LEDGE_Y))
	add_child(rb)
	move_child(rb, hero.get_index())
	bridges.append(rb)


func _gate(x: float) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(16.0, 900.0)
	cs.shape = rs
	cs.position = Vector2(x + 8.0, float(LEDGE_Y) - 450.0)  # from the deck up (the deck is at y 400 now)
	body.add_child(cs)
	add_child(body)
	return body


func _build_sky_and_debris() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "SkyLayer"
	l.layer = -90
	add_child(l)
	sky.name = "Sky"
	sky.box = Rect2(0.0, 0.0, 640.0, 360.0)
	sky.visible = false
	sky.paused = true
	l.add_child(sky)
	backdrop.name = "Backdrop"
	l.add_child(backdrop)
	rain_host = sky.lift_weather(self, cam, RAIN_Z)  # Run 17 C (Step 0): the rain in the world canvas, in front of every background plate and layer
	var top_layer: CanvasLayer = CanvasLayer.new()
	top_layer.name = "CoverLayer"
	top_layer.layer = 40  # over the world, under the HUD
	add_child(top_layer)
	cover.name = "CloudCover"
	top_layer.add_child(cover)
	field.name = "Debris"
	field.box = FALL_BOX
	field.hero = hero
	field.paused = true
	field.load_file("res://data/fall/finale.json", 31)
	field.z_index = DEBRIS_Z
	add_child(field)
	move_child(field, hero.get_index())
	frame.name = "FallFrame"
	add_child(frame)


func _build_desire() -> void:
	desire = DesireFinale.new()
	desire.name = "Desire"
	desire.position = Vector2(HER_START_X, FLOOR_Y)
	desire.bounds = Vector2(float(CH_X0 * TILE) + 40.0, float((CH_X1 + 1) * TILE) - 40.0)
	desire.intro_f = 0
	add_child(desire)
	desire.z_index = -1  # he is always drawn in front of her
	desire.ledge_floor_x = nearest_floor_x
	if hall_set != null:
		hall_set.desire = desire
	desire.last_gift_parried.connect(_on_last_gift_parried)
	desire.last_gift_tell.connect(func(on: bool) -> void: dim.color = Color(0.55, 0.55, 0.68) if on else Color.WHITE)
	desire.ledge_ended.connect(_on_ledge_ended)
	desire.crumble.connect(_on_crumble)
	desire.half_way.connect(func() -> void: Beats.play(&"finale_lightning", {"boss": desire}))
	desire.half_way.connect(_on_half_way)
	desire.gale.connect(_on_gale)
	desire.spent.connect(_on_spent)
	desire.phase_over.connect(_on_phase_over)  # Run 19 A: 0 health in any phase -> the next cutscene within 0.6 s


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	bar = BossBar.new()
	bar.boss = desire
	bar.title = "DESIRE"
	bar.notch = 0.0
	ui.add_child(bar)
	bar.card_f = 1 << 20  # the bar's mid-screen name card stays off here: the beats' card sits lower right and never covers the action
	hud.name = "FinaleHud"
	ui.add_child(hud)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)


## Run 16 C: the camera limits move toward `_view_to` by VIEW_EASE_PX a tick per edge (one stitched world: a change of space never jumps the view).
const VIEW_EASE_PX: float = 4.0
var _view_to: Rect2 = Rect2()


func _view_ease_tick() -> void:
	if not _view_to.has_area():
		return
	var r: Rect2 = cam.room_rect
	var a: Vector2 = Vector2(move_toward(r.position.x, _view_to.position.x, VIEW_EASE_PX), move_toward(r.position.y, _view_to.position.y, VIEW_EASE_PX))
	var b: Vector2 = Vector2(move_toward(r.end.x, _view_to.end.x, VIEW_EASE_PX), move_toward(r.end.y, _view_to.end.y, VIEW_EASE_PX))
	_set_limits(Rect2(a, b - a))
	if cam.room_rect.is_equal_approx(_view_to):
		_view_to = Rect2()


func _view(r: Rect2) -> void:
	_view_to = Rect2()
	_set_limits(r)


func _set_limits(r: Rect2) -> void:
	cam.room_rect = r
	cam.limit_left = int(r.position.x)
	cam.limit_top = int(r.position.y)
	cam.limit_right = int(r.end.x)
	cam.limit_bottom = int(r.end.y)


# ------------------------------------------------------------------ beats
## Plays beat `id`; each [name, callable] in `marks` runs at that mark of the beat, `done` at its end. A refused beat runs them all at once, so nothing depends on it.
func _beat(id: StringName, marks: Array, done: Callable) -> void:
	_beat_id = id
	_beat_marks = marks.duplicate()
	_beat_done = done
	_beat_ctx = {"boss": desire, "hero": hero}
	if not Beats.play(id, _beat_ctx):
		_beat_retry()


func _flush_beat() -> void:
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
	# --- lane B (Run 14) ---
	FinaleMarks.on_mark(self, id, mark_name)  # the world's part in the transition beats (game/beats/finale_marks.gd)
	# --- end lane B ---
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
		_flush_beat()


# ------------------------------------------------------------------ Phase 1: the Chamber
func _begin_chamber(skip: bool) -> void:
	_set_stage(&"chamber")
	checkpoint = 1
	_view(CHAMBER_VIEW)
	hero.position = Vector2(HERO_START_X, FLOOR_Y)
	hero.facing = 1
	cam.reset()
	cam.set_boss_focus(desire, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # Run 16 C: the hall is wider and taller than the screen: the view leans to Desire and holds both (its own saved row: an old saved BOSS FRAMING cannot hide it)
	cam.frame_boss_y = true
	cloister_frame(false)
	if not skip:
		if Beats.play(&"finale_intro", {"boss": desire}):
			FinaleScenes.of(self).c1_place()  # Run 16 E (C1): it waits at the far end of the nave, its back to him, from the first frame


func _on_last_gift_parried() -> void:
	if stage != &"chamber":
		return
	_set_stage(&"t1")
	hero.input.set_lock(INPUT_LOCK, true)
	hero.extra_iframes = true
	_beat(&"finale_t1", [[&"thrown", _throw_her_out]], _end_t1)


func _throw_her_out() -> void:
	FinaleMarks.throw_her(self)  # lane B (Run 15, T2): she tumbles at the wall and the wall breaks when she hits it (a skipped beat: both at once)
	dim.color = Color.WHITE
	if breached:
		_view(OUTSIDE_VIEW)  # Run 16 E: while the wall is whole the view stays in the Hall (FinaleMarks opens it on the tick the wall breaks)
	cam.set_boss_focus(null)
	cam.frame_boss_y = false
	sky.visible = true
	sky.paused = false
	sky.wind = 0.3
	sky.rain = 0.2
	field.paused = true


func _end_t1() -> void:
	hero.input.set_lock(INPUT_LOCK, false)
	hero.extra_iframes = false
	# R63Z begin
	if R63ZLast.heals_between():  # Z1 (row ON, the last fight): no heal between the phases
		hero.hp = hero.max_hp  # each phase starts whole: a checkpoint is a fresh start, in play as after a death
	# R63Z end
	Music.cue(&"swell_1")
	_set_stage(&"walk")


# ------------------------------------------------------------------ Phase 2: the Ledge
func _begin_ledge(from_checkpoint: bool) -> void:
	_set_stage(&"ledge")
	checkpoint = 2
	# R63Z begin
	if not from_checkpoint:
		var r63z_hp: int = R63ZLast.enter_phase(2, hero.hp, hero.max_hp)  # Z1: the Cloister's entry HP (floored), saved: a retry and CONTINUE start here
		if r63z_hp > 0:
			hero.hp = r63z_hp
	# R63Z end
	if from_checkpoint:
		_break_wall()
		_view(OUTSIDE_VIEW)
		hero.position = Vector2(FinaleScenes.C2_HERO_X, FLOOR_Y)  # Run 16 E: checkpoint 2 is the Lip, where C2 leaves him (FINALE_WORLD.md)
		hero.facing = 1
		cam.reset()
		sky.visible = true
		sky.paused = false
	sky.wind = 0.6
	sky.rain = 1.0
	if from_checkpoint:
		_view(CLOISTER_VIEW)
		cam.reset()
	else:
		_view_to = CLOISTER_VIEW  # the limits close in on the Cloister's a few px a tick: no jump as he steps onto the deck
	_arm_back_gate()
	hero.kill_y = float(LEDGE_Y) + 212.0
	var her_x: float = clampf(hero.global_position.x + 220.0, float(LEDGE_X0 + 200), float(LEDGE_END - 80))
	if not from_checkpoint and FinaleScenes.of(self).c2_done and desire.visible:
		her_x = desire.global_position.x  # Run 16 E: C2 left it over the deck: the fight finds it there, no jump
	elif from_checkpoint:
		her_x = FinaleScenes.C2_HERO_X + 240.0  # ... and a retry starts with it over the near end of the deck, in his frame
	desire.enter_ledge(float(LEDGE_Y), Vector2(float(LEDGE_X0 + 40), float(LEDGE_END - 40)), her_x)
	cam.set_boss_focus(desire, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # Run 16 C: the Cloister is 1600 x 480: the same two-fighter frame as the Hall, across and up
	cam.frame_boss_y = true
	cloister_frame(true)
	Music.cue(&"swell_1")
	if backdrop.break_stage < 0:
		open_cloud_break(0)  # the swell's partner: the clouds part behind the tallest spire (lane B's reveal may open it earlier)


## Run 17 C (Step 0): the gate in the breach only closes once he is outside it (east of the hole), so it can never shut him in the Hall,
## and it never stands between him and the deck.
func _arm_back_gate() -> void:
	if back_gate.process_mode == Node.PROCESS_MODE_DISABLED and hero.global_position.x >= BREACH.end.x + 8.0:
		back_gate.process_mode = Node.PROCESS_MODE_INHERIT
	if sill_gate != null and sill_gate.process_mode == Node.PROCESS_MODE_DISABLED and hero.global_position.x >= float(LEDGE_X0) + 12.0 			and hero.global_position.y >= float(LEDGE_Y) - 2.0 and hero.is_on_floor():
		sill_gate.process_mode = Node.PROCESS_MODE_INHERIT


## Run 15 A, for lane B's camera: the world rect that holds him and her whole body, plus `pad` px on every side (the Ledge's two-target frame).
func ledge_frame(pad: float = 48.0) -> Rect2:
	var r: Rect2 = Rect2(hero.global_position + Vector2(-8.0, -48.0), Vector2(16.0, 48.0))
	if is_instance_valid(desire) and desire.visible:
		r = r.merge(desire.body_rect())
	return r.grow(pad)


func nearest_floor_x(x: float) -> float:
	var best: float = x
	var best_d: float = INF
	for i: int in sections.size():
		var s: LedgeSection = sections[i]
		if not walkable(i):
			continue  # a cracking section is not floor any more: nothing aims at it, nothing respawns on it
		var sx: float = float(LEDGE_X0 + i * SECTION_W)  # where the stretch stands (a crumbled one's slab has fallen, its bridge hangs here)
		var lo: float = sx + 24.0
		var hi: float = sx + float(s.size.x) - 24.0
		var near: float = clampf(x, lo, hi)
		var d: float = absf(near - x)
		if d < best_d:
			best_d = d
			best = near
	return best


## Run 17 C (the lead: the bots stood still for 200 s by the rope bridges): a stretch is floor if its slab stands (not cracking), or it is
## the rope bridge, or a crumbled stretch whose rope bridge hangs there. The bots and Desire's aim read floor through nearest_floor_x.
func walkable(i: int) -> bool:
	var s: LedgeSection = sections[i]
	return s.bridged or (s.solid() and s.tell_left == 0)


## A section cracks in a fixed order (data), one gap first, then back toward the cliff: the floor drives the fight to the edge, and the two sections at the cliff stay,
## so he can always reach her at the end (anchors fade then).
const MAX_CRUMBLED: int = 2  ## Run 17 C (the lead): most of the walkway stays stone (16's arcade); at most two stretches crumble and are bridged


func _on_crumble(_share: float) -> void:
	var gone: int = 0
	for s: LedgeSection in sections:
		if s.falling or s.gone or s.tell_left > 0:
			gone += 1
	if gone >= MAX_CRUMBLED:
		return
	var order: Array = (DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("crumble_order", [1, 0, 2]) as Array
	var tell: int = int((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("crack_tell_f", 60))
	for v: Variant in order:
		var s: LedgeSection = sections[int(v)]
		if s.solid() and s.tell_left == 0:
			s.crack(tell)
			return


func _on_gale(dir: int, frames: int) -> void:
	sky.tilt = dir * 4
	_gale_f = frames


func _on_half_way() -> void:
	if stage == &"ledge":
		backdrop.lightning()
		open_cloud_break(1)


func _on_ledge_ended() -> void:
	if stage == &"ledge":
		_set_stage(&"offer")
		open_cloud_break(2)
		desire.chest_ring.visible = false
		# Run 18 A (no hooks in phase 2): the phase ends on a blow that lands on it at the edge, not on a grapple to its chest ring
		if not desire.edge_struck.is_connected(_on_edge_blow):
			desire.edge_struck.connect(_on_edge_blow)


func _on_edge_blow() -> void:
	if stage != &"offer":
		return
	_start_t2()


func _on_hook_latched(_at: Vector2, kind: StringName) -> void:
	if stage != &"offer" or kind != &"ring" or hero.grapple.anchor_node != desire.chest_ring:
		return
	_start_t2()


func _start_t2() -> void:
	if hero.grapple.latched.is_connected(_on_hook_latched):
		hero.grapple.latched.disconnect(_on_hook_latched)
	if desire.edge_struck.is_connected(_on_edge_blow):
		desire.edge_struck.disconnect(_on_edge_blow)
	_set_stage(&"t2")
	arena_ledge.set_stage(ArenaStack.LAST_STAGE)  # Run 16 C: the Cloister is won
	colour.set_state(&"ledge", ArenaStack.LAST_STAGE)
	hero.input.set_lock(INPUT_LOCK, true)
	hero.extra_iframes = true
	desire.hold()
	_beat(&"finale_t2", [[&"break", desire.break_apart], [&"drop", _ledge_goes], [&"black", _to_the_sky]], _end_t2)


func _ledge_goes() -> void:
	hero.kill_y = INF  # he goes over with her: no pit, no respawn in the middle of the beat
	var only_edge: bool = FinaleScenes.of(self).c3_live  # Run 16 E (C3): as a scene only the Edge tongue shears, at its root; the Cloister stays above them
	for i: int in sections.size():
		var s: LedgeSection = sections[i]
		if s.solid() and (not only_edge or i == sections.size() - 1):
			s.crack(1)
	hero.grapple.cancel(&"finale")
	if hero.state == &"grapple":
		hero.leave_grapple()


func _to_the_sky() -> void:
	hero.grapple.cancel(&"finale")
	if hero.state == &"grapple":
		hero.leave_grapple()
	_enter_box()


func _end_t2() -> void:
	hero.input.set_lock(INPUT_LOCK, false)
	hero.extra_iframes = false
	# R63Z begin
	if R63ZLast.heals_between():  # Z1 (row ON, the last fight): no heal between the phases
		hero.hp = hero.max_hp
	else:
		var r63z_hp: int = R63ZLast.enter_phase(3, hero.hp, hero.max_hp)  # Z1: the Fall's entry HP (floored), saved: a retry and CONTINUE start here
		if r63z_hp > 0:
			hero.hp = r63z_hp
	# R63Z end
	checkpoint = 3
	_start_fall_fight()


# ------------------------------------------------------------------ Phase 3: the Fall
func _begin_fall() -> void:
	_break_wall()
	_enter_box()
	checkpoint = 3
	_start_fall_fight()


## Run 18 C (the lead): in the Cloister the fight camera keeps both on screen: with Desire on the tower face (the Hall's outer east wall, at or
## west of the Lip's end) or far along the deck it aims at their midpoint (PixelCamera.mid_bias_*), its body clear of the HUD.
const CLOISTER_MID_DX: float = 280.0


func cloister_frame(on: bool) -> void:
	cam.mid_bias_x_max = float(LIP_END) if on else -INF
	cam.mid_bias_dx = CLOISTER_MID_DX if on else INF


## Hero and frame into the sky box. The fight itself starts at the end of the beat.
func _enter_box() -> void:
	# Run 18 C (the lead, walk m8: "the cliff column at the left edge during the fight"): the fight's view starts at the cliff's plane (the
	# box's left edge), so no frame of the fight shows the cliff; FALL_VIEW (96 px of cliff) stays the stack's size and the C3 tilt's frame
	_view(FALL_VIEW_TURNED)
	cloister_frame(false)
	if cliff_face != null:
		cliff_face.visible = false  # in the fall the cliff streams (the timeline's strip); the still rock would stand against the scroll
	colour.set_state(&"fall", 0, true)
	cam.set_boss_focus(desire, PixelCamera.HALL_WEIGHT, PixelCamera.HALL_ROW)  # Run 16 C: the box is bigger than the screen: the view holds both of them while they fit (it was null: the screen-sized box showed all of it)
	hero.global_position = FALL_BOX.position + Vector2(240.0, 110.0)
	hero.velocity = Vector2.ZERO
	hero.set_state(&"air")
	hero.kill_y = INF
	frame.attach(hero, FALL_BOX)
	field.paused = false
	sky.visible = true
	sky.paused = false
	sky.wind = 1.0
	sky.rain = 1.0
	sky.tilt = 0
	sky.follow_fall = true  # Run 16 C: the wind lines follow his real fall speed from here on
	cover.k = 0.0
	cam.reset()
	desire.hold()
	desire.visible = true
	desire.global_position = FALL_BOX.get_center() + Vector2(120.0, 40.0)
	desire._fx = desire.global_position.x
	desire._fy = desire.global_position.y


func _start_fall_fight() -> void:
	_set_stage(&"fall")
	desire.enter_fall(FALL_BOX, field)
	Music.cue(&"fall_theme")
	hud.show_depth(true)


func _on_spent() -> void:
	Music.cue(&"cut")
	spent_f = 0  # Run 16 E (C4): the DIVE prompt comes once its change into the true form has been seen (_tick_fall), not over the change


## Run 16 C: how fast he is really falling, px a tick: the world's scroll past the frame plus his own dive (or minus his climb) inside it. The wind
## lines' number and length follow this (FallSky.follow_fall).
func fall_speed_px_f() -> float:
	return maxf(float(field.rate_x60()) / 60.0 + hero.velocity.y / 60.0, 0.0)


func _tick_fall() -> void:
	var share: float = desire.hp_ratio()
	# Run 16 C: the depth timeline goes by progress (1 at the ground), the turn at half way. Lane E calls timeline.turn(90) at p 0.50 between
	# two of Desire's moves; if nobody has by p 0.55 it turns by itself, so the fall never ends on the cliff
	timeline.p = 1.0 if desire.state == &"spent" else clampf(1.0 - share, 0.0, 1.0)
	# Run 16 E (FINALE_WORLD.md 6.2): the turn comes at p 0.50 in a breath: on the first tick with none of Desire's blows or hazards live (the
	# Clash at 50% resolves into its own 60-tick breath, which is that tick); never while it is spent
	if not timeline.turned and timeline.p >= FallTimeline.TURN_P and desire.state != &"spent" and not desire.hitbox.active and get_tree().get_nodes_in_group(DesireHazards.GROUP).is_empty():
		timeline.turn(90)
	if not timeline.turned and timeline.p >= FallTimeline.TURN_P + 0.05:
		timeline.turn(90)
	if timeline.turned and cam.room_rect.position.x < FALL_VIEW_TURNED.position.x:
		var left: float = timeline.left_limit()  # the camera's left limit goes from the cliff's margin to the box's edge with the strip
		_set_limits(Rect2(left, FALL_VIEW.position.y, FALL_VIEW.end.x - left, FALL_VIEW.size.y))
	var full: float = float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("depth_m", 3000))
	if desire.state == &"spent":
		spent_f += 1
		# Run 17 A (GG): no "DIVE" word printed over its body at the end of the Fall: the dive is read from the scene, not a caption
		backdrop.ground_k = 1.0
		hud.show_depth(false)  # Run 18 C (lane B: "a 0 M label just before the freeze"): the fight is over, the depth counter goes
		var gap: float = maxf(desire.global_position.y - hero.global_position.y, 0.0)
		depth_m = roundi(full * 0.1 * clampf(gap / 200.0, 0.0, 1.0))
		sky.wind = 0.0
		sky.rain = 0.25
		field.ratio = 0.05
		var body: Rect2 = desire.body_rect().grow(18.0)  # her loose pieces count: a dive that touches any of her reaches her
		var hr: Rect2 = Rect2(hero.global_position.x - Hero.HALF_W, hero.global_position.y - Hero.BODY_H, Hero.HALF_W * 2.0, Hero.BODY_H)
		# Run 16 E (C4; lane B: "the hover is on screen under a second before the choice freezes it"): the change into the true form is SEEN:
		# its 48-tick shift and the first beats of its hover play out before a dive can end the fall
		if body.intersects(hr) and spent_f >= TRUE_FORM_SEEN_F:
			_begin_freeze()
		return
	var target: int = roundi(full * share)
	depth_m = maxi(target, depth_m - 6) if depth_m > target else target  # the counter runs down to what her health allows, never jumps
	field.ratio = share
	backdrop.ground_k = clampf((0.12 - share) / 0.06, 0.0, 0.6)  # below 10% the ground rises into the far layer (T5 panel 1)
	sky.wind = 1.0 if share > 0.25 else 0.4
	sky.speed = clampf(0.51 + (1.0 - share) * 0.51, 0.0, 0.85)  # the speed builds as you go down; below 25% the wind itself drops. Run 16 C (GG: "still a little too fast"): 15% off the streaks' rush, with the scroll
	sky.fall_px_f = fall_speed_px_f()
	hud.set_depth(depth_m)


# ------------------------------------------------------------------ the ending
func _begin_freeze() -> void:
	_set_stage(&"freeze")
	depth_m = 0
	hud.set_depth(0)
	hud.show_depth(false)
	hud.prompt("")
	field.paused = true
	for fp: FallDebris in field.pieces:  # Run 18 C (lane B: "thin dark bars in the storm sky" at the freeze): the fight is over, the footholds go
		if is_instance_valid(fp):
			fp.visible = false
	sky.paused = true
	# the frame of the choice: he is above her, clear of her (her loose halo is gone), the way the panels show it
	desire.pieces.visible = false
	desire._fy = FALL_BOX.get_center().y + 70.0
	desire._snap()
	hero.global_position = (desire.global_position + Vector2(-float(desire.facing) * 14.0, -82.0)).round()  # just above her: both fit the 2x frame inside the letterbox
	hero.facing = 1 if desire.global_position.x >= hero.global_position.x else -1
	for p: FallDebris in field.pieces:  # a clean frame: no stone across the two of them
		if is_instance_valid(p) and Rect2(p.global_position, Vector2(p.size)).grow(24.0).intersects(Rect2(hero.global_position.x - 40.0, hero.global_position.y - 60.0, 120.0, 200.0)):
			p.visible = false
	hero.set_physics_process(false)
	desire.set_physics_process(false)
	frame.set_physics_process(false)
	hero.velocity = Vector2.ZERO
	hero.input.set_lock(INPUT_LOCK, true)
	# Run 17 C (C4, lane B's true-form frames): his dive connects: it takes the blow (true_impact, 30 ticks), then hangs crumpled
	# (true_downed) through the choice. Without those clips: its final pose, as before.
	if desire.visual.form == &"true" and desire.visual.has_anim(&"true_impact"):
		desire.visual.play(&"true_impact")
	else:
		desire.visual.play(&"final_pose")
	if not RideShot.on() or Bridge.playing:
		_ride_place()  # Run 19 B: the drawn ride hides the world: Run 18's placement (44 ms, the lead's hitch trace) only without it
	else:
		bar.visible = false  # the HUD and the boss bar stay off for the drawn ride, the choice and the ending
		bar.scene_hidden = true
		desire.visible = false  # Run 19 B: the world's Desire is under the drawn shots (the walk's hold log counted its frozen drawing)
		var hh0: CanvasLayer = hero.get_node_or_null(^"HeroHud") as CanvasLayer
		if hh0 != null:
			hh0.visible = false
	_beat(&"finale_freeze", [], _freeze_beat_over)
	# Run 19 lane B: the drawn ride down plays over the freeze (it starts at once); the choice waits for it
	_cinema_ending = EndingShot.on() and not Bridge.playing
	if RideShot.on() and not Bridge.playing:
		ride_shot = RideShot.play(get_tree())
		if _cinema_ending:
			ride_shot.finished.connect(_start_cinema_ending)  # the drawn Bottom, the choice and the ending follow the ride
	elif _cinema_ending:
		_start_cinema_ending()


## Run 18 B (GG's 11_cutscene_ride.png: "the hero looks pasted on top of Desire's wings"; the 2x showed a blocky background): at 1x now (the
## beat's smash is gone) and he stands ON it: his boots on the highest drawn pixel of its body in his column, in the landing crouch, facing
## its head. F2 FINALE > RIDE SHOT ON IT (ON).
func _ride_place() -> void:
	if not F2Tunables.get_b(&"r18b_ride", true):
		return
	# the walkthrough m8: a dive that connects near the Fall's side wall left the pair at the screen's edge (the camera stops at its
	# limits, so frame2 cannot centre them). Like its y above, its x snaps into the band the camera can centre (the freeze is a cut).
	var r: Rect2 = cam.room_rect
	if r.size.x >= 640.0:
		desire._fx = clampf(desire._fx, r.position.x + 320.0, r.end.x - 320.0)
		desire._snap()
	var v: DesireVisual = desire.visual
	var playing: StringName = v.anim
	if v.form == &"true" and v.has_anim(&"true_downed"):
		v.play(&"true_downed")  # measure on the pose it will hold (limp, face down), then play the impact again
	var x: float = desire.global_position.x + float(desire.facing) * 6.0  # over the middle of its back
	var top: float = v.top_at(x)
	var tries: int = 0
	while top == INF and tries < 12:  # his column misses it (a gap between wing and back): step toward its middle
		x = move_toward(x, desire.global_position.x, 4.0)
		top = desire.visual.top_at(x)
		tries += 1
	if playing != v.anim:
		v.play(playing)
	if top == INF:
		return
	hero.global_position = Vector2(roundf(x), top + 2.0)  # his boots sink 2 px into its back: standing on it, not over it
	hero._set_move_state(&"hard_land")
	# the Build 1 critic: the HUD and the boss bar stay off for the ride shot and the choice (the room's own prompt stays); back on landing
	bar.visible = false
	bar.scene_hidden = true  # its own rule would show it again next tick
	var hh: CanvasLayer = hero.get_node_or_null(^"HeroHud") as CanvasLayer
	if hh != null:
		hh.visible = false


var _freeze_beat_done: bool = false
var ride_shot: RideShot = null  ## Run 19 lane B: the drawn ride down, while it plays
var ending_shot: EndingShot = null  ## Run 19 lane B: the drawn Bottom, choice and ending
var _cinema_ending: bool = false


func _start_cinema_ending() -> void:
	ending_shot = EndingShot.play(get_tree(), self)


## Run 19 lane B: the drawn ending moves the room's stage with it (lane C's BeginRun drives the music from the stage: choose = near-silence,
## ending + killed = the theme's impact, ending + spared = the motif resolves).
func cinema_stage(st: StringName, r: StringName = &"") -> void:
	if r != &"":
		result = r
	if stage != st:
		_set_stage(st)


## Run 19 lane B: the drawn ending is over (EndingShot calls this, then Showcase.ending_done): the fight's bookkeeping.
func cinema_ending_done(r: StringName) -> void:
	result = r
	GameState.record_desire(r)
	Events.boss_defeated.emit(desire, r)
	desire.set_state(&"done")
	_set_stage(&"over")
	if not Showcase.begin_run:
		Showcase.title(get_tree())  # Run 34 lead (DESIRE_BUGS bug 1): the cheat route never stays frozen on the Fall: back to the title
const TRUE_FORM_SEEN_F: int = 90  ## ticks the spent Desire is on screen (the shift into its true form, then its hover) before the dive can connect
var spent_f: int = 0


func _freeze_beat_over() -> void:
	_freeze_beat_done = true


func _tick_freeze() -> void:
	hero._update_anim()
	_true_downed_tick()
	if is_instance_valid(ride_shot) and not ride_shot.done:
		return  # Run 19 lane B: the ride down is on screen
	if _cinema_ending:
		return  # Run 19 lane B: the drawn Bottom holds the choice and the ending
	if stage_f >= CHOICE_LOCK_F and _freeze_beat_done:
		hero.input.set_lock(INPUT_LOCK, false)
		_set_stage(&"choose")
		hud.choice(true, 0.0, 0.0)


var _spare_reach: bool = false


## Run 17 C (C4): after the impact it hangs crumpled (true_downed, a slow 3-drawing breath) until the choice is made.
func _true_downed_tick() -> void:
	var v: DesireVisual = desire.visual
	if _spare_reach and v.anim == &"true_spare_reach" and v.finished and v.has_anim(&"true_reach_hold"):
		v.play(&"true_reach_hold")
	if v.form == &"true" and v.anim == &"true_impact" and v.finished and v.has_anim(&"true_downed"):
		v.play(&"true_downed")


func _tick_choose() -> void:
	if _cinema_ending:
		return  # Run 19 lane B: the drawn Bottom reads the holds itself
	_true_downed_tick()
	hero.input.sample()
	hero._update_anim()
	# R63Z begin
	if R63ZLast.auto_choice() != &"":  # Run 63 Z (Z1): no KILL / SPARE on the route (R61 NO CHOICE's rule): straight to its own ending
		R63ZLast.note("auto_kill")
		_choose(R63ZLast.auto_choice())
		return
	# R63Z end
	hold_attack_f = hold_attack_f + 1 if hero.input.held(&"attack_a") else 0
	hold_grapple_f = hold_grapple_f + 1 if hero.input.held(&"grapple") else 0
	hud.choice(true, float(hold_attack_f) / float(CHOICE_HOLD_F), float(hold_grapple_f) / float(CHOICE_HOLD_F))
	if hold_attack_f >= CHOICE_HOLD_F:
		_choose(&"killed")
	elif hold_grapple_f >= CHOICE_HOLD_F:
		_choose(&"spared")


func _choose(r: StringName) -> void:
	result = r
	_set_stage(&"ending")
	hud.choice(false, 0.0, 0.0)
	hud.show_depth(false)
	hero.input.set_lock(INPUT_LOCK, true)
	if r == &"killed":
		_beat(&"finale_kill", [[&"blow", _final_blow]], _land)
	else:
		_beat(&"finale_spare", [[&"reach", func() -> void: hero._set_move_state(&"reach_out")], [&"catch", _caught]], _land)


func _final_blow() -> void:
	hero._set_move_state(&"final_blow")
	if desire.visual.form == &"true" and desire.visual.has_anim(&"shatter"):
		desire.visual.play(&"shatter")  # Run 16 E (C4): on a kill the true form breaks apart as it falls away
	# lane B (Run 15, critic B1 "1 px white circles in T5"): the finale_final_blow sheet (a thin white ring with a crosshair) is no longer spawned; the
	# impact, the trauma, the shockwave and her fall away carry the blow
	# --- lane B (Run 14) ---
	FinaleMarks.of(self).fall_away()  # she falls away over about 20 ticks (critic: she vanished in one frame), then is hidden
	# --- end lane B ---
	# R63Z begin
	if not R63ZLast.no_white_hair():  # Z1 (GG 1 Dec: "no white hair mode")
		GameState.awaken(GameState.AWAKEN_MAX_VISIBLE)
		hero.awakened = true
	# R63Z end


func _caught() -> void:
	desire.global_position = hero.global_position + Vector2(float(hero.facing) * 34.0, 40.0)
	desire._fx = desire.global_position.x
	desire._fy = desire.global_position.y
	# Run 17 C (lane B via the lead): the spare: its hand reaches for his (true_spare_reach), then holds (true_reach_hold, a loop)
	if desire.visual.form == &"true" and desire.visual.has_anim(&"true_spare_reach"):
		desire.visual.play(&"true_spare_reach")
		_spare_reach = true


func _land() -> void:
	var hh: CanvasLayer = hero.get_node_or_null(^"HeroHud") as CanvasLayer
	if hh != null and F2Tunables.get_b(&"r18b_ride", true):
		hh.visible = true  # Run 18 B: off since the ride shot (FinaleMarks.ending_shot may hide it again for the ending's held frame)
	# Run 16 C (FINALE_WORLD.md 2.1, the Bottom): the ground line is y 1376, 64 px over the box's bottom; the ground runs 112 px past each side
	# of the box (x 2624..3808: past the camera's limits both ways); the landing slab is at the box's middle (x 3184..3248)
	hud.show_depth(false)  # Run 18 C: the fall is over (a skipped beat lands here straight)
	var y: float = GROUND_Y
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Ground"
	body.collision_layer = Actor.L_WORLD
	var w: float = FALL_BOX.size.x + 224.0
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(w, 96.0)
	cs.shape = rs
	cs.position = Vector2(w * 0.5, 48.0)
	body.add_child(cs)
	var bottom_art: Texture2D = null
	if ArenaStack.art_on() and ResourceLoader.exists(BOTTOM_PNG):
		bottom_art = load(BOTTOM_PNG) as Texture2D
	if bottom_art != null:
		# Run 17 C (C4, mock-up 06): the Bottom as GG drew it: the ribcage arches, the amber lake, the low sun, the broken statue head, the
		# shore he lands on (its shore line is the ground line). Behind the ground, over the far sky.
		var pic: Sprite2D = Sprite2D.new()
		pic.name = "Bottom"
		pic.centered = false
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.texture = bottom_art
		var land_at: float = clampf(hero.global_position.x, FALL_BOX.position.x + 240.0, FALL_BOX.get_center().x)
		pic.position = Vector2(roundf(land_at) - BOTTOM_HERO_DX, BOTTOM_AT.y)  # 06's frame round where he lands: the ribs behind him, the sun and the head to his right
		pic.z_index = -12
		add_child(pic)
		bottom_pic = pic
	if timeline != null:
		timeline.clouds_on = false  # the ground is still air: the streaming clouds stop
	for row: Array in ([] if bottom_art != null else [[0.0, 96.0, Color("0b0912")], [0.0, 1.0, Color("2e2742")]]):  # plain dark ground with one dim edge (the 640 px picture no longer spans the box)
		var g: ColorRect = ColorRect.new()
		g.color = row[2] as Color
		g.position = Vector2(0.0, float(row[0]))
		g.size = Vector2(w, float(row[1]))
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(g)
	var slab: ColorRect = ColorRect.new()  # the slab he lands on (the opening's landing slab)
	slab.name = "Slab"
	slab.color = Color("1a1526")
	var land_x: float = clampf(hero.global_position.x, FALL_BOX.position.x + 240.0, FALL_BOX.get_center().x)  # Run 16 E (C4): he lands under where the choice left him (it was a jump to the box's middle), west of the shore
	slab.position = Vector2(112.0 + (land_x - FALL_BOX.position.x) - 32.0, -3.0)
	slab.size = Vector2(64.0, 3.0)
	slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slab.visible = bottom_art == null  # Run 17 C (the lead: "a solid black slab under his feet"): with 06's picture its shore is the ground
	body.add_child(slab)
	backdrop.ending = true
	backdrop.ground_k = 1.0
	arena_fall.set_stage(ArenaStack.LAST_STAGE)  # Run 16 C: the ground: the Fall's last stage (full dawn)
	colour.set_state(&"fall", ArenaStack.LAST_STAGE)
	body.position = Vector2(FALL_BOX.position.x - 112.0, y)
	add_child(body)
	field.paused = true
	for p: FallDebris in field.pieces:
		if is_instance_valid(p):
			p.queue_free()
	field.pieces.clear()
	frame.set_physics_process(true)
	frame.detach()
	hero.set_physics_process(true)
	hero.input.set_lock(INPUT_LOCK, false)
	hero.velocity = Vector2(0.0, 300.0)
	hero.global_position.x = land_x - (20.0 if result == &"spared" else 0.0)
	hero.set_state(&"air")
	hero._set_move_state(&"")
	Events.hero_landed.connect(_on_final_landing, CONNECT_ONE_SHOT)
	if result == &"spared":
		desire.set_physics_process(false)
		desire.global_position = Vector2(hero.global_position.x + 34.0, y)
		if desire.visual.form == &"true" and desire.visual.has_anim(&"set_amber"):
			desire.visual.play(&"set_amber")  # Run 16 E (C4): on a spare it comes to rest beside him and sets to amber
	sky.paused = false
	sky.wind = 0.0
	sky.rain = 1.0
	bar.visible = false
	GameState.record_desire(result)
	Events.boss_defeated.emit(desire, result)
	desire.set_state(&"done")
	_set_stage(&"over")
	hud.end_card("It is gone." if result == &"killed" else "You caught it.")  # Desire is "it"
	var door: RoomDoor = RoomDoor.new()
	door.name = "Door_end"
	door.door_id = &"end"
	door.target_scene = LAB_SCENE
	door.target_door = &"finale"
	door.mood = Color("766c98")
	door.title = "lab"
	door.position = Vector2(FALL_BOX.get_center().x - 160.0, y)  # west of the slab: the lake's shore is to the east (x 3264)
	add_child(door)
	# --- lane B (Run 14) ---
	FinaleMarks.of(self).ending_shot(door)  # the ending shot is clean: the text clear of him, the way out and every HUD element appear later
	# --- end lane B ---


# ------------------------------------------------------------------ the tick
## Tapes ("finale_force": [[tick, what], ...]) jump the story for stills of every transition: t1, offer, t2, spent.
func _force_tick() -> void:
	if not Bridge.playing:
		return
	for row: Variant in (Bridge.tape.get("finale_force", []) as Array):
		var r: Array = row as Array
		if int(r[0]) != ticks:
			continue
		if String(r[1]).begins_with("hp"):  # Run 14 captures: her health to this many percent
			desire.health.hp = maxi(1, int(float(desire.health.max_hp) * float(String(r[1]).substr(2)) / 100.0))
			continue
		match String(r[1]):
			"t1":
				if stage == &"chamber":
					_on_last_gift_parried()
			"offer":
				if stage == &"ledge":
					desire.health.hp = 0
					desire._check_end()
			"t2":
				if stage == &"offer":
					_start_t2()
			"spent":
				if stage == &"fall":
					desire.health.hp = 1
					desire.begin_spent()
			"crack":  # Run 14 captures: one more crack stage on the Chamber wall
				dressing.cracks += 1
			"gift":
				if stage == &"chamber":
					desire.begin_last_gift()
			"ledge_here":
				hero.global_position = Vector2(float(LEDGE_X0 - 120), float(LEDGE_Y) + 4.0)


func _physics_process(_delta: float) -> void:
	ticks += 1
	_hp_before = hero.hp
	_force_tick()
	_beat_retry_tick()
	_pit_safe_tick()
	_view_ease_tick()
	_phase_end_tick()
	stage_f += 1
	stage_ticks[stage] = int(stage_ticks.get(stage, 0)) + 1
	if _gale_f > 0:
		_gale_f -= 1
		if _gale_f == 0:
			sky.tilt = LEDGE_TILT[clampi(arena_ledge.stage, 0, 3)] if arena_ledge != null else 0
	dressing.cracks = maxi(dressing.cracks, desire.shield_breaks) if stage == &"chamber" or stage == &"t1" else dressing.cracks
	_backdrop_tick()
	match stage:
		&"walk":
			var k: float = clampf((hero.global_position.x - WALK_X0) / (float(LEDGE_X0) - WALK_X0), 0.0, 1.0)
			sky.rain = 0.2 + 0.8 * k
			sky.wind = 0.3 + 0.3 * k
			# Run 16 C: the walk is out through the breach, along the Lip and DOWN the two rubble steps (the ramp up is gone); the view holds the
			# Hall and the Cloister together until he is on the deck
			# Run 16 E (C2): when the scene played, Desire is already over the deck in plain view and he stands on the Lip with control: the fight
			# starts when he steps down onto the deck, or by itself after 8 s; the old reveal beat is not needed
			var c2: bool = FinaleScenes.of(self).c2_done
			if hero.global_position.x >= float(LEDGE_X0 + 8) or (c2 and stage_f >= FinaleScenes.C2_WAIT_F):
				_begin_ledge(false)
				if not c2:
					# --- lane B (Run 14) ---
					FinaleMarks.ramp_top(self)  # the Ledge revealed (fin_ledge_reveal), the first time only
					# --- end lane B ---
		&"ledge", &"offer":
			_arm_back_gate()
			_keep_safe_ground()
		&"fall":
			_tick_fall()
		&"freeze":
			_tick_freeze()
		&"choose":
			_tick_choose()
		&"ending":
			_true_downed_tick()
			if not hero.is_physics_processing():
				hero._update_anim()
		&"over":
			if hero.move_state == &"hard_land" and hero.input.dir_x() != 0:
				hero._set_move_state(&"")
			_ending_wide_tick()
	if _dead_f >= 0:
		_dead_f += 1
		if _dead_f >= int(F2Tunables.get_f(&"finale_retry_f", RETRY_F)) and not Bridge.playing:
			restart_from_checkpoint()


## Run 16 C s4 (the lead: the second "puzzle-piece" join; lane E's C3 strip showed a hard vertical edge where the Cloister's sky met the
## Fall's). While C3's view tilts down the cliff (FinaleScenes: C3_TILT_F ticks after the tip) the two skies are ONE picture: the colour
## script's sky goes from the Cloister's last stage to the Fall's first (ColourScript.pan_k: the plain bands), and with plates or paintings both
## arenas' far layers stay on the screen (ArenaStack.free_far) while the Fall's comes in over the Cloister's in 16 dithered steps.
var sky_join_k: float = 0.0  ## tests
var _sky_join_on: bool = false


func _sky_join() -> void:
	var sc: FinaleScenes = get_node_or_null(^"FinaleScenes") as FinaleScenes  # only if the scenes' node exists: this must not make one (the opening is this room too)
	var on: bool = sc != null and sc.c3_live and sc.c3_t >= 0
	if on:
		sky_join_k = clampf(float(sc.c3_t - FinaleScenes.C3_TIP_F) / float(maxi(FinaleScenes.C3_TILT_F, 1)), 0.0, 1.0)
	elif _sky_join_on:
		sky_join_k = 0.0  # the scene is over: he is in the fall (or the beat was skipped), the Fall's own sky stands
	if on or _sky_join_on:
		colour.pan_k = sky_join_k if on else 0.0
		arena_ledge.free_far = on
		arena_fall.free_far = on
		arena_fall.pan_in(sky_join_k if on else 1.0)
	_sky_join_on = on


# ------------------------------------------------------------------ Run 14: the painted spaces
## Feeds the backdrop and the weather each tick, and measures the Ledge's framing (she stays within about 140 px and in the frame).
func _backdrop_tick() -> void:
	var outside: bool = stage in [&"walk", &"ledge", &"offer", &"t2"] or ((stage == &"t1") and dressing.breached)
	var falling: bool = stage in [&"fall", &"freeze", &"choose", &"ending", &"over"]
	if stage == &"t2" and frame.hero != null:
		falling = true  # the box is entered inside the beat
		outside = false
	_sky_join()
	backdrop.mode = &"fall" if falling else (&"ledge" if outside else &"off")
	backdrop.cam_pos = (cam.get_screen_center_position() - Vector2(320.0, 180.0)).round()
	backdrop.scrolled = field.scrolled
	timeline.scrolled = field.scrolled if falling else 0  # Run 16 C: the cliff strip steps on the debris field's own counter; before the fall it is pinned
	backdrop.ratio = field.ratio
	backdrop.paused = sky.paused
	sky.bands_on = backdrop.mode == &"off"
	sky.ground_mode = outside
	sky.calm = true
	sky.rain_px = 4  # the finale's fall: the rain falls slower than he does, so it drifts up past him slowly
	if stage == &"ledge" and desire.visible:
		ledge_ticks += 1
		var gap: float = desire.global_position.distance_to(hero.global_position)
		ledge_gap_max = maxf(ledge_gap_max, gap)
		if gap > 140.0:
			ledge_far_ticks += 1
		if not Rect2(backdrop.cam_pos, Vector2(640.0, 360.0)).grow(-8.0).has_point(desire.global_position + Vector2(0.0, -24.0)):
			ledge_unseen_ticks += 1


## For lane B's beats (FINALE.md 15.3). The shaft's foot in world px (NAN: it sways again); the door slab; the break in the clouds (0..2, -1 shut);
## lightning in the sky layer; the cloud bank that hides the cut into the fall (0..1); banners and beam come with _break_wall.
func set_shaft_x(world_x: float) -> void:
	dressing.set_shaft_x(world_x)


## The breach as a picture (T2): breach_burst() opens the hole (ragged gap, broken edge stones, rubble, stone flying outward, banners blown in); it is also
## part of _break_wall. breach_beam(k) drives the cold wedge of light from the hole, 0..1 (left alone it grows by itself over 40 ticks).
func breach_burst() -> void:
	dressing.breach()


func breach_beam(k: float) -> void:
	dressing.breach_beam(k)


func drop_door() -> void:
	dressing.drop_door()


func open_cloud_break(stage_n: int) -> void:
	backdrop.open_break(stage_n)


func sky_lightning() -> void:
	backdrop.lightning()


func cloud_bank(k: float) -> void:
	cover.k = k


## A pit respawn must land on floor that is still there.
func _keep_safe_ground() -> void:
	var p: Vector2 = hero.last_safe_pos
	for i: int in sections.size():
		var sx: float = float(LEDGE_X0 + i * SECTION_W)
		if p.x >= sx and p.x <= sx + float(sections[i].size.x) and walkable(i):
			return
	hero.last_safe_pos = Vector2(nearest_floor_x(p.x), float(LEDGE_Y))


## A fall into a crumbled gap is never a death: it costs one hit (the hazard rule), puts him back on floor that is still there, and gives a short
## safe time so the next blow cannot land while he gets his bearings.
var _pit_safe_f: int = 0
var pit_falls: int = 0
var _hp_before: int = 0  ## his health at the start of this tick (the room ticks before him): a pit that must not hurt gives it back


## The ledge's gaps: by default a fall costs position and time, not health (F2 DESIRE > LEDGE PIT HURTS).
func _on_hero_hazard(_p: Vector2, _dmg: int) -> void:
	if (stage == &"ledge" or stage == &"offer") and not F2Tunables.get_b(PIT_ROW, false):
		hero.hp = maxi(hero.hp, _hp_before)


func _on_hero_respawned(_p: Vector2) -> void:
	if stage != &"ledge" and stage != &"offer":
		return
	pit_falls += 1
	_keep_safe_ground()
	hero.global_position = hero.last_safe_pos
	_pit_safe_f = int((DesireMoves.finale_json().get("ledge", {}) as Dictionary).get("pit_safe_f", 75))
	hero.extra_iframes = true


func _pit_safe_tick() -> void:
	if _pit_safe_f <= 0:
		return
	_pit_safe_f -= 1
	if _pit_safe_f == 0 and hero.input.enabled:
		hero.extra_iframes = false


func _on_hero_died(_p: Vector2) -> void:
	if _phase_end_f >= 0 or stage in CUT_STAGES or stage in [&"finisher", &"choose", &"ending", &"over"] or (is_instance_valid(desire) and desire.phase_over_on):
		_hero_safe()  # Run 19 A: the hero never dies during a transition (a same-tick death: the kill wins)
		return
	if _dead_f < 0:
		_dead_f = 0
		Events.finale_retry.emit(FinaleRoom.phase_name(checkpoint), false)  # Run 16 A: lane D's short death beat; the phase restarts RETRY DELAY ticks later


## Run 16 A: the phase a checkpoint starts (the names of Events.boss_stage_changed and Events.finale_retry).
static func phase_name(cp: int) -> StringName:
	return &"ledge" if cp == 2 else (&"fall" if cp == 3 else &"chamber")


## A death: the phase starts again with its beats skipped.
func restart_from_checkpoint() -> void:
	FinaleRoom.retry_pending = true
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	get_tree().reload_current_scene.call_deferred()


## Run 17 C (C4 line 8, the storyboard's wide ending frame): once the landing beat is over, the view drifts east and up over 90 ticks so
## he stands in the left third, small, with 06's lake, the low sun and the statue's head filling the rest; it holds there until he moves,
## then comes home over 30 ticks.
const ENDING_WIDE_DX: int = 110  ## he ends at screen x ~210: the left third
const ENDING_WIDE_DY: int = -40
var _wide_state: int = 0  ## 0 waiting, 1 drifting / held, 2 going home, 3 done
var _wide_f: int = 0


func _ending_wide_tick() -> void:
	if bottom_pic == null:
		return
	match _wide_state:
		0:
			if not Beats.is_playing() and stage_f > 30:
				cam.beat_pan(Vector2i(roundi(hero.global_position.x) + ENDING_WIDE_DX, roundi(hero.global_position.y) + ENDING_WIDE_DY), 90)
				_wide_state = 1
		1:
			if hero.input.dir_x() != 0:
				cam.beat_pan_home(30)
				_wide_state = 2
				_wide_f = 0
		2:
			_wide_f += 1
			if _wide_f >= 30:
				cam.beat_end()
				_wide_state = 3


## He lands hard (lane B's clip), alone or with her: the drawing holds until he moves.
func _on_final_landing(_p: Vector2, _speed: float) -> void:
	hero._set_move_state.call_deferred(&"hard_land")
	Beats.play(&"finale_landing", {"hero": hero})  # the last image: a 2x smash on him (with her beside him, spared)


## Esc > CHEATS: the five rows (game/ui/pause/cheats_page.gd).
static func cheat(tree: SceneTree, id: StringName) -> void:
	Showcase.abandon_begin()  # Run 19 C: a cheat jump leaves a BEGIN run
	DesireGallery.phase = 0
	match id:
		&"finale_gallery_1", &"finale_gallery_2", &"finale_gallery_3":
			var gp: int = int(String(id).substr(String(id).length() - 1))
			FinaleRoom.jump_to(tree, gp)
			DesireGallery.phase = gp
		&"finale_1":
			FinaleRoom.jump_to(tree, 1)
		&"finale_2":
			FinaleRoom.jump_to(tree, 2)
		&"finale_3":
			FinaleRoom.jump_to(tree, 3)
		&"finale_opening":
			GameState.door_arrival = &""
			tree.change_scene_to_file.call_deferred(OPENING_SCENE)
		&"finale_lab":
			GameState.door_arrival = &""
			tree.change_scene_to_file.call_deferred(LAB_SCENE)


## Starts the finale from checkpoint `n` (1 Chamber, 2 Ledge, 3 Fall).
static func jump_to(tree: SceneTree, n: int) -> void:
	FinaleRoom.start_checkpoint = n
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	tree.change_scene_to_file.call_deferred("res://rooms/finale/finale.tscn")

## A beat refused because another is playing (a parry stinger on the very blow) is tried again for a few ticks; then the story goes on without it.
var _beat_ctx: Dictionary = {}
var _beat_wait: int = -1


func _beat_retry() -> void:
	var why: String = String(Beats.log.back().get("result", "")) if not Beats.log.is_empty() else ""
	if why == "busy" or why == "hostile" or why == "gap":
		_beat_wait = 40
	else:
		_flush_beat()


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
		_flush_beat()
