class_name PostGrade
extends CanvasLayer
## Run 10 lane E (R10_CONTRACTS.md section 4): the ONE shared final grade, CanvasLayer 38 (over the world, the weather and the effects;
## under the HUD at 40 and the menus). One full-screen rect with game/shaders/post_grade.gdshader, reading the screen at native size
## with nearest sampling: no blur, no scale, no smoothing. Each pixel's colour is mapped by a fixed curve (so one input colour always gives
## one output colour: no in-between colours are made from neighbours), plus a corner vignette in 2 flat bands with an ordered-dither edge.
##   * SHADOW INK  dark colours lean towards the hue of the palette's ink (#1a1526) at their own lightness: the navy stone, the night
##                 sky and every sprite's shade share one violet-black family. Light colours (the hero's lit side, effects) are untouched.
##   * VIGNETTE 2 bands in the corners only (-5 %, -10 %), dithered, so the eye goes to the middle of the screen where he is.
##   * TRUE GLOW  Run 13 lane D (docs/design/GLOW.md): the same pass gathers every pixel above 1.0 and adds it back as real light, at native size.
## Rows: F2 > LIGHT > FINAL GRADE (OFF = no grade), TRUE GLOW (OFF = the room's built-in glow), GLOW LOOK, GLOW POWER.

const SHADER_PATH: String = "res://game/shaders/post_grade.gdshader"
const INK: Color = Color("1a1526")
const SHADOW_AMT: float = 0.2  ## the shader's shadow_amt
const GLOW_ROW: StringName = &"r13d_true_glow"
const LOOK_ROW: StringName = &"r13d_glow_look"
const POWER_ROW: StringName = &"r13d_glow_power"
const LOOK_DEFAULT: float = 4.0  ## 1 smooth, 2 bands, 3 dither, 4 stepped rings with dithered borders (Run 16 C, GG: "glows today are smooth round blobs")
const MAX_POINTS: int = 8
const BOSS_HALF: Vector2 = Vector2(56.0, 52.0)  ## her body and wings round her position (feet): the box her glow is held down in
const BODY_HALF_W: float = 10.0
const BODY_H: float = 48.0
const BODY_PAD: float = 4.0  ## Run 16 C s4 (lane D's eye still, proofs/r16/c/b4/pitch_before): the top row of his hair stood 1 px outside the box, so under the pitch room's lamp it counted as a light of the room and threw a pale ring round his head

@export var shadow_amt: float = SHADOW_AMT  ## a room can ink its shadows less (the Pitch-black room keeps its warm candle pools)
static var tune_gain: float = 1.0  ## Run 42 L (F2 LIGHT > R42 GLOW TUNE): the place's glow strength x this (PlaceLights sets and resets it)
static var tune_max: float = 1.0   ## ... and its glow ceiling x this (the shader's glow_max, 0.55)
@export var grade_only_glow: bool = false  ## a room that never had a grade (the boss arenas): the glow pass alone, colours left as they were

var rect: ColorRect = null
var mat: ShaderMaterial = null
var _glow_held: bool = false


static func register_f2() -> void:
	F2Tunables.add_number("LIGHT", LOOK_ROW, "GLOW LOOK", "4 stepped rings with dithered borders (Run 16, the default); 1 smooth (Run 13), 2 flat bands, 3 ordered dither", 1.0, 4.0, 1.0, LOOK_DEFAULT)
	F2Tunables.add_number("LIGHT", POWER_ROW, "GLOW POWER", "how strong the true glow is", 0.0, 3.0, 0.1, 1.0)


