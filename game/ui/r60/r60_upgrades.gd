class_name R60Upgrades
extends Control
## Run 60 F (U6 / U7, SKILLS > R60 UPGRADES, asked through R60Scope.upgrades()): upgrading alive inside BEGIN's story.
## U6: the ten working nodes (MOVE / OTHER) are priced against the purse he carries (data/tree_pages.json r60_node_cost, read by
##     R38Nodes.cost) and the weapon tiers are closed in the story (R35Tree.state: in the story a weapon is always tier 1; a bought tier paid
##     and changed nothing). Tab opens on the first node he can buy (R38TreeFace.show_now).
## U7: the cue "TAB: UPGRADE READY" (the bound key's name; opal, never gold) for CUE_F ticks when a node becomes affordable for the first time
##     in this run, only out of a fight (no enemy within FIGHT_PX, not in a boss arena, no line or cutscene up) and once Tab is his (Kit "tab").
## HeroHud adds this node with the row ON (OFF: no node).

const CUE_F: int = 240  ## 4 s
const CHECK_EVERY_F: int = 20
const FIGHT_PX: float = 320.0
const OPAL: Color = Color("cfeaff")  ## the eye's silver-cyan (the hero's opal cycle), never gold
const OPAL_DARK: Color = Color("1a1526")
const GLYPH: String = "res://art/ui/r60/upgrade_ready_glyph.png"  ## lane D's drawn double opal chevron (14 x 14), left of the words

static var cued: Dictionary[StringName, bool] = {}  ## node ids already announced in this run (Chain.begin_setup clears it)
static var shown_count: int = 0  ## tests: cues shown since the start
# R62F begin
const R62_CUE_F: int = 180  ## Run 62 F (D5, R62 CONCISE): 3 s, in the goal plate's place (the lead's walk 1, 0152: it sat on the goal plate, cut off)
static var r62_showing: bool = false  ## a cue is on screen now (R60Goal hides its plate meanwhile: one plate at a time)


## A cue is on screen (the goal plate gives it its place).
static func cue_up() -> bool:
	return r62_showing
# R62F end

var hero: Node2D = null
var show_f: int = 0
var _tick: int = 0


static func reset_run() -> void:
	cued.clear()


## The nodes he can buy right now (open and affordable), in page order.
static func affordable() -> Array[StringName]:
	var out: Array[StringName] = []
	for page: StringName in [&"move", &"other"]:
		for key: StringName in R38Tree.keys(page):
			if R38Tree.is_bought_node(key) and R38Nodes.state(R38Tree.id_of(key)) == &"buyable":
				out.append(R38Tree.id_of(key))
	return out


## The tree key of the first node he can buy (&"" when none): where Tab opens in the story.
static func first_affordable_key() -> StringName:
	for page: StringName in [&"move", &"other"]:
		for key: StringName in R38Tree.keys(page):
			if R38Tree.is_bought_node(key) and R38Nodes.state(R38Tree.id_of(key)) == &"buyable":
				return key
	return &""


static func applies() -> bool:
	return R60Scope.upgrades() and Kit.story() and Kit.has(&"tab") and not Loadout.test_mode  # R63H: past the card too


## In a fight: an enemy near him, a boss arena, a line or a cutscene up.
func in_fight() -> bool:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return true
	var tree: SceneTree = hero.get_tree()
	var sc: Node = tree.current_scene
	if sc != null and R60Frame.boss_arena(sc.scene_file_path):
		return true
	if StoryLines.current != null or Beats.scene_playing():
		return true
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		var n2: Node2D = e as Node2D
		if n2 != null and n2.is_inside_tree() and n2.visible and n2.global_position.distance_to(hero.global_position) < FIGHT_PX:
			return true
	return false


## One check (tests call it): a newly affordable node out of a fight starts the cue. True when it started one.
func check() -> bool:
	if not applies():
		return false
	var fresh: Array[StringName] = []
	for id: StringName in affordable():
		if not cued.has(id):
			fresh.append(id)
	if fresh.is_empty() or in_fight():
		return false
	# R62F begin
	if R62Scope.concise() and R62Titles.up():  # Run 62 F (D5): an area title is up: the cue waits for it (one idea a screen)
		return false
	# R62F end
	for id: StringName in fresh:
		cued[id] = true
	show_f = CUE_F
	# R62F begin
	if R62Scope.concise():
		show_f = R62_CUE_F
	# R62F end
	shown_count += 1
	R60Sfx.play(&"upgrade_ready")  # R60S
	queue_redraw()
	return true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640.0, 360.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(_d: float) -> void:
	_tick += 1
	# R62F begin
	r62_showing = show_f > 0 and R62Scope.concise() and is_visible_in_tree()
	# R62F end
	if show_f > 0:
		show_f -= 1
		if show_f == 0 or in_fight():
			show_f = 0
		queue_redraw()
		return
	if _tick % CHECK_EVERY_F == 0:
		check()


# R62F begin
func _exit_tree() -> void:
	r62_showing = false  # a scene change never leaves the goal plate hidden
# R62F end


func text() -> String:
	return "%s: UPGRADE READY" % HeroHud.binding(&"skills")


func _draw() -> void:
	if show_f <= 0:
		return
	var s: String = text()
	var tex: Texture2D = UiStyle.tex(GLYPH) if ResourceLoader.exists(GLYPH) else null
	var gw: int = 16 if tex != null else 0
	var w: int = UiStyle.width(s) + 12 + gw
	var x0: int = 320 - w / 2
	var r: Rect2 = Rect2(Vector2(float(x0), 29.0), Vector2(float(w), 17.0))
	draw_rect(r, OPAL_DARK)
	draw_rect(r, OPAL, false)
	if tex != null:
		draw_texture(tex, Vector2(float(x0 + 3), 30.0))
	UiStyle.text(self, Vector2(float(x0 + 6 + gw), 34.0), s, OPAL, false)  # the glyphs' top (m5x7: 7 px tall): inside the box, below its top edge
