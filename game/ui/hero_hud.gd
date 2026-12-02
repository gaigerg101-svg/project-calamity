class_name HeroHud
extends CanvasLayer
## Night 02 A2, redrawn in Run 10 (lane D, contract 3 in docs/design/R10_CONTRACTS.md): the hero's HUD, in its own CanvasLayer that
## the hero adds to itself (so every room has it and no room file changes).
##
## Run 10 layout: one compact cluster in the top-left corner (Hollow Knight / Blasphemous: everything you need in one glance, the
## currency right under the life), the weapon and its right-click special as two framed slots with key marks and a cooldown sweep
## (Dead Cells' skill slots), drawn bars (assets/ui/hud, tools/ui/build_hud_kit.py):
##   [weapon][special]  (heart) ==== health (one notch per hit point) ====
##                      (gem)   ==== mana (the special's price is a tick) ====  . . .  (the hold's free swings)
##   (wings: flight)    (drop) 12   (the Ichor purse)
##   name tag: the weapon / special you just switched to, for 1.5 s.
## Nodes by name (tests and other lanes find them): HeroHud/Root (640x360) > HealthBar, ManaBar, IchorCounter, WeaponIcon,
## SpecialIcon (> Cooldown), FlightMeter (only while the wings fly or glide), Toasts (Events.hud_toast), LowHealthPulse.
## HeroHud/Face keeps the KEY CARD (the key list for the first seconds of a run in a lab) and, with F2 MENU > R10 HUD OFF, the old HUD.
## Everything is drawn at native size with whole-pixel rectangles and the 8 px body font (UiStyle); nothing is scaled or rotated,
## every colour is opaque; the low-health edge is an ordered dither.

const LAYER_NUMBER: int = 40  ## under the F2 menu (50), over the room
const KEYS_TAB: String = "KEYS"
const BAR_W: int = 80  ## the fill of both bars (tests read the fills in these pixels)
const BAR_H: int = 6
const ORIGIN: Vector2 = Vector2(8.0, 8.0)  ## the OLD HUD's corner (F2 R10 HUD OFF)
const FLASH_F: int = 18
const CARD_MIN_F: int = 180
const CARD_MAX_F: int = 900
const FONT_SIZE: int = 16
## Run 10: the new cluster.
const R10_ROW: StringName = &"r10d_hud"
const AT_WEAPON: Vector2 = Vector2(6.0, 6.0)
const AT_SPECIAL: Vector2 = Vector2(30.0, 6.0)
const AT_HP: Vector2 = Vector2(55.0, 6.0)  ## the frame; the fill sits at +12, +3
const AT_MANA: Vector2 = Vector2(55.0, 19.0)
const AT_ICHOR: Vector2 = Vector2(66.0, 31.0)
const AT_FLIGHT: Vector2 = Vector2(6.0, 31.0)
const AT_LEVEL: Vector2 = Vector2(98.0, 29.0)  ## Run 22 B (GG F4): the level rail sits on the plate's lower edge, right of the Ichor counter (Run 23 lead: 3 rows, 29-31)
const LEVEL_BAR_W: int = 48
const LEVEL_BAR_H: int = 3  ## Run 23 lead (the critic: "a hairline"): 3 rows on the plate's last rows (the plate does not grow)
const AT_TAG: Vector2 = Vector2(6.0, 44.0)
const AT_TOAST: Vector2 = Vector2(6.0, 62.0)  ## toasts stack down from here, under the name tag
const FILL_OFF: Vector2 = Vector2(12.0, 3.0)
const HIT_F: int = 6  ## the bar's rim flashes cream this long on a hit
const GHOST_HOLD_F: int = 14  ## the chunk just lost stays light this long, then drains
const GHOST_DRAIN_PX: int = 2  ## px per tick
const PULSE_F: int = 48  ## one low-health heartbeat
const READY_F: int = 10  ## the gold ring when the special is ready again
const TAG_F: int = 72  ## the name tag's life (1.2 s)
const TOAST_F: int = 150
## Run 10 (lead, b3): the room card and the death moment, each with ONE F2 OFF row (MENU > R10 ROOM CARD / R10 DEATH DIM).
const ROOM_F: int = 90  ## the room's name: 1.5 s, the last 24 ticks dither away
const ROOM_FADE_F: int = 24
const DEATH_IN_F: int = 18  ## the screen dims over 0.3 s, holds until the respawn
const ROOM_NAMES: Dictionary = {  ## scene file -> the name the card shows (placeholders, GG to name the rooms)
	"combat_lab": "The Training Hall", "movement_lab": "The Movement Yard", "forest_boss": "The Sapheart's Hollow",
	"desire_arena": "Desire's Hall", "worm_arena": "The Vein", "bright_room": "The Sunlit Cloister", "pitch_room": "The Dark Stacks",
	"rain_room": "The Rain Court",
}
const TOAST_MAX: int = 3

const INK: Color = Color("0b0912")
const CREAM: Color = Color("f8f2e0")
const GOLD: Color = Color("ffc934")
## Run 30 S (lane F's gold-reserve check on every Forest frame: the HUD's studs, ready ring, ichor count and special mark were parry gold):
## the HUD's trim is brass (desire_gold_2 / desire_ivory_2); parry gold stays for parry alone (the mana bar's parry refill keeps it).
const BRASS: Color = Color("b08d57")
const BRASS_HI: Color = Color("b8a58a")
static var _brass: Dictionary = {}  ## texture rid -> its brass copy


