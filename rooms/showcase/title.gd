class_name ShowcaseTitle
extends Node2D
## Run 16 lane D: the showcase's wrapper. Esc > CHEATS > SHOWCASE opens this: a TITLE CARD ("Press any key"), then one CONTROLS CARD (the
## keys as they are bound now, or the pad's buttons when a pad was used last; "Press any key"), then the chain itself (Showcase.start: the
## opening fall, the landing room, the finale). No painted scenery: a plain night, the rain, and type. Pixel fonts at their native size, the
## HUD's kit (UiStyle), whole pixels, alpha 0 or 255.
## Any key, mouse button or pad button moves on, GUARD_F ticks after a card came up (so the press that opened it is not the press that leaves).

const NIGHT: Color = Color("100d18")
const GUARD_F: int = 24
## Session 4 (GG: "really grand, and very polished"): the title is a moment. Black; his opal eye opens (a 1 px spark, then the lit 2x2 core);
## its ribbon streams out to the right and DRAWS THE RULE under the title; the title's letters arrive one by one on it; then the second line, the
## rain, and PRESS ANY KEY. INTRO_F ticks in all (2.5 s). Any key ends the moment at once (the whole card stands); the next key moves on.
const RULE_HALF: int = 112
const RULE_Y: int = 150
const T_SPARK: int = 20
const T_CORE: int = 28
const T_RIBBON: int = 34
const RIBBON_F: int = 40
const T_LETTERS: int = 70
const LETTER_F: int = 3
const T_SUB: int = 126
const INTRO_F: int = 150
const SKIP_GUARD_F: int = 6
const TITLE_TEXT: String = "Project Calamity"
const TRACK: int = 2  ## px between the title's letters (the font stays at its native size)
const OPAL: Color = Color("ffffff")
const SHEEN: Array[Color] = [Color("ff9ec4"), Color("8ef0c8")]  ## the eye trail's rose and mint
const STEEL: Color = Color("766c98")  ## the boss bar's frame: gold means parry only (the lead, session 4)
const STEEL_HI: Color = Color("b5b4d0")
const IVORY: Color = Color("d9cbb0")
## [label, the action whose binding is shown, a second action (shown after a slash) or &""]
const ROWS: Array[Array] = [
	["MOVE", &"move_left", &"move_right"], ["JUMP", &"jump", &""], ["DASH", &"dash", &""], ["DROP THROUGH A PLATFORM", &"move_down", &""],
	["ATTACK", &"attack_a", &"attack_a"], ["SPECIAL", &"attack_b", &"attack_b"], ["PARRY", &"parry", &""], ["GRAPPLE", &"grapple", &""],
]
const MOUSE_FIRST: Array[StringName] = [&"attack_a", &"attack_b"]  ## he aims with the mouse: its button first, the key after it
const PANEL: Rect2 = Rect2(120, 54, 400, 236)

var card: StringName = &"title"  ## title, controls, go
## Run 19 lane C: the title's entries. BEGIN (first, the default: any key takes it) = the whole fight, entrance to ending, then back here;
## OPENING = the sky fall on its own. Up / down (or the mouse) choose; any other key, a click or a pad button takes the lit one.
## Run 22 lead: TRIALS = the replayable combat run (rooms/trials/, lane C), behind F2 WORLD > THE TRIALS (Trials.enabled()).
## Run 24 lead: BEGIN is now the whole game (lane B's chain: the opening, the rooms, the Hall); THE HALL is the old BEGIN (straight to the
## Hall's door: the Dec 2 showcase's quick path); CONTINUE (above BEGIN, lit first) shows only when the chain left a checkpoint (Chain).
const ENTRIES: Array[String] = ["BEGIN", "THE HALL", "OPENING", "TRIALS"]
const CONTINUE: String = "CONTINUE"
const WASTELAND: String = "WASTELAND"  ## Run 31 W: F2 WORLD > R31 WASTELAND ON TITLE (ON): straight into rooms/wasteland/wasteland.tscn
const ENTRY_Y: int = 228  ## Run 24: up to five entries, the last (y 284) clear of PRESS ANY KEY (y 300)
const ENTRY_GAP: int = 14
var shown: Array[String] = []  ## the entries on the card: CONTINUE (with a checkpoint) + ENTRIES; read once in _ready (a file read)
var entry: int = 0
var chosen: String = ""  ## the entry taken (tests)
var card_f: int = 0  ## ticks this card has been up
var started: bool = false  ## Showcase.start was called (tests)
var start_handler: Callable = Callable()  ## tests: stands in for the scene change
## Run 27 T: the name (BEGIN with F2 STORY > R27 STORY ON): a card on the title's own sky, "NAME" and a typed line with the default already in
## it (the first letter typed replaces it), Enter or Jump accepts; at most Story.name_max() letters; no boy/girl. The controls card is skipped
## (the spar with Seren teaches the keys).
var name_text: String = ""
var name_pristine: bool = true  ## the default is still in the line untouched (the first letter replaces it)
const NAME_LETTER_F: int = 2
var sky: FallSky = FallSky.new()
var _face: _Face = _Face.new()


## Run 21 lead (UI, GG C8/F2: "the logo over the drawn academy, not bare text on a picture"): a drawn gothic plaque behind the title
## lockup (tools/r21/lead_title_plate.py). OFF = Run 20 (the type straight on the sky).
const CARTOUCHE: String = "res://assets/ui/title/r21_cartouche.png"
const CARTOUCHE_AT: Vector2 = Vector2(186.0, 84.0)  ## its frame clears the steel rule (y 112) and its lozenges


static func cartouche_on() -> bool:  # Run 22 lead (RETIRE_LIST R22-L5): always; F2 MENU > R21 TITLE PLAQUE retired (GG 13 Nov)
	return true


var cartouche_tex: Texture2D = null  ## loaded once in _ready (a load() inside _draw raced the Preloader: "uninitialized RID", a white box)


