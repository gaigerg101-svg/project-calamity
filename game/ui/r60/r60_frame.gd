class_name R60Frame
extends RefCounted
## Run 60 F (UI > R60 FRAME, asked through R60Scope.frame()): the game's frame. The pause menu's rows (U3), the window at first boot (U4).
## Every function here is asked only by an R60F hunk that has already asked the row; OFF = Run 59 exactly.
##
## U3, the player's Esc menu with the row ON: RESUME, SETTINGS, RESTART ROOM (SHRINE RESTART where a used shrine stands), TITLE, QUIT.
##   TITLE asks once ("TITLE AGAIN TO LEAVE"), then: the checkpoint written at the last mark stands (R60Checkpoint.save_now), the chain and
##   the story are left (Chain.leave + R60Checkpoint.end_story: the critic's B4), and the title comes up through ChainVeil's fade; CONTINUE
##   then returns to that mark. RESTART ROOM: in the yard the lesson's own restart (tutorial58.restart), elsewhere the shrine / room start as
##   before. Hidden (the critic's B5, H3): TITLE and RESTART ROOM while an ink or a veil is closing (their queued cut would fire after the
##   title loads), RESTART ROOM in a boss arena (a free full heal), the spar (outside the sealed ring), the finale and while a line is up.

const TITLE_ASK: String = "TITLE AGAIN TO LEAVE"
const RESTART_ROOM: String = "RESTART ROOM"
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"
const TUTORIAL58: String = "res://rooms/story/tutorial58/tutorial58.tscn"

static var log: Array[String] = []  ## tests: "title", "restart yard", "restart shrine"


## An ink or a veil is closing or holding: a cut is queued behind it.
static func cut_pending() -> bool:
	return StoryInk.up() or ChainVeil.up()


static var fake_scene: String = ""  ## a test seam: the scene path the menu believes it is in ("" = the real one)


static func _scene_path(tree: SceneTree) -> String:
	if fake_scene != "":
		return fake_scene
	if tree == null or tree.current_scene == null:
		return ""
	return tree.current_scene.scene_file_path


static func boss_arena(path: String) -> bool:
	return path.begins_with("res://rooms/boss/") or path.begins_with("res://rooms/snow/boss")


## RESTART ROOM is offered here (the critic's H3): never in a boss arena, the spar, the finale, under a line or a pending cut.
static func restart_ok(tree: SceneTree) -> bool:
	var path: String = _scene_path(tree)
	if path == "" or boss_arena(path) or path.begins_with("res://rooms/finale/") or cut_pending() or StoryLines.current != null:
		return false
	if path == TUTORIAL58 and StringName(String(tree.current_scene.get(&"t58"))) == &"spar":
		return false
	return true


static func title_ok() -> bool:
	return not cut_pending()


## "SHRINE RESTART" where a used shrine stands in the scene, else "RESTART ROOM".
static func restart_label(tree: SceneTree) -> String:
	if tree != null and tree.current_scene != null:
		for n: Node in tree.current_scene.find_children("*", "Shrine", true, false):
			if n is Shrine and (n as Shrine).spent:
				return "SHRINE RESTART"
	return RESTART_ROOM


## RESTART ROOM: the yard's lesson restart, else false (the menu's own shrine / room-start restart runs).
static func restart_in_place(tree: SceneTree) -> bool:
	if _scene_path(tree) == TUTORIAL58 and tree.current_scene.has_method(&"restart"):
		log.append("restart yard")
		tree.current_scene.call(&"restart")
		return true
	log.append("restart shrine")
	return false


## TITLE (the second press): the mark stands, the chain and the story are left, the title through the fade.
static func to_title(tree: SceneTree) -> void:
	log.append("title")
	R60Checkpoint.save_now()
	Chain.leave()
	R60Checkpoint.end_story()
	if tree == null:
		return
	tree.paused = false
	ChainVeil.fade_then(tree, func() -> void: Showcase.title(tree))


# ------------------------------------------------------------------ U4, the window at first boot
## A test seam: a fake screen and usable area (Vector2i.ZERO = the real ones).
static var fake_screen: Vector2i = Vector2i.ZERO
static var fake_usable: Vector2i = Vector2i.ZERO
const BASE: Vector2i = Vector2i(640, 360)
const FRAME_PX: Vector2i = Vector2i(16, 40)  ## a window's borders and title bar (Windows 11 at 100 %): left in the fit when it still gives the same scale