## A HUD texture with parry gold (#ffc934 / #fff08a) recoloured to brass; cached; whole pixels, alpha untouched.
static func brass_tex(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var key: RID = t.get_rid()
	if _brass.has(key):
		return _brass[key] as Texture2D
	var img: Image = t.get_image()
	if img == null:
		_brass[key] = t
		return t
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var g: Color = Color("ffc934")
	var gh: Color = Color("fff08a")
	var changed: bool = false
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var o: Color = Color(c.r, c.g, c.b, 1.0)
			if o.is_equal_approx(g):
				img.set_pixel(x, y, Color(BRASS.r, BRASS.g, BRASS.b, c.a))
				changed = true
			elif o.is_equal_approx(gh):
				img.set_pixel(x, y, Color(BRASS_HI.r, BRASS_HI.g, BRASS_HI.b, c.a))
				changed = true
	var out: Texture2D = ImageTexture.create_from_image(img) if changed else t
	_brass[key] = out
	return out
const WARN: Color = Color("e0314a")
const HP_FILL: Color = Color("e0314a")
const HP_BACK: Color = Color("4e1030")
const HP_SHADE: Color = Color("9a1d3c")
const MANA_FILL: Color = Color("8f80f0")  ## the Arcanum ramp (HeroCombat.RAMPS)
const MANA_BACK: Color = Color("2e2273")
const MANA_SHADE: Color = Color("5b47c9")
const MANA_HI: Color = Color("d0c8ff")
const PANEL_BG: Color = Color("1a1526")
const PANEL_EDGE: Color = Color("8a4410")
const SCHOOL: Dictionary[StringName, Color] = {
	&"ferrum": Color("e0314a"), &"sagitta": Color("2ed0be"), &"arcanum": Color("8f80f0"), &"umbra": Color("e8823a"),
}
const SCHOOL_NAME: Dictionary[StringName, String] = {
	&"ferrum": "FERRUM", &"sagitta": "SAGITTA", &"arcanum": "ARCANUM", &"umbra": "UMBRA",
}

## Tests switch it off so a hero spawned in a test has no HUD; headless runs never get one by themselves either.
static var enabled: bool = true
## The key card is shown once per run of the game, in the first room that has a hero (a second lab does not show it again).
static var card_seen: bool = false

var hero: Hero
var flash_f: int = 0
var card_on: bool = false
var card_f: int = 0
var refusals: int = 0  ## Events.mana_refused seen (tests)
var screen: SkillTreeScreen  ## the Tab screen (the HUD opens it)
## Run 10 state (tests read these)
var hit_f: int = 0  ## ticks of the hit flash left
var ichor_disp: int = -1  ## Run 22 B: the number the Ichor counter shows (it counts UP to the purse when shards land on it)
var ichor_pop_f: int = 0  ## ticks the counter is bright / hopped after a shard landed
var ichor_step_t: int = 0
var level_flash_f: int = 0  ## Run 22 B: the level rail flashes cream this long after a level-up
## Run 24 lead (lane A's look, assets/hero_fx/r24/save_mark.png): when the chain saves its checkpoint (a room entered: Chain.log gets "room:<id>"),
## his eye's opal glint plays once right of "LV n" (~1.3 s, 6 drawings of 13 x 13, native size). No text.
## Run 25 (the Run 24 critic: "a tiny +"): lane A's 19 px glint (arms 8 px, a second ring of rose sparkles, ink outline; never gold), drawn new, never scaled.
const SAVE_MARK: String = "res://assets/hero_fx/r25/save_mark_19.png"
const SAVE_MARK_PX: int = 19
const SAVE_MARK_TICKS: Array[int] = [3, 3, 3, 60, 5, 5]  ## save_mark.json: 50, 50, 50, 1000, 83, 83 ms
var save_mark_f: int = -1  ## -1 none, else ticks since the save
var save_marks: int = 0  ## marks started (tests)
var _chain_log_n: int = -1
var _save_mark_tex: Texture2D = null
var ghost_px: int = 0  ## the right end of the lost chunk (px of the fill); 0 = none
var ghost_hold: int = 0
var pulse_f: int = 0  ## counts while health is low
var ready_f: int = 0
var pop_f: int = 0  ## Run 35 U (R35 WEAPON HUD): ticks of the weapon frame's pop left after a switch
var tag_text: String = ""
var tag_f: int = 0
var toasts: Array[Dictionary] = []  ## {text, kind, f}
var room_title: String = ""
var room_f: int = 0  ## ticks of the room card left
var dead_f: int = -1  ## -1 alive, else ticks since Events.hero_died
var parts: Dictionary[StringName, Control] = {}
var _skills_seen: int = -1
var _face: _Face
var _root: Control
var _shown_hp: int = -1
var _last_weapon: StringName = &""
var _last_special: String = ""
var _last_cd: float = 0.0


## Hero._ready: a HUD for live play (a real window, no tape). Tests build one with attach().
static func auto_attach(h: Hero) -> void:
	if not enabled or DisplayServer.get_name() == "headless":
		return
	var hud: HeroHud = attach(h)
	PlaytestLog.ensure(h.get_tree())  # Run 35 U item 7: this session's playtest log (live play only)
	if not Bridge.playing and not card_seen:
		hud.show_card()


static func attach(h: Hero) -> HeroHud:
	var hud: HeroHud = HeroHud.new()
	hud.name = "HeroHud"
	h.add_child(hud)
	hud.setup(h)
	var r: Reticle = Reticle.new()  # Run 33 S: the 5x5 cross at the mouse in play
	hud.add_child(r)
	return hud


## F2 MENU > R10 HUD: ON = the Run 10 drawn HUD (default), OFF = the Run 09 code-drawn bars.
static func r10_on() -> bool:  # Run 22 (R22-L13): MENU > R10 HUD, R10 F2 STYLE, R10 PAUSE STYLE retired (always the drawn HUD and menus)
	return true


## Run 21 lead (GG C8 / F2 / H11, "new UI"): one drawn plate behind the slots and the bars (tools/r21/lead_hud_plate.py), and no Ichor
## counter in the story's rooms (it has no use there: nothing is bought in the showcase). OFF = Run 20.
## Run 22 lead (RETIRE_LIST R22-L3/L4): both always on; F2 MENU > R21 HUD PLATE and R21 NO ICHOR IN THE STORY retired (GG 13 Nov).
const AT_PLATE: Vector2 = Vector2(2.0, 2.0)


static func plate_on() -> bool:
	return true


func ichor_shown() -> bool:
	if not is_inside_tree():
		return true
	return not DamageNumber.story_scene(get_tree())


func setup(h: Hero) -> void:
	hero = h
	layer = LAYER_NUMBER
	# R60F begin
	if R60Scope.upgrades():  # Run 60 F (U7): the TAB: UPGRADE READY cue (no node with the row OFF)
		var cue: R60Upgrades = R60Upgrades.new()
		cue.name = "R60UpgradeCue"
		cue.hero = h
		add_child(cue)
	# R60F end
	# R63K begin
	if R63Tips.on():  # Run 63 K (C6): the one tip line (no node with both K rows OFF)
		var tips: R63Tips = R63Tips.new()
		tips.name = "R63Tips"
		tips.hero = h
		add_child(tips)
	if R63Waves.on():  # Run 63 K (W5): WAVE n / N and the last foe's finish over every SnowLock (no node with R63 COMBAT OFF)
		var waves: R63Waves = R63Waves.new()
		waves.name = "R63Waves"
		waves.hero = h
		add_child(waves)
	# R63K end
	# R61F begin
	if R61Scope.death():  # Run 61 F (N12): the death screen listens to Events.hero_died (one static hook; it adds no node until a death)
		R61Death.listen()
	# R61F end
	# R62M begin
	if R62Scope.map():  # Run 62 M (D3): the map's node (M opens it; Esc > MAP calls R62Map.open_from); no node with UI > R62 MAP OFF
		R62Map.attach(h)
	# R62M end
	_face = _Face.new()
	_face.name = "Face"
	_face.hud = self
	_face.position = Vector2.ZERO
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_face)
	_build_root()
	Events.mana_refused.connect(_on_refused)
	Events.hud_toast.connect(_on_toast)
	Loadout.leveled_up.connect(_on_leveled_up)  # Run 22 B: the level rail flashes
	if Events.has_signal(&"special_changed"):
		Events.special_changed.connect(_on_special_changed)
	screen = SkillTreeScreen.attach(h)
	_shown_hp = h.hp
	Events.hero_died.connect(_on_died)
	Events.hero_respawned.connect(_on_respawned)
	_show_room_card()
	process_mode = Node.PROCESS_MODE_ALWAYS  # the card still dismisses and the bars still draw while the F2 menu has the game paused


func _build_root() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.size = Vector2(640.0, 360.0)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	var specs: Array[Array] = [  # [name, position, size] (local drawing starts at the part's top-left)
		[&"LowHealthPulse", Vector2.ZERO, Vector2(640, 360)],
		[&"Plate", AT_PLATE, Vector2(154, 30)],  # Run 21: under the slots and bars
		[&"WeaponIcon", AT_WEAPON, Vector2(22, 22)],
		[&"SpecialIcon", AT_SPECIAL, Vector2(22, 22)],
		[&"R35Weapon", Vector2(2, 2), Vector2(48, 44)],  # Run 35 U: the weapon in hand, big and framed, its special a round glass on the corner (the two slots above hide while it is ON)
		[&"HealthBar", AT_HP, Vector2(96, 12)],
		[&"ManaBar", AT_MANA, Vector2(126, 10)],  # Run 12 D: +10 px for the cast cue hint
		[&"IchorCounter", AT_ICHOR, Vector2(60, 10)],
		[&"LevelBar", AT_LEVEL, Vector2(58, 15)],  # Run 22 B: a 2-row rail on the plate's lower edge + "LV n" under it
		[&"FlightMeter", AT_FLIGHT, Vector2(56, 8)],
		[&"Toasts", Vector2.ZERO, Vector2(640, 360)],
		[&"NameTag", AT_TAG, Vector2(200, 16)],
		[&"RoomCard", Vector2.ZERO, Vector2(640, 360)],
		[&"DeathDim", Vector2.ZERO, Vector2(640, 360)],
	]
	for s: Array in specs:
		var p: _Part = _Part.new()
		p.name = String(s[0])
		p.kind = s[0]
		p.hud = self
		p.position = s[1]
		p.size = s[2]
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_root.add_child(p)
		parts[s[0]] = p
	var rc: Control = parts.get(&"RoomCard", null)
	if rc != null:
		var sh: Shader = Shader.new()
		sh.code = DITHER_FADE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		rc.material = mat
	var cd: _Part = _Part.new()  # the sweep over the special's glyph (its own node: contract 3)
	cd.name = "Cooldown"
	cd.kind = &"Cooldown"
	cd.hud = self
	cd.position = Vector2(3, 3)
	cd.size = Vector2(16, 16)
	cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts[&"SpecialIcon"].add_child(cd)
	parts[&"Cooldown"] = cd


static func room_card_on() -> bool:
	return true


## Run 29 D (the text family, data/ui/text_family.json): the room card's name and rule colours (the specimen tool reads these).
static func room_card_col() -> Color:
	return UiStyle.CREAM  # Run 29 D: never gold (gold = parry only; the Build 1 critic: the room title in blackletter gold)


static func room_rule_col() -> Color:
	return UiStyle.DIM


static func death_dim_on() -> bool:
	return true


## The room's name from the scene file it was loaded from (ROOM_NAMES), "" when the room has none.
func _show_room_card() -> void:
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	var file: String = scene.scene_file_path.get_file().get_basename() if scene != null else ""
	room_title = str(ROOM_NAMES.get(file, "")) if not file.ends_with("_arena") else ""  # critic b4: a boss room has the boss's own name card and bar
	if scene != null and not PlaceNames.place_of(scene.scene_file_path).is_empty():
		room_title = ""  # Run 33 S: a story place's name is PlaceNames' banner at the top (never two names)
	room_f = ROOM_F if room_title != "" and room_card_on() and not Bridge.playing else 0


## True while a death moment runs on any HUD (the boss bar hides meanwhile, critic b4).
static var death_active: bool = false


func _on_died(_pos: Vector2) -> void:
	dead_f = 0
	death_active = death_dim_on()


func _on_respawned(_pos: Vector2) -> void:
	dead_f = -1
	death_active = false


func _exit_tree() -> void:
	death_active = false
	for pair: Array in [[Events.hero_died, _on_died], [Events.hero_respawned, _on_respawned]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)
	if Events.mana_refused.is_connected(_on_refused):
		Events.mana_refused.disconnect(_on_refused)
	if Events.hud_toast.is_connected(_on_toast):
		Events.hud_toast.disconnect(_on_toast)
	if Events.has_signal(&"special_changed") and Events.special_changed.is_connected(_on_special_changed):
		Events.special_changed.disconnect(_on_special_changed)


func show_card() -> void:
	card_on = true
	card_f = 0
	card_seen = true


func dismiss_card() -> void:
	card_on = false


func _on_refused(_pos: Vector2) -> void:
	flash_f = FLASH_F
	refusals += 1


## Events.hud_toast: a short line in the toast plate under the HUD block (top left) (kind: info cream, gain gold, warn red). At most 3 at once.
func _on_toast(text: String, kind: StringName) -> void:
	toast(text, kind)


func toast(text: String, kind: StringName = &"info") -> void:
	for t: Dictionary in toasts:
		if String(t["text"]) == text:  # the same line again: it stays up longer, never stacks twice
			t["f"] = TOAST_F
			return
	toasts.append({"text": text, "kind": kind, "f": TOAST_F})
	while toasts.size() > TOAST_MAX:
		toasts.pop_front()


func _on_leveled_up(_level: int, _card: String) -> void:
	level_flash_f = 14


