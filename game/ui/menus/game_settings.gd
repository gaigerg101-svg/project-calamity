# MIT License. The input, audio and video parts are adapted from Maaack's Godot-Menus-Template
# (https://github.com/Maaack/Godot-Menus-Template), addons/maaacks_menus_template/base/nodes/config/app_settings.gd
# at commit 8f80355 (v1.7.2). Copyright (c) 2022-present Marek Belski.
# Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
# documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
# rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
# persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice
# and this permission notice shall be included in all copies or substantial portions of the Software.
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
# WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
# COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
# OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#
# Changes for Calamity Demo 3 (Day 01): static types; one ConfigStore (user://settings.cfg); the window is sized by an
# INTEGER scale of 640x360 only (no free resolution); defaults come from project.godot, not from a captured copy;
# rebinding replaces one event per device kind and reports conflicts; the accessibility values below are ours.
class_name GameSettings
extends RefCounted
## Player settings (the Options tab of the playtest menu), saved with ConfigFile in user://settings.cfg.
## Autoload-free: every system reads them through these static functions, e.g.
##   GameSettings.shake_strength()   0.0 .. 1.0  (1 = full; multiply camera trauma by it)
##   GameSettings.flash_reduction()  bool        (true = no full-screen or big white flashes)
##   GameSettings.hitstop_strength() 0.0 .. 2.0  (1 = as designed; multiply hit-stop frames by it, round to whole frames)
##   GameSettings.hold_to_repeat()   bool        (the default for "hold = repeat" on every weapon type)
## Saved values are read only in live play (a window and no Bridge tape). Tests, headless runs and tape captures
## always see the defaults, so GG's saved settings can never change a test or a proof.

const PATH: String = "user://settings.cfg"
const BASE: Vector2i = Vector2i(640, 360)

const INPUT_SECTION: String = "InputSettings"
const AUDIO_SECTION: String = "AudioSettings"
const VIDEO_SECTION: String = "VideoSettings"
const ACCESS_SECTION: String = "Accessibility"
const FX_SECTION: String = "SpeedFx"  ## Day 02 step C: the speed juice numbers (run afterimages, dust, dash trail and streak)

