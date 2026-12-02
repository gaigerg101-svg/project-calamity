class_name R61Menu
extends RefCounted
## Run 61 F (N7 / N8 / N9, STORY > R61 MENU, asked through R61Scope.menu()): the player's menus. GG 1 Dec ~07:50: "when you press espape it
## shoule not have all the lab stuff and jump to that. there should be a concise menu resume settings meain menu ect, save game, but at the
## main menu theres a cheat/lab toggle that when you press it then you get acsess to that stuff but it should start turned off".
##   N8, the title: NEW GAME, CONTINUE, SETTINGS, CREDITS, CHEATS / LAB: OFF, QUIT. The toggle IS Loadout.test_mode (saved in loadout.cfg; OFF on
##       a fresh profile; GG's saved ON is turned OFF once by migrate_loadout). ON adds THE LAB under it and THE HALL / OPENING / TRIALS (as
##       Run 59's TEST MODE did), and brings back F1 / F2 / F3 / F9 / H and Esc's CHEATS / JUMP TO / TO LAB / RESTART ROOM / SAVE LOG. The SETTINGS
##       page's TEST MODE row goes (the toggle lives on the main menu).
##   N7, Esc: RESUME, SETTINGS, SAVE GAME, (SKIP ROOM), MAIN MENU, QUIT. SAVE GAME writes the checkpoint now ("SAVED"); MAIN MENU is Run 60's
##       TITLE renamed (asks once); RESTART ROOM leaves the player's menu (SKIP ROOM takes its place; it comes back with the toggle ON).
## OFF: Run 60's menus exactly.

const TOGGLE_OFF: String = "CHEATS / LAB: OFF"
const TOGGLE_ON: String = "CHEATS / LAB: ON"
const LAB: String = "THE LAB"
const SAVE_ID: StringName = &"r61_save"
const SKIP_ID: StringName = &"r61_skip"
const TITLE_ID: StringName = &"title"  ## Run 60's TITLE row, shown as MAIN MENU
const LABELS: Dictionary[StringName, String] = {SAVE_ID: "SAVE GAME", SKIP_ID: "SKIP ROOM", TITLE_ID: "MAIN MENU"}
const DESC: Dictionary[StringName, String] = {SAVE_ID: "save here: CONTINUE comes back to this place", SKIP_ID: "stuck? open the next room",
	TITLE_ID: "back to the main menu (CONTINUE returns here)"}
const MAIN_ASK: String = "MAIN MENU AGAIN TO LEAVE"
const SAVED: String = "SAVED"
const NOTHING: String = "NOTHING TO SAVE YET"
const DEV_ITEMS: Array[StringName] = [&"cheats", &"jump", &"lab", &"restart", &"savelog"]

## Run 61 F: the one-time reset of a saved TEST MODE and a saved "awakened" cheat (MIGRATIONS[24]'s companion: those two live in
## loadout.cfg / playtest.cfg, not in the F2 file, so the F2 table cannot reach them). The mark is written in loadout.cfg.
const MIGRATED_KEY: String = "r61_migrated"
const MIGRATION: int = 24

static var log: Array[String] = []  ## tests: "save", "nothing", "toggle on", "toggle off", "migrate"


# ------------------------------------------------------------------ N8, the title
static func toggle_label() -> String:
	return TOGGLE_ON if Loadout.test_mode else TOGGLE_OFF


static func is_toggle(label: String) -> bool:
	return label == TOGGLE_OFF or label == TOGGLE_ON


## The toggle pressed: TEST MODE flips and is saved (Loadout.set_value saves in live play).
static func flip() -> void:
	Loadout.set_value("test_mode", not Loadout.test_mode)
	sfx(&"ui_lab_toggle")
	log.append("toggle on" if Loadout.test_mode else "toggle off")


## The title's entries with the row ON, from Run 59 / 60's list: THE LAB out, the toggle before QUIT, THE LAB back under it when ON.
static func title_entries(base: Array[String]) -> Array[String]:
	var out: Array[String] = base.duplicate()
	out.erase(LAB)
	var q: int = out.find("QUIT")
	out.insert(q if q >= 0 else out.size(), toggle_label())
	if Loadout.test_mode:
		out.insert(out.find(toggle_label()) + 1, LAB)
	return out