## Run 22 B (item 4): an Ichor shard landed on the counter (IchorTarget.arrived): it hops and brightens; the number counts up in _tick_ichor.
func ichor_landed(_n: int) -> void:
	ichor_pop_f = 8


## The number on the counter: the purse (Run 21) or, with F2 R22 ICHOR TO THE COUNTER ON, a count that steps up to it (a spend drops it at once).
func ichor_text() -> String:
	var real: int = Inventory.ichor()
	if not IchorTarget.on() or ichor_disp < 0 or ichor_disp > real:
		ichor_disp = real
	return str(ichor_disp)


func _tick_ichor() -> void:
	if ichor_pop_f > 0:
		ichor_pop_f -= 1
	var real: int = Inventory.ichor()
	if not IchorTarget.on() or ichor_disp < 0 or ichor_disp > real:
		ichor_disp = real
		return
	if ichor_disp < real:
		if ichor_step_t == 0:
			SoundCues.play_id(get_tree(), &"ichor_tick")  # one soft tick as the count starts (the event has its own gap)
		ichor_step_t += 1
		if ichor_step_t % 2 == 0:
			ichor_disp = mini(real, ichor_disp + maxi(1, (real - ichor_disp) / 4))
			ichor_pop_f = maxi(ichor_pop_f, 4)
	else:
		ichor_step_t = 0


func _on_special_changed(_weapon: StringName, _special: StringName) -> void:
	_last_special = ""  # the next tick shows the name tag


func _physics_process(_delta: float) -> void:
	if screen != null and hero != null and hero.input.tick != _skills_seen and hero.input.pressed(&"skills"):
		_skills_seen = hero.input.tick
		if Kit.has(&"tab") or screen.is_open:
			screen.toggle()  # Tab (Run 30 S: dead before the first shrine: no menu, no hint)
	if get_tree().paused:
		return
	if flash_f > 0:
		flash_f -= 1
	if card_on:
		card_f += 1
		if card_f >= CARD_MAX_F:
			card_on = false
	_tick_r10()


func _tick_r10() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	R35Assist.keep_full(hero)  # Run 35 U item 6: DAMAGE TAKEN 0 % keeps the bar full
	# hit flash and the lost chunk (a "ghost" that holds, then drains to the new fill)
	if _shown_hp >= 0 and hero.hp < _shown_hp:
		hit_f = HIT_F
		var before: int = clampi(roundi(float(_shown_hp) / float(maxi(hero.max_hp, 1)) * float(BAR_W)), 0, BAR_W)
		ghost_px = maxi(ghost_px, before)
		ghost_hold = GHOST_HOLD_F
	_shown_hp = hero.hp
	if level_flash_f > 0:
		level_flash_f -= 1
	_watch_chain_save()
	_tick_ichor()
	if hit_f > 0:
		hit_f -= 1
	if ghost_hold > 0:
		ghost_hold -= 1
	elif ghost_px > 0:
		ghost_px = maxi(0, ghost_px - GHOST_DRAIN_PX)
		if ghost_px <= hp_fill():
			ghost_px = 0
	pulse_f = pulse_f + 1 if low_health() else 0
	# special ready again: a gold ring for a few ticks
	var cd: float = special_cooldown()
	if _last_cd > 0.0 and cd <= 0.0 and hero.combat != null and hero.combat.weapon == _last_weapon:  # not on a weapon switch
		ready_f = READY_F
	_last_cd = cd
	if ready_f > 0:
		ready_f -= 1
	# a new weapon or special: its name for a moment
	var w: StringName = hero.combat.weapon if hero.combat != null else &""
	var sp: String = special_name()
	if w != _last_weapon and _last_weapon != &"":
		pop_f = R35Hud.pop_ticks()  # Run 35 U: the weapon frame pops (a hop and a rim), never a name
	if pop_f > 0:
		pop_f -= 1
	if w != _last_weapon or sp != _last_special:
		if _last_weapon != &"" or _last_special != "":  # Run 10 (critic): the special's name only, quiet colour, short life
			tag_text = sp if sp != "" else SCHOOL_NAME.get(w, String(w).to_upper())
			tag_f = TAG_F
		_last_weapon = w
		_last_special = sp
	if tag_f > 0:
		tag_f -= 1
	if room_f > 0:
		room_f -= 1
	if dead_f >= 0:
		dead_f += 1
	for t: Dictionary in toasts:
		t["f"] = int(t["f"]) - 1
	var keep: Array[Dictionary] = []
	for t2: Dictionary in toasts:
		if int(t2["f"]) > 0:
			keep.append(t2)
	toasts = keep


## Any key, click or pad button closes the card once it has been up for CARD_MIN_F frames.
func _input(event: InputEvent) -> void:
	InputPrompts.note(event)  # Run 11 D: the prompts follow the last device used
	if not card_on or card_f < CARD_MIN_F:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		if event.is_pressed() and not (event is InputEventKey and (event as InputEventKey).echo):
			card_on = false


func _process(_delta: float) -> void:
	if _face != null:
		_face.queue_redraw()
	var on: bool = r10_on()
	if _root != null:
		_root.visible = on
		if on:
			for p: Control in parts.values():
				p.queue_redraw()
			var fm: Control = parts.get(&"FlightMeter", null)
			if fm != null:
				fm.visible = flight_shown()
				fm.position = Vector2(48, 43) if R35Hud.on() else AT_FLIGHT  # Run 35 U: clear of the round glass


## Run 30 S: the HUD grows with the story (Kit): health only at first; mana, the weapon and its special at the awakening; the Ichor
## counter at the first drop; the level rail at the shrine. Outside BEGIN's story (Kit.active() false) every part shows.
const PART_KIT: Dictionary[StringName, StringName] = {
	&"ManaBar": &"mana", &"WeaponIcon": &"weapon", &"SpecialIcon": &"weapon", &"Cooldown": &"weapon", &"R35Weapon": &"weapon",
	&"IchorCounter": &"ichor", &"LevelBar": &"level", &"FlightMeter": &"wings",
}


static func part_shown(kind: StringName) -> bool:
	return Kit.has(PART_KIT.get(kind, &"") as StringName)


# ------------------------------------------------------------------ numbers the bars show (tests read them)
func hp_fill() -> int:
	if hero == null:
		return 0
	return clampi(roundi(float(hero.hp) / float(maxi(hero.max_hp, 1)) * float(BAR_W)), 0, BAR_W)


func mana_fill() -> int:
	if hero == null or hero.combat == null:
		return 0
	var bw: int = mana_bar_px()
	return clampi(roundi(hero.combat.mana / maxf(hero.combat.mana_max, 1.0) * float(bw)), 0, bw)


## Run 31 B (GG note 14, "barely any mana"): with R31 SCARCE MANA active the bar's own length follows the pool (100 = the whole bar), so
## 30 mana is a short bar that grows as the shrine's levels and gear raise it; the rest of the frame is sealed (ink). Else the whole bar.
func mana_bar_px() -> int:
	if hero == null or hero.combat == null or not ManaMomentum.scarce() or hero.combat.mana_max >= MANA_BASE:
		return BAR_W
	return clampi(roundi(float(BAR_W) * hero.combat.mana_max / MANA_BASE), 8, BAR_W)


## Where the special's price sits on the mana bar (px from the left edge).
func special_mark() -> int:
	if hero == null or hero.combat == null:
		return 0
	var bw: int = mana_bar_px()
	return clampi(roundi(hero.combat.special_cost() / maxf(hero.combat.mana_max, 1.0) * float(bw)), 0, bw)


## Free swings the hold in progress still has (all of them when no hold runs).
func free_pips() -> int:
	if hero == null or hero.combat == null:
		return 0
	return maxi(0, hero.combat.free_swings() - maxi(hero.combat.hold_swings, 0))


func flashing() -> bool:
	return flash_f > 0 and (flash_f / 2) % 2 == 0


## Health at a quarter or less (and alive): the heart beats and the screen edge pulses red.
func low_health() -> bool:
	return hero != null and hero.hp > 0 and hero.hp * 4 <= hero.max_hp + 1 and hero.max_hp >= 2


## Lane C's HeroCombat.special_cooldown_frac() when it exists (0 = ready, 1 = just used).
func special_cooldown() -> float:
	if hero == null or hero.combat == null or not hero.combat.has_method(&"special_cooldown_frac"):
		return 0.0
	return clampf(float(hero.combat.call(&"special_cooldown_frac")), 0.0, 1.0)


## The right-click special in hand: lane C's current_special when it exists, else the Run 06 alternate / the weapon's own special.
func special_id() -> StringName:
	if hero == null or hero.combat == null:
		return &""
	var w: StringName = hero.combat.weapon
	if hero.combat.has_method(&"current_special"):
		return StringName(str(hero.combat.call(&"current_special", w)))
	var sp: Dictionary = SkillTree.special_def(w)
	return StringName(str(sp.get("id", ""))) if not sp.is_empty() else &""


## Lane C's skill node of the special in hand ("" = none): SkillNodes.special_node(weapon, current_special) ("" special = the base one).
func special_node() -> StringName:
	if hero == null or hero.combat == null or not hero.combat.has_method(&"current_special"):
		return &""
	return SkillNodes.special_node(hero.combat.weapon, special_id())


func special_unlocked() -> bool:
	if hero == null or hero.combat == null:
		return false
	if hero.combat.has_method(&"current_special"):
		var n: StringName = special_node()
		return n != &"" and SkillNodes.is_owned(n)
	var sp: Dictionary = SkillTree.special_def(hero.combat.weapon)
	return not sp.is_empty() and SkillTree.is_unlocked(sp["id"])


