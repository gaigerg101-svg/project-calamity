class_name IntroBackdrop
extends Sprite2D
## Run 17 lane C (the lead, item 5): a dim converted backdrop for the two spaces GG sees before the Hall, behind their play layer, under
## F2 DESIRE > ARENA ART (art/arenas/opening/sky.png from mock-up 01, art/arenas/landing/far.png from mock-up 14; tools/r17c/intro_art.py).
##   opening  a screen-fixed picture in the sky's canvas layer; it drifts UP as he falls (`field.scrolled`, 6%), the academy passing
##   landing  a far plate in the world at 50% parallax against the camera
## Whole pixels, never scaled. Without the PNG or with the switch off it hides itself.

var mode: StringName = &"opening"
var field: FallDebrisField = null  ## the opening's debris field (its scroll counter)
var cam: Camera2D = null  ## the landing room's camera
var room_w: float = 1280.0
const RATE: float = 0.06


static func make(path: String, m: StringName) -> IntroBackdrop:
	ArenaStack.register_f2()
	var b: IntroBackdrop = IntroBackdrop.new()
	b.name = "IntroBackdrop"
	b.mode = m
	b.centered = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(path):
		b.texture = load(path) as Texture2D
	return b


func _physics_process(_delta: float) -> void:
	visible = texture != null and ArenaStack.art_on()
	if not visible:
		return
	if mode == &"opening":
		var travel: float = float(texture.get_height()) - 360.0
		var s: float = float(field.scrolled) * RATE if field != null and is_instance_valid(field) else 0.0
		position = Vector2(0.0, -roundf(clampf(s, 0.0, travel)))
	elif cam != null and is_instance_valid(cam):
		var left: float = cam.get_screen_center_position().x - 320.0
		var span: float = maxf(1.0, room_w - 640.0)
		var k: float = clampf(left / span, 0.0, 1.0)
		position = Vector2(roundf(left - k * (float(texture.get_width()) - 640.0)), roundf(cam.get_screen_center_position().y - 180.0))
