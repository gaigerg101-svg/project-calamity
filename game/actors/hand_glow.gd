class_name HandGlow
extends Sprite2D
## Run 09 A4 (lead): the magic tier look on the casting hand: from tier 4 a 1 px rim in the tier's glow colour (data/weapon_looks.json "arcanum")
## around the skin of the hand on the drawing on screen, within RADIUS px of the hand point (MagicTips). The same frame texture as the body, placed
## like the body (offset, flip), drawn in front of it by game/combat/hand_glow.gdshader. No new drawing, no scale.

const SHADER: Shader = preload("res://game/combat/hand_glow.gdshader")
const RADIUS: float = 5.0
const SKIN: Array[String] = ["#efb893", "#c07a62"]

var _mat: ShaderMaterial = null


func _init() -> void:
	name = "HandGlow"
	centered = true
	visible = false
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var a: Color = Color(SKIN[0])
	var b: Color = Color(SKIN[1])
	_mat.set_shader_parameter(&"skin_a", Vector3(a.r, a.g, a.b))
	_mat.set_shader_parameter(&"skin_b", Vector3(b.r, b.g, b.b))
	_mat.set_shader_parameter(&"radius", RADIUS)
	material = _mat


## Shows the rim for drawing `frame` of `clip` on `body`, the hand at `hand_cell` (cell px, facing right), or hides it.
func show_on(body: AnimatedSprite2D, clip: StringName, frame: int, hand_cell: Vector2, glow_hex: String) -> void:
	if body == null or body.sprite_frames == null or not body.sprite_frames.has_animation(clip) or glow_hex == "" or hand_cell == Vector2.INF:
		visible = false
		return
	var tex: AtlasTexture = body.sprite_frames.get_frame_texture(clip, clampi(frame, 0, body.sprite_frames.get_frame_count(clip) - 1)) as AtlasTexture
	if tex == null or tex.atlas == null:
		visible = false
		return
	texture = tex
	position = body.position
	offset = body.offset
	flip_h = body.flip_h
	texture_filter = body.texture_filter
	var ts: Vector2 = tex.atlas.get_size()
	var r: Rect2 = tex.region
	_mat.set_shader_parameter(&"region", Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y))
	_mat.set_shader_parameter(&"hand_px", r.position + hand_cell.floor())
	var g: Color = Color(glow_hex)
	_mat.set_shader_parameter(&"glow_c", Vector3(g.r, g.g, g.b))
	visible = true


func hide_glow() -> void:
	visible = false