func _ready() -> void:
	Trials.register_f2()  # Run 22: F2 WORLD > THE TRIALS exists from the title on (setup, never per frame)
	WastelandRoom.register_f2()  # Run 31 W: F2 WORLD > R31 WASTELAND ART / ON TITLE, in setup
	SnowRoom.register_f2()  # Run 37 W: F2 WORLD > R37 SNOW GUSTS / HAZARDS / BLOCKOUT, in setup
	PlaceLights.register_f2()  # Run 42 L: F2 LIGHT > R42 PLACE LIGHTS / GLOW TUNE, in setup (one-line hook)
	Story.register_f2()  # Run 27 T: F2 STORY > R27 STORY
	ShowcaseRoute.register_f2()  # Run 29 W: F2 STORY > R29 SHOWCASE ROUTE (setup, never lazily)
	TrialsRoom.register_f2()  # Run 25 C: F2 WORLD > R25 ROOM PROPS from the title on
	shown = entries()
	# R59F begin
	if R59Scope.title():
		r59_refresh()
	# R59F end
	if cartouche_on() and ResourceLoader.exists(CARTOUCHE):
		cartouche_tex = load(CARTOUCHE) as Texture2D
	var back: CanvasLayer = CanvasLayer.new()
	back.name = "Sky"
	back.layer = -90
	add_child(back)
	var dark: ColorRect = ColorRect.new()
	dark.color = NIGHT
	dark.size = Vector2(640, 360)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.z_index = -60
	back.add_child(dark)
	# Run 18 C (the brief's stretch: "a slow parallax of the academy in the rain behind the title"): the opening's sky (the academy on the
	# god's spine in the storm, tools/r18/intro.py) drifts slowly up behind the title, dimmed so the type stays the brightest thing
	var tex: Texture2D = load(BACKDROP) as Texture2D if ResourceLoader.exists(BACKDROP) else null
	if tex != null:
		_backdrop = Sprite2D.new()
		_backdrop.name = "Academy"
		_backdrop.centered = false
		_backdrop.texture = tex
		_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop.modulate = Color(0.62, 0.6, 0.72)
		_backdrop.z_index = -55
		back.add_child(_backdrop)
	sky.name = "Rain"
	sky.bands_on = false
	sky.ground_mode = true  # rain falling past the title: weather, not scenery
	back.add_child(sky)
	var ui: CanvasLayer = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 50
	add_child(ui)
	_face.title = self
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.add_child(_face)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Preloader.attach(self)  # Run 19 C: the finale, the opening, the arena pictures and Desire's true form load while the title shows
	# R60F begin
	_r60_ready_frame = Engine.get_process_frames()
	if R60Scope.frame() and r60_skip_intro:
		r60_skip_intro = false
		card_f = INTRO_F
	if R60Scope.frame():
		GameSettings.apply_all()  # Run 60 F (U4): the window (a saved choice, else the first boot's fit) at launch, not at the first room
	if not R60Scope.frame():  # Run 60 F (M1): with UI > R60 FRAME ON the hero is warmed under the ink before CHAPTER 1 (r60_warm_under_ink), not before the intro (2.8-3.9 s of black in the exe)
		_warm_hero.call_deferred()
	# R60F end
	# R60F begin
	if R60LaunchTrace.wanted():  # Run 60 F (M1): the launch traced inside a build, only with the user argument --r60-trace
		R60LaunchTrace.attach(self)
	if R60FreshStart.wanted():  # Run 60 F (G3): a stranger's first minutes driven inside a build, only with the user argument --r60-fresh
		R60FreshStart.attach(self)
	# R60F end


## Run 27 T: the first hero of a session costs ~0.8 s to build (his sheets read back once, his layers, his weapons: walk t1hitch measured
## 822 ms in home's first frame). With the story ON the first hero is home's, at a join: build one here instead, on the title's first
## black frames (before the eye's spark), hidden, and free it; every later hero reuses the caches.
static var hero_warmed: bool = false
# R60F begin
const R60_SETTLE_FRAMES: int = 3
var _r60_ready_frame: int = 0


## Run 60 F (M1, UI > R60 FRAME): the first hero is built while the screen is black between the name card's ink and the CHAPTER 1 card
## (Story.chapter_then), where nobody presses; the title's intro then starts 2.8-3.9 s sooner. A no-op when the title is not the scene.
## Run 60 F (U5): "V0.1 SHOWCASE" from application/config/version ("" when none).
static func r60_version() -> String:
	var v: String = String(ProjectSettings.get_setting("application/config/version", ""))
	return ("V" + v).to_upper() if v != "" else ""


static func r60_warm_under_ink(tree: SceneTree) -> void:
	if tree == null or hero_warmed:
		return
	var t: ShowcaseTitle = tree.current_scene as ShowcaseTitle
	if t != null:
		t._warm_hero()


# R60F end


func _warm_hero() -> void:
	if hero_warmed or not Story.on() or not is_inside_tree():
		return
	hero_warmed = true
	var was: bool = HeroHud.enabled
	HeroHud.enabled = false
	var h: Node2D = (load(StoryScene.HERO_SCENE) as PackedScene).instantiate() as Node2D
	h.name = "WarmHero"
	h.visible = false
	h.position = Vector2(-400.0, -400.0)
	add_child(h)
	HeroHud.enabled = was
	h.remove_from_group(&"hero")
	h.process_mode = Node.PROCESS_MODE_DISABLED
	h.queue_free()
	for who: String in ["seren", "corvin"]:  # their drawings are built on first use too (Corvin: 102 ms in home's first frame)
		var p: String = StoryScene.NPC % who
		if ResourceLoader.exists(p):
			var n: Node2D = (load(p) as PackedScene).instantiate() as Node2D
			n.visible = false
			n.position = Vector2(-400.0, -400.0)
			add_child(n)
			n.queue_free()


const BACKDROP: String = "res://art/arenas/opening/sky.png"
var _backdrop: Sprite2D = null
var _drift_f: int = 0


func _physics_process(_delta: float) -> void:
	# R60F begin
	if R60Scope.frame() and card == &"title" and card_f == 0 and Engine.get_process_frames() - _r60_ready_frame < R60_SETTLE_FRAMES:  # Run 60 F (M1): the intro's clock starts once the scene's first heavy frames are drawn (it jumped 8 ticks in a 212 ms first frame)
		return
	# R60F end
	card_f += 1
	_drift_f += 1
	if _backdrop != null:  # one px every 10 ticks, down the academy to the cloud and back (whole px, never a smooth slide)
		var travel: int = maxi(0, _backdrop.texture.get_height() - 360)
		var k: int = (_drift_f / 10) % maxi(1, travel * 2)
		_backdrop.position = Vector2(0.0, -float(k if k <= travel else travel * 2 - k))
		_backdrop.visible = card != &"title" or card_f >= T_SUB
	sky.visible = card != &"title" or card_f >= T_SUB  # black first: the rain comes in with the second line
	_face.queue_redraw()


## The title's moment has played (or was ended by a key).
func intro_done() -> bool:
	return card != &"title" or card_f >= INTRO_F