## Every setting the Options tab shows: key -> [section, default].
const DEFAULTS: Dictionary[StringName, Array] = {
	&"fullscreen": [VIDEO_SECTION, false],
	&"window_scale": [VIDEO_SECTION, 3],
	&"vsync": [VIDEO_SECTION, true],
	&"master": [AUDIO_SECTION, 1.0],
	&"music": [AUDIO_SECTION, 1.0],
	&"sfx": [AUDIO_SECTION, 1.0],
	&"shake": [ACCESS_SECTION, 1.0],
	&"flash_reduction": [ACCESS_SECTION, false],
	&"hitstop": [ACCESS_SECTION, 1.0],
	&"hold_repeat": [ACCESS_SECTION, true],
	## Run 11 lane D (GG plays on a trackpad): a charged special (bow laser, magic beam, Charged Cleave) charges by itself after one press and
	## fires when full. Lane A built it (HeroCombat.auto_charge reads this key; F2 SPECIALS > AUTO-FIRE AT FULL CHARGE is its OFF row).
	&"auto_charge_fire": [ACCESS_SECTION, true],
	## Run 35 U item 6 (assist settings, for family): GG's defaults are the old behaviour. docs: R35Assist.
	&"damage_taken": [ACCESS_SECTION, 1.0],  ## the share of every hit he takes: 1.0 / 0.5 / 0.0
	&"game_speed": [ACCESS_SECTION, 1.0],  ## 1.0 / 0.8 (Engine.time_scale in live play)
	&"aim_help": [ACCESS_SECTION, false],  ## shots bend a little toward the nearest enemy in front
	# R64K begin
	&"double_tap_dash": [ACCESS_SECTION, true],  ## Run 64 K (P6, R64KDash): a double press of A or D dashes (with FEEL > R64 POLISH ON); default ON
	# R64K end
	# speed juice (visual only): the F2 menu's MOVE tab. 0 switches a count off.
	&"fx_run_speed_pct": [FX_SECTION, 95],  ## the afterimages start at this percent of the preset run speed, on the floor
	&"fx_run_images": [FX_SECTION, 3],  ## run afterimages alive at once (0 = off)
	&"fx_run_gap_f": [FX_SECTION, 2],  ## ticks between two run afterimages
	&"fx_run_life_f": [FX_SECTION, 5],  ## ticks a run afterimage lives
	&"fx_dust_run_every": [FX_SECTION, 2],  ## a dust puff every N-th footfall (2 = the near foot only; 1 = every step; 0 = off)
	&"fx_dust_turn": [FX_SECTION, true],  ## a dust puff on a turnaround at speed
	&"fx_dash_images": [FX_SECTION, 3],  ## dash afterimages alive at once (0 = off); Night 02: 4 -> 3, GG: the trail hid the hero
	&"fx_dash_streak_lines": [FX_SECTION, 3],  ## speed lines per burst behind a dash (0 = off); Night 02: 4 -> 3
	&"fx_dash_streak_len": [FX_SECTION, 10],  ## longest speed line in px; Night 02: 16 -> 10
	&"fx_dash_streak_f": [FX_SECTION, 5],  ## ticks a speed line lives (0 = off)
}
const BUSES: Dictionary[StringName, String] = {&"master": "Master", &"music": "Music", &"sfx": "SFX"}
## The actions the player can rebind (the hero's InputSampler list plus pause).
const REBIND_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a",
	&"attack_b", &"skill", &"special_next", &"special_prev", &"dash", &"parry", &"grapple", &"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4",
	&"skills", &"interact", &"vial", &"pause",
]
## The three columns of the Controls page (Run 11 D: the mouse got its own column, so a mouse button can be rebound too).
const KINDS: Array[StringName] = [&"key", &"mouse", &"pad"]
## Run 11 D: saved bindings from before this run get the new defaults (InputMeta/version < INPUT_VERSION). Only actions GG saved are touched
## (the others follow project.godot by themselves). Per version: action -> {"add": [spec], "remove": [spec]}; spec = ["key", Key] |
## ["mouse", MouseButton] | ["pad", JoyButton] | ["axis", JoyAxis, sign]. A spec already there is not added twice.
const INPUT_META: String = "InputMeta"
const INPUT_VERSION: int = 4
const INPUT_MIGRATIONS: Dictionary = {
	4: {  # Run 32 S (GG 18 Nov: "look at them with your arrow keys"): Left/Right browse the magic (the specials); WASD moves him
		&"move_left": {"remove": [["key", KEY_LEFT]]},
		&"move_right": {"remove": [["key", KEY_RIGHT]]},
		&"special_prev": {"add": [["key", KEY_LEFT]]},
		&"special_next": {"add": [["key", KEY_RIGHT]]},
	},
	3: {  # Run 12 D: the skill key (G; the right stick click on a pad: the d-pad already picks weapons, so weapon_next gives it up)
		&"skill": {"add": [["key", KEY_G], ["pad", JOY_BUTTON_RIGHT_STICK]]},
		&"weapon_next": {"remove": [["pad", JOY_BUTTON_RIGHT_STICK]]},
	},
	2: {
		&"attack_b": {"add": [["key", KEY_C], ["mouse", MOUSE_BUTTON_XBUTTON1], ["mouse", MOUSE_BUTTON_XBUTTON2]]},
		&"parry": {"add": [["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]], "remove": [["pad", JOY_BUTTON_LEFT_SHOULDER]]},
		&"interact": {"add": [["pad", JOY_BUTTON_DPAD_DOWN]], "remove": [["pad", JOY_BUTTON_RIGHT_SHOULDER]]},
		&"vial": {"add": [["pad", JOY_BUTTON_LEFT_STICK]], "remove": [["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]]},
		&"skills": {"add": [["pad", JOY_BUTTON_BACK]]},
		&"weapon_prev": {"remove": [["pad", JOY_BUTTON_LEFT_STICK]]},
		&"move_left": {"remove": [["pad", JOY_BUTTON_DPAD_LEFT]]},
		&"move_right": {"remove": [["pad", JOY_BUTTON_DPAD_RIGHT]]},
		&"move_up": {"remove": [["pad", JOY_BUTTON_DPAD_UP]]},
		&"move_down": {"remove": [["pad", JOY_BUTTON_DPAD_DOWN]]},
		&"weapon_1": {"add": [["pad", JOY_BUTTON_DPAD_LEFT]]},
		&"weapon_2": {"add": [["pad", JOY_BUTTON_DPAD_UP]]},
		&"weapon_3": {"add": [["pad", JOY_BUTTON_DPAD_RIGHT]]},
	},
}

static var store: ConfigStore = null
## Run 04B B6 (the window shrank on Q at a door): the window is a PLAYER choice, not a room's. Every room builds its own
## PlaytestMenu, whose _ready calls apply_all(); apply_all used to force the saved window mode and size again each time, so
## fullscreen or a bigger window the player had set up outside the Settings page snapped back to a windowed 640x360 x scale
## (1920x1080) on every room change. Now apply_all touches the window at most once per run (the first room, and only when a window
## setting was saved); after that only the Settings page (set_value on `fullscreen` or `window_scale`) changes it.
## `window_applies` counts the real changes (tests read it); `force_live` lets a headless test act as live play.
static var window_applies: int = 0
static var force_live: bool = false
static var _window_booted: bool = false


## Live play: a real window and no tape playing. Only then are saved settings read or written.
static func live() -> bool:
	if force_live:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bridge: Node = tree.root.get_node_or_null(^"Bridge") if tree != null else null
	return not (bridge != null and bool(bridge.get(&"playing")))


static func _store() -> ConfigStore:
	if store == null:
		store = ConfigStore.new(PATH, live())
	return store


## Tests: forget the store (the next read makes a fresh in-memory one when not live).
static func reset_store(s: ConfigStore = null) -> void:
	store = s


static func value(key: StringName) -> Variant:
	var d: Array = DEFAULTS.get(key, ["", null])
	# R60M begin
	if key == &"music" and R60Scope.music():
		return _store().get_config(String(d[0]), String(key), R60M_MUSIC_DEFAULT)  # Run 60 M: 70 % for a player with no saved value; a saved value wins
	if key == &"master" and (R60Scope.music() or R60Scope.sfx()):
		return _store().get_config(String(d[0]), String(key), R60M_MASTER_DEFAULT)  # Run 60 M with S: the whole mix -4 dB for a player with no saved value
	# R60M end
	return _store().get_config(String(d[0]), String(key), d[1])


# R60M begin
const R60M_MUSIC_DEFAULT: float = 0.7  ## Run 60 M (GG's add-on): the Music slider's default with MUSIC > R60 MUSIC ON (Effects stays 1.0)
## Run 60 M with S (02:50, the lead's knob 01:19): the Master default with R60 MUSIC or R60 SFX ON. A lean forest walk read -15.5 LUFS (the locked
## effects make it: -14.9 alone); 0.63 = -4.0 dB brings it to about -19.5. A saved Master wins; Effects and Music keep their relation to the locked sounds.
const R60M_MASTER_DEFAULT: float = 0.63
# R60M end


static func default_value(key: StringName) -> Variant:
	# R60M begin
	if key == &"music" and R60Scope.music():
		return R60M_MUSIC_DEFAULT
	if key == &"master" and (R60Scope.music() or R60Scope.sfx()):
		return R60M_MASTER_DEFAULT
	# R60M end
	return (DEFAULTS.get(key, ["", null]) as Array)[1]


static func set_value(key: StringName, v: Variant) -> void:
	if not DEFAULTS.has(key):
		push_warning("GameSettings: unknown key %s" % key)
		return
	_store().set_config(String(DEFAULTS[key][0]), String(key), v)
	_apply_one(key)


# ------------------------------------------------------------------ what other systems read
static func shake_strength() -> float:
	return clampf(float(value(&"shake")), 0.0, 1.0)


static func flash_reduction() -> bool:
	return bool(value(&"flash_reduction"))


static func hitstop_strength() -> float:
	return clampf(float(value(&"hitstop")), 0.0, 2.0)


static func hold_to_repeat() -> bool:
	return bool(value(&"hold_repeat"))


## Run 35 U item 6: the assist settings (R35Assist reads these).
static func damage_taken_mult() -> float:
	return clampf(float(value(&"damage_taken")), 0.0, 1.0)


static func game_speed() -> float:
	return clampf(float(value(&"game_speed")), 0.5, 1.0)


static func aim_help() -> bool:
	return bool(value(&"aim_help"))


## A speed-juice number as a whole number (the menu steps floats; the effects want ints).
static func fx_int(key: StringName) -> int:
	return roundi(float(value(key)))


# ------------------------------------------------------------------ apply
## Applies every saved setting (every room's playtest menu calls this when it loads). Audio, vsync and rebinds are idempotent;
## the WINDOW is applied once per run, from a saved choice only, so a room change never resizes or un-fullscreens it.
static func apply_all() -> void:
	if not live():
		return
	set_inputs_from_config()
	for key: StringName in DEFAULTS:
		if key == &"fullscreen" or key == &"window_scale":
			continue
		_apply_one(key)
	if not _window_booted:
		_window_booted = true
		if _store().has_section_key(VIDEO_SECTION, "fullscreen") or _store().has_section_key(VIDEO_SECTION, "window_scale"):
			_apply_window()
		# R60F begin
		elif R60Scope.frame():  # Run 60 F (U4): no window saved: the first boot's fit (R60Frame.first_boot), never written to the settings
			_r60_first_boot_window()
		# R60F end


## Tests: forget that the window was applied once (a fresh run).
static func reset_window_boot() -> void:
	_window_booted = false
	window_applies = 0


static func _apply_one(key: StringName) -> void:
	match key:
		&"master", &"music", &"sfx":
			set_bus_volume(BUSES[key], float(value(key)))
		&"fullscreen", &"window_scale":
			if live():
				_apply_window()
		&"vsync":
			if live():
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(value(&"vsync")) else DisplayServer.VSYNC_DISABLED)
		&"game_speed":
			R35Assist.apply_speed()  # Run 35 U item 6 (live play only)


static func _apply_window() -> void:
	window_applies += 1
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return  # a headless run has no window to change (the count above is what a test reads)
	var window: Window = tree.root
	if bool(value(&"fullscreen")):
		window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var k: int = clampi(int(value(&"window_scale")), 1, max_window_scale())
	window.size = BASE * k


# R60F begin
static var r60_first_boot_applied: Array = []  ## tests: [scale, fullscreen] the first boot chose (empty = none)


## Run 60 F (U4): the window when no window key is saved: fullscreen on an exact whole multiple of 640x360, else the biggest whole windowed
## scale that fits the usable area, centred. Nothing is written to the store (a saved choice always wins; GG's settings never change).
static func _r60_first_boot_window() -> void:
	var fb: Array = R60Frame.first_boot()
	r60_first_boot_applied = fb
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var window: Window = tree.root
	if bool(fb[1]):
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	window.size = BASE * int(fb[0])
	window.move_to_center()


# R60F end
## The biggest whole scale of 640x360 that fits the screen (x3 = 1920x1080).
static func max_window_scale() -> int:
	if DisplayServer.get_name() == "headless":
		return 4
	var s: Vector2i = DisplayServer.screen_get_usable_rect().size
	return maxi(1, mini(s.x / BASE.x, s.y / BASE.y))


# ------------------------------------------------------------------ audio (adapted from AppSettings)
static func _bus_index(bus_name: String) -> int:
	var i: int = AudioServer.get_bus_index(bus_name)
	if i == -1 and bus_name != "Master":
		AudioServer.add_bus()  # the project has no bus layout yet: Music and SFX are made on first use, sent to Master
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, &"Master")
	return i


static func set_bus_volume(bus_name: String, linear: float) -> void:
	var i: int = _bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	# R60S begin
	if R60Mute.active():  # Run 60 lane S (A6): SOUND > R60 SFX ON: Master + SFX audible; Blips (dialogue) and Music keep the lead's flags (R60Mute)
		AudioServer.set_bus_mute(i, R60Mute.muted(bus_name, linear))
		return
	# R60S end
	AudioServer.set_bus_mute(i, linear <= 0.001 or (bus_name == "Music" and music_off_for_run()) or mute_all_for_run())


## GG 19 Nov (Run 36, live: "turn off music during this prompt"): the Music bus stays muted while data/config.json "lead" music_off is true.
## His saved slider is never touched; set the flag false (or delete it) to hear music again.
static func music_off_for_run() -> bool:
	return bool(CombatConfig.section("lead").get("music_off", false))


## GG 20 Nov (Run 40, live: "mute game", "why is it not fully muted"): every bus muted, Master included, while data/config.json
## "lead" mute_all is true. His saved sliders are never touched; set the flag false to hear the game again.
static func mute_all_for_run() -> bool:
	return bool(CombatConfig.section("lead").get("mute_all", false))


## Mutes every bus now (called at boot and whenever a bus is made).
static func apply_mute_all() -> void:
	# R60S begin
	if R60Mute.active():  # Run 60 lane S (A6): the mute pair, bus by bus; the host wires the new effect events
		R60Mute.apply()
		R60Sfx.boot()
		return
	# R60S end
	if not mute_all_for_run():
		return
	for b: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(b, true)


static func get_bus_volume(bus_name: String) -> float:
	var i: int = AudioServer.get_bus_index(bus_name)
	if i < 0:
		return 1.0
	return db_to_linear(AudioServer.get_bus_volume_db(i))


# ------------------------------------------------------------------ input (adapted from AppSettings)
## The project's own events for an action (project.godot, written by tools/setup_input.gd).
static func default_events(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	var s: Variant = ProjectSettings.get_setting("input/" + String(action))
	if s is Dictionary:
		for e: Variant in ((s as Dictionary).get("events", []) as Array):
			if e is InputEvent:
				out.append((e as InputEvent).duplicate() as InputEvent)
	return out


static func set_config_input_events(action: StringName, inputs: Array[InputEvent]) -> void:
	_store().set_config(INPUT_SECTION, String(action), inputs)


static func set_inputs_from_config() -> void:
	migrate_inputs()
	for action: StringName in REBIND_ACTIONS:
		if not _store().has_section_key(INPUT_SECTION, String(action)):
			continue  # ConfigFile.get_value with a null default prints an engine error for every unsaved action
		var saved: Variant = _store().get_config(INPUT_SECTION, String(action), null)
		if not (saved is Array) or (saved as Array).is_empty():
			continue
		InputMap.action_erase_events(action)
		for e: Variant in (saved as Array):
			if e is InputEvent:
				InputMap.action_add_event(action, e as InputEvent)


## Run 11 D: brings saved bindings up to INPUT_VERSION (INPUT_MIGRATIONS). Returns the actions it changed. Runs once per file.
static func migrate_inputs() -> Array[StringName]:
	var changed: Array[StringName] = []
	var v: int = int(_store().get_config(INPUT_META, "version", 1))
	if v >= INPUT_VERSION:
		return changed
	for step: int in range(v + 1, INPUT_VERSION + 1):
		var table: Dictionary = INPUT_MIGRATIONS.get(step, {})
		for a: Variant in table.keys():
			var action: StringName = a as StringName
			if not _store().has_section_key(INPUT_SECTION, String(action)):
				continue  # not saved: project.godot's (new) defaults apply
			var saved: Variant = _store().get_config(INPUT_SECTION, String(action), null)
			if not (saved is Array):
				continue
			var evs: Array[InputEvent] = []
			for e: Variant in (saved as Array):
				if e is InputEvent:
					evs.append(e as InputEvent)
			var spec: Dictionary = table[a]
			for r: Variant in (spec.get("remove", []) as Array):
				var gone: InputEvent = event_of(r as Array)
				evs = evs.filter(func(x: InputEvent) -> bool: return not same_input(x, gone))
			for ad: Variant in (spec.get("add", []) as Array):
				var ne: InputEvent = event_of(ad as Array)
				if not evs.any(func(x: InputEvent) -> bool: return same_input(x, ne)):
					evs.append(ne)
			set_config_input_events(action, evs)
			changed.append(action)
	_store().set_config(INPUT_META, "version", INPUT_VERSION)
	return changed


## A stored event from a migration spec (["key", KEY_C], ["mouse", 8], ["pad", 12], ["axis", 4, 1.0]).
static func event_of(spec: Array) -> InputEvent:
	match String(spec[0]):
		"key":
			var k: InputEventKey = InputEventKey.new()
			k.device = -1
			k.physical_keycode = int(spec[1]) as Key
			return k
		"mouse":
			var m: InputEventMouseButton = InputEventMouseButton.new()
			m.device = -1
			m.button_index = int(spec[1]) as MouseButton
			return m
		"pad":
			var b: InputEventJoypadButton = InputEventJoypadButton.new()
			b.device = -1
			b.button_index = int(spec[1]) as JoyButton
			return b
		"axis":
			var x: InputEventJoypadMotion = InputEventJoypadMotion.new()
			x.device = -1
			x.axis = int(spec[1]) as JoyAxis
			x.axis_value = float(spec[2])
			return x
	return null


static func reset_to_default_inputs() -> void:
	_store().erase_section(INPUT_SECTION)
	for action: StringName in REBIND_ACTIONS:
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		for e: InputEvent in default_events(action):
			InputMap.action_add_event(action, e)


## "key" for the keyboard, "mouse" for mouse buttons (Run 11 D: its own column), "pad" for joypad buttons and axes.
static func device_kind(e: InputEvent) -> StringName:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		return &"pad"
	if e is InputEventMouseButton:
		return &"mouse"
	return &"key"


## The mouse buttons a player may bind: left, right, middle and the two side buttons. The wheel stays the specials' cycle.
static func bindable_mouse(button: int) -> bool:
	return button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]


static func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var ma: InputEventJoypadMotion = a as InputEventJoypadMotion
		var mb: InputEventJoypadMotion = b as InputEventJoypadMotion
		return ma.axis == mb.axis and signf(ma.axis_value) == signf(mb.axis_value)
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


## Keys the labs read directly (not actions): pressed with the menu closed they also do these. A rebind onto one warns
## ("H IS ALSO AWAKENED"). The names are what the warning prints.
const HOTKEYS: Dictionary[Key, StringName] = {
	KEY_1: &"SLOT A FERRUM", KEY_2: &"SLOT A SAGITTA", KEY_3: &"SLOT A ARCANUM", KEY_4: &"SLOT A UMBRA",
	KEY_H: &"AWAKENED", KEY_F1: &"TUNING PANEL", KEY_F2: &"MENU", KEY_F3: &"NEXT PRESET", KEY_F4: &"INTERPOLATION",
	KEY_F6: &"FRAME STEP", KEY_F9: &"TAPE RECORD",
}


## The other rebindable actions that already use this input, then any lab hotkey it hits (by its HOTKEYS name).
static func conflicts(action: StringName, e: InputEvent) -> Array[StringName]:
	var out: Array[StringName] = []
	for other: StringName in REBIND_ACTIONS:
		if other == action or not InputMap.has_action(other):
			continue
		for oe: InputEvent in InputMap.action_get_events(other):
			if same_input(oe, e):
				out.append(other)
				break
	var k: InputEventKey = e as InputEventKey
	if k != null and HOTKEYS.has(k.physical_keycode):
		if not (action == &"pause" and k.physical_keycode == KEY_F2):  # pause on F2 is the menu key twice over: harmless
			out.append(HOTKEYS[k.physical_keycode])
	return out


## Replaces the action's first event of the same device kind (keyboard or pad) with `e`, saves, and returns the
## conflicts (the binding is kept even when another action uses the same input: the menu shows a warning).
static func rebind(action: StringName, e: InputEvent) -> Array[StringName]:
	var clean: InputEvent = _clean(e)
	if clean == null or not InputMap.has_action(action):
		return []
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	var kind: StringName = device_kind(clean)
	var replaced: bool = false
	var out: Array[InputEvent] = []
	for old: InputEvent in events:
		if not replaced and device_kind(old) == kind:  # Run 11 D: a mouse button now replaces the action's first mouse button
			out.append(clean)
			replaced = true
		else:
			out.append(old)
	if not replaced:
		out.insert(0, clean)
	InputMap.action_erase_events(action)
	for ne: InputEvent in out:
		InputMap.action_add_event(action, ne)
	set_config_input_events(action, out)
	return conflicts(action, clean)


## A stored copy of a pressed event: device -1 (any pad), no pressed / echo state.
static func _clean(e: InputEvent) -> InputEvent:
	if e is InputEventKey:
		var k: InputEventKey = InputEventKey.new()
		k.device = -1
		k.physical_keycode = (e as InputEventKey).physical_keycode
		return k
	if e is InputEventJoypadButton:
		var b: InputEventJoypadButton = InputEventJoypadButton.new()
		b.device = -1
		b.button_index = (e as InputEventJoypadButton).button_index
		return b
	if e is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
		m.device = -1
		m.axis = (e as InputEventJoypadMotion).axis
		m.axis_value = signf((e as InputEventJoypadMotion).axis_value)
		return m
	if e is InputEventMouseButton and bindable_mouse((e as InputEventMouseButton).button_index):
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.device = -1
		mb.button_index = (e as InputEventMouseButton).button_index
		return mb
	return null


## Run 11 D: what the Controls page shows for a kind: every key ("K C"); the first mouse / pad input and how many more ("MOUSE R +2").
static func binding_list(action: StringName, kind: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var names: Array[String] = []
	for e: InputEvent in InputMap.action_get_events(action):
		if device_kind(e) == kind:
			names.append(InputNames.short(e))
	if names.is_empty():
		return "-"
	if kind == &"key":
		return ", ".join(names.slice(0, 3))
	return names[0] + (" +%d" % (names.size() - 1) if names.size() > 1 else "")


## The short label of an action's first event of a kind ("SPACE", "MOUSE R", "PAD A"), "-" when none.
static func binding_text(action: StringName, kind: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	for e: InputEvent in InputMap.action_get_events(action):
		if device_kind(e) == kind:
			return InputNames.short(e)
	return "-"
