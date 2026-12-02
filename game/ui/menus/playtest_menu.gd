class_name PlaytestMenu
extends Control
## The F2 test menu (docs/kickoff/V3_DAY_01.md section 3, regrouped in Run 03 B1). One self-contained node every lab adds to its UI
## layer: `var menu: PlaytestMenu = PlaytestMenu.new(); menu.hero = hero; ui_layer.add_child(menu)` (the hero is found by group
## "hero" when not set). The old F2 LabMenu is a thin subclass of this, so a room that still makes a LabMenu gets it.
##
## F2 opens THIS menu (testing); Esc / pad Start open the small player pause menu (`pause_menu`, game/ui/pause/pause_menu.gd) that
## this node owns. Both pause the game through PauseController (frame counting stops).
##
## F2 has 6 sections (F2Tunables.SECTIONS: PLAYER, COMBAT, BOSSES, WORLD, SOUND, CHEATS). A section shows its tabs as pages on a
## strip under the section strip. A page lists at most MAX_ROWS (9) rows, then an ADVANCED row that expands the rarely used ones
## (F2Tunables.is_advanced, planned rows, and anything past 9), then RESET TAB (the WORLD page lists every room and teleport and scrolls).
## Keys: Q/E or pad LB/RB change section, Tab / Shift+Tab or PageUp/PageDown (pad triggers) change page, 1-6 jump to a section,
## up/down pick a row, left/right change it (held: repeats after 20 f, then every 4 f), jump / attack / Enter activate, R or pad Y
## resets the row, Esc / F2 / B close.
## Run 04B B6: a SEARCH box (the / key, Ctrl+F or a click) filters every row of every page as you type, and a FAVOURITES row sits
## under the page strip: F (pad X) or a click on the star at the left of any row stars it, the starred rows are chips you click to use
## right there, and key 0 (pad Back, or a click on the star by the chips) lists them as full rows. Favourites are saved per player in
## user://f2_favourites.cfg (a window and no tape: tape runs, captures and tests never touch it).
## The mouse works everywhere: hover highlights, a click picks a section, a page or a row (and flips a toggle or runs an action), the
## < > arrows step a number, a click or drag on a slider sets it, the wheel scrolls long pages and changes nothing else.
## Closed: 1-4 set slot A, H toggles awakened, F6 steps one physics tick while frame step is on.
##
## Values: every row has an id; value_of(id) / set_value(id, v) / default_of(id). A Bridge tape header
## {"playtest": {"god": true, "show_hitboxes": true}} sets any of them for the run. Changes save to
## user://playtest.cfg (live play only: a window and no tape), apart from the player settings (GameSettings,
## user://settings.cfg: the Esc Settings page). The menu reaches other systems only through public methods with has_method / "in" guards.

signal changed(row: StringName)

const OPEN_KEY: Key = KEY_F2
const AWAKEN_KEY: Key = KEY_H  ## Run 12 D: was G, which is the skill key now (a press did both)
const STEP_KEY: Key = KEY_F6
const INPUT_LOCK: StringName = &"menu"
const SIZE: int = 16  ## the pixel font's native size
const ROW_H: int = 18  ## Run 04B B6: was 16 (no air between lines); the pixel font stays at its native 16
const MAX_ROWS: int = 9  ## data rows a page shows before its ADVANCED row (the rest go under it; search and favourites find them)
const VIEW_ROWS: int = 11  ## rows on screen at once: MAX_ROWS + the ADVANCED row + RESET TAB; an expanded page scrolls
const UNCAPPED_TABS: Array[int] = [4]  ## pages that list every row and scroll (WORLD: the rooms, bosses and teleports are all actions)
const PANEL: Rect2 = Rect2(8, 6, 624, 348)
## Layout (absolute y): the section strip, the page strip (1 or 2 rows), then the rows, the description and the footer.
const SECTION_Y: float = 10.0
const SECTION_H: float = 18.0
const PAGE_Y: float = 31.0
const PAGE_H: float = 16.0
const PAGE_PITCH: float = 18.0
const PAGE_PAD: float = 14.0  ## text padding inside a page button
const PAGE_GAP: float = 4.0
const SCROLLBAR_W: float = 6.0
const BAR_H: float = 20.0  ## Run 04B B6: the search box and the favourites row under the page strip
const BAR_GAP: float = 3.0
const SEARCH_W: float = 232.0
const SEARCH_MAX: int = 24
const STAR_W: float = 18.0  ## the click zone of the star at the left of a row
const CHIP_PAD: float = 12.0
const FAV_PATH: String = "user://f2_favourites.cfg"
## Starred until the player stars or un-stars anything (then the saved list rules, even when empty).
const DEFAULT_FAVS: Array[StringName] = [&"god", &"infinite_mana", &"no_cooldowns", &"show_hitboxes"]
## The star, 7x7 (one string a row, # = a pixel).
const STAR: Array[String] = ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]
const REPEAT_DELAY_F: int = 20
const REPEAT_EVERY_F: int = 4
const PLAYTEST_PATH: String = "user://playtest.cfg"
const MOVEMENT_LAB: String = "res://rooms/test/movement_lab.tscn"
const COMBAT_LAB: String = "res://rooms/combat/combat_lab.tscn"
const LAB_MAP: String = "res://rooms/test/movement_lab_map.txt"

const INK: Color = Color("0b0912")
const BG: Color = Color("1a1526")  ## palette "night"
const DUSK: Color = Color("2e2742")
const GOLD: Color = Color("ffc934")
const GOLD_LOW: Color = Color("8a4410")
const CREAM: Color = Color("f8f2e0")
const SOFT: Color = Color("b5b4d0")
const DIM: Color = Color("766c98")
const WARN: Color = Color("e0314a")
const SCHOOL_COLOR: Dictionary[StringName, Color] = {
	&"ferrum": Color("e0314a"), &"sagitta": Color("2ed0be"), &"arcanum": Color("8f80f0"), &"umbra": Color("e8823a"),
}