# ------------------------------------------------------------------ N7, Esc
## The Esc menu's ids with the row ON, from Run 60's list `ids` (which already holds what is allowed here: TITLE when no cut is pending,
## RESTART ROOM where it is safe, CHEATS / TO LAB / SAVE LOG / JUMP TO with TEST MODE).
static func esc_items(ids: Array[StringName], skip_ok: bool) -> Array[StringName]:
	var out: Array[StringName] = [&"resume", &"settings"]
	if Loadout.test_mode:
		for id: StringName in DEV_ITEMS:
			if ids.has(id):
				out.append(id)
	out.append(SAVE_ID)
	if skip_ok:
		out.append(SKIP_ID)
	if ids.has(TITLE_ID) or R60Frame.title_ok():
		out.append(TITLE_ID)
	out.append(&"quit")
	return out


## SAVE GAME: the checkpoint is written NOW at the place CONTINUE knows (the last mark's step and place, today's purse, level, kit and
## bought nodes). True when written. Never over the finale; nothing outside a BEGIN chain.
static func save_game() -> bool:
	if not Chain.active:
		log.append("nothing")
		return false
	var cp: Dictionary = Chain.load_checkpoint()
	if cp.is_empty() or String(cp.get("step", "")) == "finale":
		log.append("nothing")
		return false
	var extra: Dictionary = cp.duplicate()
	extra.erase("v")  # written again by save_checkpoint
	Chain.save_checkpoint(extra)  # the step keys kept; xp, ichor, granted, rewards, name, class, kit and kit_nodes are today's
	log.append("save")
	sfx(&"ui_saved")
	return true


# ------------------------------------------------------------------ MIGRATIONS[24]'s companion (N8, N23)
## Called once a loadout.cfg is read (Loadout.load_saved): a file older than this migration gets TEST MODE OFF (GG's was saved ON: he saw the
## lab's entries), and the mark is set so a later ON (the main menu's toggle) stays. A fresh profile has no file: nothing to do (OFF anyway).
## Returns true when it turned something off.
static func migrate_loadout(cf: ConfigFile, section: String) -> bool:
	if int(cf.get_value(section, MIGRATED_KEY, 0)) >= MIGRATION:
		return false
	cf.set_value(section, MIGRATED_KEY, MIGRATION)
	var was: bool = bool(cf.get_value(section, "test_mode", false))
	cf.set_value(section, "test_mode", false)
	log.append("migrate")
	return was


# ------------------------------------------------------------------ N9, SKIP ROOM (the seams land with N9; until then the row is not offered)
const SKIP_ASK: String = "SKIP AGAIN TO OPEN THE NEXT ROOM"
const SKIP_EDGE: Color = Color("5fd4e8")  ## opal cyan (the eye's cycle): a colour no other entry has, never gold (parry) or crimson (danger)
const SKIP_DARK: Color = Color("12333d")


## SKIP ROOM is offered here (BEGIN's chain, no cut pending, never in the finale or Desire's Hall).
static func skip_ok(tree: SceneTree) -> bool:
	return R61Skip.ok(tree)


## SKIP ROOM's second press: the next room / lesson / place.
static func skip(tree: SceneTree) -> void:
	log.append("skip")
	sfx(&"ui_skip_room")
	R61Skip.skip(tree)


## SKIP ROOM's button: the menu's own button shape in opal cyan (lit when selected or under the pointer).
const SKIP_PLATE: String = "res://art/ui/r61/skip_room_plate.png"  ## lane D (112 x 20): frost-teal iron, a double chevron at its right end


