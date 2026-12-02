class_name R61Death
extends CanvasLayer
## Run 61 F (N12, FEEL > R61 DEATH, asked through R61Scope.death()). GG 1 Dec: "detah animation needs to be slower and stop game and allow
## ocntinue form last checkpoint black fade different msuic track". A death on BEGIN's route (a Forest, Snow or Wasteland place, or a boss
## arena) is a death screen:
##   1. he falls where he died and stays down (Hero.death_hold: his own death drawing), the WORLD stops (the tree paused; only he moves)
##      for DRAWN_F ticks (1.2 s; today 0.2-0.37 s before he stood up again at the last safe ground);
##   2. the screen goes to ink in the ordered dither of DeathFall (16 steps, FADE_STEP_F ticks each), the place's music falls away and the
##      game-over track plays once (lane S: Music.r61s_death_screen(true));
##   3. a card: CONTINUE / MAIN MENU (Up / Down, Enter, a click, the pad's A). CONTINUE: a place = back at the last checkpoint (the lit
##      lantern in the Snow and the Wasteland, the last safe ground in the Forest: the game's own respawn) with full health (no checkpoint
##      stores health); a boss arena = the fight again by the arena's own retry (Run 58's 60 ticks after the press: 1.2-1.6 s with the load).
##      MAIN MENU: the pause menu's MAIN MENU (the mark stands for CONTINUE). Either way the place's tune comes back (lane S).
## Never: the yard (it never kills: a lesson restarts), the Trials chain (DeathFall's own), the finale, the lab, outside a BEGIN chain.
## Lives on the tree's root (a boss arena's reload does not take it); after a retry it opens its ink over the new room.

const DRAWN_F: int = 72  ## 1.2 s of the death drawn before the ink
const FADE_STEP_F: int = 2
const OPEN_STEP_F: int = 1
const ITEMS: Array[String] = ["CONTINUE", "MAIN MENU"]
const HEAD: String = "YOU FELL"  ## UI words (the HUD said "You fall")
const YARD: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const MAX_WAIT_F: int = 600  ## a retry that never brought a room: the ink opens anyway after 10 s
# Polish (the lead, GG live 13:36 "itterated and imporved and polsihed"): an authored moment, not a pause.
const HITSTOP_F: int = 8  ## the killing blow holds: he is frozen with the world for 8 ticks before he falls
const DRAIN: Array[float] = [0.3, 0.55, 0.75, 0.9]  ## the world's colour drains in flat steps (never eased); he stays in colour
const DRAIN_STEP_F: int = 12
const DRAIN_TINT: Color = Color(0.42, 0.46, 0.62)  ## a cool cast (gold means parry only)
const DRAIN_SHADER: String = "res://game/shaders/time_stop.gdshader"  ## Desire's time-stop grade: colour maths on the screen's pixels
const HEAD_FACE: String = "You Fell"  ## HEAD in the title's own blackletter (capitals do not read in it)
const LETTER_F: int = 2  ## the head's letters arrive one by one, as the title's do
const T_RULE: int = 16  ## then the steel rule under it grows from the middle
const T_FRAME: int = 12
const T_ITEM: Array[int] = [18, 22]  ## CONTINUE, then MAIN MENU
const READY_F: int = 18  ## a press counts once CONTINUE stands (0.3 s into the card)

static var current: R61Death = null
static var shown: int = 0  ## tests, the walk
static var log: Array[String] = []  ## "open <scene>", "card", "continue place", "continue boss", "menu"
static var drawn_ticks: int = -1  ## tests: the ticks of the drawn death before the ink started
static var _listening: bool = false
static var _tex: Array[ImageTexture] = []

var f: int = 0
var phase: StringName = &"drawn"  ## drawn, fade, card, retry (black until the new room), open
var level: int = 0
var entry: int = 0
var boss: bool = false
var hero: Node2D = null
var _face: Control
var _scene_id: int = 0
var _was_paused: bool = false
var _drain: Node2D = null
var _drain_mat: ShaderMaterial = null
var _hero_z: int = 0
var _hero_rel: bool = true


## Hooked once (HeroHud's R61F hunk asks for it in every room that has a HUD).
static func listen() -> void:
	if _listening:
		return
	_listening = true
	Events.hero_died.connect(_on_hero_died)


## A death here gets the screen (the row ON, BEGIN's route, a place or a boss arena).
static func applies(tree: SceneTree) -> bool:
	if not R61Scope.death() or tree == null or tree.current_scene == null or not Chain.active or Bridge.playing:
		return false
	var path: String = tree.current_scene.scene_file_path
	if path == "" or path == YARD or path.begins_with("res://rooms/finale/") or path.begins_with("res://rooms/test/") or DeathFall.holds():
		return false
	return Story.on()