## The built-in pages (Run 03 B1: OPTIONS and the controls page left F2; they live in the Esc Settings page). Each belongs to a section
## through F2Tunables.section_of_tab: MOVE and RELICS to PLAYER, WEAPONS to COMBAT, WORLD to WORLD, CHEATS to CHEATS.
const TABS: Array[String] = ["MOVE", "WEAPONS", "RELICS", "CHEATS", "WORLD"]
const TAB_TITLES: Array[String] = ["MOVEMENT", "WEAPONS", "RELICS AND ACCESSORIES", "ABILITIES AND CHEATS", "WORLD"]
## Tabs other lanes register through F2Tunables come after the built-in ones: registered tab k is REG_BASE + k.
const REG_BASE: int = 5
## Run 10 (critic b4): a registered tab whose name repeats a built-in one is SHOWN by what it holds (its rows and its data id stay).
const SHOWN_AS: Dictionary = {"MOVE": "GEAR"}  ## as short as the name it replaces (the tab is sized by that name)
## Built-in rows judged rare: they sit under the page's ADVANCED row. (Planned rows always do.)
const ADVANCED_BUILTIN: Array[StringName] = [&"frames_to_max_fall"]  # Run 04B B6: the teleports are all on show now (the WORLD page scrolls)
const TYPES: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum", &"umbra"]
const TYPE_NAMES: Dictionary[StringName, String] = {
	&"ferrum": "FERRUM", &"sagitta": "SAGITTA", &"arcanum": "ARCANUM", &"umbra": "UMBRA",
}
const PRESET_NAMES: Dictionary[String, String] = {
	"classic": "CLASSIC", "crisp": "CRISP", "momentum": "MOMENTUM", "d2_port": "D2 PORT",
}
## The 11 accessories of docs/design/ACCESSORIES_V3.md section 3: id -> [name, one-line idea]. An accessory is live when
## HeroCombat has a playtest option with its id (combat.options.has(id)); otherwise its row is greyed "PLANNED".
const ACCESSORIES: Array[Array] = [
	[&"brooch", "MIRROR-TONGUE BROOCH", "a gold parry sends the shot back; parry window 1 f shorter"],
	[&"open_vial", "OPEN VIAL", "pour the vial: 8 s awakened, every hit a crit; no heal"],
	[&"wisp_lantern", "WANTING-WISP LANTERN", "kills drop a gold wisp: touch it to refresh jump and dash"],
	[&"glass_halo", "GLASS HALO", "at full HP attacks throw a gold ring; the first hit breaks it"],
	[&"grudge_ledger", "GRUDGE LEDGER", "damage taken charges pips; the next parry releases a shockwave"],
	[&"quick_draw_cord", "QUICK-DRAW CORD", "after a backstep shot the next full draw is instant"],
	[&"fletching", "ROPE-MAKER'S FLETCHING", "an arrow stuck in a wall becomes a grapple ring for 4 s"],
	[&"parry_chalk", "PARRY CHALK", "a gold parry refills 25 mana; mana regen halved"],
	[&"second_circle", "SECOND CIRCLE", "the burst leaves a chalk trap; costs twice the mana"],
	[&"shadow_hem", "SHADOW HEM", "dash through an enemy: the next hit x1.5; dash cooldown longer"],
	[&"unfinished_sonnet", "UNFINISHED SONNET", "one more accessory slot; you take double damage"],
]
## Movement-lab teleports: [id, name, map column, blurb] from the strip comments of tools/make_lab_map.py.
const STRIPS: Array[Array] = [
	[&"tp_a", "A START + RUN", 4, "the start: flat run strip"],
	[&"tp_b", "B JUMP HEIGHTS", 18, "blocks 2, 4 and 6 tiles high (6 needs the mantle)"],
	[&"tp_c", "C GAPS", 38, "gaps of 3, 5 and 6 tiles over spikes"],
	[&"tp_d", "D ONE-WAY TOWER", 63, "one-way planks: drop-through practice"],
	[&"tp_e", "E HEAD BUMP", 80, "low slab with 1-tile holes (corner correction)"],
	[&"tp_f", "F LIPS", 94, "ledge lips to run over"],
	[&"tp_g", "G POGO PIT", 103, "spike pit: cross on two lanterns by pogo"],
	[&"tp_h", "H PLATFORMS", 120, "moving platform, lift shaft, high bridge"],
	[&"tp_i", "I DASH GAP", 140, "18-tile gap: dash-jump or jump + air dash"],
	[&"tp_run", "RUNWAY", 180, "the flat measurement runway"],
	[&"tp_j", "J BOTTLED SIGH", 246, "the shrine and the proving slab"],
	[&"tp_k", "K RAMPART", 279, "turret corridor, cracked wall, dummy"],
	[&"tp_l", "L LEVIATHAN LINE", 328, "hook block, ring gap, high ledge, combo"],
]
## Run 04B B6: every room and boss arena, to go to from the menu (the lab doors do the same): [id, name, scene, blurb].
const ROOMS: Array[Array] = [
	[&"go_bright", "BRIGHT ROOM", "res://rooms/light/bright_room.tscn", "the lit room"],
	[&"go_rain", "RAIN ROOM", "res://rooms/light/rain_room.tscn", "the rain room"],
	[&"go_pitch", "DARK ROOM", "res://rooms/light/pitch_room.tscn", "the pitch-black room"],
	[&"go_forest_boss", "BOSS: FOREST", "res://rooms/boss/forest_boss.tscn", "boss select: the Sapheart (the Ichor Forest's boss, Run 28)"],
	[&"go_desire", "BOSS: DESIRE", "res://rooms/boss/desire_arena.tscn", "boss select: Desire's arena"],
	[&"go_worm", "BOSS: VEINWYRM", "res://rooms/boss/worm_arena.tscn", "boss select: the Veinwyrm's arena"],
	[&"go_wasteland", "R31 WASTELAND", "res://rooms/wasteland/wasteland.tscn", "Run 31 W: the world after the Snow, rooms 1-3 (the Ash Line, the Wire Field, the Bleeding Pipe); not on BEGIN"],
]
const STATIC_INFO: Dictionary[StringName, Array] = {
	# id: [label, description]
	&"preset": ["PRESET", "movement feel; F3 also cycles it"],
	&"run_speed_px_s": ["RUN SPEED", "top run speed in px/s"],
	&"ground_accel_px_s2": ["SPEED-UP", "run acceleration px/s2 (frames from stand to full speed)"],
	&"ground_friction_px_s2": ["STOP", "friction px/s2 when you let go (frames to stop)"],
	&"fh_height_bodies": ["JUMP HEIGHT", "full jump height in px (gravity follows it)"],
	&"jump_sustain_f": ["RISE FRAMES", "frames of constant rise while jump is held (0 = cut jump)"],
	&"frames_to_full_drift": ["AIR CONTROL", "frames to reach full speed in the air"],
	&"frames_to_max_fall": ["MAX FALL", "frames of falling to reach the top fall speed"],
	&"dash_air_n": ["AIR DASHES", "dashes per airtime"],
	&"fx_run_speed_pct": ["TRAIL FROM SPEED", "afterimages start at this percent of run speed"],
	&"fx_run_images": ["RUN IMAGES", "run afterimages alive at once (OFF = none)"],
	&"fx_run_gap_f": ["RUN IMAGE GAP", "ticks between two run afterimages"],
	&"fx_run_life_f": ["RUN IMAGE LIFE", "ticks a run afterimage lives"],
	&"fx_dust_run_every": ["STEP DUST", "a puff every N-th footfall (2 = near foot, 1 = each)"],
	&"fx_dust_turn": ["TURN DUST", "a dust puff when you turn round at speed"],
	&"fx_dash_images": ["DASH IMAGES", "dash afterimages alive at once (OFF = none)"],
	&"fx_dash_streak_lines": ["DASH LINES", "speed lines per burst behind a dash (OFF = none)"],
	&"fx_dash_streak_len": ["DASH LINE LENGTH", "longest speed line in px"],
	&"fx_dash_streak_f": ["DASH LINE LIFE", "ticks a speed line lives (OFF = none)"],
	&"f1_panel": ["FULL PANEL (F1)", "close this menu and open every tuning slider"],
	&"save_preset": ["SAVE PRESET", "write the current tuning to data/tuning/presets/"],
	&"slot_a": ["WEAPON", "the weapon in hand: left click attacks, right click is its special (keys 1-4 or the wheel)"],
	&"slot_b": ["SLOT B", "not used any more (one weapon in hand since Night 02)"],
	&"tier": ["TIER", "weapon tier 1 or 2"],
	&"repeat_ferrum": ["HOLD REPEAT: FERRUM", "holding attack keeps swinging"],
	&"repeat_sagitta": ["HOLD REPEAT: SAGITTA", "holding attack keeps shooting"],
	&"repeat_arcanum": ["HOLD REPEAT: ARCANUM", "holding attack keeps casting"],
	&"repeat_umbra": ["HOLD REPEAT: UMBRA", "holding attack keeps striking (twin daggers)"],
	&"bow_hold_to_charge": ["BOW MODE", "REPEAT: quick shots while held; CHARGE: hold to draw"],
	&"awakened": ["AWAKENED", "the less-human look (H when closed)"],
	&"god": ["GOD MODE", "no damage from hits"],
	&"infinite_mana": ["INFINITE MANA", "mana never runs out"],
	&"refill_hp": ["REFILL HP + MANA", "full health and mana now"],
	&"no_cooldowns": ["NO COOLDOWNS", "dash and grapple ready at once"],
	&"show_hitboxes": ["SHOW HITBOXES", "hit rects crimson, hurt rects teal, yours gold"],
	&"input_overlay": ["INPUT OVERLAY", "show the held actions at the bottom left"],
	&"aim_debug": ["AIM DEBUG", "a 1 px line chest to aim, plus the index 0-15 and its source"],
	&"frame_step": ["FRAME STEP", "the game stays paused when this menu closes; F6 = 1 tick"],
	&"go_combat": ["COMBAT LAB", "go to the combat lab"],
	&"go_movement": ["MOVEMENT LAB", "go to the movement lab"],
	&"reset_dummies": ["RESET DUMMIES", "every dummy back to full health"],
	&"reset_room": ["RESET ROOM", "reload this room"],
	&"fullscreen": ["FULLSCREEN", "window or exclusive fullscreen"],
	&"window_scale": ["WINDOW SCALE", "whole scales of 640x360 only (x3 = 1920x1080)"],
	&"vsync": ["VSYNC", "wait for the screen refresh"],
	&"master": ["MASTER VOLUME", "all sound"],
	&"music": ["MUSIC VOLUME", "the Music bus"],
	&"sfx": ["SFX VOLUME", "the SFX bus"],
	&"shake": ["SCREEN SHAKE", "camera shake strength"],
	&"flash_reduction": ["FLASH REDUCTION", "no big white flashes"],
	&"hitstop": ["HIT-STOP", "freeze-frame strength on hits"],
	&"hold_repeat": ["HOLD TO REPEAT", "default for every weapon's hold = repeat"],
	&"advanced": ["ADVANCED", "rarely used rows: click or Enter to show or hide them"],
	&"reset_tab": ["RESET TAB", "every row of this tab back to its default"],
}
const ACTION_NAMES: Dictionary[StringName, String] = {
	&"move_left": "LEFT", &"move_right": "RIGHT", &"move_up": "UP", &"move_down": "DOWN", &"jump": "JUMP",
	&"attack_a": "ATTACK", &"attack_b": "SPECIAL", &"skill": "SKILL", &"dash": "DASH", &"parry": "PARRY", &"grapple": "GRAPPLE",
	&"interact": "INTERACT", &"vial": "VIAL", &"pause": "PAUSE",
	&"weapon_1": "WEAPON 1 FERRUM", &"weapon_2": "WEAPON 2 ARCANUM", &"weapon_3": "WEAPON 3 SAGITTA", &"weapon_4": "WEAPON 4 UMBRA",
	&"weapon_next": "NEXT WEAPON", &"weapon_prev": "PREVIOUS WEAPON", &"skills": "SKILL TREE",
	&"special_next": "NEXT SPECIAL", &"special_prev": "PREVIOUS SPECIAL",  # Run 11 D: the pad's bumpers
}
## Number rows: id -> [min, max, step].
const NUMBERS: Dictionary[StringName, Array] = {
	&"run_speed_px_s": [60.0, 400.0, 6.0],
	&"ground_accel_px_s2": [200.0, 6000.0, 24.0],
	&"ground_friction_px_s2": [200.0, 8000.0, 48.0],
	&"fh_height_bodies": [0.8, 3.5, 0.0625],
	&"jump_sustain_f": [0.0, 30.0, 1.0],
	&"frames_to_full_drift": [2.0, 60.0, 1.0],
	&"frames_to_max_fall": [2.0, 60.0, 1.0],
	&"dash_air_n": [0.0, 3.0, 1.0],
	&"master": [0.0, 1.0, 0.1],
	&"music": [0.0, 1.0, 0.1],
	&"sfx": [0.0, 1.0, 0.1],
	&"shake": [0.0, 1.0, 0.25],
	&"hitstop": [0.0, 2.0, 0.25],
	&"fx_run_speed_pct": [50.0, 100.0, 1.0],
	&"fx_run_images": [0.0, 6.0, 1.0],
	&"fx_run_gap_f": [1.0, 6.0, 1.0],
	&"fx_run_life_f": [1.0, 12.0, 1.0],
	&"fx_dust_run_every": [0.0, 4.0, 1.0],
	&"fx_dash_images": [0.0, 8.0, 1.0],
	&"fx_dash_streak_lines": [0.0, 8.0, 1.0],
	&"fx_dash_streak_len": [4.0, 48.0, 2.0],
	&"fx_dash_streak_f": [0.0, 12.0, 1.0],
}
## Day 02 step C: the speed-juice rows (MOVE tab, after the movement numbers). Values live in GameSettings (section SpeedFx).
const FX_ROWS: Array[StringName] = [
	&"fx_run_speed_pct", &"fx_run_images", &"fx_run_gap_f", &"fx_run_life_f", &"fx_dust_run_every", &"fx_dust_turn",
	&"fx_dash_images", &"fx_dash_streak_lines", &"fx_dash_streak_len", &"fx_dash_streak_f",
]
const TUNING_KEYS: Array[StringName] = [
	&"run_speed_px_s", &"ground_accel_px_s2", &"ground_friction_px_s2", &"fh_height_bodies", &"jump_sustain_f",
	&"frames_to_full_drift", &"frames_to_max_fall", &"dash_air_n",
]
const CHEATS: Array[StringName] = [&"god", &"no_cooldowns", &"show_hitboxes", &"input_overlay", &"aim_debug", &"frame_step"]
## Rows never written to user://playtest.cfg: a saved frame step would start the next launch with the banner up and the
## game running (frame step acts only when it is switched on).
## Run 04B B1: a saved SHOW HITBOXES would leave the red and teal boxes on for good (the red box GG saw): never saved, never read back.
const NO_SAVE: Array[StringName] = [&"frame_step", &"show_hitboxes"]
const NAV_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]
const CHEAT_SHORT: Dictionary[StringName, String] = {
	&"god": "GOD", &"infinite_mana": "MANA", &"no_cooldowns": "NO CD", &"show_hitboxes": "HITBOXES", &"frame_step": "STEP",
}

## A strip teleport asked for from another room: the movement lab places the hero there when it loads.
static var pending_teleport: Vector2 = Vector2.INF

var hero: Hero
var is_open: bool = false  ## the F2 menu (the Esc pause menu is `pause_menu.is_open`)
var tab: int = 0  ## 0-4 the built-in pages, REG_BASE+ the pages F2Tunables registered
var row_index: int = 0
var scroll: int = 0  ## the first row on screen (a page past VIEW_ROWS rows scrolls)
var warning: String = ""  ## a one-line note under the rows ("SAVED ...")
var pause_ctl: PauseController = PauseController.new()
var pause_menu: PauseMenu = null  ## Esc / pad Start: the player pause menu
var store: ConfigStore = null
var tape_frame: int = -1  ## physics frames since the tape started, paused ones included (drives "menu_events")
## Mouse state: what is under the pointer (highlight only), the drawn cursor and a slider being dragged.
var hover_section: int = -1
var hover_tab: int = -1
var hover_row: int = -1
var hover_chip: int = -1
var hover_search: bool = false
var hover_stars: bool = false
var view: StringName = &"page"  ## &"page" (the section's pages), &"search" (rows matching search_text) or &"fav" (the starred rows)
var search_text: String = ""
var typing: bool = false  ## keys go into the search box
var fav_store: ConfigStore = null  ## user://f2_favourites.cfg; a test points it at a scratch file or an in-memory store
var cursor: Vector2 = Vector2(-100.0, -100.0)

var _favs: Array[StringName] = []
var _catalog: Array[Dictionary] = []  ## every row of every page, built when the menu opens (search and favourites read it)
var _catalog_tabs: int = -1
var _rows: Array[Dictionary] = []  ## what the page shows now: data rows, the ADVANCED row, (the advanced rows), RESET TAB
var _all_rows: Array[Dictionary] = []  ## every row of the page, hidden or not, without the two system rows
var _row_by_tab: Dictionary[int, int] = {}  ## tab index -> the last row picked there
var _adv_open: Dictionary[int, bool] = {}  ## tab index -> its ADVANCED rows are expanded
var _page_of_section: Dictionary[String, int] = {}  ## section -> the last page opened there
var _layout_key: String = ""
var _layout: Dictionary[int, Rect2] = {}
var _layout_rows: int = 1
var _drag_row: int = -1
var _adv_count: int = 0  ## rows under the ADVANCED row of the current page
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _cheats: Dictionary[StringName, bool] = {}
var _overlay: HitboxOverlay = null
var _aim_overlay: AimOverlay = null
var _chips_hidden: int = 0
var _rebuilding: bool = false
var _held_f: Dictionary[StringName, int] = {}
var _preset_cache: Dictionary[String, TuningData] = {}
var _floor_cache: Dictionary[int, float] = {}
var _applied_tape: bool = false
var r61_skipped_saved: int = 0  ## R61F (N8 / N23): saved lab values NOT applied this launch (the toggle OFF)
var _release_wait: bool = false  ## closed, but the input lock waits for every hero action to be released
var _axis_down: Dictionary[StringName, bool] = {}  ## stick directions past the deadzone (one row per push, not per event)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # Run 06 C0: a real 640x360 rect (anchors alone left it 0x0: no mouse)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pause_ctl.name = "PauseController"
	add_child(pause_ctl)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.close_requested.connect(func() -> void: set_pause_open(false))
	pause_menu.changed.connect(_on_pause_setting)
	add_child(pause_menu)
	for id: StringName in CHEATS:
		_cheats[id] = false
	_find_hero()
	if store == null:
		store = ConfigStore.new(PLAYTEST_PATH, GameSettings.live())
	GameSettings.apply_all()  # live play only: video, audio and rebinds saved by the Esc Settings page
	_load_saved()
	_load_favs()
	_apply_tape_values()
	_sync_repeat_options()
	_place_pending_teleport()
	visible = true
	queue_redraw()


func _exit_tree() -> void:
	if is_open or pause_ctl.paused_by_us:
		get_tree().paused = false  # never leave the tree paused behind us (a scene change, a test that frees the menu)
		pause_ctl.paused_by_us = false
	if any_open():
		Input.mouse_mode = _prev_mouse_mode
	if hero != null and is_instance_valid(hero) and hero.input != null:
		hero.input.set_lock(INPUT_LOCK, false)
	if "playtest" in Bridge:
		Bridge.set(&"playtest", {})


func _find_hero() -> void:
	if hero == null and is_inside_tree():
		hero = get_tree().get_first_node_in_group(&"hero") as Hero


# ------------------------------------------------------------------ open / close
func toggle() -> void:
	set_open(not is_open)


## True while either menu (F2 or the Esc pause menu) is up.
func any_open() -> bool:
	return is_open or (pause_menu != null and pause_menu.is_open)


func set_open(open: bool) -> void:
	_find_hero()
	if open and pause_menu != null and pause_menu.is_open:
		return  # the pause menu is up: F2 waits
	if is_open and not open:
		_row_by_tab[tab] = row_index  # the last row of each tab survives a close and a reopen
	var was_up: bool = any_open()
	is_open = open
	warning = ""
	_drag_row = -1
	hover_row = -1
	typing = false
	if open:
		view = &"page"  # a reopen starts on the page list; the search text is cleared, the stars stay
		search_text = ""
		_catalog.clear()
	_lock_hero(open)
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	if open:
		pause_ctl.pause()
		_show_mouse(true, was_up)
		for a: StringName in NAV_ACTIONS:
			_axis_down[a] = Input.is_action_pressed(a)  # a stick already held does not move a row on its next small change
		_rebuild()
		row_index = clampi(int(_row_by_tab.get(tab, 0)), 0, maxi(0, _rows.size() - 1))
		_follow()
	else:
		_show_mouse(false, false)
		if bool(_cheats.get(&"frame_step", false)):
			pause_ctl.pause()  # frame step: the game stays paused; F6 runs one tick
		else:
			pause_ctl.resume()
	queue_redraw()


