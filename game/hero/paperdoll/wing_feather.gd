class_name WingFeather
extends Sprite2D
## Run 09 B2 (GG: "too many feathers"): one feather shed by a wing beat. At most FEATHERS_PER_FLAP per beat, none while gliding, each gone
## LIFE_TICKS after it is shed (0.4 s). The drawing is the last cell of the wing layer's sheet (cut from pick 14's wing tip, palette only).
## It drifts down and back at whole pixels, behind the hero (z -1), in /World/Effects (or next to the hero).

const FEATHERS_PER_FLAP: int = 2  ## the most one beat may shed (the brief)
const EVERY_BEATS: int = 2  ## Run 09 B2 (the wings now beat all the time he flies): one feather every 2 beats
const LIFE_TICKS: int = 24  ## 0.4 s at 60 Hz
const DRIFT: Vector2 = Vector2(-18.0, 30.0)  ## px/s, facing right (mirrored by facing)

static var alive: int = 0
static var shed_total: int = 0

var _t: int = 0
var _origin: Vector2 = Vector2.ZERO
var _face: int = 1


static func shed(hero: Hero, at: Vector2, tex: Texture2D, region: Rect2, count: int = FEATHERS_PER_FLAP) -> Array[WingFeather]:
	var out: Array[WingFeather] = []
	if hero == null or tex == null or not hero.is_inside_tree():
		return out
	var parent: Node = hero.get_tree().root.get_node_or_null(^"World/Effects")
	if parent == null:
		parent = hero.get_parent()
	for k: int in mini(count, FEATHERS_PER_FLAP):
		var f: WingFeather = WingFeather.new()
		f.texture = tex
		f.region_enabled = true
		f.region_rect = region
		f.centered = false
		f.z_index = -1
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		f._face = hero.facing
		f.flip_h = hero.facing < 0
		f._origin = at + Vector2(float(-4 * k * hero.facing), float(3 * k))
		f.global_position = f._origin.round()
		parent.add_child(f)
		f.global_position = f._origin.round()
		out.append(f)
	return out


func _enter_tree() -> void:
	alive += 1
	shed_total += 1
	process_physics_priority = 1000


func _exit_tree() -> void:
	alive -= 1


func _physics_process(_delta: float) -> void:
	_t += 1
	if _t >= LIFE_TICKS:
		queue_free()
		set_physics_process(false)
		visible = false
		return
	var s: float = float(_t) / 60.0
	global_position = (_origin + Vector2(DRIFT.x * float(_face), DRIFT.y) * s).round()
