class_name SisterStandIn
extends Node2D
## Run 13 lane A: THE SISTER, a placeholder stand-in until her own drawing exists (no new art). It is the hero's own idle drawing re-dyed through the
## paper doll's dye (PaperDoll.dye_image: a wine coat, ash hair), so she reads as someone else of his blood. Her shove is his clash drawing with the arm
## thrust out. Whole pixels, flip_h only, nothing scaled. Facing right (toward him) unless `facing` says otherwise.

const STRIP_DIR: String = "res://assets/approved/hero_pl/"
const MASK_DIR: String = "res://assets/approved/hero_pl/masks/"
const CELL: Vector2i = Vector2i(64, 64)
const ANCHOR: Vector2i = Vector2i(32, 59)
const DYES: Dictionary = {"coat": "desire_wine", "hair": "bone", "trim": "bone"}
const IDLE_HOLD_F: int = 6
const SHOVE_DRAWING: int = 2  ## clash.png: the arm driven forward

var facing: int = 1
var shoving: bool = false
var _idle: Texture2D = null
var _shove: Texture2D = null
var _sprite: Sprite2D = Sprite2D.new()
var _t: int = 0


func _ready() -> void:
	_idle = _dyed("idle")
	_shove = _dyed("clash")
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(-ANCHOR.x, -ANCHOR.y)
	add_child(_sprite)
	_show()


## One strip, dyed once (the paper doll's own baking), as a texture.
func _dyed(strip: String) -> Texture2D:
	var src: Texture2D = load(STRIP_DIR + strip + ".png") as Texture2D
	if src == null:
		return null
	var mask_tex: Texture2D = load(MASK_DIR + strip + ".png") as Texture2D
	if mask_tex == null:
		return src
	var img: Image = src.get_image().duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var mask: Image = mask_tex.get_image().duplicate() as Image
	mask.convert(Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(PaperDoll.dye_image(img, mask, DYES))


## The shove: she drives her arm out (the moment he goes over).
func shove() -> void:
	shoving = true
	_show()


func _physics_process(_delta: float) -> void:
	_t += 1
	if not shoving and _t % IDLE_HOLD_F == 0:
		_show()


func _show() -> void:
	var tex: Texture2D = _shove if shoving else _idle
	if tex == null:
		return
	_sprite.texture = tex
	var i: int = SHOVE_DRAWING if shoving else (_t / IDLE_HOLD_F) % maxi(1, tex.get_width() / CELL.x)
	_sprite.region_rect = Rect2(i * CELL.x, 0, CELL.x, CELL.y)
	_sprite.flip_h = facing < 0
	_sprite.offset = Vector2(-(CELL.x - ANCHOR.x) if facing < 0 else -ANCHOR.x, -ANCHOR.y)