func special_name() -> String:
	if hero == null or hero.combat == null:
		return ""
	var w: StringName = hero.combat.weapon
	if hero.combat.has_method(&"current_special"):
		if not special_unlocked():
			return ""
		return str(SkillNodes.node(special_node()).get("name", ""))
	var sp: Dictionary = SkillTree.special_def(w)
	if sp.is_empty():
		return ""
	return HeroHud.rmb_name(w, String(sp["name"])).to_upper() if SkillTree.is_unlocked(sp["id"]) else ""


## The name of lane C's skill node that equips `special` (data/skill_nodes.json, read once), "" when there is none yet.
static var _node_names: Dictionary = {}
static var _names_loaded: bool = false


static func _skill_node_name(special: StringName) -> String:
	if special == &"":
		return ""
	if not _names_loaded:
		_names_loaded = true
		var path: String = "res://data/skill_nodes.json"
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				for n: Variant in ((parsed as Dictionary).get("nodes", []) as Array):
					var d: Dictionary = n as Dictionary
					var nm: String = str(d.get("name", ""))
					_node_names[str(d.get("id", ""))] = nm
					if str(d.get("special", "")) != "" and not _node_names.has("sp:" + str(d.get("special", ""))):
						_node_names["sp:" + str(d.get("special", ""))] = nm
	return str(_node_names.get("sp:" + String(special), _node_names.get(String(special), "")))


## The flight meter shows while the wings carry him (flying) or he glides on them.
func flight_shown() -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	var wings: bool = hero.has_method(&"wings_fly") and bool(hero.call(&"wings_fly"))
	return wings and (hero.flying or hero.gliding)


## 0..1 of the wing flight left.
func flight_frac() -> float:
	if hero == null or not hero.has_method(&"wing_flight_time"):
		return 0.0
	var full: float = float(hero.call(&"wing_flight_time"))
	return clampf(hero.flight_left / full, 0.0, 1.0) if full > 0.0 else 0.0


# ------------------------------------------------------------------ the key list
## The name of an action's key on the card. `prefer_mouse`: its mouse button when it has one ("LMB"); `prefer_key`: that physical key
## when the action has it (Shift for the dash, which also has L); else the first key bound to it.
static func binding(action: StringName, prefer_mouse: bool = false, prefer_key: int = 0) -> String:
	if not InputMap.has_action(action):
		return "-"
	if InputPrompts.pad() and InputPrompts.pad_label(action) != "":  # Run 11 D: a pad player reads pad buttons
		return InputPrompts.pad_label(action)
	var mouse: String = ""
	var key: String = ""
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventMouseButton and mouse == "":
			mouse = _mouse_name((e as InputEventMouseButton).button_index)
		elif e is InputEventKey:
			if key == "" or (prefer_key != 0 and (e as InputEventKey).physical_keycode == prefer_key):
				key = InputNames.short(e)
	if prefer_mouse and mouse != "":
		return mouse
	return key if key != "" else (mouse if mouse != "" else "-")


## Every binding of an action worth showing: "LMB / J" (the mouse button, then the first key).
static func both(action: StringName) -> String:
	var a: String = binding(action, true)
	var b: String = binding(action, false)
	return a if a == b else "%s / %s" % [a, b]