## Opens or closes the player pause menu (Esc, pad Start, the pause action). It pauses the game like the F2 menu does.
func set_pause_open(open: bool) -> void:
	_find_hero()
	if open and is_open:
		return
	if pause_menu == null or pause_menu.is_open == open:
		return
	var was_up: bool = any_open()
	_lock_hero(open)
	if open:
		pause_ctl.pause()
		_show_mouse(true, was_up)
	else:
		_show_mouse(false, false)
		if bool(_cheats.get(&"frame_step", false)):
			pause_ctl.pause()
		else:
			pause_ctl.resume()
	pause_menu.show_menu(open)


## Only our own lock: a ceremony card keeps its lock when the menu closes. Closing keeps it on until every hero action is released
## (pad B is also dash, Space jump, J and the left click attack): a button held through the menu never fires.
func _lock_hero(open: bool) -> void:
	if hero == null:
		return
	if open:
		hero.input.set_lock(INPUT_LOCK, true)
	_release_wait = not open
	_release_if_clear()


## A visible mouse cursor while a menu is open; the mode from before comes back on close.
func _show_mouse(open: bool, already_up: bool) -> void:
	if open:
		if not already_up:
			_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = _prev_mouse_mode


## After a close: the menu's input lock goes only once no hero action is held (InputSampler would read a held button as a
## fresh press on the first unlocked tick). Runs from set_open and every physics tick, paused or not.
func _release_if_clear() -> void:
	if not _release_wait or hero == null or not is_instance_valid(hero) or hero.input == null:
		return
	for a: StringName in InputSampler.ACTIONS:
		if Input.is_action_pressed(a):
			return
	_release_wait = false
	hero.input.set_lock(INPUT_LOCK, false)


## A setting changed on the pause menu's Settings page: HOLD TO REPEAT is the default of every weapon's repeat option.
func _on_pause_setting(id: StringName) -> void:
	if id == &"hold_repeat":
		var on: bool = GameSettings.hold_to_repeat()
		for t: StringName in TYPES:
			_set_option(StringName("repeat_" + String(t)), on)
	changed.emit(id)


# ------------------------------------------------------------------ sections and pages
## The tabs other lanes registered through F2Tunables (names, in the order they were added).
func registered_tabs() -> Array[String]:
	return F2Tunables.tab_names()


## Every page on offer: the built-in tabs, then the registered ones.
func tab_count() -> int:
	return TABS.size() + registered_tabs().size()


func tab_name(t: int) -> String:
	if t >= 0 and t < TABS.size():
		return TABS[t]
	var reg: Array[String] = registered_tabs()
	return reg[t - REG_BASE].to_upper() if t >= REG_BASE and t - REG_BASE < reg.size() else ""


func tab_title(t: int) -> String:
	if t >= 0 and t < TAB_TITLES.size():
		return TAB_TITLES[t]
	return tab_name(t)


func slot_tab(slot: int) -> int:
	return slot if slot < TABS.size() else REG_BASE + slot - TABS.size()


## A tab index the menu can show: a registered tab that exists, else a built-in tab (wrapped).
func _valid_tab(t: int) -> int:
	if t >= REG_BASE and t - REG_BASE < registered_tabs().size():
		return t
	return posmod(t, TABS.size())


## The section a page belongs to (F2Tunables.SECTIONS); a page nobody placed goes to CHEATS.
func section_of_page(t: int) -> String:
	return F2Tunables.section_of(tab_name(t))


func current_section() -> String:
	return section_of_page(tab)


## The pages of a section, in strip order: the built-in ones, then the registered ones in the order they were added.
func pages_in(section: String) -> Array[int]:
	var out: Array[int] = []
	for slot: int in tab_count():
		var t: int = slot_tab(slot)
		if section_of_page(t) == section:
			out.append(t)
	return out


func set_tab(t: int) -> void:
	if view == &"page":
		_row_by_tab[tab] = row_index
	view = &"page"
	typing = false
	tab = _valid_tab(t)
	_page_of_section[current_section()] = tab
	warning = ""
	scroll = 0
	_drag_row = -1
	_rebuild()
	row_index = clampi(int(_row_by_tab.get(tab, 0)), 0, maxi(0, _rows.size() - 1))
	_follow()
	queue_redraw()


## Opens a section on the page last used there (else its first page). A section with no page is skipped.
func set_section(section: String) -> void:
	var pages: Array[int] = pages_in(section)
	if pages.is_empty():
		return
	var t: int = int(_page_of_section.get(section, pages[0]))
	set_tab(t if pages.has(t) else pages[0])


## Q / E / LB / RB: the next section that has a page.
func next_section(dir: int) -> void:
	var n: int = F2Tunables.SECTIONS.size()
	var i: int = maxi(0, F2Tunables.SECTIONS.find(current_section()))
	for _k: int in n:
		i = posmod(i + dir, n)
		if not pages_in(F2Tunables.SECTIONS[i]).is_empty():
			set_section(F2Tunables.SECTIONS[i])
			return


## Tab / Shift+Tab: the next page of the current section (wraps).
func next_tab(dir: int) -> void:
	var pages: Array[int] = pages_in(current_section())
	if pages.size() < 2:
		return
	set_tab(pages[posmod(pages.find(tab) + dir, pages.size())])


func back() -> void:
	set_open(false)
	queue_redraw()


# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if _handle(event):
		get_viewport().set_input_as_handled()


## Returns true when the menu used the event.
func _handle(event: InputEvent) -> bool:
	if pause_menu != null and pause_menu.is_open:
		return pause_menu.handle(event)  # the Esc menu is modal and owns every key while it is up
	if event is InputEventKey and (event as InputEventKey).echo:
		if not (is_open and typing and (event as InputEventKey).physical_keycode == KEY_BACKSPACE):
			return false
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick != null and is_open:
		return _handle_stick(stick)
	if not event.is_pressed():
		return false
	var k: InputEventKey = event as InputEventKey
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if not is_open:
		if k != null:
			# R59F begin
			if (k.physical_keycode == OPEN_KEY or k.physical_keycode == AWAKEN_KEY) and not (not R59Scope.title() or Loadout.test_mode):  # Run 59 F (N16): F2 and H only with TEST MODE when UI > R59 TITLE is ON
				return false
			# R59F end
			if k.physical_keycode == OPEN_KEY:
				set_open(true)
				return true
			# Night 02 A2: keys 1-4 and the wheel pick the weapon through the weapon_1..4 actions (HeroCombat), not here
			if k.physical_keycode == AWAKEN_KEY and not R61Scope.menu():  # R61F (N23): H no longer turns the look on with R61 MENU ON
				toggle_awakened()
				return true
			if k.physical_keycode == STEP_KEY and bool(_cheats.get(&"frame_step", false)):
				pause_ctl.step_one()
				return true
		if event.is_action_pressed(&"pause") and not Beats.scene_playing():  # Run 13 C: Esc during a scene skips it (Beats) and opens nothing
			set_pause_open(true)  # Run 03 B1: Esc / pad Start open the player pause menu, not F2
			return true
		return false
	# open
	if k != null:
		if typing:
			return _type_key(k)
		if k.physical_keycode == KEY_SLASH or (k.ctrl_pressed and k.physical_keycode == KEY_F):
			start_search()
			return true
		match k.physical_keycode:
			KEY_F:
				toggle_favourite_current()
				return true
			KEY_0, KEY_KP_0:
				set_view(&"page" if view == &"fav" else &"fav")
				return true
			OPEN_KEY, KEY_ESCAPE:
				if view != &"page" and k.physical_keycode == KEY_ESCAPE:
					set_view(&"page")  # Esc leaves a search or the stars first, then the menu
					return true
				back()
				return true
			KEY_Q:
				next_section(-1)
				return true
			KEY_E:
				next_section(1)
				return true
			KEY_TAB:
				next_tab(-1 if k.shift_pressed else 1)
				return true
			KEY_PAGEUP:
				next_tab(-1)
				return true
			KEY_PAGEDOWN:
				next_tab(1)
				return true
			KEY_R:
				reset_row()
				return true
			KEY_ENTER, KEY_KP_ENTER:
				activate()
				return true
		if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_6:  # a section by its number
			set_section(F2Tunables.SECTIONS[k.physical_keycode - KEY_1])
			return true
	if pad != null:
		match pad.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				next_section(-1)
				return true
			JOY_BUTTON_RIGHT_SHOULDER:
				next_section(1)
				return true
			JOY_BUTTON_Y:
				reset_row()
				return true
			JOY_BUTTON_X:
				toggle_favourite_current()
				return true
			JOY_BUTTON_BACK:
				set_view(&"page" if view == &"fav" else &"fav")
				return true
			JOY_BUTTON_B, JOY_BUTTON_START:
				back()
				return true
	if event is InputEventMouseButton:
		return false  # the mouse goes through _gui_input (Run 06 C0: the left button is also attack_a, which used to run the picked row)
	if event.is_action_pressed(&"pause"):
		back()
	elif event.is_action_pressed(&"move_up"):
		move_row(-1)
	elif event.is_action_pressed(&"move_down"):
		move_row(1)
	elif event.is_action_pressed(&"move_left"):
		step(-1)
	elif event.is_action_pressed(&"move_right"):
		step(1)
	elif event.is_action_pressed(&"jump") or event.is_action_pressed(&"attack_a") or event.is_action_pressed(&"ui_accept"):
		activate()
	else:
		return true  # the menu is modal: nothing else reaches the paused game
	return true


## Godot sends one motion event per stick value change, so a single flick past the deadzone arrives as 0.55, 0.7, 0.9,
## 1.0. Only the not-pressed -> pressed change of a direction moves a row; holding it repeats through _hold_repeat.
## The two triggers change page (an edge each).
func _handle_stick(m: InputEventJoypadMotion) -> bool:
	if m.axis == JOY_AXIS_TRIGGER_LEFT or m.axis == JOY_AXIS_TRIGGER_RIGHT:
		var key: StringName = &"trig_l" if m.axis == JOY_AXIS_TRIGGER_LEFT else &"trig_r"
		var down: bool = m.axis_value > 0.6
		var was_down: bool = bool(_axis_down.get(key, false))
		_axis_down[key] = down
		if down and not was_down:
			next_tab(-1 if key == &"trig_l" else 1)
		return true
	for a: StringName in NAV_ACTIONS:
		if not InputMap.has_action(a) or not m.is_action(a):
			continue
		var on: bool = m.is_action_pressed(a)
		var was: bool = bool(_axis_down.get(a, false))
		_axis_down[a] = on
		if on and not was:
			_nav(a)
	return true  # the menu is modal


func _nav(a: StringName) -> void:
	match a:
		&"move_up":
			move_row(-1)
		&"move_down":
			move_row(1)
		&"move_left":
			step(-1)
		&"move_right":
			step(1)


# ------------------------------------------------------------------ search and favourites (Run 04B B6)
## Starts typing into the search box (the / key, Ctrl+F, a click on the box). The results show at once.
func start_search() -> void:
	typing = true
	set_view(&"search", false)


## The search text (tests and tapes set it directly); an empty text lists every row of every page.
func set_search(text: String) -> void:
	search_text = text.substr(0, SEARCH_MAX)
	set_view(&"search", false)


## One of &"page", &"search", &"fav". Leaving a search clears it.
func set_view(v: StringName, stop_typing: bool = true) -> void:
	if v == &"page" and view == &"search":
		search_text = ""
	if stop_typing:
		typing = false
	if v == view:
		_rebuild()
		queue_redraw()
		return
	if view == &"page":
		_row_by_tab[tab] = row_index
	view = v
	scroll = 0
	row_index = 0
	warning = ""
	_rebuild()
	if v == &"page":
		row_index = clampi(int(_row_by_tab.get(tab, 0)), 0, maxi(0, _rows.size() - 1))
	_follow()
	queue_redraw()


## A key while the search box has the keys: text goes in, Backspace takes it out, Enter / Down / Tab hand the keys back to the rows
## (the results stay), Esc clears the search and closes it. The menu stays modal: nothing else gets the key.
func _type_key(k: InputEventKey) -> bool:
	match k.physical_keycode:
		OPEN_KEY:
			back()
		KEY_ESCAPE:
			set_view(&"page")
		KEY_ENTER, KEY_KP_ENTER, KEY_DOWN, KEY_TAB:
			typing = false
			row_index = 0
			_follow()
			queue_redraw()
		KEY_BACKSPACE:
			if search_text != "":
				search_text = search_text.substr(0, search_text.length() - 1)
				_rebuild()
				queue_redraw()
		_:
			if k.unicode >= 32 and k.unicode != 127 and search_text.length() < SEARCH_MAX:
				search_text += String.chr(k.unicode)
				row_index = 0
				scroll = 0
				_rebuild()
				queue_redraw()
	return true