## 0 dark, 1 the spark, 2 the lit core.
func eye_stage() -> int:
	if card != &"title" or card_f >= T_CORE:
		return 2
	return 1 if card_f >= T_SPARK else 0


## How far the ribbon has drawn the rule (px from the eye, 0 .. RULE_HALF * 2).
func ribbon_px() -> int:
	return clampi(((card_f - T_RIBBON) * RULE_HALF * 2) / RIBBON_F, 0, RULE_HALF * 2)


func letters_shown() -> int:
	return clampi((card_f - T_LETTERS) / LETTER_F + 1, 0, TITLE_TEXT.length()) if card_f >= T_LETTERS else 0


func _unhandled_input(e: InputEvent) -> void:
	InputPrompts.note(e)
	if card == &"name":
		name_input(e)
		return
	# R59F begin
	if R59Scope.title() and card == &"title" and _r59_input(e):  # Run 59 F (N16): the menu of the real game (only Enter / Space / a click / pad A pick)
		return
	# R59F end
	var press: bool = (e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo) \
		or (e is InputEventMouseButton and (e as InputEventMouseButton).pressed) \
		or (e is InputEventJoypadButton and (e as InputEventJoypadButton).pressed) \
		or (e is InputEventAction and (e as InputEventAction).pressed)
	if card == &"title" and intro_done():
		if e is InputEventMouseMotion:
			var hit: int = entry_at((e as InputEventMouseMotion).position)
			if hit >= 0:
				entry = hit
			return
		if press and (e.is_action_pressed(&"move_up") or e.is_action_pressed(&"ui_up")):
			entry = posmod(entry - 1, shown.size())
			return
		if press and (e.is_action_pressed(&"move_down") or e.is_action_pressed(&"ui_down")):
			entry = posmod(entry + 1, shown.size())
			return
		if press and e is InputEventMouseButton:
			var at: int = entry_at((e as InputEventMouseButton).position)
			if at >= 0:
				entry = at
	if press:
		advance()


## Run 27 T: the name card (BEGIN with the story ON).
func open_name() -> void:
	card = &"name"
	card_f = 0
	if is_inside_tree() and _face != null:
		StoryStills.warm(_face)  # the stills' dither shader and pictures, while the name is typed
		StoryInk.warm(_face)  # the iris's shader too
		Story.preload_step(&"stills")
	name_text = Story.hero_name()
	name_pristine = true


## A key on the name card: a letter types (the first replaces the default), Backspace takes one off, Enter or Jump accepts.
func name_input(e: InputEvent) -> void:
	if card_f < GUARD_F:
		return
	if e is InputEventKey:
		var k: InputEventKey = e as InputEventKey
		if not k.pressed:
			return
		if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or (not k.echo and e.is_action_pressed(&"jump")):
			accept_name()
			return
		if k.keycode == KEY_BACKSPACE:
			if name_pristine:
				name_text = ""
				name_pristine = false
			elif name_text.length() > 0:
				name_text = name_text.substr(0, name_text.length() - 1)
			return
		if k.keycode == KEY_ESCAPE:
			return
		var u: int = k.unicode
		if u > 32 and u < 127:
			type_name(String.chr(u))
		return
	if e is InputEventJoypadButton and (e as InputEventJoypadButton).pressed and e.is_action_pressed(&"jump"):
		accept_name()


## One letter typed on the name card (tests type through this).
func type_name(c: String) -> void:
	if c.length() != 1 or not Story.name_char_ok(c):
		return
	if name_pristine:
		name_text = ""
		name_pristine = false
	if name_text.length() < Story.name_max():
		name_text += c


## The name is taken (an empty line takes the default): on into the story.
func accept_name() -> bool:
	if card != &"name" or card_f < GUARD_F:
		return false
	Story.set_hero_name(name_text)
	card = &"go"
	card_f = 0
	started = true
	if start_handler.is_valid():
		start_handler.call()
	elif is_inside_tree():
		Showcase.start_chain(get_tree())
	return true


## The title's entries: CONTINUE first when the chain has a checkpoint (Chain.chain_path), then BEGIN, THE HALL, OPENING, TRIALS.
static func entries() -> Array[String]:
	# R59F begin
	if R59Scope.title():  # Run 59 F (N16): the front end of the real game
		return r59_entries()
	# R59F end
	var out: Array[String] = []
	if Chain.has_checkpoint():
		out.append(CONTINUE)
	out.append_array(ENTRIES)
	if not out.has(CONTINUE) and WastelandRoom.title_on():  # Run 31 W: the world after the Snow (not on BEGIN); five rows fit, six don't
		out.append(WASTELAND)
	return out


## The entry under a point on the card (the 640 x 360 canvas), -1 when none.
func entry_at(p: Vector2) -> int:
	var q: Vector2 = p  # the event's position in the 640 x 360 canvas (the window's stretch is undone by the viewport)
	for i: int in shown.size():
		var y: int = ENTRY_Y + i * ENTRY_GAP
		# R59F begin
		y = r59_entry_y(i)
		# R59F end
		# R63R begin
		if r63_label(shown[i]) != shown[i] and absf(q.x - 320.0) <= float(UiStyle.width(r63_label(shown[i])) / 2 + 8) and q.y >= float(y - 4) and q.y < float(y + ENTRY_GAP - 4):  # the long grading entry is clickable along its words
			return i
		# R63R end
		if absf(q.x - 320.0) <= 60.0 and q.y >= float(y - 4) and q.y < float(y + ENTRY_GAP - 4):
			return i
	return -1