func _ready() -> void:
	layer = 38
	register_f2()
	add_to_group(&"post_grade")
	rect = ColorRect.new()
	rect.name = "Grade"
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	mat.set_shader_parameter(&"ink", Vector3(INK.r, INK.g, INK.b))
	mat.set_shader_parameter(&"shadow_amt", 0.0 if grade_only_glow else shadow_amt)
	if grade_only_glow:
		mat.set_shader_parameter(&"vig_1", 0.0)
		mat.set_shader_parameter(&"vig_2", 0.0)
	rect.material = mat
	add_child(rect)
	_sync()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	var glow: bool = glow_on() and not _glow_held
	var on: bool = true
	if rect == null:
		return
	rect.visible = on
	mat.set_shader_parameter(&"glow_mode", int(F2Tunables.get_f(LOOK_ROW, LOOK_DEFAULT)) if glow else 0)
	mat.set_shader_parameter(&"glow_gain", F2Tunables.get_f(POWER_ROW, 1.0) * tune_gain)
	mat.set_shader_parameter(&"glow_max", 0.55 * tune_max)
	var boss: Node2D = get_tree().get_first_node_in_group(&"bosses") as Node2D
	if boss != null and boss.is_visible_in_tree():
		var bp: Vector2 = get_viewport().get_canvas_transform() * boss.global_position
		var box: Vector4 = Vector4(bp.x - BOSS_HALF.x, bp.y - BOSS_HALF.y * 2.0, bp.x + BOSS_HALF.x, bp.y + 12.0)
		# Run 16 C (critic B1: "a round orange bloom behind its halo", "yellow glow blobs on the fingertips"; GG: nothing round on Desire). Desire
		# throws NO glow: its halo arc and its sparks are their own drawn pixels, held at the brightness of his rim, and nothing blooms round them.
		# Its box is its real body (every pose: the coil on the floor, the flight) grown 12 px, not a fixed box over its feet.
		var is_desire: bool = boss is Desire
		if is_desire and boss.has_method(&"body_rect"):
			var br: Rect2 = (boss.call(&"body_rect") as Rect2).grow(36.0)  # Run 16 C s4 (critic B3: a small yellow glow in its hand at rest): 12 px left its reaching hand outside the box, so the glow pass bloomed the hand's lit pixels
			var a: Vector2 = get_viewport().get_canvas_transform() * br.position
			var b2: Vector2 = get_viewport().get_canvas_transform() * br.end
			box = Vector4(minf(box.x, a.x), minf(box.y, a.y), maxf(box.z, b2.x), maxf(box.w, b2.y))
		mat.set_shader_parameter(&"boss_box", box)
		mat.set_shader_parameter(&"boss_keep", 0.0 if is_desire else 0.15)
		# Run 18 C (lane B, the lead: the parry tell's gold on its claw read dull orange under the 0.6 cap): gold means parry and must read
		# at 1x, so while Desire's visual tell is gold its lit pixels keep their full brightness (cap 1.0); still no bloom (keep 0.0)
		mat.set_shader_parameter(&"boss_cap", 1.0 if (is_desire and PostGrade.gold_tell(boss)) else 0.6)
	else:
		mat.set_shader_parameter(&"boss_box", Vector4(-1000.0, -1000.0, -999.0, -999.0))
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if hero != null and hero.is_visible_in_tree():
		var p: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
		mat.set_shader_parameter(&"hero_box", Vector4(p.x - BODY_HALF_W - BODY_PAD, p.y - BODY_H - BODY_PAD, p.x + BODY_HALF_W + BODY_PAD, p.y + 1.0))
	else:
		mat.set_shader_parameter(&"hero_box", Vector4(-1000.0, -1000.0, -999.0, -999.0))


## Desire is showing its parry tell (its visual's `_tell` is gold): the grade must not dull the gold.
static func gold_tell(boss: Node) -> bool:
	var v: Variant = boss.get(&"visual")
	if v is Object and is_instance_valid(v as Object):
		var t: Variant = (v as Object).get(&"_tell")
		return t is StringName and t == &"gold" or (t is String and t == "gold")
	return false


## The glow lives in the grade's pass, so FINAL GRADE OFF turns it off too and the room's built-in glow comes back.
static func glow_on() -> bool:
	return true


## Run 13 (K10): the room's mood on the grade (Mood.apply).
func set_mood(sat: float, contrast: float, tint: Color) -> void:
	if mat == null:
		return
	mat.set_shader_parameter(&"mood_sat", sat)
	mat.set_shader_parameter(&"mood_contrast", contrast)
	mat.set_shader_parameter(&"mood_tint", Vector3(tint.r, tint.g, tint.b))


## Point glows for this frame (world positions): lights with no pixels of their own. At most MAX_POINTS.
func set_points(world: PackedVector2Array, energy: float) -> void:
	if mat == null:
		return
	var n: int = mini(world.size(), MAX_POINTS)
	var t: Transform2D = get_viewport().get_canvas_transform()
	var pts: PackedVector4Array = PackedVector4Array()
	pts.resize(MAX_POINTS)
	for i: int in n:
		var p: Vector2 = t * world[i]
		pts[i] = Vector4(p.x, p.y, energy, 0.0)
	mat.set_shader_parameter(&"glow_pts", pts)
	mat.set_shader_parameter(&"glow_pts_n", n)


## Stills only: the same frame with the pass off.
func set_glow_for_test(on: bool) -> void:
	_glow_held = not on
	_sync()


## The grade as the shader does it, for one sRGB colour at the middle of the screen (no vignette): tests check it is a fixed map
## that leaves light colours alone and pulls dark ones towards the ink's hue.
static func grade(c: Color) -> Color:
	var y: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var w: float = (1.0 - smoothstep(0.10, 0.42, y)) * SHADOW_AMT
	var iy: float = maxf(INK.r * 0.299 + INK.g * 0.587 + INK.b * 0.114, 0.001)
	var inked: Color = Color(clampf(INK.r * y / iy, 0.0, 1.0), clampf(INK.g * y / iy, 0.0, 1.0), clampf(INK.b * y / iy, 0.0, 1.0))
	return Color(lerpf(c.r, inked.r, w), lerpf(c.g, inked.g, w), lerpf(c.b, inked.b, w), c.a)