## Every row of every page (built-in and registered), each tagged with the page and section it lives on. Built when the menu opens
## (a new page in the registry rebuilds it). Search and the favourites read it; the live value of a row is always asked of value_text.
func catalog() -> Array[Dictionary]:
	if _catalog.is_empty() or _catalog_tabs != tab_count():
		_catalog_tabs = tab_count()
		_catalog = []
		for slot: int in tab_count():
			var t: int = slot_tab(slot)
			for r: Dictionary in _build_all(t):
				r["tab"] = t
				r["page"] = tab_name(t)
				r["section"] = section_of_page(t)
				_catalog.append(r)
	return _catalog


func _row_in_catalog(id: StringName) -> Dictionary:
	for r: Dictionary in catalog():
		if r["id"] == id:
			return r
	return {}


## The rows whose label, description, id, page or section hold every word of the search text: a label that starts with the first
## word first, then labels that hold it, then the rest, each group in page order.
func search_rows(text: String) -> Array[Dictionary]:
	var terms: PackedStringArray = text.strip_edges().to_lower().split(" ", false)
	var first: Array[Dictionary] = []
	var second: Array[Dictionary] = []
	var third: Array[Dictionary] = []
	for r: Dictionary in catalog():
		var label: String = String(r["label"]).to_lower()
		var hay: String = "%s %s %s %s %s" % [label, String(r["desc"]).to_lower(), String(r["id"]).to_lower(), String(r["page"]).to_lower(), String(r["section"]).to_lower()]
		var ok: bool = true
		var in_label: bool = true
		for w: String in terms:
			if not hay.contains(w):
				ok = false
				break
			if not label.contains(w):
				in_label = false
		if not ok:
			continue
		if not terms.is_empty() and label.begins_with(terms[0]) and in_label:
			first.append(r)
		elif in_label:
			second.append(r)
		else:
			third.append(r)
	first.append_array(second)
	first.append_array(third)
	return first


func favourites() -> Array[StringName]:
	return _favs


func is_favourite(id: StringName) -> bool:
	return _favs.has(id)


func toggle_favourite(id: StringName) -> void:
	if id == &"" or id == &"advanced" or id == &"reset_tab":
		return
	if _favs.has(id):
		_favs.erase(id)
	else:
		_favs.append(id)
	_save_favs()
	var r: Dictionary = _row_in_catalog(id)
	warning = ("STARRED " if _favs.has(id) else "UN-STARRED ") + String(r.get("label", String(id).to_upper()))
	if view == &"fav":
		_rebuild()
	queue_redraw()


func toggle_favourite_current() -> void:
	toggle_favourite(StringName(String(current().get("id", ""))))


func _load_favs() -> void:
	if fav_store == null:
		fav_store = ConfigStore.new(FAV_PATH, GameSettings.live())  # not live (a tape, a capture, a test): in memory only
	_favs.clear()
	if fav_store.has_section_key("f2", "ids"):
		for v: Variant in (fav_store.get_config("f2", "ids", []) as Array):
			_favs.append(StringName(String(v)))
	else:
		_favs.append_array(DEFAULT_FAVS)


func _save_favs() -> void:
	var ids: Array = []
	for f: StringName in _favs:
		ids.append(String(f))
	fav_store.set_config("f2", "ids", ids)


## The starred rows that exist now (a star on a row that left the game is kept in the file but not shown), in the order starred.
func favourite_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _favs:
		var r: Dictionary = _row_in_catalog(id)
		if not r.is_empty():
			out.append(r)
	return out


## A click on a favourite chip: a toggle flips, an action runs, a choice steps forward, a number (or a read-only row) opens its page
## and picks the row.
func use_chip(i: int) -> void:
	var chips: Array[Dictionary] = chip_layout()
	if i < 0 or i >= chips.size():
		return
	var r: Dictionary = chips[i]["row"]
	var id: StringName = r["id"]
	match r["kind"]:
		&"toggle":
			set_value(id, not bool(value_of(id)))
		&"action":
			run_action(id)
		&"choice":
			var opts: Array = choices(id)
			if not opts.is_empty():
				set_value(id, opts[posmod(maxi(0, opts.find(value_of(id))) + 1, opts.size())])
		_:
			goto_row(id)
	_refresh_rows()


# ------------------------------------------------------------------ the search box and the favourites row
func bar_top() -> float:
	return PAGE_Y + PAGE_PITCH * float(tab_rows()) + 2.0


func search_rect() -> Rect2:
	return Rect2(PANEL.position.x + 8.0, bar_top(), SEARCH_W, BAR_H)


## The star in front of the chips: a click lists the starred rows as full rows.
func stars_rect() -> Rect2:
	var sr: Rect2 = search_rect()
	return Rect2(sr.end.x + 6.0, sr.position.y, 24.0, BAR_H)


func chip_text(r: Dictionary) -> String:
	var id: StringName = r["id"]
	var name_: String = String(CHEAT_SHORT.get(id, String(r["label"])))
	if name_.length() > 14:
		name_ = name_.substr(0, 14)
	if r["kind"] in [&"number", &"choice"]:
		name_ += " " + value_text(r)
	return name_