## The next card (ignored for GUARD_F ticks after a card came up). After the controls card: the chain.
func advance() -> bool:
	if card == &"go":
		return false
	if card == &"title" and not intro_done():
		if card_f >= SKIP_GUARD_F:
			card_f = INTRO_F  # any key ends the moment at once: the whole card stands
		return false
	if card != &"title" and card_f < GUARD_F:
		return false
	if card == &"title":
		chosen = shown[clampi(entry, 0, shown.size() - 1)]
		# R59F begin
		if R59Scope.title() and _r59_take():  # Run 59 F (N16): SETTINGS, THE LAB, QUIT, a dim CONTINUE are handled here; NEW GAME goes on as BEGIN
			return true
		# R59F end
		if chosen == CONTINUE and not start_handler.is_valid() and is_inside_tree():  # Run 24: straight back to the saved room's door
			card = &"go"
			card_f = 0
			started = true
			# R63G begin
			if not Chain.has_checkpoint() and R63Profile.finished() and R63Profile.continue_finished(get_tree()):
				return true  # Run 63 G (G4): a FINISHED chapter's CONTINUE: the town, his kit and level
			# R63G end
			if Chain.continue_run(get_tree()):
				return true
			chosen = "BEGIN"  # the file went bad between the card and the press: a fresh game
			card = &"title"
			started = false
		if chosen == "TRIALS" and Trials.enabled() and not start_handler.is_valid() and is_inside_tree():  # Run 22: straight into the first room
			card = &"go"
			card_f = 0
			started = true
			Showcase.abandon_begin()
			Trials.start(get_tree())
			return true
		if chosen == WASTELAND and not start_handler.is_valid() and is_inside_tree():  # Run 31 W: straight into the Wasteland's first room
			card = &"go"
			card_f = 0
			started = true
			Showcase.abandon_begin()
			get_tree().change_scene_to_file(WastelandRoom.DEFAULT_SCENE)
			return true
		if chosen == "BEGIN" and Story.on():
			open_name()  # Run 27 T: the name first; the spar teaches the keys (no controls card)
			return true
		card = &"controls"
		card_f = 0
		return true
	if card == &"name":
		return accept_name()
	card = &"go"
	card_f = 0
	started = true
	if start_handler.is_valid():
		start_handler.call()
	elif is_inside_tree():
		if chosen == "OPENING":
			Showcase.abandon_begin()
			Showcase.opening_run = true
			FinaleRoom.cheat(get_tree(), &"finale_opening")
		elif chosen == "THE HALL":
			Showcase.start_hall(get_tree())  # Run 24: the old BEGIN, straight to the Hall's door
		else:
			Showcase.start_chain(get_tree())  # Run 24: BEGIN, the whole game (lane B's chain)
	return true


## The text of an action's binding as the device in use shows it ("A", "SPACE", "MOUSE L", a pad button), "-" when it has none.
static func key_of(action: StringName) -> String:
	if InputPrompts.pad():
		var p: String = InputPrompts.pad_label(action)
		if p != "":
			return p
	for kind: StringName in [&"key", &"mouse"]:
		var t: String = GameSettings.binding_text(action, kind)
		if t != "-":
			return t
	return "-"


## The rows of the controls card: [label, key text, second key text or ""].
static func control_rows() -> Array[Array]:
	var out: Array[Array] = []
	for r: Array in ROWS:
		var a: StringName = r[1]
		var b: StringName = r[2]
		if MOUSE_FIRST.has(a) and not InputPrompts.pad():
			var m: String = GameSettings.binding_text(a, &"mouse")
			var k: String = GameSettings.binding_text(a, &"key")
			out.append([String(r[0]), m if m != "-" else k, k if m != "-" and k != "-" else ""])
		elif MOUSE_FIRST.has(a):
			out.append([String(r[0]), key_of(a), ""])
		else:
			out.append([String(r[0]), key_of(a), key_of(b) if b != &"" else ""])
	return out


## PRESS ANY KEY: two hard steps (bright, dim), half a second each; hidden while the guard runs.
func press_shown() -> int:
	var from: int = INTRO_F if card == &"title" else GUARD_F
	if card_f < from:
		return 0
	return 2 if ((card_f - from) / 30) % 2 == 0 else 1


# R59F begin
## Run 59 F (N16; GG 30 Nov 17:58: "when you open up game it should act like youre starting it like its the real game, tehre will still be a
## button to take you to the alb"): with UI > R59 TITLE ON (R59Scope.title()) the title's menu is NEW GAME, CONTINUE (dim with no save),
## SETTINGS (the pause menu's settings page, with TEST MODE), THE LAB, QUIT (asks once); THE HALL, OPENING, TRIALS (and WASTELAND when
## its row is on) only with TEST MODE. Only Enter / Space / a click / pad A take the lit entry; Esc asks to quit. OFF: Run 58's title.
const R59_ENTRIES: Array[String] = ["NEW GAME", "CONTINUE", "SETTINGS", "THE LAB", "QUIT"]
const R59_TEST_ENTRIES: Array[String] = ["THE HALL", "OPENING", "TRIALS"]
const R59_DIM: Color = Color("3e3654")
const R59_LAB: String = "res://rooms/test/movement_lab.tscn"
var r59_quit_armed: bool = false
var r59_settings: PauseMenu = null
var _r59_has_save: bool = false
# R60F begin
const R60_OLD_SAVE: String = "SAVE FROM AN OLDER BUILD"  ## Run 60 F (U2): UI words under the menu when CONTINUE cannot read the save
var r60_old_save: bool = false
const R60_CREDITS: String = "CREDITS"
const R60_PLATE: String = "res://art/ui/r60/title_menu_plate.png"  ## lane D (112 x 102), behind the six entries
const R60_CURSOR: String = "res://art/ui/r60/title_cursor.png"  ## lane D (14 x 14), the lit entry's opal star
static var r60_skip_intro: bool = false  ## Run 60 F (U1): back from the title's CREDITS: the menu stands at once
# R60F end
# R63R begin
## Run 63 R (L1, GG 1 Dec ~22:00: "add next to credits its (use for grading) ... make that button a different color to constarst"): no row,
## it ships plain. The entry's id stays CREDITS (the menu's match, tests); only its drawn words and colour change: the opal teal of
## SKIP ROOM (R61Menu.SKIP_EDGE), never gold (parry) or crimson (danger).
const R63_CREDITS_LABEL: String = "CREDITS (USE FOR GRADING)"
const R63_TEAL_DIM: Color = Color("3f97a6")  ## unlit: the same teal, one step darker (still apart from the cream / dim entries)


## The words an entry is drawn with (the grading entry's longer label; every other entry as it is).
static func r63_label(id: String) -> String:
	return R63_CREDITS_LABEL if id == R60_CREDITS else id


## The grading entry's colour: lit = the opal teal, unlit = its darker step. Never gold.
static func r63_teal(lit: bool) -> Color:
	return R61Menu.SKIP_EDGE if lit else R63_TEAL_DIM
# R63R end


static func r59_entries() -> Array[String]:
	var out: Array[String] = R59_ENTRIES.duplicate()
	# R60F begin
	if R60Scope.frame():  # Run 60 F (U1): CREDITS between SETTINGS and THE LAB (ANSWERS 5)
		out.insert(out.find("THE LAB"), R60_CREDITS)
	# R60F end
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N8): THE LAB leaves the main menu; CHEATS / LAB: OFF (TEST MODE) stands before QUIT and brings it back
		out = R61Menu.title_entries(out)
	# R61F end
	if Loadout.test_mode:
		out.append_array(R59_TEST_ENTRIES)
		if WastelandRoom.title_on():
			out.append(WASTELAND)
	# R61F begin
	if R61Scope.menu() and out.has("QUIT"):  # Run 61 F (N8): QUIT stays the last entry, under the lab's ones
		out.erase("QUIT")
		out.append("QUIT")
	# R61F end
	return out