## The first boot's window when NO window key is saved (a saved choice always wins; nothing here is ever written to the settings):
## [scale, fullscreen]. A screen that is an exact whole multiple of 640x360 (1920x1080 = 3, 2560x1440 = 4, 3840x2160 = 6) opens fullscreen at
## that scale (the lead's ruling, 00:55); any other screen opens windowed at the biggest whole scale that fits its usable area (the taskbar
## out), with the title bar's room when that still leaves the same scale (1366x768 -> 2, the brief).
static func first_boot() -> Array:
	var screen: Vector2i = fake_screen if fake_screen != Vector2i.ZERO else DisplayServer.screen_get_size()
	var usable: Vector2i = fake_usable if fake_usable != Vector2i.ZERO else DisplayServer.screen_get_usable_rect().size
	if screen.x > 0 and screen.y > 0 and screen.x % BASE.x == 0 and screen.y % BASE.y == 0 and screen.x / BASE.x == screen.y / BASE.y:
		return [screen.x / BASE.x, true]
	var k: int = maxi(1, mini(usable.x / BASE.x, usable.y / BASE.y))
	var k_framed: int = maxi(1, mini((usable.x - FRAME_PX.x) / BASE.x, (usable.y - FRAME_PX.y) / BASE.y))
	return [k_framed if k_framed >= 2 or k == 1 else k, false]


# ------------------------------------------------------------------ U8, the last grant shown
## Kit key -> [the action whose key cap shows, one UI word]: the moves a player presses (mana, glow, the purse, the level, the trail and
## the wings are not moves he presses: no line).
const GRANT_WORDS: Array = [[&"weapon", &"attack_a", "ATTACK"], [&"parry", &"parry", "PARRY"], [&"dash", &"dash", "DASH"],
	[&"dash2", &"dash", "SECOND DASH"], [&"double_jump", &"jump", "JUMP TWICE"], [&"grapple", &"grapple", "GRAPPLE"], [&"float", &"jump", "GLIDE"],
	[&"dash_warp", &"dash", "DASH WARP"], [&"tab", &"skills", "GRIMOIRE"], [&"skills", &"skill", "SKILL"]]


## The moves Kit.unlock_rest() is about to give (asked just before it): "<key cap>  <word>" per move he does not own yet; [] outside the story.
static func missing_moves() -> Array[String]:
	var out: Array[String] = []
	if not Kit.active():
		return out
	for g: Variant in GRANT_WORDS:
		var row: Array = g as Array
		# R61F begin
		if R61Scope.menu() and R61_GRANT_SKIP.has(row[0] as StringName):  # Run 61 F (NEXT 17): one job per key: no DASH WARP on SHIFT beside SECOND DASH, no G SKILL never taught
			continue
		if R61Scope.menu() and row[0] == &"float" and not Kit.has(&"float"):
			out.append("HOLD %s  GLIDE" % HeroHud.binding(&"jump", false, 0))  # glide is a HOLD of jump in the air
			continue
		# R61F end
		if not Kit.has(row[0] as StringName):
			out.append("%s  %s" % [HeroHud.binding(row[1] as StringName, false, KEY_SHIFT if row[1] == &"dash" else 0), R62Frame.w(String(row[2]))])  # R62F: the table's word (JUMP TWICE -> DOUBLE JUMP, GRIMOIRE -> SKILLS)
	return out


# R61F begin
const R61_GRANT_SKIP: Array[StringName] = [&"dash_warp", &"skills"]  ## Run 61 F (NEXT 17): not shown on the card (SHIFT keeps one job; the skill key is never taught)
# R61F end


# ------------------------------------------------------------------ U12
## A room of the route after the yard (the Forest, the Snow, the Wasteland, a boss arena): no damage digits there with the row ON.
static func route_room(p: String) -> bool:
	return p.begins_with("res://rooms/forest/") or p.begins_with("res://rooms/snow/") or p.begins_with("res://rooms/wasteland/") or p.begins_with("res://rooms/boss/")