## The favourite chips that fit the row: [{"row": Dictionary, "rect": Rect2}], left to right; the rest are counted by chips_hidden().
func chip_layout() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var font: Font = DamageNumber.pixel_font()
	var x: float = stars_rect().end.x + 4.0
	var right: float = PANEL.end.x - 8.0
	_chips_hidden = 0
	var rows_: Array[Dictionary] = favourite_rows()
	for r: Dictionary in rows_:
		var w: float = ceilf(font.get_string_size(chip_text(r), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x) + CHIP_PAD
		if x + w > right:
			_chips_hidden = rows_.size() - out.size()
			break
		out.append({"row": r, "rect": Rect2(x, bar_top(), w, BAR_H)})
		x += w + 3.0
	return out


func chips_hidden() -> int:
	chip_layout()
	return _chips_hidden


func chip_at(pos: Vector2) -> int:
	var chips: Array[Dictionary] = chip_layout()
	for i: int in chips.size():
		if (chips[i]["rect"] as Rect2).has_point(pos):
			return i
	return -1


# ------------------------------------------------------------------ mouse
func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		mouse_move(mm.position, (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null:
		return
	cursor = mb.position
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_release()
		return
	click(mb.position, mb.button_index)
	accept_event()


## The pointer moved: only a highlight changes (and a slider follows while it is held). Nothing is picked or changed by hovering.
func mouse_move(pos: Vector2, left_down: bool = false) -> void:
	cursor = pos
	if _drag_row >= 0 and left_down:
		drag_to(pos)
		return
	hover_section = section_at(pos)
	hover_tab = tab_at(pos)
	hover_search = search_rect().has_point(pos)
	hover_stars = stars_rect().has_point(pos)
	hover_chip = chip_at(pos)
	var on_bar: bool = hover_search or hover_stars or hover_chip >= 0
	hover_row = row_at(pos) if hover_section < 0 and hover_tab < 0 and not on_bar else -1
	queue_redraw()


func mouse_release() -> void:
	_drag_row = -1


## A mouse click at a menu position (tests call it too): a section or a page button opens it; on a row the left button picks it and
## does it (a toggle flips, an action runs, the arrows step, the slider sets the number; the label of a number row only picks it),
## the right button steps back, the wheel scrolls the list and changes nothing else.
func click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_rows(-1 if button == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if button == MOUSE_BUTTON_LEFT:
		var s: int = section_at(pos)
		if s >= 0:
			set_section(F2Tunables.SECTIONS[s])
			return
		var t: int = tab_at(pos)
		if t >= 0:
			set_tab(t)
			return
		if search_rect().has_point(pos):
			start_search()
			return
		typing = false
		if stars_rect().has_point(pos):
			set_view(&"page" if view == &"fav" else &"fav")
			return
		var chip: int = chip_at(pos)
		if chip >= 0:
			use_chip(chip)
			return
	var hit: int = row_at(pos)
	if hit < 0:
		return
	row_index = hit
	var r: Dictionary = current()
	if button == MOUSE_BUTTON_LEFT and pos.x < row_rect(hit).position.x + STAR_W:
		toggle_favourite(StringName(String(r.get("id", ""))))  # the star at the left of the row
		queue_redraw()
		return
	var zone: StringName = MenuWidgets.zone(row_rect(hit), r["kind"], pos)
	match button:
		MOUSE_BUTTON_LEFT:
			match zone:
				&"left":
					step(-1)
				&"right":
					step(1)
				&"track":
					_drag_row = hit
					drag_to(pos)
				_:
					if r["kind"] != &"number":
						activate()
		MOUSE_BUTTON_RIGHT:
			if r["kind"] in [&"toggle", &"choice", &"number"]:
				step(-1)
	queue_redraw()


## The wheel: moves the window of rows on a long page. It never changes a value.
func scroll_rows(dir: int) -> void:
	scroll = clampi(scroll + dir, 0, max_scroll())
	hover_row = -1
	queue_redraw()


## [lo, hi, step] of a number row (a slider needs it), or [] when the row has no range.
func number_range(id: StringName) -> Array:
	if F2Tunables.has(id):
		var fr: Dictionary = F2Tunables.row(id)
		if fr.get("kind", &"") == &"number":
			return [float(fr["lo"]), float(fr["hi"]), float(fr["step"])]
		return []
	return NUMBERS.get(id, [])


## A slider drag at a mouse position: the number under the pointer, snapped to the row's step.
func drag_to(pos: Vector2) -> void:
	if _drag_row < 0 or _drag_row >= _rows.size():
		return
	var r: Dictionary = _rows[_drag_row]
	var n: Array = number_range(r["id"])
	if n.is_empty():
		return
	var v: float = MenuWidgets.slider_value(float(n[0]), float(n[1]), float(n[2]), MenuWidgets.ratio_at(row_rect(_drag_row), pos.x))
	if not is_equal_approx(v, float(value_of(r["id"]))):
		set_value(r["id"], v)
		_refresh_rows()


func _physics_process(_delta: float) -> void:
	_drive_tape()
	if is_open and typing and Engine.get_physics_frames() % 30 == 0:
		queue_redraw()  # the caret blinks
	_apply_cheats()
	if not is_open:
		_release_if_clear()
	if is_open and not Bridge.playing:
		_hold_repeat()
	if not is_open and (_cheats.get(&"input_overlay", false) or _cheats.get(&"frame_step", false) or _any_cheat()):
		queue_redraw()


## Held left/right/up/down repeat inside the menu: after 20 f, then every 4 f (pad and keyboard alike).
func _hold_repeat() -> void:
	for a: StringName in NAV_ACTIONS:
		if Input.is_action_pressed(a):
			var f: int = int(_held_f.get(a, 0)) + 1
			_held_f[a] = f
			if f > REPEAT_DELAY_F and (f - REPEAT_DELAY_F) % REPEAT_EVERY_F == 0:
				_nav(a)
		else:
			_held_f[a] = 0


## A tape can drive the menus for proofs: "menu_events": [[frame, "open"], [frame, "key:E"], [frame, "move_down"], ...].
## "open" toggles F2, "pause" toggles the Esc menu, "key:Escape" is a real Esc key; the mouse: "mouse:x,y" moves the pointer,
## "click:x,y" clicks, "rclick:x,y" right-clicks, "down:x,y" / "up:x,y" press and release the left button (a slider drag is
## down, mouse moves, up), "wheel:1" / "wheel:-1" turn the wheel at the last pointer position.
## The frame counts every physics frame since the tape started, paused ones included (Bridge.frame stops in a pause).
func _drive_tape() -> void:
	if not Bridge.playing:
		tape_frame = -1
		return
	tape_frame += 1
	if not Bridge.tape.has("menu_events"):
		return
	for ev: Array in (Bridge.tape["menu_events"] as Array):
		if int(ev[0]) != tape_frame:
			continue
		var what: String = String(ev[1])
		if what == "open":
			toggle()
		elif what == "pause":
			set_pause_open(not pause_menu.is_open)
		elif what.begins_with("key:"):
			var e: InputEventKey = InputEventKey.new()
			e.physical_keycode = OS.find_keycode_from_string(what.substr(4))
			e.pressed = true
			_handle(e)
		elif what.begins_with("search:"):
			set_search(what.substr(7))  # a proof tape: the search box filled in
		elif what == "star":
			toggle_favourite_current()
		elif what == "stars":
			set_view(&"fav")
		elif what.begins_with("goto:"):
			goto_row(StringName(what.substr(5)))
		elif ":" in what and what.get_slice(":", 0) in ["mouse", "click", "rclick", "down", "up", "wheel"]:
			mouse_command(what.get_slice(":", 0), what.get_slice(":", 1))
		else:
			var a: InputEventAction = InputEventAction.new()
			a.action = StringName(what)
			a.pressed = true
			_handle(a)
		# Bridge writes no rows while the game is paused, so the log says what the menu shows itself: one event per menu
		# event, stamped with the tape frame that counts paused frames (= the video frame of a capture). Filmstrips of a
		# capture that pauses label from these, never from row counts.
		var cur: Dictionary = current() if is_open else (pause_menu.current() if pause_menu.is_open else {})
		Bridge.event(&"menu", {"tf": tape_frame, "did": what, "open": is_open, "pause": pause_menu.is_open,
			"tab": tab_title(tab) if is_open else "", "section": current_section() if is_open else "",
			"row": String(cur.get("id", "")), "warning": warning})


## One tape mouse command (see _drive_tape) sent to whichever menu is up, through the same code the real mouse uses.
func mouse_command(kind: String, arg: String) -> void:
	var pos: Vector2 = cursor
	if kind != "wheel":
		var xy: PackedStringArray = arg.split(",")
		pos = Vector2(float(xy[0]), float(xy[1]))
	var target: Control = pause_menu if pause_menu.is_open else (self if is_open else null)
	if target == null:
		return
	var ev: InputEvent = null
	match kind:
		"mouse":
			var mm: InputEventMouseMotion = InputEventMouseMotion.new()
			mm.position = pos
			mm.button_mask = MOUSE_BUTTON_MASK_LEFT if _any_drag() else 0
			ev = mm
		"wheel":
			var w: InputEventMouseButton = InputEventMouseButton.new()
			w.position = pos
			w.button_index = MOUSE_BUTTON_WHEEL_DOWN if int(arg) > 0 else MOUSE_BUTTON_WHEEL_UP
			w.pressed = true
			ev = w
		_:
			var b: InputEventMouseButton = InputEventMouseButton.new()
			b.position = pos
			b.button_index = MOUSE_BUTTON_RIGHT if kind == "rclick" else MOUSE_BUTTON_LEFT
			b.pressed = kind != "up"
			ev = b
			if kind == "click" or kind == "rclick":
				target._gui_input(ev)
				var up: InputEventMouseButton = b.duplicate() as InputEventMouseButton
				up.pressed = false
				ev = up
	target._gui_input(ev)


func _any_drag() -> bool:
	return _drag_row >= 0 or (pause_menu != null and pause_menu.is_dragging())


# ------------------------------------------------------------------ rows
func _row(id: StringName, kind: StringName, extra: Dictionary = {}) -> Dictionary:
	var info: Array = STATIC_INFO.get(id, [String(id).to_upper(), ""])
	var r: Dictionary = {"id": id, "kind": kind, "label": info[0], "desc": info[1]}
	r.merge(extra, true)
	return r


## Every row of one page (no ADVANCED / RESET TAB rows yet), from the live game. Rows judged rare carry "adv": true.
func _build_all(t: int) -> Array[Dictionary]:
	_find_hero()
	var out: Array[Dictionary] = []
	if t >= REG_BASE and t - REG_BASE < registered_tabs().size() and registered_tabs()[t - REG_BASE] == HeroHud.KEYS_TAB:
		HeroHud.register_keys_tab()  # the key list shows what the keys are NOW (rebinding)
	match t:
		0:
			out.append(_row(&"preset", &"choice"))
			for key: StringName in TUNING_KEYS:
				out.append(_row(key, &"number"))
			for key: StringName in FX_ROWS:
				out.append(_row(key, &"toggle" if key == &"fx_dust_turn" else &"number", {"adv": true}))
			out.append(_row(&"f1_panel", &"action"))
			out.append(_row(&"save_preset", &"action"))
		1:
			out.append(_row(&"slot_a", &"choice"))
			out.append(_row(&"tier", &"choice"))
			for ty: StringName in HeroCombat.shown_types():
				var rid: StringName = StringName("repeat_" + String(ty))
				out.append(_row(rid, &"toggle" if _type_built(ty) and _has_option(rid) else &"planned"))
			if not HeroCombat.showcase_only:
				out.append(_row(&"bow_hold_to_charge", &"choice" if _has_option(&"bow_hold_to_charge") else &"planned"))
			if not R61Scope.menu():  # R61F (N23): no AWAKENED row (the white-hair look) with R61 MENU ON
				out.append(_row(&"awakened", &"toggle"))
		2:
			for id: StringName in RelicSet.IDS:
				var built: bool = RelicSet.INFO[id]["built"]
				out.append({"id": id, "kind": &"toggle" if built else &"planned", "label": RelicSet.INFO[id]["name"],
					"desc": RelicSet.INFO[id]["blurb"], "group": &"relic"})
			for a: Array in ACCESSORIES:
				var aid: StringName = a[0]
				out.append({"id": aid, "kind": &"toggle" if _has_option(aid) else &"planned", "label": a[1],
					"desc": a[2], "group": &"accessory"})
		3:
			out.append(_row(&"god", &"toggle"))
			out.append(_row(&"infinite_mana", &"toggle" if _has_option(&"infinite_mana") else &"planned"))
			out.append(_row(&"refill_hp", &"action"))
			out.append(_row(&"no_cooldowns", &"toggle"))
			out.append(_row(&"show_hitboxes", &"toggle"))
			out.append(_row(&"input_overlay", &"toggle"))
			out.append(_row(&"aim_debug", &"toggle"))
			out.append(_row(&"frame_step", &"toggle"))
		4:
			out.append(_row(&"go_movement" if _in_combat_lab() else &"go_combat", &"action"))
			for rm: Array in ROOMS:
				out.append({"id": rm[0], "kind": &"action", "label": rm[1], "desc": "go to: " + String(rm[3]), "scene": rm[2]})
			out.append(_row(&"reset_dummies", &"action"))
			out.append(_row(&"reset_room", &"action"))
			for s: Array in STRIPS:
				out.append({"id": s[0], "kind": &"action", "label": s[1], "desc": "teleport: " + String(s[3]), "col": s[2]})
	if t >= REG_BASE and t - REG_BASE < registered_tabs().size():
		for fr: Variant in F2Tunables.rows(registered_tabs()[t - REG_BASE]):
			var f2: Dictionary = fr
			out.append({"id": f2["id"], "kind": f2["kind"], "label": f2["label"], "desc": f2["desc"], "group": &"f2",
				"adv": F2Tunables.is_advanced(f2["id"])})
	for r: Dictionary in out:
		if r["id"] in ADVANCED_BUILTIN:
			r["adv"] = true
	return out


## Rebuilds the current page from the live game (values change from outside too: tapes, F3, keys 1-4): the data rows (at most
## MAX_ROWS; rare ones, planned ones and the tail past MAX_ROWS go under ADVANCED), the ADVANCED row, the advanced rows when it is open, and RESET TAB.
func _rebuild() -> void:
	if tab >= REG_BASE and tab - REG_BASE >= registered_tabs().size():
		tab = 0  # the registry shrank under an open registered tab: back to the first tab
	if view != &"page":
		_rebuild_view()
		return
	_all_rows = _build_all(tab)
	var cap: int = 100000 if tab in UNCAPPED_TABS else MAX_ROWS
	var data: Array[Dictionary] = []
	var rare: Array[Dictionary] = []
	for r: Dictionary in _all_rows:
		if bool(r.get("adv", false)) or r["kind"] == &"planned":
			rare.append(r)
		else:
			data.append(r)
	if data.size() > cap:
		var tail: Array[Dictionary] = data.slice(cap)
		data = data.slice(0, cap)
		tail.append_array(rare)
		rare = tail
	_rows = data
	for r: Dictionary in rare:
		r["rare"] = true
	if not rare.is_empty():
		_rows.append(_row(&"advanced", &"action"))
		if bool(_adv_open.get(tab, false)):
			_rows.append_array(rare)
	_rows.append(_row(&"reset_tab", &"action"))
	_adv_count = rare.size()
	for r: Dictionary in _all_rows:
		r["value"] = value_text(r)
	for r: Dictionary in _rows:
		r["value"] = value_text(r)
	row_index = clampi(row_index, 0, maxi(0, _rows.size() - 1))
	scroll = clampi(scroll, 0, max_scroll())


## The search results or the starred rows as the page: copies of the catalog rows with live values, no ADVANCED and no RESET TAB.
func _rebuild_view() -> void:
	var src: Array[Dictionary] = search_rows(search_text) if view == &"search" else favourite_rows()
	var out: Array[Dictionary] = []
	for r: Dictionary in src:
		var c: Dictionary = r.duplicate()
		c["rare"] = false
		c["value"] = value_text(c)
		out.append(c)
	_all_rows = out
	_rows = out
	_adv_count = 0
	row_index = clampi(row_index, 0, maxi(0, _rows.size() - 1))
	scroll = clampi(scroll, 0, max_scroll())


## The rows on the current page (data rows, ADVANCED, the advanced rows when open, RESET TAB). Tests read them.
func rows() -> Array[Dictionary]:
	if _rows.is_empty() and not _rebuilding:
		_rebuilding = true  # a search with no match leaves no rows: rebuilding asks max_scroll(), which asks rows() again
		_rebuild()
		_rebuilding = false
	return _rows


## Every row of the current page, advanced ones included, without the two system rows.
func all_rows() -> Array[Dictionary]:
	if _rows.is_empty():
		_rebuild()
	return _all_rows


func current() -> Dictionary:
	var rs: Array[Dictionary] = rows()
	return rs[row_index] if row_index < rs.size() else {}


func _index_of(id: StringName) -> int:
	for i: int in _rows.size():
		if _rows[i]["id"] == id:
			return i
	return 0


## The tab a row id lives on (tests and the tape header use it), -1 when unknown. Advanced rows count.
func tab_of(id: StringName) -> int:
	var all_tabs: Array[int] = []
	for t: int in TABS.size():
		all_tabs.append(t)
	for k: int in registered_tabs().size():
		all_tabs.append(REG_BASE + k)
	for t: int in all_tabs:
		for r: Dictionary in _build_all(t):
			if r["id"] == id:
				return t
	return -1


## Opens the page a row is on, expands ADVANCED when the row is under it and selects the row. False when no page has it.
func goto_row(id: StringName) -> bool:
	var t: int = tab_of(id)
	if t < 0:
		return false
	if t != tab or view != &"page":
		set_tab(t)
	_rebuild()
	var i: int = _index_of(id)
	if _rows[i]["id"] != id:
		_adv_open[tab] = true
		_rebuild()
		i = _index_of(id)
	row_index = i
	_follow()
	queue_redraw()
	return _rows[i]["id"] == id


func move_row(dir: int) -> void:
	if _rows.is_empty():
		_rebuild()
	if _rows.is_empty():
		return
	row_index = posmod(row_index + dir, _rows.size())
	warning = ""
	_follow()
	queue_redraw()


## Left/right: toggles flip, choices cycle, numbers step; actions only run on activate.
func step(dir: int) -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	match r["kind"]:
		&"toggle":
			set_value(r["id"], not bool(value_of(r["id"])))
		&"choice":
			var opts: Array = choices(r["id"])
			if not opts.is_empty():
				var cur: int = maxi(0, opts.find(value_of(r["id"])))
				set_value(r["id"], opts[posmod(cur + dir, opts.size())])
		&"number":
			if F2Tunables.has(r["id"]):
				F2Tunables.step(r["id"], dir)
				changed.emit(r["id"])
				_refresh_rows()
				return
			var n: Array = NUMBERS[r["id"]]
			var v: float = clampf(float(value_of(r["id"])) + float(n[2]) * float(dir), float(n[0]), float(n[1]))
			set_value(r["id"], snappedf(v, float(n[2])) if float(n[2]) < 1.0 else roundf(v))
	_refresh_rows()


## Jump / attack / Enter / left click: actions run, everything else steps forward.
func activate() -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	match r["kind"]:
		&"action":
			run_action(r["id"])
		&"planned":
			pass
		_:
			step(1)
			return
	_refresh_rows()


## R / pad Y: the row back to its default.
func reset_row() -> void:
	var r: Dictionary = current()
	if r.is_empty():
		return
	match r["kind"]:
		&"toggle", &"choice", &"number":
			set_value(r["id"], default_of(r["id"]))
		&"action":
			if r["id"] == &"reset_tab":
				reset_tab()
	_refresh_rows()


## Every row of this page back to its default, the advanced ones too.
func reset_tab() -> void:
	for r: Dictionary in all_rows():
		if r["kind"] in [&"toggle", &"choice", &"number"]:
			set_value(r["id"], default_of(r["id"]))
	_refresh_rows()


func _refresh_rows() -> void:
	var keep: int = row_index
	_rebuild()
	row_index = clampi(keep, 0, maxi(0, _rows.size() - 1))
	_follow()
	queue_redraw()


# ------------------------------------------------------------------ values
func choices(id: StringName) -> Array:
	match id:
		&"preset":
			return Array(Hero.PRESETS)
		&"slot_a", &"slot_b":
			var out: Array = []
			for t: StringName in HeroCombat.shown_types():
				if _type_built(t):
					out.append(t)
			return out
		&"tier":
			return [1, 2]
		&"bow_hold_to_charge":
			return [false, true]
	return []


func value_of(id: StringName) -> Variant:
	if F2Tunables.has(id):
		return F2Tunables.value(id)
	if id in TUNING_KEYS:
		return hero.tuning.get(id) if hero != null and hero.tuning != null else default_of(id)
	if GameSettings.DEFAULTS.has(id):
		return GameSettings.value(id)
	if _cheats.has(id):
		return _cheats[id]
	if id in RelicSet.IDS:
		return hero != null and hero.relics.has(id)
	match id:
		&"preset":
			return hero.preset_id if hero != null else Hero.DEFAULT_PRESET
		&"slot_a", &"slot_b":
			return _slot_type(&"a" if id == &"slot_a" else &"b")
		&"tier":
			return _tier()
		&"awakened":
			return hero != null and hero.awakened
	if _has_option(id):
		return bool(hero.combat.call(&"get_option", id))
	return default_of(id)


func default_of(id: StringName) -> Variant:
	if F2Tunables.has(id):
		return F2Tunables.row(id)["default"]
	if id in TUNING_KEYS:
		var p: TuningData = _preset_res(hero.preset_id if hero != null else Hero.DEFAULT_PRESET)
		return p.get(id) if p != null else 0
	if GameSettings.DEFAULTS.has(id):
		return GameSettings.default_value(id)
	match id:
		&"preset":
			return Hero.DEFAULT_PRESET
		&"slot_a":
			return &"ferrum"
		&"slot_b":
			return HeroCombat.default_slot_b()
		&"tier":
			return 1
	if String(id).begins_with("repeat_"):
		return GameSettings.hold_to_repeat()
	if id in RelicSet.IDS:
		return RelicSet.live_default(id)  # Day 02: the Leviathan Line starts ON in the labs (live play), so ON is not "(CHANGED)"
	return false


func is_default(id: StringName) -> bool:
	var v: Variant = value_of(id)
	var d: Variant = default_of(id)
	if v is float or d is float:
		return is_equal_approx(float(v), float(d))
	return v == d


## Sets one value (a row, a tape header, the saved file). Unknown or unbuilt ids are ignored with a warning.
func set_value(id: StringName, v: Variant, save: bool = true) -> void:
	_find_hero()
	if F2Tunables.has(id):
		F2Tunables.set_value(id, v)  # saved by F2Tunables itself (user://f2_tunables.cfg)
		changed.emit(id)
		return
	if id in TUNING_KEYS:
		if hero == null:
			return
		if typeof(hero.tuning.get(id)) == TYPE_INT:
			hero.tuning.set(id, int(round(float(v))))
		else:
			hero.tuning.set(id, float(v))
		hero.tuning.derive()
		Events.tuning_changed.emit()
	elif GameSettings.DEFAULTS.has(id):
		GameSettings.set_value(id, v)
		if id == &"hold_repeat":
			for t: StringName in TYPES:
				_set_option(StringName("repeat_" + String(t)), bool(v))
		save = false  # GameSettings saves its own file
	elif _cheats.has(id):
		_cheats[id] = bool(v)
		_on_cheat(id)
	elif id in RelicSet.IDS:
		if hero != null and RelicSet.INFO[id]["built"]:
			hero.relics.set_on(id, bool(v))
	else:
		match id:
			&"preset":
				if hero != null and String(v) in Hero.PRESETS and hero.preset_id != String(v):
					hero.load_preset(String(v))
			&"slot_a", &"slot_b":
				var slot: StringName = &"a" if id == &"slot_a" else &"b"
				if not _combat_has(&"set_slot"):
					return
				hero.combat.set_slot(slot, StringName(String(v)))
			&"tier":
				if not _combat_has(&"set_tier"):
					return
				hero.combat.set_tier(int(v))
			&"awakened":
				if hero == null:
					return
				hero.awakened = bool(v)
			_:
				if not _has_option(id):
					push_warning("PlaytestMenu: '%s' is not built or unknown" % id)
					return
				_set_option(id, bool(v))
	changed.emit(id)
	if save:
		_save(id)
	_publish()


func toggle_awakened() -> void:
	set_value(&"awakened", not bool(value_of(&"awakened")))
	if is_open:
		_refresh_rows()


## Display text of a row's value.
func value_text(r: Dictionary) -> String:
	var id: StringName = r["id"]
	match r["kind"]:
		&"planned":
			return "PLANNED"
		&"action":
			if id == &"advanced":
				return "HIDE <" if bool(_adv_open.get(tab, false)) else "%d MORE >" % _adv_count
			return ">" if id != &"reset_tab" else ""
		&"toggle":
			return "ON" if bool(value_of(id)) else "OFF"
	if F2Tunables.has(id):
		return F2Tunables.value_text(id)
	var v: Variant = value_of(id)
	match id:
		&"preset":
			return PRESET_NAMES.get(String(v), String(v).to_upper())
		&"slot_a", &"slot_b":
			if not _combat_has(&"set_slot"):
				return "n/a"
			return TYPE_NAMES.get(StringName(String(v)), "?")
		&"tier":
			return str(v) if _combat_has(&"set_tier") else "n/a"
		&"bow_hold_to_charge":
			return "CHARGE" if bool(v) else "REPEAT"
		&"window_scale":
			return "x%d  %dx%d" % [int(v), 640 * int(v), 360 * int(v)]
		&"run_speed_px_s":
			return "%d" % roundi(float(v))
		&"ground_accel_px_s2", &"ground_friction_px_s2":
			var run: float = maxf(1.0, float(value_of(&"run_speed_px_s")))
			return "%d  %d f" % [roundi(float(v)), ceili(run / maxf(1.0, float(v)) * 60.0 - 0.001)]
		&"fh_height_bodies":
			var body: float = hero.tuning.body_px if hero != null else 48.0
			return "%.0f px" % (float(v) * body)
		&"frames_to_max_fall":
			return "%d f  %d px/s" % [int(v), roundi(hero.tuning.max_fall) if hero != null else 0]
		&"master", &"music", &"sfx", &"shake", &"hitstop":
			return "%d%%" % roundi(float(v) * 100.0)
	if id in FX_ROWS:
		return _fx_text(id, v)
	if v is float:
		return "%.2f" % float(v)
	return str(v).to_upper()


## A speed-juice number in words: whole numbers with their unit, a count of 0 as OFF.
func _fx_text(id: StringName, v: Variant) -> String:
	var n: int = roundi(float(v))
	match id:
		&"fx_run_speed_pct":
			return "%d%%" % n
		&"fx_run_gap_f", &"fx_run_life_f":
			return "%d f" % n
		&"fx_dash_streak_len":
			return "%d px" % n
		&"fx_dash_streak_f":
			return "OFF" if n <= 0 else "%d f" % n
	return "OFF" if n <= 0 else "%d" % n


## Colour of a row's value: ON gold, OFF soft, a weapon its own school colour, a planned or unusable row dim.
func value_color(r: Dictionary) -> Color:
	match r["kind"]:
		&"planned":
			return DIM
		&"toggle":
			return GOLD if String(r.get("value", value_text(r))) == "ON" else SOFT
	if r["id"] in [&"slot_a", &"slot_b"]:
		var txt: String = String(r.get("value", value_text(r)))
		if txt == "n/a":
			return DIM
		return SCHOOL_COLOR.get(StringName(txt.to_lower()), CREAM)
	if String(r.get("value", "")) == "n/a":
		return DIM
	return CREAM


## The ids that differ from their defaults: {id: value} (Bridge headers and tape recordings carry this, so an F9 tape
## replays with the same weapons, relics, accessories and cheats). Every menu value except Options (the player's own
## settings) and the preset (the tape header's "preset" key carries that).
func changes() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in _cheats:
		if _cheats[id]:
			out[String(id)] = true
	if hero == null:
		return out
	for id: StringName in TUNING_KEYS:
		if not is_default(id):
			out[String(id)] = value_of(id)
	var ids: Array[StringName] = []
	if _combat_has(&"set_slot"):
		ids.append_array([&"slot_a", &"slot_b"])
	if _combat_has(&"set_tier"):
		ids.append(&"tier")
	ids.append(&"awakened")
	for t: StringName in TYPES:
		ids.append(StringName("repeat_" + String(t)))
	ids.append_array([&"bow_hold_to_charge", &"infinite_mana"])
	for id: StringName in RelicSet.IDS:
		if RelicSet.INFO[id]["built"]:
			ids.append(id)
	for a: Array in ACCESSORIES:
		ids.append(a[0] as StringName)
	for id: StringName in ids:
		var optional: bool = not (id in [&"slot_a", &"slot_b", &"tier", &"awakened"] or id in RelicSet.IDS)
		if optional and not _has_option(id):
			continue
		if is_default(id):
			continue
		var v: Variant = value_of(id)
		out[String(id)] = String(v) if v is StringName else v
	return out


func _publish() -> void:
	if "playtest" in Bridge:
		Bridge.set(&"playtest", changes())


# ------------------------------------------------------------------ saving, tape headers
func _save(id: StringName) -> void:
	if store == null or id in NO_SAVE:
		return
	var v: Variant = value_of(id)
	store.set_config("playtest", String(id), v)


func _load_saved() -> void:
	if store == null or not store.persist:
		return
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N8 / N23): a saved "awakened" is turned OFF once (with the TEST MODE reset); with the main menu's CHEATS / LAB toggle OFF no saved lab value applies: a player plays the plain game
		if Loadout.r61_test_reset and store.has_section_key("playtest", "awakened"):
			store.set_config("playtest", "awakened", false)
			Loadout.r61_test_reset = false
		if not Loadout.test_mode:
			r61_skipped_saved = store.get_section_keys("playtest").size()
			return
	# R61F end
	var keys: PackedStringArray = store.get_section_keys("playtest")
	# the preset first, so the tuning values saved after it land on the right preset
	var ordered: Array[String] = []
	if keys.has("preset"):
		ordered.append("preset")
	for k: String in keys:
		if k != "preset" and not (StringName(k) in NO_SAVE):  # a file written before NO_SAVE may still hold frame_step
			ordered.append(k)
	for k: String in ordered:
		set_value(StringName(k), store.get_config("playtest", k), false)


## HOLD TO REPEAT (Options) is the default of every weapon's repeat row: a weapon with no saved or taped value of its own
## takes it at launch and after a scene change (HeroCombat starts every repeat_<type> on).
func _sync_repeat_options() -> void:
	var taped: Dictionary = {}
	if Bridge.playing and Bridge.tape.has("playtest"):
		taped = Bridge.tape["playtest"] as Dictionary
	for t: StringName in TYPES:
		var rid: StringName = StringName("repeat_" + String(t))
		if not _has_option(rid) or taped.has(String(rid)):
			continue
		if store != null and store.persist and store.has_section_key("playtest", String(rid)):
			continue
		_set_option(rid, GameSettings.hold_to_repeat())


## A tape header {"playtest": {"god": true, "slot_a": "sagitta"}} sets those values for the run (never saved).
func _apply_tape_values() -> void:
	if _applied_tape or not Bridge.playing or not Bridge.tape.has("playtest"):
		return
	_applied_tape = true
	apply_values(Bridge.tape["playtest"] as Dictionary)


func apply_values(values: Dictionary) -> void:
	if values.has("preset"):
		set_value(&"preset", values["preset"], false)
	for k: Variant in values.keys():
		if String(k) != "preset":
			set_value(StringName(String(k)), values[k], false)


# ------------------------------------------------------------------ actions
func run_action(id: StringName) -> void:
	match id:
		&"reset_tab":
			reset_tab()
		&"f1_panel":
			var panel: Node = _find_tuning_panel()
			set_open(false)
			if panel != null:
				(panel as CanvasItem).visible = true
				(panel as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		&"save_preset":
			warning = "SAVED " + save_preset().get_file().to_upper()
		&"refill_hp":
			if hero != null:
				hero.hp = hero.max_hp
				if hero.combat != null and "mana" in hero.combat:
					hero.combat.mana = hero.combat.mana_max
		&"go_combat":
			_change_scene(COMBAT_LAB)
		&"go_movement":
			_change_scene(MOVEMENT_LAB)
		&"reset_dummies":
			reset_dummies()
		&"reset_room":
			pause_ctl.resume()
			get_tree().reload_current_scene()
		&"advanced":
			_adv_open[tab] = not bool(_adv_open.get(tab, false))
			_rebuild()
			_follow()
		_:
			for rm: Array in ROOMS:
				if rm[0] == id:
					if ResourceLoader.exists(String(rm[2])):
						GameState.door_arrival = &""  # not through a door: the room's own start
						_change_scene(String(rm[2]))
					return
			for s: Array in STRIPS:
				if s[0] == id:
					teleport(int(s[2]))
					return
	changed.emit(id)


## Writes the hero's live tuning as a new preset file (user:// always, res://data/tuning/presets/ in the editor build).
func save_preset() -> String:
	if hero == null:
		return ""
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var copy: TuningData = hero.tuning.duplicate() as TuningData
	var paths: Array[String] = ["user://presets/hero_%s.tres" % stamp]
	if not OS.has_feature("template") and GameSettings.live():
		paths.append("res://data/tuning/presets/hero_%s.tres" % stamp)
	var last: String = ""
	for path: String in paths:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if ResourceSaver.save(copy, path) == OK:
			last = path
	return last


## The hero to a movement-lab strip column (standing on the floor under it). From another room: go there first.
func teleport(col: int) -> void:
	if _in_combat_lab() or not _in_movement_lab():
		pending_teleport = Vector2(float(col * 16 + 8), strip_floor_y(col))
		_change_scene(MOVEMENT_LAB)
		return
	_place(Vector2(float(col * 16 + 8), strip_floor_y(col)))


func _place(pos: Vector2) -> void:
	if hero == null:
		return
	if hero.grapple != null and hero.grapple.phase != Grapple.PHASE_NONE:
		var latched: bool = hero.state == &"grapple"
		hero.grapple.cancel(&"teleport")
		if latched:
			hero.leave_grapple()
	hero.global_position = pos
	hero.velocity = Vector2.ZERO
	hero.last_safe_pos = pos
	hero.set_state(&"idle")
	Events.hero_respawned.emit(pos)  # the room's camera snaps to the hero (as the F1 panel's respawn does)


func _place_pending_teleport() -> void:
	if pending_teleport == Vector2.INF or not _in_movement_lab():
		return
	var p: Vector2 = pending_teleport
	pending_teleport = Vector2.INF
	_place.call_deferred(p)


## The top of the lowest floor under a map column with 3 free tiles above it (rooms/test/movement_lab_map.txt).
func strip_floor_y(col: int) -> float:
	if _floor_cache.has(col):
		return _floor_cache[col]
	var y: float = 448.0
	var f: FileAccess = FileAccess.open(LAB_MAP, FileAccess.READ)
	if f != null:
		var lines: PackedStringArray = f.get_as_text().strip_edges().split("\n")
		for r: int in range(3, lines.size()):
			if col >= lines[r].length():
				continue
			var c: String = lines[r][col]
			if (c == "#" or c == "-") and _free(lines, r - 1, col) and _free(lines, r - 2, col) and _free(lines, r - 3, col):
				y = float(r * 16)
	_floor_cache[col] = y
	return y


func _free(lines: PackedStringArray, r: int, col: int) -> bool:
	return col < lines[r].length() and not (lines[r][col] in ["#", "-", "X", "^"])


func reset_dummies() -> void:
	for d: Node in get_tree().get_nodes_in_group(&"dummies"):
		if d.has_method(&"reset"):
			d.call(&"reset")
		elif "health" in d:
			var h: Object = d.get(&"health")
			if h != null and "hp" in h and "max_hp" in h:
				h.set(&"hp", h.get(&"max_hp"))


func _change_scene(path: String) -> void:
	set_open(false)
	pause_ctl.resume()
	get_tree().change_scene_to_file(path)


func _in_combat_lab() -> bool:
	var s: Node = get_tree().current_scene if is_inside_tree() else null
	return s != null and s.scene_file_path == COMBAT_LAB


func _in_movement_lab() -> bool:
	var s: Node = get_tree().current_scene if is_inside_tree() else null
	return s != null and s.scene_file_path == MOVEMENT_LAB


func _find_tuning_panel() -> Node:
	if get_parent() == null:
		return null
	for c: Node in get_parent().get_children():
		if c is TuningPanel:
			return c
	return null


# ------------------------------------------------------------------ cheats
func _on_cheat(id: StringName) -> void:
	match id:
		&"god":
			if hero != null:
				hero.invulnerable = _cheats[id]
		&"no_cooldowns":
			if hero != null and not _cheats[id]:
				var p: TuningData = _preset_res(hero.preset_id)
				if p != null:
					hero.tuning.dash_cd_f = p.dash_cd_f
					hero.tuning.grapple_cd_f = p.grapple_cd_f
			if _has_option(&"no_cooldowns"):
				_set_option(&"no_cooldowns", _cheats[id])
		&"show_hitboxes":
			if _cheats[id] and not is_instance_valid(_overlay) and is_inside_tree():
				_overlay = HitboxOverlay.new()
				_overlay.name = "HitboxOverlay"
				var world: Node = hero.get_parent() if hero != null else get_tree().current_scene
				_overlay.root = world
				world.add_child(_overlay)
			elif not _cheats[id] and is_instance_valid(_overlay):
				_overlay.queue_free()
				_overlay = null
		&"aim_debug":
			if _cheats[id] and not is_instance_valid(_aim_overlay) and is_inside_tree() and hero != null:
				_aim_overlay = AimOverlay.new()
				_aim_overlay.name = "AimOverlay"
				_aim_overlay.hero = hero
				(hero.get_parent() if hero.get_parent() != null else get_tree().current_scene).add_child(_aim_overlay)
			elif not _cheats[id] and is_instance_valid(_aim_overlay):
				_aim_overlay.queue_free()
				_aim_overlay = null
		&"frame_step":
			if not _cheats[id] and not is_open and pause_ctl.paused_by_us:
				pause_ctl.resume()


## Every tick (paused or not): the cheats that other systems could undo stay applied.
func _apply_cheats() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if _cheats.get(&"god", false) and not hero.invulnerable:
		hero.invulnerable = true
	if _cheats.get(&"god", false) and hero.hp < hero.max_hp:
		hero.hp = hero.max_hp
	if _cheats.get(&"no_cooldowns", false) and hero.tuning != null:
		hero.tuning.dash_cd_f = 0
		hero.tuning.grapple_cd_f = 0


func _any_cheat() -> bool:
	for id: StringName in _cheats:
		if _cheats[id]:
			return true
	return false


# ------------------------------------------------------------------ the combat side (guarded)
func _combat_has(method: StringName) -> bool:
	return hero != null and hero.combat != null and hero.combat.has_method(method)


## A playtest option HeroCombat can set: one of its `options`, or a BUILT accessory of its AccessorySet
## (combat.accessories.is_built(id); set_option / get_option route those to the set).
func _has_option(id: StringName) -> bool:
	if not _combat_has(&"set_option") or not _combat_has(&"get_option"):
		return false
	var opts: Variant = hero.combat.get(&"options")
	if opts is Dictionary and (opts as Dictionary).has(id):
		return true
	var acc: Variant = hero.combat.get(&"accessories") if "accessories" in hero.combat else null
	return acc is Object and (acc as Object).has_method(&"is_built") and bool((acc as Object).call(&"is_built", id))


func _set_option(id: StringName, v: bool) -> void:
	if _has_option(id):
		hero.combat.call(&"set_option", id, v)


## A weapon type is built when HeroCombat loaded an attack move for it (Umbra shows up when builder 3 adds its moves).
func _type_built(t: StringName) -> bool:
	if t != &"umbra":
		return true
	if hero == null or hero.combat == null or not ("attacks" in hero.combat):
		return false
	for d: Variant in (hero.combat.get(&"attacks") as Dictionary).values():
		var ad: AttackData = d as AttackData
		if ad != null and ad.type == t and ad.input_kind != &"parry":
			return true
	return false


func _slot_type(slot: StringName) -> StringName:
	if hero == null or hero.combat == null:
		return &"ferrum"
	var slots: Variant = hero.combat.get(&"slots")
	if slots is Dictionary:
		return StringName((slots as Dictionary).get(slot, &"ferrum"))
	return &"ferrum"


func _tier() -> int:
	if hero == null or hero.combat == null:
		return 1
	var t: Variant = hero.combat.get(&"tier")
	return int(t) if t != null else 1


func _preset_res(id: String) -> TuningData:
	if not _preset_cache.has(id):
		var res: TuningData = load(Hero.PRESET_DIR + id + ".tres") as TuningData
		if res != null:
			res = res.duplicate() as TuningData
			res.derive()
		_preset_cache[id] = res
	return _preset_cache[id]


# ------------------------------------------------------------------ layout
## One column (Run 03 B1: no second column; a page past VIEW_ROWS rows scrolls).
func columns() -> int:
	return 1


## Rows on screen at once.
func per_column() -> int:
	return mini(rows().size(), VIEW_ROWS)


func max_scroll() -> int:
	return maxi(0, rows().size() - VIEW_ROWS)


## Keeps the selected row inside the window of VIEW_ROWS rows.
func _follow() -> void:
	if row_index < scroll:
		scroll = row_index
	elif row_index >= scroll + VIEW_ROWS:
		scroll = row_index - VIEW_ROWS + 1
	scroll = clampi(scroll, 0, max_scroll())


## The section strip: six equal buttons.
func section_rect(i: int) -> Rect2:
	var w: float = floorf((PANEL.size.x - 16.0) / float(F2Tunables.SECTIONS.size()))
	return Rect2(PANEL.position.x + 8.0 + w * float(i), SECTION_Y, w - 4.0, SECTION_H)


func section_at(pos: Vector2) -> int:
	for i: int in F2Tunables.SECTIONS.size():
		if section_rect(i).has_point(pos):
			return i
	return -1


## The page strip of the current section: a button as wide as its name, left to right, wrapping onto a second row when the panel
## is full. Cached until the section or its pages change.
func _page_layout() -> void:
	var sec: String = current_section()
	var pages: Array[int] = pages_in(sec)
	var key: String = sec
	for t: int in pages:
		key += "|%d%s" % [t, tab_name(t)]
	if key == _layout_key:
		return
	_layout_key = key
	_layout.clear()
	var font: Font = DamageNumber.pixel_font()
	var x: float = PANEL.position.x + 8.0
	var right: float = PANEL.end.x - 8.0
	var row: int = 0
	for t: int in pages:
		var w: float = ceilf(font.get_string_size(tab_name(t), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x) + PAGE_PAD
		if x + w > right and x > PANEL.position.x + 8.0:
			x = PANEL.position.x + 8.0
			row += 1
		_layout[t] = Rect2(x, PAGE_Y + PAGE_PITCH * float(row), w, PAGE_H)
		x += w + PAGE_GAP
	_layout_rows = row + 1


## The page button of a tab index in the current section (Rect2() for a page of another section).
func tab_rect(t: int) -> Rect2:
	_page_layout()
	return _layout.get(t, Rect2())


func tab_at(pos: Vector2) -> int:
	_page_layout()
	for t: int in _layout:
		if _layout[t].has_point(pos):
			return t
	return -1


## 1 or 2 rows of page buttons.
func tab_rows() -> int:
	_page_layout()
	return _layout_rows


## The extra height the second page row takes: the rows and the description sit this much lower.
func strip_extra() -> float:
	return PAGE_PITCH * float(tab_rows() - 1)


## The text on a page button: always the full name (the buttons are as wide as their names).
func tab_label(t: int, _font: Font = null) -> String:
	return tab_name(t)


func rows_top() -> float:
	return bar_top() + BAR_H + BAR_GAP


func desc_top() -> float:
	return rows_top() + float(VIEW_ROWS * ROW_H) + 3.0


## The rect of row i on screen; Rect2() for a row scrolled out of the window.
func row_rect(i: int) -> Rect2:
	var slot: int = i - scroll
	if slot < 0 or slot >= VIEW_ROWS:
		return Rect2()
	return Rect2(PANEL.position.x + 8.0, rows_top() + float(slot * ROW_H), PANEL.size.x - 16.0 - SCROLLBAR_W, float(ROW_H))


func row_at(pos: Vector2) -> int:
	for i: int in range(scroll, mini(rows().size(), scroll + VIEW_ROWS)):
		if row_rect(i).has_point(pos):
			return i
	return -1


## True when the drawn cursor should show: a tape is playing or there is no window (the OS cursor is not in a capture).
func soft_cursor() -> bool:
	return Bridge.playing or DisplayServer.get_name() == "headless"


# ------------------------------------------------------------------ drawing
## Run 10 lane D: F2 MENU > R10 F2 STYLE: the one UI style (UiStyle: m5x7 at its native 16, the leather plate, a cream bracket
## on the selected row, key caps in the footer). Layout, rows, search and stars are unchanged (only the drawing). OFF = the Run 03 look.
const R10_ROW: StringName = &"r10d_f2"


## Read only: the row is registered with the HUD's rows (HeroHud.r10_on), so this menu never adds a tab by drawing itself.
static func r10_on() -> bool:
	return true


func _draw() -> void:
	var r10: bool = r10_on()
	var font: Font = UiStyle.body() if r10 else DamageNumber.pixel_font()  # both at their native 16
	if not is_open:
		_draw_hud(font)
		return
	var p: Rect2 = PANEL
	if r10:
		UiStyle.plate(self, p)
		UiStyle.dither_rect(self, p.grow(-4.0), DUSK, 3)  # a faint grain on the night face, like the Grimoire's pages
	else:
		draw_rect(p, INK)
		draw_rect(p.grow(-1), BG)
		draw_rect(Rect2(p.position.x + 1, p.position.y + 1, p.size.x - 2, 1), GOLD_LOW)
	var cur_section: String = current_section()
	for i: int in F2Tunables.SECTIONS.size():
		var sname: String = F2Tunables.SECTIONS[i]
		var sr: Rect2 = section_rect(i)
		var s_on: bool = sname == cur_section
		var has_pages: bool = not pages_in(sname).is_empty()
		var s_hot: bool = i == hover_section and has_pages
		draw_rect(sr, (UiStyle.CLOTH if r10 else GOLD_LOW) if s_on else DUSK)
		if s_on:
			draw_rect(Rect2(sr.position.x, sr.end.y - 2, sr.size.x, 2), CREAM if r10 else GOLD)
		elif s_hot:
			draw_rect(Rect2(sr.position.x, sr.end.y - 2, sr.size.x, 2), DIM)
		draw_string(font, Vector2(sr.position.x + 6, sr.position.y + 14), "%d %s" % [i + 1, sname], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE,
			(CREAM if r10 else GOLD) if s_on else (CREAM if s_hot else (SOFT if has_pages else DIM)))
	_page_layout()
	for t: int in _layout:
		var pr: Rect2 = _layout[t]
		var p_on: bool = t == tab and view == &"page"
		var p_hot: bool = t == hover_tab
		draw_rect(pr, (UiStyle.CLOTH if r10 else GOLD_LOW) if p_on else DUSK)
		if p_on:
			draw_rect(Rect2(pr.position.x, pr.end.y - 1, pr.size.x, 1), CREAM if r10 else GOLD)
		elif p_hot:
			draw_rect(Rect2(pr.position.x, pr.end.y - 1, pr.size.x, 1), DIM)
		var shown: String = tab_name(t)
		if r10 and t >= REG_BASE:  # Run 10 (critic b4): a registered page that repeats a built-in name is shown by what it holds
			shown = str(SHOWN_AS.get(shown, shown))
		draw_string(font, Vector2(pr.position.x + PAGE_PAD * 0.5, pr.position.y + 13), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE,
			(CREAM if r10 else GOLD) if p_on else (CREAM if p_hot else SOFT))
	_draw_bar(font)
	var rs: Array[Dictionary] = rows()
	for i: int in range(scroll, mini(rs.size(), scroll + VIEW_ROWS)):
		_draw_row(font, i, rs[i])
	if rs.is_empty():
		var none: String = "NO ROW HAS \"%s\"" % search_text.to_upper() if view == &"search" else "NO STARS YET: PRESS F ON A ROW, OR CLICK ITS STAR"
		# R54 begin
		draw_string(font, Vector2(p.position.x + 24, rows_top() + 22), none, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 48, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
		# R54 end
	if max_scroll() > 0:
		var track: Rect2 = Rect2(p.end.x - 8.0 - SCROLLBAR_W + 2.0, rows_top(), 4.0, float(VIEW_ROWS * ROW_H))
		draw_rect(track, DUSK)
		var th: float = floorf(track.size.y * float(VIEW_ROWS) / float(rs.size()))
		var ty: float = floorf((track.size.y - th) * float(scroll) / float(max_scroll()))
		draw_rect(Rect2(track.position.x, track.position.y + ty, track.size.x, th), GOLD_LOW)
	# the selected row's one-line description, its default, or a note
	var dy: float = desc_top()
	draw_rect(Rect2(p.position.x + 8, dy - 1, p.size.x - 16, 1), GOLD_LOW)
	var cur: Dictionary = current()
	if not cur.is_empty():
		draw_string(font, Vector2(p.position.x + 8, dy + 14), String(cur["label"]) + ": " + String(cur["desc"]), HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16, SIZE, CREAM)
		var line2: String = default_line(cur)
		if view != &"page" and cur.has("page"):
			line2 = "ON %s > %s   %s" % [String(cur["section"]), String(cur["page"]), line2]
		var c2: Color = DIM
		if warning != "":
			line2 = warning
			c2 = GOLD
		draw_string(font, Vector2(p.position.x + 8, dy + 32), line2, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16, SIZE, c2)
	if tab_rows() < 2:  # a second page row pushes the description down to where the first footer line sits
		var keys_line: String = "Q/E 1-6 SECTION  TAB PAGE  / SEARCH  F STAR  0 STARS  ENTER DO  R RESET  ESC"
		if typing:
			keys_line = "TYPE TO FILTER  BACKSPACE ERASES  ENTER OR DOWN PICKS A ROW  ESC CLEARS"
		if r10 and not typing:
			UiStyle.key_line(self, Vector2(p.position.x + 8, p.end.y - 33), [["Q/E", "SECTION"], ["1-6", ""], ["TAB", "PAGE"], ["/", "SEARCH"],
				["F", "STAR"], ["0", "STARS"], ["ENTER", "DO"], ["R", "RESET"], ["ESC", "CLOSE"]])
		else:
			# R54 begin
			draw_string(font, Vector2(p.position.x + 8, p.end.y - 26), keys_line, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
			# R54 end
	# R54 begin
	draw_string(font, Vector2(p.position.x + 8, p.end.y - 9), "MOUSE: CLICK PICKS  STAR = FAVOURITE  < > AND SLIDERS CHANGE  WHEEL SCROLLS", HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 16, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
	# R54 end
	if soft_cursor() and cursor.x >= 0.0:
		MenuWidgets.draw_cursor(self, cursor)


func default_line(r: Dictionary) -> String:
	match r["kind"]:
		&"planned":
			return "PLANNED: not built yet"
		&"action", &"bind", &"info":
			return ""
	var txt: String = _format_default(r, default_of(r["id"]))
	return "DEFAULT: " + txt + ("" if is_default(r["id"]) else "   (CHANGED)")


func _format_default(r: Dictionary, d: Variant) -> String:
	var id: StringName = r["id"]
	if r["kind"] == &"toggle":
		return "ON" if bool(d) else "OFF"
	match id:
		&"preset":
			return PRESET_NAMES.get(String(d), String(d).to_upper())
		&"slot_a", &"slot_b":
			return TYPE_NAMES.get(StringName(String(d)), "?")
		&"bow_hold_to_charge":
			return "CHARGE" if bool(d) else "REPEAT"
		&"window_scale":
			return "x%d" % int(d)
		&"fh_height_bodies":
			return "%.0f px" % (float(d) * (hero.tuning.body_px if hero != null else 48.0))
		&"master", &"music", &"sfx", &"shake", &"hitstop":
			return "%d%%" % roundi(float(d) * 100.0)
	if id in FX_ROWS:
		return _fx_text(id, d)
	if d is float:
		return "%d" % roundi(float(d)) if is_equal_approx(float(d), roundf(float(d))) else "%.2f" % float(d)
	return str(d).to_upper()


func _draw_row(font: Font, i: int, r: Dictionary) -> void:
	var rr: Rect2 = row_rect(i)
	var selected: bool = i == row_index
	if selected and r10_on():  # Run 10: the cream bracket (gold means on / equipped, never "picked")
		draw_rect(rr, DUSK)
		UiStyle.select_ring(self, rr, CREAM)
	elif selected:
		draw_rect(rr, GOLD_LOW)
		draw_rect(Rect2(rr.position.x, rr.position.y, 2, rr.size.y), GOLD)
	elif i == hover_row:
		draw_rect(rr, DUSK)
	var kind: StringName = r["kind"]
	var id: StringName = r["id"]
	var enabled: bool = kind != &"planned" and String(r.get("value", "")) != "n/a"
	var base_y: float = rr.position.y + floorf((rr.size.y - 16.0) * 0.5) + 12.0
	# the left gutter: the star (gold = a favourite, dim on a row you point at or have picked), then the changed-from-default dot
	if _favs.has(id):
		_draw_star(Vector2(rr.position.x + 5.0, rr.position.y + floorf((rr.size.y - 7.0) * 0.5)), GOLD)
	elif selected or i == hover_row:
		_draw_star(Vector2(rr.position.x + 5.0, rr.position.y + floorf((rr.size.y - 7.0) * 0.5)), DIM)
	if kind in [&"toggle", &"choice", &"number"] and not is_default(id):
		draw_rect(Rect2(rr.position.x + 14, rr.position.y + floorf((rr.size.y - 3.0) * 0.5), 3, 3), GOLD)
	var label_c: Color = CREAM if enabled else DIM
	var indent: float = 28.0 if bool(r.get("rare", false)) else 20.0  # an advanced row sits a little further right
	var label: String = String(r["label"])
	draw_string(font, Vector2(rr.position.x + indent, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, label_c)
	var value: String = String(r.get("value", ""))
	var vw: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	draw_string(font, Vector2(rr.end.x - 4.0 - vw, base_y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, value_color(r))
	if view != &"page" and r.has("page"):  # a search or the stars: say which page the row lives on, if there is room
		var lw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		var tag: String = String(r["page"])
		var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		var tx: float = rr.position.x + indent + lw + 12.0
		var limit: float = rr.end.x - (MenuWidgets.LEFT_X + 8.0 if kind in [&"number", &"choice"] else vw + 16.0)
		if tx + tw < limit:
			# R54 begin
			draw_string(font, Vector2(tx, base_y), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
			# R54 end
	var hot: Color = CREAM if (selected or i == hover_row) else SOFT
	if kind == &"number":
		var n: Array = number_range(id)
		if not n.is_empty():
			MenuWidgets.draw_controls(self, font, rr, MenuWidgets.ratio_of(float(n[0]), float(n[1]), float(value_of(id))), SIZE, GOLD, DUSK, hot)
	elif kind == &"choice" and enabled:
		MenuWidgets.draw_controls(self, font, rr, -1.0, SIZE, GOLD, DUSK, hot)


## The 7x7 star in whole pixels.
func _draw_star(at: Vector2, c: Color) -> void:
	for y: int in STAR.size():
		var line: String = STAR[y]
		for x: int in line.length():
			if line[x] == "#":
				draw_rect(Rect2(at.x + float(x), at.y + float(y), 1.0, 1.0), c)


## The search box, the star that lists the starred rows, and one chip per starred row that fits (a click uses it right there).
func _draw_bar(font: Font) -> void:
	var sr: Rect2 = search_rect()
	var s_on: bool = view == &"search"
	draw_rect(sr, INK)
	draw_rect(sr.grow(-1.0), BG if (s_on or typing) else DUSK)
	if typing:
		draw_rect(Rect2(sr.position.x + 1.0, sr.end.y - 3.0, sr.size.x - 2.0, 2.0), GOLD)
	elif hover_search:
		draw_rect(Rect2(sr.position.x + 1.0, sr.end.y - 3.0, sr.size.x - 2.0, 2.0), DIM)
	var ty: float = sr.position.y + 15.0
	if search_text == "" and not typing and not s_on:
		# R54 begin
		draw_string(font, Vector2(sr.position.x + 7.0, ty), "/ SEARCH EVERY ROW", HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 14.0, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
		# R54 end
	else:
		var shown: String = search_text
		if typing and (Engine.get_physics_frames() / 30) % 2 == 0:
			shown += "_"
		draw_string(font, Vector2(sr.position.x + 7.0, ty), shown, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 50.0, SIZE, GOLD if typing else CREAM)
		if s_on:
			var cnt: String = "%d" % rows().size()
			var cw: float = font.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
			# R54 begin
			draw_string(font, Vector2(sr.end.x - 6.0 - cw, ty), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
			# R54 end
	var st: Rect2 = stars_rect()
	var f_on: bool = view == &"fav"
	draw_rect(st, GOLD_LOW if f_on else DUSK)
	if hover_stars and not f_on:
		draw_rect(Rect2(st.position.x, st.end.y - 2.0, st.size.x, 2.0), DIM)
	_draw_star(Vector2(st.position.x + 8.0, st.position.y + 6.0), GOLD if (f_on or not _favs.is_empty()) else DIM)
	var chips: Array[Dictionary] = chip_layout()
	for i: int in chips.size():
		var cr: Rect2 = chips[i]["rect"]
		var row: Dictionary = chips[i]["row"]
		var is_on: bool = row["kind"] == &"toggle" and bool(value_of(row["id"]))
		var hot: bool = i == hover_chip
		draw_rect(cr, GOLD_LOW if is_on else DUSK)
		if hot:
			draw_rect(Rect2(cr.position.x, cr.end.y - 2.0, cr.size.x, 2.0), GOLD if is_on else DIM)
		draw_string(font, Vector2(cr.position.x + CHIP_PAD * 0.5, cr.position.y + 15.0), chip_text(row), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE,
			GOLD if is_on else (CREAM if hot else SOFT))
	if _chips_hidden > 0:
		var more: String = "+%d" % _chips_hidden
		var mw: float = font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		# R54 begin
		draw_string(font, Vector2(PANEL.end.x - 8.0 - mw, sr.position.y + 15.0), more, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
		# R54 end
	elif _favs.is_empty():
		# R54 begin
		draw_string(font, Vector2(st.end.x + 6.0, sr.position.y + 15.0), "F, OR A CLICK ON A ROW'S STAR, PINS IT HERE", HORIZONTAL_ALIGNMENT_LEFT, PANEL.end.x - st.end.x - 14.0, SIZE, R54Ui.text_col(DIM))  # Run 54 Q (UI_AUDIT U4, R54 UI): F2 hint text at 4.5:1
		# R54 end


## The aim debug line: the aim index the next swing would use (0 straight down .. 15 straight up), the elevation, where the aim
## came from, the side it points to, the side the hero's body faces (they differ when the body does not follow the mouse), and the
## latched index of the swing that is running.
func aim_debug_text() -> String:
	if hero == null or not is_instance_valid(hero):
		return "AIM -"
	var s: InputSampler = hero.input
	var deg: int = roundi(rad_to_deg(atan2(-s.aim.y, absf(s.aim.x))))
	var swing: String = ""
	if hero.combat != null and hero.combat.aim_index >= 0:
		swing = "  SWING %d" % hero.combat.aim_index
	return "AIM %d (%d DEG)  FROM %s  AIM SIDE %s  BODY %s%s" % [s.aim_index(hero.is_on_floor()), deg, String(s.aim_source).to_upper(),
		"RIGHT" if s.aim_facing() > 0 else "LEFT", "RIGHT" if hero.facing > 0 else "LEFT", swing]


## Closed: the frame-step banner, the active cheats line and the input overlay.
func _draw_hud(font: Font) -> void:
	var y: float = 14.0
	if bool(_cheats.get(&"frame_step", false)):
		draw_string(font, Vector2(8, y), "FRAME STEP  F6 = 1 TICK  (%d)" % pause_ctl.steps, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, GOLD)
		y += 16.0
	if bool(_cheats.get(&"aim_debug", false)):
		draw_string(font, Vector2(8, y), aim_debug_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, CREAM)
		y += 16.0
	# Run 18 C Step 0 (GG's 03_sky_opening.png): the active-cheats line ("PLAYTEST: MANA") is gone from the screen; the cheats show in Esc > CHEATS only.
	if bool(_cheats.get(&"input_overlay", false)):
		var held: Array[String] = []
		for a: StringName in InputSampler.ACTIONS:
			if Input.is_action_pressed(a):
				held.append(ACTION_NAMES.get(a, String(a).to_upper()))
		draw_rect(Rect2(6, 334, 300, 20), INK)
		draw_string(font, Vector2(10, 349), "HELD: " + (" ".join(held) if not held.is_empty() else "-"), HORIZONTAL_ALIGNMENT_LEFT, 292, SIZE, CREAM)