## F1, F2, F3, F9 and H work: always with R59 TITLE OFF (Run 58); with it ON only with TEST MODE (Esc > SETTINGS > TEST MODE, or the title's).
static func r59_dev_keys() -> bool:
	return not R59Scope.title() or Loadout.test_mode


func r59_entry_y(i: int) -> int:
	# R60F begin
	if R60Scope.frame() and R59Scope.title() and shown.size() == 6:  # Run 60 F (U1): six player entries (CREDITS) keep the plain rows
		return ENTRY_Y + i * ENTRY_GAP
	# R61F begin
	if R61Scope.menu() and R59Scope.title() and shown.size() == 7:  # Run 61 F (N8): with the toggle ON, THE LAB under it: seven plain rows
		return ENTRY_Y - 6 + i * (ENTRY_GAP - 1)
	# R61F end
	# R60F end
	if not R59Scope.title() or shown.size() <= 5:
		return ENTRY_Y + i * ENTRY_GAP
	return 206 + i * 12  # the test entries: eight or nine rows still clear the bottom


## CONTINUE with no save is dim and never taken.
func r59_dim(i: int) -> bool:
	return R59Scope.title() and i >= 0 and i < shown.size() and shown[i] == CONTINUE and not _r59_has_save


func r59_refresh() -> void:
	_r59_has_save = Chain.has_checkpoint()
	# R60F begin
	r60_old_save = false
	if R60Scope.checkpoints() and _r59_has_save and not R60Checkpoint.step_known(Chain.load_checkpoint()):  # Run 60 F (U2): a step no build knows is said, never a silent room 0
		_r59_has_save = false
		r60_old_save = true
	# R60F end
	# R63G begin
	if not _r59_has_save and R63Profile.finished():
		_r59_has_save = true  # Run 63 G (G4, STORY > R63 PROFILE): a FINISHED chapter: CONTINUE is lit (it opens the town)
		r60_old_save = false
	# R63G end
	shown = entries()
	entry = clampi(entry, 0, shown.size() - 1)
	if r59_dim(entry):
		entry = 0
	elif _r59_has_save and shown.has(CONTINUE) and card_f <= 1:
		entry = shown.find(CONTINUE)


func _r59_step(dir: int) -> void:
	# R60S begin
	R60Sfx.play(&"ui_move")
	# R60S end
	for k: int in shown.size():
		entry = posmod(entry + dir, shown.size())
		if not r59_dim(entry):
			return