static func _on_hero_died(_at: Vector2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not applies(tree) or (current != null and is_instance_valid(current)):
		return
	var d: R61Death = R61Death.new()
	d.name = "R61Death"
	d.hero = tree.get_first_node_in_group(&"hero") as Node2D
	d.boss = R60Frame.boss_arena(tree.current_scene.scene_file_path)
	d._scene_id = tree.current_scene.get_instance_id()
	shown += 1
	log.append("open %s" % tree.current_scene.scene_file_path.get_file())
	tree.root.add_child(d)
	current = d


func _ready() -> void:
	layer = 99  # over everything in the room (the HUD 50, DeathFall 54, the finale's lid 55, a place's name card)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_face.draw.connect(_draw_face)
	add_child(_face)
	_was_paused = get_tree().paused
	if hero != null and is_instance_valid(hero):
		hero.set(&"death_hold", true)  # he stays down in his death drawing (no respawn under the screen)
		# the killing blow's hit-stop: he stays frozen with the world for HITSTOP_F ticks; then only he moves (he falls and lies)
	get_tree().paused = true


func _exit_tree() -> void:
	_undrain()
	if current == self:
		current = null


## A full-screen grade in the WORLD canvas just under him (his z raised over it, put back after): the room, its enemies and
## its painted bands lose their colour, he does not. A scene change takes it with the room.
func _drain_on() -> void:
	if hero == null or not is_instance_valid(hero) or not ResourceLoader.exists(DRAIN_SHADER) or _drain != null:
		return
	var host: Node = hero.get_parent()
	if host == null:
		return
	_drain_mat = ShaderMaterial.new()
	_drain_mat.shader = load(DRAIN_SHADER) as Shader
	_drain_mat.set_shader_parameter(&"tint_color", DRAIN_TINT)
	_drain = Node2D.new()
	_drain.name = "R61DeathDrain"
	_drain.material = _drain_mat
	_drain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drain.process_mode = Node.PROCESS_MODE_ALWAYS
	_drain.z_as_relative = false
	_drain.z_index = 2000
	var q: Node2D = _drain
	_drain.draw.connect(func() -> void: q.draw_rect(Rect2(-8.0, -8.0, 656.0, 376.0), Color.WHITE))
	host.add_child(_drain)
	_drain.global_position = get_viewport().get_canvas_transform().affine_inverse().origin.round()
	_hero_z = hero.z_index
	_hero_rel = hero.z_as_relative
	hero.z_as_relative = false
	hero.z_index = 2001


func _drain_level(k: float) -> void:
	if _drain_mat != null:
		_drain_mat.set_shader_parameter(&"desat", k)
		_drain_mat.set_shader_parameter(&"tint_k", k * 0.25)


func _undrain() -> void:
	if _drain != null and is_instance_valid(_drain):
		_drain.queue_free()
		if hero != null and is_instance_valid(hero):
			hero.z_index = _hero_z
			hero.z_as_relative = _hero_rel
	_drain = null
	_drain_mat = null


func _physics_process(_d: float) -> void:
	f += 1
	match phase:
		&"drawn":
			if f == HITSTOP_F and hero != null and is_instance_valid(hero):
				hero.process_mode = Node.PROCESS_MODE_ALWAYS  # the hit-stop ends: only he moves while the world stands still
				_drain_on()
			if f >= HITSTOP_F:
				_drain_level(DRAIN[mini(DRAIN.size() - 1, (f - HITSTOP_F) / DRAIN_STEP_F)])
			if f >= DRAWN_F:
				drawn_ticks = f
				if hero != null and is_instance_valid(hero):
					hero.process_mode = Node.PROCESS_MODE_INHERIT  # down and still now, under the ink
				phase = &"fade"
				f = 0
		&"fade":
			level = mini(16, f / FADE_STEP_F)
			if level >= 16:
				phase = &"card"
				f = 0
				log.append("card")
				_music(true)
		&"retry":
			var sc: Node = get_tree().current_scene
			if (sc != null and sc.get_instance_id() != _scene_id and (get_tree().get_first_node_in_group(&"hero") != null or sc is ShowcaseTitle)) or f > MAX_WAIT_F:
				phase = &"open"
				f = 0
		&"open":
			level = maxi(0, 16 - f / OPEN_STEP_F)
			if level <= 0:
				queue_free()
	_face.queue_redraw()


# ------------------------------------------------------------------ the card's keys
func _input(event: InputEvent) -> void:
	if phase != &"card":
		if phase == &"drawn" or phase == &"fade":
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
				get_viewport().set_input_as_handled()  # nothing opens over the death (not the pause menu, not Tab)
		return
	get_viewport().set_input_as_handled()
	if f < READY_F:
		return  # the card is still arriving
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		var at: int = item_at(mm.position)
		if at >= 0:
			entry = at
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and item_at(mb.position) >= 0:
			entry = item_at(mb.position)
			choose()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
		entry = posmod(entry - 1, ITEMS.size())
		R60Sfx.play(&"ui_move")
	elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
		entry = posmod(entry + 1, ITEMS.size())
		R60Sfx.play(&"ui_move")
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A):
		choose()