static func _mouse_name(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
	return "MOUSE %d" % button


## Run 06 C2: the name of the right-click move in hand: the equipped alternate (the skill screen picks it), else the weapon's own special `base`.
static func rmb_name(w: StringName, base: String) -> String:
	var alt: Dictionary = Loadout.rmb_alt_for(w)
	return String(alt.get("name", base)).to_upper() if not alt.is_empty() else base


## The lines of the key card, from the keys bound right now. Plain English, at most about 46 characters each.
static func card_lines(special_cost: float = 25.0) -> Array[String]:
	if HintTable.on():
		return short_card_lines()
	var out: Array[String] = []
	out.append("%s ATTACK   HOLD TO KEEP SWINGING" % binding(&"attack_a", true))
	if InputPrompts.pad():  # Run 11 D
		out.append("%s SPECIAL   %s SWAP SPECIAL   %d MANA" % [binding(&"attack_b"), binding(&"special_next"), roundi(special_cost)])
	else:  # Run 11 D: C and the mouse side buttons fire the special too (a trackpad has no easy right click)
		out.append("%s SPECIAL   %s ALSO SPECIAL   COSTS %d MANA" % [binding(&"attack_b", true), binding(&"attack_b", false, KEY_C), roundi(special_cost)])
	out.append("%s JUMP   %s DASH   %s PARRY" % [binding(&"jump"), binding(&"dash", false, KEY_SHIFT), binding(&"parry")])
	# Run 07 B0: only the weapons that are offered (sword + magic): keys 1-2, not 1-4
	if InputPrompts.pad():
		out.append("%s GRAPPLE   DPAD WEAPON   %s HEAL" % [binding(&"grapple"), binding(&"vial")])
	else:
		out.append("%s GRAPPLE   %s-%s: WEAPON   WHEEL: SPECIAL" % [binding(&"grapple"), binding(&"weapon_1"), binding(HeroCombat.WEAPON_ACTIONS[maxi(0, HeroCombat.shown_types().size() - 1)])])
	if InputPrompts.pad():  # Run 11 D: the pad's Start pauses
		out.append("%s SKILLS   %s PAUSE" % [binding(&"skills"), binding(&"pause")])
	else:
		out.append("%s SKILLS   F2 MENU   ESC PAUSE" % binding(&"skills"))
	return out


## Run 34 U (R34 SHORT HINTS ON; GG's class playtest: too many words): the key card in four short lines, one word a key, every word from data/ui/hints.json
## "keys" (38 words became 11 with its title). Nothing about holding, costs, the second special key, wheels or F2: the Esc menu and the Grimoire say the rest.
static func short_card_lines() -> Array[String]:
	var w: Callable = func(id: String, old: String) -> String: return HintTable.key_word(id, old)
	var out: Array[String] = []
	out.append("%s %s   %s %s" % [binding(&"attack_a", true), w.call("attack", "ATTACK"), binding(&"attack_b", true), w.call("special", "SPECIAL")])
	out.append("%s %s   %s %s   %s %s" % [binding(&"jump"), w.call("jump", "JUMP"), binding(&"dash", false, KEY_SHIFT), w.call("dash", "DASH"), binding(&"parry"), w.call("parry", "PARRY")])
	if InputPrompts.pad():
		out.append("%s %s   %s %s   %s %s" % [binding(&"grapple"), w.call("grapple", "GRAPPLE"), binding(&"skills"), w.call("skills", "SKILLS"), binding(&"vial"), w.call("heal", "HEAL")])
		out.append("DPAD %s   %s %s" % [w.call("weapon", "WEAPON"), binding(&"pause"), w.call("pause", "PAUSE")])
	else:
		out.append("%s %s   %s %s" % [binding(&"grapple"), w.call("grapple", "GRAPPLE"), binding(&"skills"), w.call("skills", "SKILLS")])
		out.append("%s-%s %s   ESC %s" % [binding(&"weapon_1"), binding(HeroCombat.WEAPON_ACTIONS[maxi(0, HeroCombat.shown_types().size() - 1)]), w.call("weapon", "WEAPON"), w.call("pause", "PAUSE")])
	return out


## The F2 KEYS tab: one read-only row per key, rewritten from the keys bound right now (the menu calls it when the tab opens).
static func register_keys_tab() -> void:
	var rows: Array[Array] = [
		[&"key_attack", "ATTACK", both(&"attack_a"), "the weapon in hand; hold to keep swinging (the first 3 swings are free)"],
		[&"key_special", "SPECIAL", both(&"attack_b"), "the weapon's special move; costs 25 mana"],
		[&"key_jump", "JUMP", binding(&"jump"), "hold for a higher jump; jump again in the air with the double jump"],
		# R62F begin
		[&"key_dash", "DASH", ("%s" if R62Scope.dash_key() else "%s / DOUBLE TAP") % binding(&"dash", false, KEY_SHIFT), "a quick dash" if R62Scope.dash_key() else "a quick dash; double tap left or right works too"],  # R62F: FEEL > R62 DASH KEY ONLY (lane B's row): no double tap taught
		# R62F end
		[&"key_parry", "PARRY", binding(&"parry"), "gold attacks only; red ones you dodge"],
		[&"key_grapple", "GRAPPLE", "%s / %s" % [binding(&"grapple"), _mouse_name(MOUSE_BUTTON_MIDDLE)], "hooks the nearest tile, platform or ring toward the mouse"],
		[&"key_weapon", "WEAPON", "%s-%s / WHEEL" % [binding(&"weapon_1"), binding(HeroCombat.WEAPON_ACTIONS[maxi(0, HeroCombat.shown_types().size() - 1)])], "1 Ferrum sword, 2 Arcanum magic (3 and 4 come back later)"],
		[&"key_skills", "SKILL TREE", binding(&"skills"), "the skill screen; unlock everything with the SKILLS tab here"],
		[&"key_menu", "THIS MENU", "F2", "the playtest menu; ESC pauses"],
		[&"key_aim", "AIM", "MOUSE", "attacks, spells and the grapple aim at the mouse"],
	]
	for r: Array in rows:
		F2Tunables.add_info(KEYS_TAB, r[0], r[1], r[2], r[3])


# ------------------------------------------------------------------ Run 10 drawing (one part per node)
func _draw_part(c: Control, kind: StringName) -> void:
	if hero == null or not is_instance_valid(hero) or hero.combat == null:
		return
	if not part_shown(kind):
		return  # Run 30 S: the HUD grows with the story
	match kind:
		&"HealthBar":
			_draw_hp(c)
		&"ManaBar":
			_draw_mana(c)
		&"Plate":
			if plate_on():
				c.draw_texture(HeroHud.brass_tex(UiStyle.hud("r21_plate")), Vector2.ZERO)
		&"IchorCounter":
			if not ichor_shown():
				return
			var ic: Texture2D = HeroHud.brass_tex(UiStyle.kit("ichor_icon"))
			var hop: float = -1.0 if ichor_pop_f > 3 else 0.0  # Run 22 B: a 1 px hop as a shard lands
			if not IchorIcon.draw_hud(c, Vector2(0.0, -1.0 + hop), ichor_pop_f) and ic != null:  # Run 45 M's new Ichor icon (F2 WORLD > R45 ICHOR, OFF by default); false = the old icon below
				c.draw_texture(ic, Vector2(0, -1 + hop))
			UiStyle.text(c, Vector2(10, hop), ichor_text(), BRASS_HI if ichor_pop_f > 0 else BRASS)
		&"LevelBar":
			_draw_level(c)
		&"WeaponIcon":
			if not R35Hud.on():
				_draw_weapon(c)
		&"SpecialIcon":
			if not R35Hud.on():
				_draw_special(c)
		&"Cooldown":
			if not R35Hud.on():
				_draw_cooldown(c)
		&"R35Weapon":
			if R35Hud.on():
				R35Hud.draw(self, c)
			# R63K begin: lane K: the three weapons under the frame (C3, SKILLS > R63 THREE WEAPONS) and the Headmaster's hex (B4, lane H's); OFF = nothing
			R63Hud.draw_weapons(self, c)
			R63Hud.draw_hex(self, c)
			# R63K end
		&"FlightMeter":
			c.draw_texture(HeroHud.brass_tex(UiStyle.hud("bar_flight")), Vector2.ZERO)
			var fw: int = roundi(flight_frac() * 44.0)
			if fw > 0:
				c.draw_texture_rect_region(HeroHud.brass_tex(UiStyle.hud("fill_flight")), Rect2(10, 3, fw, 3), Rect2(0, 0, fw, 3))
		&"NameTag":
			if not R35Hud.on() and tag_f > 0 and tag_text != "" and not (tag_f < 12 and tag_f % 4 < 2):  # blinks out (no alpha fade)
				UiStyle.text(c, Vector2(1, 2), tag_text, UiStyle.SOFT)  # Run 10 (critic b2): no plate, just the words (shadowed), gone after ~1.2 s
		&"Toasts":
			_draw_toasts(c)
		&"LowHealthPulse":
			_draw_pulse(c)
		&"RoomCard":
			_draw_room_card(c)
		&"DeathDim":
			_draw_death(c)


## Run 22 lane B (GG F4): the level bar. A 2-row rail on the plate's lower edge, right of the Ichor counter (the plate does not grow), filled by the Ichor
## EARNED towards the next level; its hue turns through the eye's opal cycle (silver-white, cyan, violet, rose; never gold); "LV n" under it. Hidden with F2
## SKILLS > R22 LEVELS off, and where the Ichor counter is hidden. A level-up flashes the fill cream for a few ticks.
func _draw_level(c: Control) -> void:
	if not ichor_shown() or not Loadout.levels_on():
		return
	var hue: Array = EyeTrail.opal_at(Engine.get_physics_frames())
	var centre: Color = hue[0] as Color
	var arms: Color = hue[1] as Color
	var ring: Color = hue[2] as Color
	var w: int = LEVEL_BAR_W
	var fill: int = roundi(Loadout.level_progress() * float(w))
	var bh: float = float(LEVEL_BAR_H)
	c.draw_rect(Rect2(1.0, 0.0, float(w + 2), bh), UiStyle.INK)  # a 1 px cap beyond each end: the rail reads as cut into the plate
	c.draw_rect(Rect2(2.0, 0.0, float(w), 1.0), UiStyle.CLOTH)
	c.draw_rect(Rect2(2.0, 1.0, float(w), bh - 1.0), UiStyle.DUSK)
	if fill > 0:
		var flash: bool = level_flash_f > 0 and (level_flash_f / 3) % 2 == 0
		c.draw_rect(Rect2(2.0, 0.0, float(fill), 1.0), UiStyle.CREAM if flash else centre)  # Run 23: a lit top row, the hue body, a darker foot
		c.draw_rect(Rect2(2.0, 1.0, float(fill), 1.0), UiStyle.CREAM if flash else arms)
		c.draw_rect(Rect2(2.0, 2.0, float(fill), bh - 2.0), arms if flash else ring)
		c.draw_rect(Rect2(float(1 + fill), 0.0, 1.0, bh - 1.0), centre)  # the bright head of the fill
	UiStyle.text(c, Vector2(2.0, bh + 1.0), "LV %d" % Loadout.level(), arms)  # m5x7 at its native 16, never scaled
	var fr: int = save_mark_frame()
	if fr >= 0 and _save_mark_tex != null:  # Run 24: the checkpoint mark, 3 px right of "LV n", just under the rail
		var at: Vector2 = Vector2(float(2 + UiStyle.width("LV %d" % Loadout.level()) + 3), bh - 3.0)  # Run 25: 6 px taller, the same centre
		c.draw_texture_rect_region(_save_mark_tex, Rect2(at, Vector2(SAVE_MARK_PX, SAVE_MARK_PX)), Rect2(fr * SAVE_MARK_PX, 0, SAVE_MARK_PX, SAVE_MARK_PX))


## Run 24 lead: a new "room:<id>" in Chain.log (the chain saved its checkpoint) starts the mark; a HUD born in a room the chain just saved shows it too.
func _watch_chain_save() -> void:
	var n: int = Chain.log.size()
	if _chain_log_n < 0:
		_chain_log_n = n
		if Chain.active and Chain.where == &"room" and n > 0 and Chain.log[n - 1].begins_with("room:"):
			_start_save_mark()
		return
	if n > _chain_log_n:
		for i: int in range(_chain_log_n, n):
			if Chain.log[i].begins_with("room:"):
				_start_save_mark()
		_chain_log_n = n
	elif n < _chain_log_n:
		_chain_log_n = n  # a new chain cleared the log
	if save_mark_f >= 0:
		save_mark_f += 1
		if save_mark_frame() < 0:
			save_mark_f = -1


func _start_save_mark() -> void:
	if _save_mark_tex == null and ResourceLoader.exists(SAVE_MARK):
		_save_mark_tex = load(SAVE_MARK) as Texture2D
	save_mark_f = 0
	save_marks += 1


## The mark's drawing for save_mark_f (-1 when it is over or not playing).
func save_mark_frame() -> int:
	if save_mark_f < 0:
		return -1
	var t: int = save_mark_f
	for i: int in SAVE_MARK_TICKS.size():
		if t < SAVE_MARK_TICKS[i]:
			return i
		t -= SAVE_MARK_TICKS[i]
	return -1


## Run 35 U item 4 (colour-blind health bar): the width of a health tick, 2 px up to 12 hit points, 1 px beyond (the segments keep >= 4 px).
static func tick_width(max_hp: int) -> float:
	return 2.0 if max_hp <= 12 else 1.0


func _draw_hp(c: Control) -> void:
	var frame: String = "bar_hp_hit" if hit_f > 0 else ("bar_hp_low" if low_health() and (pulse_f % PULSE_F) < 10 else "bar_hp")
	c.draw_texture(HeroHud.brass_tex(UiStyle.hud(frame)), Vector2.ZERO)
	var fill: int = hp_fill()
	if ghost_px > fill:
		c.draw_texture_rect_region(HeroHud.brass_tex(UiStyle.hud("fill_hp_ghost")), Rect2(FILL_OFF.x + float(fill), FILL_OFF.y, ghost_px - fill, BAR_H),
			Rect2(fill, 0, ghost_px - fill, BAR_H))
	if fill > 0:
		c.draw_texture_rect_region(HeroHud.brass_tex(UiStyle.hud("fill_hp")), Rect2(FILL_OFF, Vector2(fill, BAR_H)), Rect2(0, 0, fill, BAR_H))
	var nw: float = tick_width(hero.max_hp)  # Run 35 U item 4: the ticks are 2 px (a shape a colour-blind eye can count) while the segments stay wide enough
	for i: int in range(1, maxi(hero.max_hp, 1)):  # one notch per hit point
		var x: float = FILL_OFF.x + roundf(float(BAR_W * i) / float(hero.max_hp))
		c.draw_rect(Rect2(x - (nw - 1.0), FILL_OFF.y, nw, float(BAR_H)), UiStyle.INK)


## Run 13 E: a momentum reward shows on the bar: the slice it just paid back lights for MOMENTUM_LIT_F ticks (gold for a parry, gold means parry;
## pale violet for the rest). A kill's free dash is a pale line under the whole bar until it is used.
const MOMENTUM_LIT_F: int = 16


func _draw_momentum(c: Control, fill: int) -> void:
	var m: ManaMomentum = hero.combat.momentum
	if m == null or not ManaMomentum.on():
		return
	if m.free_dash:
		c.draw_rect(Rect2(FILL_OFF.x, FILL_OFF.y + 4.0, float(mana_bar_px()), 1.0), MANA_HI)
	if hero.tick - m.last_tick >= MOMENTUM_LIT_F or m.last_amount <= 0.0:
		return
	var w: int = clampi(roundi(m.last_amount / maxf(hero.combat.mana_max, 1.0) * float(mana_bar_px())), 1, maxi(fill, 1))
	c.draw_rect(Rect2(FILL_OFF.x + float(fill - w), FILL_OFF.y, float(w), 4.0), UiStyle.GOLD if m.last_kind == &"parry" else MANA_HI)


func _draw_mana(c: Control) -> void:
	var flash: bool = flashing()
	var urgent: bool = hero.combat.weapon == &"arcanum" and cue_stage >= 2 and (cue_stage == 3 or (Engine.get_physics_frames() / 3) % 2 == 0)  # Run 12 D: the last warning lights the bar's frame too
	c.draw_texture(HeroHud.brass_tex(UiStyle.hud("bar_mana_warn" if flash or urgent else "bar_mana")), Vector2.ZERO)
	var fill: int = mana_fill()
	if fill > 0:
		c.draw_texture_rect_region(HeroHud.brass_tex(UiStyle.hud("fill_mana_flash" if flash else "fill_mana")), Rect2(FILL_OFF, Vector2(fill, 4)), Rect2(0, 0, fill, 4))
	_draw_momentum(c, fill)
	var bw: int = mana_bar_px()
	if bw < BAR_W:  # Run 31 B: the part of the frame he has not grown into yet: sealed ink, a brass cap where the pool ends
		c.draw_rect(Rect2(FILL_OFF.x + float(bw), FILL_OFF.y, float(BAR_W - bw), 4.0), UiStyle.INK)
		c.draw_rect(Rect2(FILL_OFF.x + float(bw), FILL_OFF.y - 1.0, 1.0, 6.0), BRASS)
	if hero.combat.mana_max > MANA_BASE + 0.5:  # Run 12 D: more mana shows: a notch per 20, so a Well Stone or a cloak changes the bar
		var step: float = float(BAR_W) * MANA_NOTCH / hero.combat.mana_max
		var k: float = step
		while k < float(BAR_W) - 0.5:
			c.draw_rect(Rect2(FILL_OFF.x + roundf(k), FILL_OFF.y, 1.0, 4.0), UiStyle.INK)
			k += step
	BigMoment.draw_mana_gain(c, FILL_OFF, bw, hero.combat.mana_max)  # Run 25 A (Build 2): a Well Stone's new length lights up in steps
	var m: int = special_mark()
	if m > 0 and m < bw:  # the special's price: a gold caret on the frame over an ink notch (left of it = not enough for the special)
		var mx: float = FILL_OFF.x + float(m)
		c.draw_rect(Rect2(mx, FILL_OFF.y, 1.0, 4.0), UiStyle.INK)
		c.draw_rect(Rect2(mx - 1.0, 0.0, 3.0, 1.0), BRASS)
		c.draw_rect(Rect2(mx, 1.0, 1.0, 1.0), BRASS)
	if hero.combat.hold_swings > 0:  # only while a hold runs: its free swings left (Run 10: no unexplained dots at rest)
		var lit: int = free_pips()
		for i: int in 3:
			c.draw_texture(HeroHud.brass_tex(UiStyle.hud("pip_on" if i < lit else "pip_off")), Vector2(98.0 + float(i * 6), 2.0))
	_draw_cast_cue(c)
	_draw_dash_notches(c)


## Run 34 P (F2 FEEL > R34 DASH CHARGES; the class: "the dash can be spammed"): two small notches right of the mana bar, one per dash in hand. Lit
## brass = a dash ready; dark = spent; the next one fills left to right while he stands on the ground (a charge comes back every dash_recharge_s);
## a refused press flashes them cream for 6 ticks. Brass, never gold (gold means parry). Hidden until the dash is earned.
const DASH_NOTCH_AT: Vector2 = Vector2(76.0, 15.0)  ## local to the ManaBar part: in the Ichor / LV row under the panel, right of "LV n" (lead, 04:38: at 124,2 they floated outside the frame)
const DASH_NOTCH_W: int = 9  ## outer width, 1 px ink border
const DASH_NOTCH_H: int = 5
const DASH_NOTCH_GAP: int = 1
const DASH_REFUSED_F: int = 6
const DASH_EARNED_F: int = 30  ## Run 35 M: how long the newly earned notch's frame flashes


func _draw_dash_notches(c: Control) -> void:
	if not R34Feel.dash_charges_on() or not Kit.has(&"dash"):
		return
	var mx: int = R34Feel.dash_charges_max()
	var refused: bool = hero.tick - hero.dash_refused_tick < DASH_REFUSED_F
	var inner_w: int = DASH_NOTCH_W - 2
	var earned_f: int = hero.tick - hero.r35.earned_tick  # Run 35 M: the second notch has just appeared: its frame flashes cream for 30 ticks
	for i: int in mx:
		var x: float = DASH_NOTCH_AT.x + float(i * (DASH_NOTCH_W + DASH_NOTCH_GAP))
		var frame: Color = CREAM if (i == mx - 1 and earned_f >= 0 and earned_f < DASH_EARNED_F and (earned_f / 5) % 2 == 0) else INK
		c.draw_rect(Rect2(x, DASH_NOTCH_AT.y, float(DASH_NOTCH_W), float(DASH_NOTCH_H)), frame)
		var inner: Rect2 = Rect2(x + 1.0, DASH_NOTCH_AT.y + 1.0, float(inner_w), float(DASH_NOTCH_H - 2))
		c.draw_rect(inner, PANEL_BG)
		if i < hero.dash_charges:
			c.draw_rect(inner, CREAM if refused else BRASS_HI)
		elif i == hero.dash_charges:
			var w: int = floori(hero.dash_recharge_frac() * float(inner_w))
			if w > 0:
				c.draw_rect(Rect2(inner.position, Vector2(float(w), inner.size.y)), BRASS)
			if refused:
				c.draw_rect(inner, CREAM)
		elif refused:
			c.draw_rect(inner, CREAM)


## Run 12 D (lead: lane C's mage slowdown cue, "a tiny hint by the mana bar, same palette as the hand sign"): with the magic in hand, a
## 5 px sign right of the mana bar shows how close the held cast is to running slow, in the same steps as CastCue at the hand:
## 0 READY a small star (quiet), 1 STRAIN a lit ring, 2 SPUTTER a 7 px cream burst flashing + the bar frame flashing (the last warning), 3 SLOWED a red cross-out.
## Reads HeroCombat.cast_slow_frac() (lane C) through has_method, so it is silent until that is in. F2 MANA > CAST SLOW CUE OFF hides it.
const MANA_BASE: float = 100.0
const MANA_NOTCH: float = 20.0
const CUE_AT: Vector2 = Vector2(117.0, 2.0)  ## top-left of the 5x5 sign, inside the ManaBar part
const CUE_RAMP: Array[Color] = [Color("2e2273"), Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]  ## art/palette.json arcanum
const CUE_ASH: Color = Color("b5b4d0")  ## art/palette.json steel
const CUE_ASH_DIM: Color = Color("766c98")
var cue_stage: int = -1  ## what the HUD sign shows now (-1 = none; tests)


static func cue_stage_of(f: float) -> int:  # the same steps as CastCue.stage_of (lane C)
	if f >= 0.999:
		return 3
	if f >= 0.8:
		return 2
	if f >= 0.4:
		return 1
	return 0


static var cue_force: float = -1.0  ## stills and tests: show this fraction instead of asking HeroCombat (-1 = ask)


func cast_slow_frac() -> float:
	if cue_force >= 0.0:
		return cue_force
	if hero == null or hero.combat == null or not hero.combat.has_method(&"cast_slow_frac"):
		return -1.0
	return float(hero.combat.call(&"cast_slow_frac"))


func _draw_cast_cue(c: Control) -> void:
	cue_stage = -1
	if hero.combat.weapon != &"arcanum":
		return
	var f: float = cast_slow_frac()
	if f < 0.0:
		return
	cue_stage = cue_stage_of(f)
	var o: Vector2 = CUE_AT
	var px: Callable = func(x: int, y: int, col: Color) -> void: c.draw_rect(Rect2(o.x + float(x), o.y + float(y), 1.0, 1.0), col)
	# critic b1: urgency RISES: fine is small and quiet, the last warning is the biggest and brightest thing here
	var f60: int = Engine.get_physics_frames()
	match cue_stage:
		0:  # READY: a small quiet star
			for i: int in 3:
				px.call(i + 1, 2, CUE_RAMP[1])
				px.call(2, i + 1, CUE_RAMP[1])
			px.call(2, 2, CUE_RAMP[2])
		1:  # STRAIN: a ring, lit
			for q: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(4, 1), Vector2i(0, 2), Vector2i(4, 2),
					Vector2i(0, 3), Vector2i(4, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]:
				px.call(q.x, q.y, CUE_RAMP[2])
			px.call(2, 2, CUE_RAMP[3])
		2:  # SPUTTER, the last warning: a 7 px cream burst, flashing every 3 ticks between its two shapes
			var big: bool = (f60 / 3) % 2 == 0
			for i: int in 7:
				px.call(i - 1, 2, CREAM if big else CUE_RAMP[3])
				px.call(2, i - 1, CREAM if big else CUE_RAMP[3])
			if big:
				for q: Vector2i in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
					px.call(q.x, q.y, CUE_RAMP[3])
		3:  # SLOWED: it has happened: a solid 7 px red cross-out, steady
			for i: int in 7:
				px.call(i - 1, i - 1, WARN)
				px.call(5 - i, i - 1, WARN)
				px.call(i - 1, i, CUE_RAMP[0])


func _draw_weapon(c: Control) -> void:
	c.draw_texture(HeroHud.brass_tex(UiStyle.hud("slot_weapon")), Vector2.ZERO)
	var w: StringName = hero.combat.weapon
	var ic: Texture2D = UiStyle.item_icon(w)
	if ic != null:
		c.draw_texture(ic, Vector2(3, 3))
	var num: int = HeroCombat.WEAPON_ORDER.find(w) + 1
	if num >= 1 and num <= 4:
		c.draw_texture(HeroHud.brass_tex(UiStyle.hud("key_%d" % num)), Vector2(-1, 16))


func _draw_special(c: Control) -> void:
	c.draw_texture(HeroHud.brass_tex(UiStyle.hud("slot_special")), Vector2.ZERO)
	var w: StringName = hero.combat.weapon
	var open: bool = special_unlocked()
	var g: Texture2D = HeroHud.brass_tex(UiStyle.hud("sp_locked"))
	if open:  # Run 10: each special has its own glyph (assets/ui/hud/sp_<node id>.png), else the school's
		g = UiStyle.tex("res://assets/ui/icons/specials/%s_16.png" % String(special_node()))  # the master set (shared with the skill pages' _12)
		if g == null:
			g = HeroHud.brass_tex(UiStyle.hud("sp_%s" % String(w)))
	if g == null:
		g = HeroHud.brass_tex(UiStyle.hud("sp_ferrum"))
	if open and special_node() == &"magic_void" and EyeTrail.opal_on():
		draw_opal_orb(c, Engine.get_physics_frames())  # Run 18 B: the round orb is his eye's opal, centred to the pixel, glowing
	else:
		c.draw_texture(g, Vector2(3, 3))
	if open and not hero.combat.can_afford(hero.combat.special_cost()):  # can't pay: a half veil over the glyph
		UiStyle.dither_rect(c, Rect2(3, 3, 16, 16), UiStyle.INK, 8)
	if ready_f > 0 and open:
		c.draw_texture(HeroHud.brass_tex(UiStyle.hud("slot_ready")), Vector2.ZERO)


## Run 18 B (brief: "the HUD's round mana orb (the second slot, top left): centre it to the pixel, the same shifting colours and glow as
## the eye"): an even 16 px round drawn by rule round the slot's own middle (the corner between its 4 middle pixels, so it is symmetric to the
## pixel; the painted icon's rune sat a pixel off). Ink rim, a 1 px ring in the hue, a dithered inner light, a dark well, a 4 x 4 core in the
## hue with a 2 x 2 centre drawn over 1.0 (the true glow blooms it), a dithered halo round the core, a glint top-left. The hue is
## EyeTrail.opal_at: the eye's own cycle.
static func draw_opal_orb(c: CanvasItem, t: int) -> void:
	var hc: Array = EyeTrail.opal_at(t, 1)
	var hot: Color = (hc[0] as Color) * EyeTrail.HDR_K
	hot.a = 1.0
	for y: int in range(3, 19):
		for x: int in range(3, 19):
			var d: float = Vector2(float(x) + 0.5 - 11.0, float(y) + 0.5 - 11.0).length()  # the slot's middle is the corner between 4 pixels
			var ax: float = absf(float(x) + 0.5 - 11.0)
			var ay: float = absf(float(y) + 0.5 - 11.0)
			var col: Color = Color(0, 0, 0, 0)
			if d > 8.0:
				continue
			elif d > 7.1:
				col = UiStyle.INK
			elif d > 6.0:
				col = hc[2] as Color
			elif d > 5.0 and (x + y) % 2 == 0:
				col = hc[1] as Color  # the ring's inner light, dithered: the glow on the glass
			elif ax < 1.0 and ay < 1.0:
				col = hot
			elif ax < 2.0 and ay < 2.0:
				col = hc[1] as Color
			elif d < 3.2 and (x + y) % 2 == 0:
				col = hc[2] as Color  # the core's halo, dithered
			else:
				col = Color("1a1526")
			c.draw_rect(Rect2(x, y, 1, 1), col)
	c.draw_rect(Rect2(7, 6, 1, 1), hc[0] as Color)  # the glint
	c.draw_rect(Rect2(6, 7, 1, 1), hc[0] as Color)


## Dead Cells' sweep: the used part of the cooldown is a heavy ink veil that drains from the top as it recharges.
func _draw_cooldown(c: Control) -> void:
	var cd: float = special_cooldown()
	if cd <= 0.0:
		return
	var h: int = clampi(ceili(cd * 16.0), 1, 16)
	UiStyle.dither_rect(c, Rect2(0, 0, 16, h), UiStyle.INK, 12)
	c.draw_rect(Rect2(0, float(h), 16, 1), UiStyle.GOLD_MID)  # the edge of the sweep


## Run 10 (lead, b1): under the HUD block, top left, newest on top: never on the floor line where the fight is.
func _draw_toasts(c: Control) -> void:
	var y: float = AT_TOAST.y
	for i: int in range(toasts.size() - 1, -1, -1):
		var t: Dictionary = toasts[i]
		var f: int = int(t["f"])
		if f < 12 and f % 4 < 2:
			y += 18.0
			continue
		var s: String = String(t["text"])
		var warn: bool = t["kind"] == &"warn"
		var col: Color = BRASS_HI if t["kind"] == &"gain" else UiStyle.CREAM  # warn: cream text on a red tab (red on dark red did not read)
		var w: int = UiStyle.width(s) + 14 + (4 if warn else 0)
		var slide: float = -float(maxi(0, f - (TOAST_F - 4)) * 2)  # slides in 8 px from the left as it appears
		UiStyle.plate(c, Rect2(AT_TOAST.x + slide, y, w, 16))
		if warn:
			c.draw_rect(Rect2(AT_TOAST.x + slide + 3.0, y + 3.0, 3.0, 10.0), UiStyle.WARN)
		UiStyle.text(c, Vector2(AT_TOAST.x + slide + 7.0 + (4.0 if warn else 0.0), y + 4.0), s, col, false)
		y += 18.0


func _draw_pulse(c: Control) -> void:
	if not low_health():
		return
	# Run 10 (critic b2): a thin, light vignette in the HUD's red (not magenta): two 3 px dithered bands, beating with the heart
	var beat: int = pulse_f % PULSE_F
	var k: int = 2 if beat < 6 else (1 if beat < 16 else 0)
	if k == 0:
		return
	var bands: Array[int] = [k, k - 1]  # Bayer levels (of 16), outer to inner: peak 2 / 1, then 1 / 0
	for b: int in bands.size():
		var lv: int = bands[b]
		if lv <= 0:
			continue
		var e0: float = float(b * 3)
		UiStyle.dither_rect(c, Rect2(e0, e0, 640.0 - 2.0 * e0, 3.0), UiStyle.WARN, lv)
		UiStyle.dither_rect(c, Rect2(e0, 360.0 - e0 - 3.0, 640.0 - 2.0 * e0, 3.0), UiStyle.WARN, lv)
		UiStyle.dither_rect(c, Rect2(e0, e0 + 3.0, 3.0, 360.0 - 2.0 * e0 - 6.0), UiStyle.WARN, lv)
		UiStyle.dither_rect(c, Rect2(640.0 - e0 - 3.0, e0 + 3.0, 3.0, 360.0 - 2.0 * e0 - 6.0), UiStyle.WARN, lv)


## The room card: the name in the blackletter title at its native size between two short gold rules, top centre under the boss
## bar's line; its last ROOM_FADE_F ticks it dithers away (a 4x4 Bayer mask eats more pixels each tick: no alpha).
func _draw_room_card(c: Control) -> void:
	if room_f <= 0 or room_title == "":
		return
	var t: String = room_title
	var f: Font = UiStyle.title()
	var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE).x
	var x: float = floorf(320.0 - w * 0.5)
	var y: float = 46.0
	c.draw_string(f, Vector2(x + 1.0, y + 1.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, UiStyle.INK)
	c.draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, room_card_col())
	var half: float = floorf(w * 0.5) + 10.0
	c.draw_rect(Rect2(320.0 - half, y + 5.0, half * 2.0, 1.0), room_rule_col())
	var lv: int = clampi(16 - roundi(16.0 * float(room_f) / float(ROOM_FADE_F)), 0, 16) if room_f < ROOM_FADE_F else 0
	var m: ShaderMaterial = c.material as ShaderMaterial
	if m != null:
		m.set_shader_parameter(&"level", lv)  # dithers away: a 4x4 Bayer mask drops more pixels each tick (no alpha)