## The menu's own keys while the title card is up; true when the event was used.
func _r59_input(e: InputEvent) -> bool:
	if r59_settings != null:
		if is_instance_valid(r59_settings) and r59_settings.is_open:
			r59_settings.handle(e)
			if r59_settings.page == &"main" or not r59_settings.is_open:
				_r59_close_settings()
		return true
	if not intro_done():
		return false  # any key still ends the moment (advance)
	var press: bool = (e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo) \
		or (e is InputEventJoypadButton and (e as InputEventJoypadButton).pressed) or (e is InputEventMouseButton and (e as InputEventMouseButton).pressed)
	if e is InputEventMouseMotion:
		var hit: int = entry_at((e as InputEventMouseMotion).position)
		if hit >= 0 and not r59_dim(hit):
			entry = hit
		return true
	if not press:
		return true
	if e.is_action_pressed(&"move_up") or e.is_action_pressed(&"ui_up"):
		_r59_step(-1)
		return true
	if e.is_action_pressed(&"move_down") or e.is_action_pressed(&"ui_down"):
		_r59_step(1)
		return true
	if e.is_action_pressed(&"pause") or e.is_action_pressed(&"ui_cancel"):
		# R60S begin
		R60Sfx.play(&"ui_back")
		# R60S end
		entry = shown.find("QUIT")
		_r59_quit()
		return true
	if e is InputEventMouseButton:
		var at: int = entry_at((e as InputEventMouseButton).position)
		if at < 0 or r59_dim(at) or (e as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return true
		entry = at
		advance()
		return true
	if e.is_action_pressed(&"ui_accept") or e.is_action_pressed(&"jump"):
		advance()
		return true
	return true  # any other key does nothing on the menu


## The entry taken on the new menu: true when handled here (NEW GAME and the test entries go on through advance()'s own paths).
func _r59_take() -> bool:
	# R60S begin
	R60Sfx.play(&"ui_blocked" if chosen == CONTINUE and not _r59_has_save else (&"game_start" if chosen in ["NEW GAME", CONTINUE] else &"ui_confirm"))
	# R60S end
	if chosen != "QUIT":
		r59_quit_armed = false
	# R61F begin
	if R61Scope.menu() and R61Menu.is_toggle(chosen):  # Run 61 F (N8): the CHEATS / LAB toggle flips TEST MODE (saved) and the list follows; the cursor stays on it
		R61Menu.flip()
		r59_refresh()
		entry = maxi(0, shown.find(R61Menu.toggle_label()))
		return true
	# R61F end
	match chosen:
		"NEW GAME":
			chosen = "BEGIN"
			# R63G begin
			if R63Profile.on():
				R63Profile.clear()  # Run 63 G (G4): a new game keeps nothing of a FINISHED chapter but the bests
			# R63G end
			return false
		CONTINUE:
			return not _r59_has_save  # a dim CONTINUE does nothing; with a save advance() continues as today
		"SETTINGS":
			_r59_open_settings()
			return true
		# R60F begin
		R60_CREDITS:  # Run 60 F (U1): the credits card, then back to this menu (its intro not replayed)
			card = &"go"
			started = true
			if start_handler.is_valid():
				start_handler.call()
			elif is_inside_tree():
				var tree: SceneTree = get_tree()
				r60_skip_intro = true
				R60Credits.open(tree, func() -> void: Showcase.title(tree))
			return true
		# R60F end
		"THE LAB":
			card = &"go"
			started = true
			if start_handler.is_valid():
				start_handler.call()
			elif is_inside_tree():
				Showcase.abandon_begin()
				var tree: SceneTree = get_tree()
				ChainVeil.fade_then(tree, func() -> void: tree.change_scene_to_file.call_deferred(R59_LAB))
			return true
		"QUIT":
			_r59_quit()
			return true
	return false


func _r59_quit() -> void:
	if not r59_quit_armed:
		r59_quit_armed = true
		return
	card = &"go"
	if start_handler.is_valid():
		start_handler.call()
	elif is_inside_tree():
		get_tree().quit()


func _r59_open_settings() -> void:
	if r59_settings != null and is_instance_valid(r59_settings):
		return
	var ui: Node = get_node_or_null(^"UI")
	r59_settings = PauseMenu.new()
	r59_settings.name = "R59Settings"
	r59_settings.lab_handler = func() -> void: pass
	r59_settings.quit_handler = func() -> void: pass
	r59_settings.restart_handler = func() -> void: pass
	(ui if ui != null else self).add_child(r59_settings)
	r59_settings.close_requested.connect(_r59_close_settings)
	r59_settings.show_menu(true)
	r59_settings._go(&"settings")


func _r59_close_settings() -> void:
	if r59_settings != null and is_instance_valid(r59_settings):
		r59_settings.queue_free()
	r59_settings = null
	r59_refresh()  # TEST MODE may have changed the list


# R59F end
class _Face:
	extends Control
	var title: ShowcaseTitle = null
	var _rule_done_f: int = -1  ## Run 18 B: the card tick the rule finished (his eye goes out after it)
	var eye_out: bool = false  ## Run 18 B (tests): the last draw left no eye dot at the rule's left end

	func _draw() -> void:
		if title == null:
			return
		if title.card == &"title":
			if title.cartouche_tex != null and ShowcaseTitle.cartouche_on():
				draw_texture(title.cartouche_tex, ShowcaseTitle.CARTOUCHE_AT)
			_title()
			# R59F begin
			if R59Scope.title():
				_press()  # the quit ask under the entries (no PRESS ANY KEY on the new menu: the lit entry blinks)
			# R59F end
		elif title.card == &"controls":
			_controls()
		elif title.card == &"name":
			_name()

	## Run 27 T: "NAME" in steel over the typed line (cream), its letters typing in, a block cursor blinking in two hard steps; nothing else.
	func _name() -> void:
		var f: int = title.card_f
		var y: int = 160
		UiStyle.text_mid(self, Vector2(320.0, float(y - 18)), "NAME", ShowcaseTitle.STEEL_HI)
		var t: String = title.name_text
		var n: int = mini(t.length(), f / ShowcaseTitle.NAME_LETTER_F)
		var w: int = UiStyle.width(t)
		var x0: int = 320 - w / 2
		UiStyle.text(self, Vector2(float(x0), float(y)), t.substr(0, n), UiStyle.CREAM if not title.name_pristine else UiStyle.SOFT)
		var half: int = mini(48, f * 4)  # a short rule under the line draws out from the middle
		draw_rect(Rect2(320 - half, y + 11, half * 2, 1), ShowcaseTitle.STEEL)
		if n >= t.length() and (f / 30) % 2 == 0:
			draw_rect(Rect2(x0 + w + 1, y, 4, 8), UiStyle.CREAM)  # the cursor
		if f >= ShowcaseTitle.GUARD_F + 30:
			UiStyle.text(self, Vector2(float(320 + 48 + 8), float(y)), "ENTER", UiStyle.DIM)  # on the field's line, past the rule's end

	## Run 19 lane C: the title's entries (BEGIN, OPENING) under the second line: the lit one cream with a steel mark each side, blinking
	## in two hard steps like PRESS ANY KEY; the other dim.
	func _entries() -> void:
		var p: int = title.press_shown()
		if p == 0:
			return
		# R60F begin
		var r60_art: bool = R60Scope.frame() and R59Scope.title() and title.shown.size() <= 6 and ResourceLoader.exists(ShowcaseTitle.R60_PLATE)
		# R61F begin
		var r61_frame: bool = R61Scope.menu() and R59Scope.title()
		if r61_frame:  # Run 61 F (the lead's look: QUIT sat on the drawn plate's lower edge): a dark frame that grows with the entries (six, or the lab's eleven)
			var wmax: int = 0
			for s: String in title.shown:
				wmax = maxi(wmax, UiStyle.width(ShowcaseTitle.r63_label(s)))  # R63R: the frame fits the grading entry's words
			var top: int = title.r59_entry_y(0) - 10
			var bot: int = title.r59_entry_y(title.shown.size() - 1) + 17
			var fw: int = wmax + 56
			UiStyle.panel_dark(self, Rect2(float(320 - fw / 2), float(top), float(fw), float(bot - top)))
			r60_art = ResourceLoader.exists(ShowcaseTitle.R60_CURSOR)  # the opal star still marks the lit entry (the drawn plate is not drawn)
		# R61F end
		if r60_art and not r61_frame:  # R61F: the frame above replaces the plate. Run 60 F (lane D's drawn plate): the six entries stand on a dark plate (they were small and dim against the rain)
			var plate: Texture2D = UiStyle.tex(ShowcaseTitle.R60_PLATE)
			draw_texture(plate, Vector2(float(320 - plate.get_width() / 2), float(ShowcaseTitle.ENTRY_Y - 12)))  # the six rows (77 px) centred in the plate (102 px)
		# R60F end
		for i: int in title.shown.size():
			var y: int = ShowcaseTitle.ENTRY_Y + i * ShowcaseTitle.ENTRY_GAP
			# R59F begin
			y = title.r59_entry_y(i)  # Run 59 F (N16): the same rows unless the test entries make the list long
			# R59F end
			var lit: bool = i == title.entry
			var label: String = title.shown[i]
			# R63G begin
			if label == ShowcaseTitle.CONTINUE and R63Profile.finished():  # Run 63 G (G4): beside CONTINUE, the FINISHED chapter: its pip, its grade, n / N AREAS
				var fw63: int = 0
				for s63: String in title.shown:
					fw63 = maxi(fw63, UiStyle.width(ShowcaseTitle.r63_label(s63)))
				R63Profile.draw_title_line(self, Vector2(float(320 + (fw63 + 56) / 2 + 8), float(y)), title.card_f)
			# R63G end
			# R59F begin
			if title.r59_dim(i):  # CONTINUE with no save: dim, never lit
				UiStyle.text_mid(self, Vector2(320.0, float(y)), label, ShowcaseTitle.R59_DIM)
				continue
			# R59F end
			# R61F begin
			# R63R begin
			if label == ShowcaseTitle.R60_CREDITS:  # Run 63 R (L1): CREDITS (USE FOR GRADING) in the opal teal of SKIP ROOM, lit brighter
				label = ShowcaseTitle.r63_label(label)
				UiStyle.text_mid(self, Vector2(320.0, float(y)), label, ShowcaseTitle.r63_teal(lit))
			elif R61Scope.menu() and R61Menu.is_toggle(label):  # R63R end. Run 61 F polish: the toggle's state at a glance: OFF dim, ON lit (mint)
				var head: String = label.substr(0, label.find(":") + 1) + " "
				var x0: int = 320 - UiStyle.width(label) / 2
				UiStyle.text(self, Vector2(float(x0), float(y)), head, (UiStyle.CREAM if p == 2 else UiStyle.SOFT) if lit else UiStyle.DIM)
				var on: bool = label == R61Menu.TOGGLE_ON
				UiStyle.text(self, Vector2(float(x0 + UiStyle.width(head)), float(y)), label.substr(head.length()), ShowcaseTitle.SHEEN[1] if on else ShowcaseTitle.R59_DIM)
			else:
				UiStyle.text_mid(self, Vector2(320.0, float(y)), label, (UiStyle.CREAM if p == 2 else UiStyle.SOFT) if lit else UiStyle.DIM)
			# R61F end
			# R60F begin
			if lit and r60_art and ResourceLoader.exists(ShowcaseTitle.R60_CURSOR):  # Run 60 F (lane D's drawn opal star, either side of the lit entry)
				var star: Texture2D = UiStyle.tex(ShowcaseTitle.R60_CURSOR)
				var half: int = UiStyle.width(label) / 2 + 6
				draw_texture(star, Vector2(float(320 - half - star.get_width()), float(y - 3)))
				draw_texture(star, Vector2(float(320 + half), float(y - 3)))
				continue
			# R60F end
			if lit:
				var hw: int = UiStyle.width(label) / 2 + 8
				for side: int in [-1, 1]:
					var cx: int = 320 + side * hw
					for r: int in 3:
						var w: int = 1 - absi(r - 1)
						draw_rect(Rect2(cx - w, y + 3 + r, w * 2 + 1, 1), ShowcaseTitle.STEEL_HI if r == 1 else ShowcaseTitle.STEEL)

	func _press() -> void:
		# R59F begin
		if R59Scope.title() and title.card == &"title":  # Run 59 F: no PRESS ANY KEY on the new menu; QUIT asks once (the pause menu's own words)
			if title.r59_quit_armed:
				UiStyle.text_mid(self, Vector2(320.0, 336.0), PauseMenu.R58F_QUIT_ASK, UiStyle.CREAM)
			# R60F begin
			elif title.r60_old_save:  # Run 60 F (U2)
				UiStyle.text_mid(self, Vector2(320.0, 336.0), ShowcaseTitle.R60_OLD_SAVE, UiStyle.DIM)
			# R61F begin
			elif R61Scope.menu() and R61Menu.sound_off_line() != "":  # Run 61 F (N6): a saved 0 never silences a launch without a word
				UiStyle.text_mid(self, Vector2(320.0, 350.0 if title.shown.size() > 6 else 336.0), R61Menu.sound_off_line(), UiStyle.SOFT)
			# R61F end
			var r62_line: bool = title.r59_quit_armed or title.r60_old_save or (R61Scope.menu() and R61Menu.sound_off_line() != "")  # R62F
			if R60Scope.frame() and not (R62Frame.title_lean() and r62_line):  # Run 60 F (U5): the build's version in the corner; R62F (D5): not beside a line (12 words)
				UiStyle.text(self, Vector2(6.0, 350.0), R62Frame.version_word(ShowcaseTitle.r60_version()), UiStyle.DIM)  # R62F (D5): "V0.1" with the row ON
			# R60F end
			return
		# R59F end
		var p: int = title.press_shown()
		if p > 0:
			UiStyle.text_mid(self, Vector2(320.0, 300.0), "PRESS ANY KEY", UiStyle.CREAM if p == 2 else UiStyle.DIM)

	func _title() -> void:
		var f: int = title.card_f
		var x0: int = 320 - ShowcaseTitle.RULE_HALF
		var y: int = ShowcaseTitle.RULE_Y
		# the ribbon: it leaves his eye 2 px thick, thins to 1, and its leading end curls up; when it has crossed the card it is the rule
		var len_px: int = title.ribbon_px()
		var drawing: bool = len_px < ShowcaseTitle.RULE_HALF * 2
		for i: int in range(2, len_px):
			var from_tip: int = len_px - 1 - i
			var up: int = 0
			if from_tip < 3:
				up = 2
			elif from_tip < 8:
				up = 1
			var col: Color = ShowcaseTitle.IVORY
			if i < 24 or (drawing and from_tip < 14):
				col = ShowcaseTitle.OPAL
			elif i < 56:
				col = UiStyle.CREAM
			# Run 18 C (GG's 02_title.png: "a glitchy bright segment at its left end"): once the ribbon has crossed the card it is one
			# even 1 px rule; only the moving ribbon is 2 px thick near his eye; the finished rule starts 8 px from his eye, its first 16 px dimmer
			var thick: int = 2 if (drawing and i < 40) else 1
			if not drawing:
				if i < 8:
					continue  # a clean gap between his eye and the rule
				col = ShowcaseTitle.IVORY  # Run 19 C (GG's 01_title: "the underline's left third is still brighter"): the finished rule is one even colour
			draw_rect(Rect2(x0 + i, y - up, 1, thick), col)
			if drawing and i > 6 and i < 96 and (i + f / 3) % 17 == 0:  # the opal sheen: a rose or a mint pixel riding the ribbon's edge near his eye
				draw_rect(Rect2(x0 + i, y - up - 1, 1, 1), ShowcaseTitle.SHEEN[(i / 17) % 2])
		# his eye at the ribbon's root: a 1 px spark, then the lit 2x2 core with one small glint
		var st: int = title.eye_stage()
		# Run 18 B (GG's 02_title, the Build 1 critic: "the bright dot at the underline's left end is still there"): once the rule is drawn,
		# his eye has done its work: it goes out in three dithered steps (4, 2, 1 pixels, 4 ticks each) and the rule stands alone
		if not drawing:
			if _rule_done_f < 0:
				_rule_done_f = f
			var gone: int = (f - _rule_done_f) / 4
			eye_out = false
			if gone >= 3:
				st = 0
				eye_out = true
			elif gone >= 1 and st == 2:
				draw_rect(Rect2(x0 - 1, y - 1, 4, 4), UiStyle.INK)
				draw_rect(Rect2(x0, y, 1, 1), ShowcaseTitle.OPAL)
				if gone == 1:
					draw_rect(Rect2(x0 + 1, y + 1, 1, 1), ShowcaseTitle.OPAL)
				st = 0
		else:
			_rule_done_f = -1
			eye_out = false
		if st == 1:
			draw_rect(Rect2(x0, y, 1, 1), ShowcaseTitle.OPAL)
		elif st == 2:
			draw_rect(Rect2(x0 - 1, y - 1, 4, 4), UiStyle.INK)
			draw_rect(Rect2(x0, y, 2, 2), ShowcaseTitle.OPAL)
			var g: int = f - ShowcaseTitle.T_CORE
			if g < 8:
				var arm: int = 4 if g < 4 else 3
				for k: int in range(2, arm + 1):
					var gc: Color = ShowcaseTitle.OPAL if k < arm else ShowcaseTitle.STEEL_HI
					draw_rect(Rect2(x0 + 1 + k, y, 1, 1), gc)
					draw_rect(Rect2(x0 - k, y + 1, 1, 1), gc)
					draw_rect(Rect2(x0, y - k + 1, 1, 1), gc)
					draw_rect(Rect2(x0 + 1, y + k, 1, 1), gc)
			elif (f / 24) % 2 == 0:
				draw_rect(Rect2(x0 + 1, y - 1, 1, 1), ShowcaseTitle.SHEEN[(f / 48) % 2])
		# the title: its letters arrive one by one on the rule (each drops in from 2 px above, dim, then stands)
		# R63A begin
		var font: Font = UiStyle.header_font()  # Run 63 A (L3): the picked header font (UiStyle.header_path)
		var name_s: String = UiStyle.header_text(ShowcaseTitle.TITLE_TEXT)
		var widths: Array[int] = []
		var total: int = 0
		for c: int in name_s.length():
			var cw: int = UiStyle.width(name_s[c], font, UiStyle.TITLE_SIZE)
			widths.append(cw)
			total += cw + (ShowcaseTitle.TRACK if c > 0 else 0)
		var x: int = 320 - total / 2
		var shown: int = title.letters_shown()
		for c2: int in name_s.length():
			if c2 < shown:
				var age: int = f - (ShowcaseTitle.T_LETTERS + c2 * ShowcaseTitle.LETTER_F)
				var fresh: bool = age < 2
				UiStyle.header_char(self, Vector2(float(x), float(y - 26 - (2 if fresh else 0))), name_s[c2], UiStyle.DIM if fresh else UiStyle.CREAM, not fresh, UiStyle.TITLE_SIZE)
			x += widths[c2] + ShowcaseTitle.TRACK
		# R63A end
		# the second line, a short steel rule over the title with a wine lozenge at each end
		if f >= ShowcaseTitle.T_SUB:
			var half: int = clampi((f - ShowcaseTitle.T_SUB + 1) * 8, 0, 72)
			draw_rect(Rect2(320 - half, y - 38, half * 2, 1), ShowcaseTitle.STEEL)
			if half >= 72:
				for side: int in [-1, 1]:
					var cx: int = 320 + side * 78
					for r: int in 5:
						var hw: int = 2 - absi(r - 2)
						draw_rect(Rect2(cx - hw, y - 40 + r, hw * 2 + 1, 1), Color("9a1d3c") if r < 2 else Color("7a2e3a"))
			# R62F begin
			if not R62Frame.title_lean():  # Run 62 F (D5): the title is its name and its entries (the lead: cut "DEMO 3   THE SHOWCASE")
				UiStyle.text_mid(self, Vector2(320.0, float(y + 10)), "DEMO 3   THE SHOWCASE", UiStyle.SOFT)
			# R62F end
		_entries()

	func _controls() -> void:
		var p: Rect2 = ShowcaseTitle.PANEL
		# session 4 (the lead: the kit's frame and the header were orange-gold; gold means parry only): an ink plate in a steel frame with
		# stepped corners and an ivory header, like the boss bar
		draw_rect(Rect2(p.position.x + 1.0, p.position.y + 1.0, p.size.x - 2.0, p.size.y - 2.0), UiStyle.INK)
		draw_rect(Rect2(p.position.x + 2.0, p.position.y, p.size.x - 4.0, 1.0), ShowcaseTitle.STEEL_HI)
		draw_rect(Rect2(p.position.x + 2.0, p.end.y - 1.0, p.size.x - 4.0, 1.0), ShowcaseTitle.STEEL)
		draw_rect(Rect2(p.position.x, p.position.y + 2.0, 1.0, p.size.y - 4.0), ShowcaseTitle.STEEL)
		draw_rect(Rect2(p.end.x - 1.0, p.position.y + 2.0, 1.0, p.size.y - 4.0), ShowcaseTitle.STEEL)
		for cx: float in [p.position.x + 1.0, p.end.x - 2.0]:
			for cy: float in [p.position.y + 1.0, p.end.y - 2.0]:
				draw_rect(Rect2(cx, cy, 1.0, 1.0), ShowcaseTitle.STEEL)
		UiStyle.text(self, Vector2(p.position.x + 14.0, p.position.y + 12.0), "CONTROLS", ShowcaseTitle.IVORY)
		draw_rect(Rect2(p.position.x + 14.0, p.position.y + 22.0, float(UiStyle.width("CONTROLS")) + 8.0, 1.0), ShowcaseTitle.STEEL)
		var rows: Array[Array] = ShowcaseTitle.control_rows()
		var y: float = p.position.y + 38.0
		for r: Array in rows:
			UiStyle.text(self, Vector2(p.position.x + 24.0, y + 1.0), String(r[0]), UiStyle.CREAM)
			var pairs: Array = [[String(r[1]), ""]]
			if String(r[2]) != "":
				pairs.append([String(r[2]), ""])
			UiStyle.key_line(self, Vector2(p.position.x + 232.0, y), pairs)
			y += 20.0
		draw_rect(Rect2(p.position.x + 14.0, p.end.y - 30.0, p.size.x - 28.0, 1.0), ShowcaseTitle.STEEL)
		# R59F begin
		if R59Scope.title() or R60Scope.frame():  # Run 59 F (N16, the audit): the fall is gone: its line is dropped (nothing new written); Run 60 F (U12): with R60 FRAME too
			UiStyle.text(self, Vector2(p.position.x + 14.0, p.end.y - 22.0), "ESC PAUSES.", UiStyle.SOFT)
			_press()
			return
		# R59F end
		UiStyle.text(self, Vector2(p.position.x + 14.0, p.end.y - 22.0), "ESC PAUSES.  THE FALL TEACHES THE REST.", UiStyle.SOFT)
		_press()