const FRAME: String = "res://art/ui/r61/death_card_frame.png"  ## lane D (112 x 102), drawn beside Run 60's title plate
const STAR: String = "res://art/ui/r60/title_cursor.png"  ## lane D's opal star (the title's lit entry)
const FRAME_AT: Vector2 = Vector2(264.0, 140.0)


func item_rect(i: int) -> Rect2:
	return Rect2(272.0, 172.0 + 24.0 * float(i), 96.0, 16.0)


func item_at(p: Vector2) -> int:
	for i: int in ITEMS.size():
		if item_rect(i).has_point(p):
			return i
	return -1


## The lit entry taken.
func choose() -> void:
	if phase != &"card" or f < READY_F:
		return
	_undrain()  # under the full ink
	_music(false)
	if entry == 0:
		R61Menu.sfx(&"ui_death_continue")
		_continue()
	else:
		R61Menu.sfx(&"ui_death_menu")
		log.append("menu")
		var tree: SceneTree = get_tree()
		phase = &"retry"  # the ink stays down until the title is up, then opens over it
		f = 0
		tree.paused = false
		R60Frame.to_title(tree)


func _continue() -> void:
	var tree: SceneTree = get_tree()
	phase = &"retry"
	f = 0
	if boss:
		log.append("continue boss")
		tree.paused = _was_paused  # the arena's own retry counts on (Run 58's 60 ticks): the same fight again under this ink
		return
	log.append("continue place")
	if hero != null and is_instance_valid(hero):
		hero.set(&"death_hold", false)  # the game's own respawn: the last checkpoint (the lantern / the last safe ground), full health
		Events.hero_respawned.connect(func(_p: Vector2) -> void: _scene_id = -1, CONNECT_ONE_SHOT)
	tree.paused = _was_paused


func _music(on: bool) -> void:
	if Music.has_method(&"r61s_death_screen"):  # lane S's hook: the game-over track once / the place's tune back
		Music.call(&"r61s_death_screen", on)


# ------------------------------------------------------------------ drawing
static func tile(k: int) -> ImageTexture:
	return DeathFall.tile(k)


func _draw_face() -> void:
	if level > 0:
		if level >= 16:
			_face.draw_rect(Rect2(0, 0, 640, 360), DeathFall.INK)
		else:
			_face.draw_texture_rect(tile(level), Rect2(0, 0, 640, 360), true)
	if phase != &"card":
		return
	_draw_head()
	if f < T_FRAME:
		return
	if ResourceLoader.exists(FRAME):
		_face.draw_texture(UiStyle.tex(FRAME), FRAME_AT)
	else:
		UiStyle.panel_dark(_face, Rect2(FRAME_AT, Vector2(112.0, 102.0)))
	var star: Texture2D = UiStyle.tex(STAR) if ResourceLoader.exists(STAR) else null
	for i: int in ITEMS.size():
		if f < T_ITEM[i]:
			continue
		var r: Rect2 = item_rect(i)
		var lit: bool = i == entry
		UiStyle.text_mid(_face, Vector2(320.0, r.position.y + 4.0), ITEMS[i], UiStyle.CREAM if lit else UiStyle.DIM)
		if lit and star != null:
			var half: int = UiStyle.width(ITEMS[i]) / 2 + 5
			_face.draw_texture(star, Vector2(float(320 - half - star.get_width()), r.position.y + 1.0))
			_face.draw_texture(star, Vector2(float(320 + half), r.position.y + 1.0))


## The head in the title's own face: its letters arrive one by one (each drops in from 2 px above, dim, then stands), then the
## title's steel rule grows under it from the middle.
func _draw_head() -> void:
	var font: Font = UiStyle.title()
	var total: int = UiStyle.width(HEAD_FACE, font, UiStyle.TITLE_SIZE)
	var x: int = 320 - total / 2
	for c: int in HEAD_FACE.length():
		var age: int = f - c * LETTER_F
		if age < 0:
			break
		var fresh: bool = age < 2
		UiStyle.text(_face, Vector2(float(x), 104.0 - (2.0 if fresh else 0.0)), HEAD_FACE[c], UiStyle.DIM if fresh else UiStyle.CREAM, not fresh, font, UiStyle.TITLE_SIZE)
		x += UiStyle.width(HEAD_FACE[c], font, UiStyle.TITLE_SIZE)
	if f >= T_RULE:
		var half: int = clampi((f - T_RULE + 1) * 8, 0, total / 2 + 12)
		_face.draw_rect(Rect2(float(320 - half), 128.0, float(half * 2), 1.0), ShowcaseTitle.STEEL)
