class_name UnlockFly
extends CanvasLayer
## Run 35 lane U, item 3 (brief: "the new icon flies to its place on the HUD or the tree"; rule U6, visibility of system status): when an unlock's stop ends (its 0.9 s, or the new key pressed),
## the power's own icon (the tab's 16 px icon of it) lifts off above him and arcs to the HUD's weapon frame at the top left in 28 ticks, where the frame pops once, and the icon is waiting
## marked in the tree's bottom row the next time the Tab opens (R35Tree.fresh). No words, no flash, no trail: whole pixels, one icon, nothing scaled. Only the powers that have an icon
## and a stop fly (dash, double jump; the Tab's own place is the screen itself, the parry has the world's held tell). F2 SKILLS > R35 SKILL TREE ON (OFF = Run 34: no flight).

const LAYER_NUMBER: int = 55  ## over the HUD (40) and the unlock caps (50)
const FLY_TICKS: int = 28
const TARGET: Vector2 = Vector2(11, 10)  ## the 16 px icon's top-left when it lands on the weapon frame
const POWER_OF: Dictionary[StringName, String] = {  ## Kit key -> the tab power (data/ui/hints.json "tab" "powers" id)
	&"dash": "dash", &"double_jump": "double_jump", &"parry": "parry", &"grapple": "grapple", &"float": "float", &"wings": "wings",
}

static var enabled: bool = DisplayServer.get_name() != "headless"  ## the unit tests opt in
static var arrivals: Array[StringName] = []  ## tests: every key whose icon landed

var key: StringName = &""
var hero: Hero = null
var from: Vector2 = Vector2.ZERO
var f: int = 0
var tex: Texture2D = null
var _pic: Control = null


static func power_id(key: StringName) -> String:
	return String(POWER_OF.get(key, ""))


## The tab icon of the power `key` gives ("" = it has none: it does not fly).
static func icon_path(key: StringName) -> String:
	var id: String = power_id(key)
	if id == "":
		return ""
	for p: Variant in (HintTable.section("tab").get("powers", []) as Array):
		var pd: Dictionary = p as Dictionary
		if String(pd.get("id", "")) == id:
			var path: String = String(pd.get("icon", ""))
			return path if ResourceLoader.exists(path) else ""
	return ""


## Starts the flight of `key`'s icon from over `h` (one physics frame later: it is called from UnlockBeat's exit, where the tree is busy, and may be a room teardown). True = it will fly.
static func go(h: Hero, key: StringName) -> bool:
	if not enabled or not R38Tree.on() or h == null or not is_instance_valid(h) or not h.is_inside_tree() or icon_path(key) == "":
		return false
	_spawn.call_deferred(h, key)
	return true


static func _spawn(h: Hero, key: StringName) -> void:
	if h == null or not is_instance_valid(h) or not h.is_inside_tree() or h.is_queued_for_deletion() or h.get_parent() == null:
		return  # the room went first: nothing is created, nothing is left over
	var fly: UnlockFly = UnlockFly.new()
	fly.name = "UnlockFly"
	fly.layer = LAYER_NUMBER
	fly.key = key
	fly.hero = h
	fly.tex = load(icon_path(key)) as Texture2D
	fly.from = (h.get_global_transform_with_canvas().origin + Vector2(-8, -64)).round()
	h.get_parent().add_child(fly)


func _ready() -> void:
	_pic = _Pic.new()
	_pic.name = "Icon"
	_pic.size = Vector2(16, 16)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(_pic as _Pic).tex = tex
	_pic.position = from
	add_child(_pic)


## Where the icon is at tick f (an arc that hangs a moment, then rushes to the frame; whole pixels).
func at(tick: int) -> Vector2:
	var t: float = clampf(float(tick) / float(FLY_TICKS), 0.0, 1.0)
	var e: float = t * t * (3.0 - 2.0 * t) * 0.5 + t * t * 0.5  # a soft start, a firm finish
	var ctrl: Vector2 = Vector2((from.x + TARGET.x) * 0.5, minf(from.y, TARGET.y) - 36.0)
	var p: Vector2 = from.lerp(ctrl, e).lerp(ctrl.lerp(TARGET, e), e)
	return p.round()


func _physics_process(_d: float) -> void:
	f += 1
	_pic.position = at(f)
	if f >= FLY_TICKS:
		_land()


func _land() -> void:
	arrivals.append(key)
	R35Tree.fresh[StringName(power_id(key))] = true  # the tree's bottom row marks it on the next open
	if hero != null and is_instance_valid(hero):
		var hud: HeroHud = hero.get_node_or_null(^"HeroHud") as HeroHud
		if hud != null:
			hud.pop_f = R35Hud.pop_ticks()
	queue_free()


static func reset_for_test() -> void:
	arrivals.clear()
	R35Tree.fresh.clear()


class _Pic extends Control:
	var tex: Texture2D = null

	func _draw() -> void:
		if tex != null:
			draw_texture(tex, Vector2.ZERO)