## A canvas shader that drops the pixels whose 4x4 Bayer value is under `level` (0 = all shown, 16 = none): an ordered-dither fade.
const DITHER_FADE: String = """shader_type canvas_item;
uniform int level = 0;
const int B[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
void fragment() {
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	if (B[q.y * 4 + q.x] < level) { discard; }
}
"""


func _draw_death(c: Control) -> void:
	if dead_f < 0 or not death_dim_on():
		return
	var lv: int = clampi(roundi(10.0 * float(dead_f) / float(DEATH_IN_F)), 0, 10)
	UiStyle.dither_rect(c, Rect2(0, 0, 640, 360), UiStyle.INK, lv)
	_draw_body_over(c)  # the world dims, not him (critic b4): his drawing again, at 1x, over the veil
	if dead_f > DEATH_IN_F / 2:
		var t: String = "You fall"
		var f: Font = UiStyle.title()
		var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE).x
		c.draw_string(f, Vector2(floorf(320.0 - w * 0.5) + 1.0, 181.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, UiStyle.INK)
		c.draw_string(f, Vector2(floorf(320.0 - w * 0.5), 180.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, UiStyle.WARN)


## His body drawing as it is on screen this tick (the AnimatedSprite2D "Sprite": frame, offset, flip), at 1x, never scaled.
func _draw_body_over(c: Control) -> void:
	var spr: AnimatedSprite2D = hero.get_node_or_null(^"Sprite") as AnimatedSprite2D if hero != null else null
	if spr == null or not spr.is_visible_in_tree() or spr.sprite_frames == null or not spr.sprite_frames.has_animation(spr.animation):
		return
	var t: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if t == null:
		return
	var sz: Vector2 = t.get_size()
	var o: Vector2 = (spr.get_global_transform_with_canvas().origin + spr.offset - (sz * 0.5 if spr.centered else Vector2.ZERO)).round()
	if spr.flip_h:
		c.draw_texture_rect(t, Rect2(o + Vector2(sz.x, 0.0), Vector2(-sz.x, sz.y)), false)  # flip_h only (the zero-mixel rule)
	else:
		c.draw_texture(t, o)


class _Part extends Control:
	var hud: HeroHud
	var kind: StringName

	func _draw() -> void:
		if hud != null:
			hud._draw_part(self, kind)


# ------------------------------------------------------------------ the key card, and the Run 09 HUD (F2 R10 HUD OFF)
class _Face extends Control:
	var hud: HeroHud

	func _draw() -> void:
		if hud == null or hud.hero == null or not is_instance_valid(hud.hero):
			return
		if not HeroHud.r10_on():
			_bars()
			_ichor()
			_weapon_line()
		if hud.card_on:
			_card()

	func _bar(at: Vector2, fill: int, c_fill: Color, c_back: Color, c_shade: Color, c_hi: Color, edge: Color) -> void:
		draw_rect(Rect2(at + Vector2(-1.0, -1.0), Vector2(float(BAR_W + 2), float(BAR_H + 2))), edge)
		draw_rect(Rect2(at, Vector2(float(BAR_W), float(BAR_H))), c_back)
		if fill > 0:
			draw_rect(Rect2(at, Vector2(float(fill), float(BAR_H))), c_fill)
			draw_rect(Rect2(at + Vector2(0.0, float(BAR_H - 2)), Vector2(float(fill), 2.0)), c_shade)
			draw_rect(Rect2(at, Vector2(float(fill), 1.0)), c_hi)

	func _bars() -> void:
		var h: Hero = hud.hero
		var hp_at: Vector2 = HeroHud.ORIGIN
		_bar(hp_at, hud.hp_fill(), HeroHud.HP_FILL, HeroHud.HP_BACK, HeroHud.HP_SHADE, HeroHud.HP_FILL.lightened(0.4), HeroHud.INK)
		for i: int in range(1, maxi(h.max_hp, 1)):  # one tick per hit point
			var x: float = hp_at.x + roundf(float(HeroHud.BAR_W * i) / float(h.max_hp))
			draw_rect(Rect2(x, hp_at.y, 1.0, float(HeroHud.BAR_H)), HeroHud.INK)
		var m_at: Vector2 = HeroHud.ORIGIN + Vector2(0.0, 10.0)
		var flash: bool = hud.flashing()
		_bar(m_at, hud.mana_fill(), HeroHud.CREAM if flash else HeroHud.MANA_FILL, HeroHud.MANA_BACK, HeroHud.MANA_SHADE,
				HeroHud.MANA_HI, HeroHud.WARN if flash else HeroHud.INK)
		var x10: int = 10
		while x10 < HeroHud.BAR_W:  # a tick every 10 px of the bar
			draw_rect(Rect2(m_at.x + float(x10), m_at.y + float(HeroHud.BAR_H - 1), 1.0, 1.0), HeroHud.INK)
			x10 += 10
		draw_rect(Rect2(m_at.x + float(hud.special_mark()), m_at.y - 2.0, 1.0, float(HeroHud.BAR_H + 4)), HeroHud.MANA_HI)
		var lit: int = hud.free_pips()
		for i: int in 3:  # the free swings of the hold in progress
			var px: float = m_at.x + float(HeroHud.BAR_W) + 6.0 + float(i * 5)
			draw_rect(Rect2(px - 1.0, m_at.y, 4.0, 4.0), HeroHud.INK)
			draw_rect(Rect2(px, m_at.y + 1.0, 2.0, 2.0), HeroHud.MANA_HI if i < lit else HeroHud.MANA_BACK)

	## Run 09 C4: the Ichor counter right of the health bar: the kit's drop icon and the purse in the 8 px body font, 1 px ink shadow.
	func _ichor() -> void:
		var at: Vector2 = HeroHud.ORIGIN + Vector2(float(HeroHud.BAR_W) + 8.0, -2.0)
		var ic: Texture2D = HeroHud.brass_tex(UiStyle.kit("ichor_icon"))
		if ic != null:
			draw_texture(ic, at)
		var font: Font = UiStyle.body()
		var txt: String = str(Inventory.ichor())
		var p: Vector2 = at + Vector2(10.0, 9.0)
		draw_string(font, p + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.BODY_SIZE, HeroHud.INK)
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.BODY_SIZE, HeroHud.BRASS)

	func _weapon_line() -> void:  # Run 09 C (session 4): the body font at its 8 px size, like the Grimoire
		var c: HeroCombat = hud.hero.combat
		var font: Font = UiStyle.body()
		var fs: int = UiStyle.BODY_SIZE
		var w: StringName = c.weapon
		var num: int = HeroCombat.WEAPON_ORDER.find(w) + 1
		var col: Color = HeroHud.SCHOOL.get(w, HeroHud.CREAM)
		var y: float = HeroHud.ORIGIN.y + 34.0
		var name_text: String = "%d %s" % [num, HeroHud.SCHOOL_NAME.get(w, String(w).to_upper())]
		draw_string(font, Vector2(HeroHud.ORIGIN.x - 1.0, y + 1.0), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HeroHud.INK)
		draw_string(font, Vector2(HeroHud.ORIGIN.x - 1.0, y), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var sp: Dictionary = SkillTree.special_def(w)
		if not sp.is_empty():
			var open: bool = SkillTree.is_unlocked(sp["id"])
			var line: String = "RMB %s %d" % [HeroHud.rmb_name(w, String(sp["name"])), roundi(c.special_cost())] if open else "RMB LOCKED"
			if Loadout.test_mode:  # Run 06 C3: a reminder that everything is unlocked and free
				line += "   TEST MODE"
			var x: float = HeroHud.ORIGIN.x - 1.0 + font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10.0
			var lc: Color = HeroHud.CREAM if open and c.can_afford(c.special_cost()) else Color("766c98")
			draw_string(font, Vector2(x, y + 1.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HeroHud.INK)
			draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lc)

	## Run 10: the card in the one style: the dark inset panel, the blackletter title, 8 px body lines.
	func _card() -> void:
		var lines: Array[String] = HeroHud.card_lines(hud.hero.combat.special_cost())
		var w: int = 160
		for ln: String in lines:
			w = maxi(w, UiStyle.width(ln) + 28 + 16 * ln.split("   ", false).size())
		var h: int = lines.size() * (UiStyle.LINE + 2) + (34 if HintTable.on() else 50)  # Run 34 U: no "press any key" line under the short card
		var at: Vector2 = Vector2(floorf((640.0 - float(w)) * 0.5), 360.0 - float(h) - 16.0)
		UiStyle.panel_dark(self, Rect2(at, Vector2(w, h)))
		UiStyle.text(self, at + Vector2(12.0, 12.0), "KEYS", BRASS_HI)  # Run 10: the body font (no blackletter)
		var y: float = 30.0
		var keys: Array[String] = ["F2", "ESC"]
		for act: StringName in [&"attack_a", &"attack_b", &"jump", &"parry", &"grapple", &"skills"]:
			keys.append(HeroHud.binding(act, true))
			keys.append(HeroHud.binding(act))
		keys.append(HeroHud.binding(&"dash", false, KEY_SHIFT))
		keys.append(HeroHud.binding(&"attack_b", false, KEY_C))  # Run 11 D: C fires the special too; the pad's bumpers, vial, d-pad
		for act2: StringName in [&"special_prev", &"special_next", &"vial"]:
			keys.append(HeroHud.binding(act2))
		keys.append("DPAD")
		keys.append(HeroHud.binding(&"pause"))
		for line: String in lines:  # Run 10: each key in a cream key cap, the verb after it (the prompt's look)
			var x: float = at.x + 12.0
			for seg: String in line.split("   ", false):
				var key: String = seg.get_slice(" ", 0)
				if not (key in keys or key.contains("-")):  # a plain phrase ("HOLD TO KEEP SWINGING"): no cap
					UiStyle.text(self, Vector2(x, at.y + y), seg, UiStyle.SOFT, false)
					x += float(UiStyle.width(seg)) + 12.0
					continue
				var verb: String = seg.substr(key.length()).strip_edges()
				var kw: float = float(UiStyle.width(key)) + 4.0
				draw_rect(Rect2(x, at.y + y - 1.0, kw, 9.0), UiStyle.CREAM)
				draw_rect(Rect2(x, at.y + y + 7.0, kw, 1.0), UiStyle.SOFT)
				UiStyle.text(self, Vector2(x + 2.0, at.y + y), key, UiStyle.INK, false)
				x += kw + 4.0
				UiStyle.text(self, Vector2(x, at.y + y), verb, UiStyle.CREAM, false)
				x += float(UiStyle.width(verb)) + 12.0
			y += float(UiStyle.LINE) + 2.0
		var tail: String = "PRESS ANY KEY TO CLOSE" if hud.card_f >= HeroHud.CARD_MIN_F and not HintTable.on() else ""  # Run 34 U: any key still closes it; nothing says so  # Run 10 (critic b3): no stray "..."
		UiStyle.text(self, at + Vector2(12.0, y + 3.0), tail, UiStyle.DIM, false)
