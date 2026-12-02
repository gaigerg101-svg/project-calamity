class_name DamageNumber
extends Node2D
## Lab-only damage number in the pixel font at its native size (assets/approved/fonts/). Rises 1 px every
## 2 frames for 36 frames on whole pixels, no fade (a drop shadow keeps it readable). Never scaled.

const FONT_PATH: String = UiStyle.FONT_BODY  ## Run 29 D (one text family): the body font (was Alkhemikal); its users are menus, labels and cards
const SIZE: int = 16
static var _font: FontFile = null

var _age: int = 0


static func spawn(tree: SceneTree, at: Vector2, amount: int, color: Color = Color("fff08a")) -> DamageNumber:
	if no_digits_scene(tree):
		return null  # Run 19 C (GG: no damage digits; the B1 critic saw an "8" in the landing room): never in the story's rooms
	if DamageNumbers.on():  # Run 10 lane D: the pooled numbers in the UI style (game/ui/damage_numbers.gd); F2 MENU > R10 DAMAGE NUMBERS
		DamageNumbers.spawn(tree, at, amount, color)
		return null
	var n: DamageNumber = DamageNumber.new()
	FxSpawner.fx_root(tree).add_child(n)
	n.global_position = at.round()
	n._build(str(amount), color)
	return n


## Run 19 C: true in the story's rooms (the title chain, the opening, the landing room, the finale) while F2 MENU > NO DAMAGE DIGITS IN THE
## STORY is ON (the default): the labs and the arenas keep their numbers.
static func story_scene(tree: SceneTree) -> bool:
	# Run 21 lead (RETIRE_LIST R21-6): always on; F2 MENU > NO DAMAGE DIGITS IN THE STORY and its OFF side are retired (CLAUDE.md: no damage numbers)
	if tree == null or tree.current_scene == null:
		return false
	var p: String = tree.current_scene.scene_file_path
	return p.begins_with("res://rooms/finale/") or p.begins_with("res://rooms/showcase/")


## Run 22 lead (brief: "the Trials may show none either: keep it consistent"): no damage digits in the story rooms AND the Trials.
## (story_scene stays the story rooms only: the HUD's Ichor counter is hidden there but shown in the Trials.)
static func no_digits_scene(tree: SceneTree) -> bool:
	if story_scene(tree):
		return true
	if tree == null or tree.current_scene == null:
		return false
	var p: String = tree.current_scene.scene_file_path
	# R60F begin
	if R60Scope.frame() and R60Frame.route_room(p):
		return true  # Run 60 F (U12): no damage digits on any route room (the Forest, the Snow, the Wasteland, the boss arenas: the audit saw them in the Wasteland)
	# R60F end
	return p.begins_with("res://rooms/trials/") or p.begins_with("res://rooms/story/")  # Run 27 S: none in the new story rooms (the spar)


static func pixel_font() -> FontFile:
	if _font == null:
		var base: FontFile = load(FONT_PATH) as FontFile
		_font = base.duplicate() as FontFile
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.hinting = TextServer.HINTING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font.oversampling = 1.0
	return _font


func _build(text: String, color: Color) -> void:
	for off: Vector2 in [Vector2(1, 1), Vector2.ZERO]:
		var l: Label = Label.new()
		l.text = text
		l.add_theme_font_override(&"font", pixel_font())
		l.add_theme_font_size_override(&"font_size", SIZE)
		l.add_theme_color_override(&"font_color", color if off == Vector2.ZERO else Color("0b0912"))
		l.position = off - Vector2(float(text.length() * 4), 12.0)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(l)


func _physics_process(_delta: float) -> void:
	_age += 1
	if _age % 2 == 0:
		position.y -= 1.0
	if _age > 36:
		queue_free()