static func draw_skip(ci: CanvasItem, r: Rect2, hot: bool) -> void:
	if ResourceLoader.exists(SKIP_PLATE):  # lane D's plate at its native 20 px height: its left cap, a plain middle slice repeated (never scaled), its right cap with the chevron once
		var tex: Texture2D = UiStyle.tex(SKIP_PLATE)
		var py: float = r.position.y + floorf((r.size.y - 20.0) * 0.5)
		ci.draw_texture_rect_region(tex, Rect2(r.position.x, py, 10.0, 20.0), Rect2(0.0, 0.0, 10.0, 20.0))
		var x: float = r.position.x + 10.0
		var x_end: float = r.end.x - 26.0
		while x < x_end:
			var wpart: float = minf(10.0, x_end - x)
			ci.draw_texture_rect_region(tex, Rect2(x, py, wpart, 20.0), Rect2(20.0, 0.0, wpart, 20.0))
			x += wpart
		ci.draw_texture_rect_region(tex, Rect2(x_end, py, 26.0, 20.0), Rect2(86.0, 0.0, 26.0, 20.0))
		if hot:
			ci.draw_rect(r.grow(1.0), UiStyle.CREAM, false)
		UiStyle.text_mid(ci, Vector2(r.position.x + (r.size.x - 16.0) * 0.5, r.position.y + floorf((r.size.y - float(UiStyle.BODY_CAP)) * 0.5)), LABELS[SKIP_ID], UiStyle.CREAM if hot else SKIP_EDGE, false)
		return
	ci.draw_rect(r, UiStyle.INK)
	ci.draw_rect(r.grow(-1.0), SKIP_EDGE if hot else SKIP_DARK)
	ci.draw_rect(r.grow(-2.0), SKIP_DARK if hot else UiStyle.NIGHT)
	UiStyle.text_mid(ci, Vector2(r.position.x + r.size.x * 0.5, r.position.y + floorf((r.size.y - float(UiStyle.BODY_CAP)) * 0.5)), LABELS[SKIP_ID], UiStyle.CREAM if hot else SKIP_EDGE, false)

## Lane S's frame sounds (SOUND > R61 SFX; silent with its row OFF). Through the path, so this file never names S's class before it lands on main.
const SFX_SCRIPT: String = "res://game/audio/r61/r61_sfx.gd"


static func sfx(id: StringName) -> void:
	if ResourceLoader.exists(SFX_SCRIPT):
		var s: Script = load(SFX_SCRIPT) as Script
		if s == null:
			return
		for m: Dictionary in s.get_script_method_list():
			if String(m.get("name", "")) == "ui":
				s.call(&"ui", id)
				return

# ------------------------------------------------------------------ N6, a saved 0
## "SOUND IS OFF: SETTINGS" under the title's menu when the saved Master or Music volume is 0 (a launch is never silent without a word);
## "" otherwise. The lead's data/config.json lead.mute_all (the dialogue blips) is not a player's 0 and says nothing.
static func sound_off_line() -> String:
	var master: float = float(GameSettings.value(&"master"))
	var music: float = float(GameSettings.value(&"music"))
	if master <= 0.001:
		return "SOUND IS OFF: SETTINGS > MASTER VOLUME"
	if music <= 0.001:
		return "MUSIC IS OFF: SETTINGS > MUSIC VOLUME"
	return ""

## NEXT 15: MAIN MENU's ask. In a boss arena a CONTINUE starts at the place before the fight (arenas keep no checkpoint of their own): it says so.
const MAIN_ASK_FIGHT: String = "MAIN MENU AGAIN: CONTINUE IS BEFORE THE FIGHT"


static func main_ask(tree: SceneTree) -> String:
	if tree != null and tree.current_scene != null and R60Frame.boss_arena(tree.current_scene.scene_file_path) and tree.current_scene.scene_file_path != R59Route.SCENE:  # Cairnspire keeps its own mouth checkpoint
		return MAIN_ASK_FIGHT
	return MAIN_ASK

## The asks drawn as plain lines under the buttons (cream, no WARNING: crimson is danger); QUIT's ask keeps Run 58's warning.
const ASKS: Array[String] = [SKIP_ASK, MAIN_ASK, MAIN_ASK_FIGHT]

## SAVE GAME's answer: "SAVED", and in a boss arena (no checkpoint of its own but Cairnspire's) where CONTINUE will start.
const SAVED_FIGHT: String = "SAVED: CONTINUE IS BEFORE THE FIGHT"


static func saved_line(tree: SceneTree) -> String:
	return SAVED_FIGHT if main_ask(tree) == MAIN_ASK_FIGHT else SAVED