class_name R60Wow
extends Node2D
## Run 60 O (STORY > R60 OPENING; the brief's M7 "the first wow NAMED and DRAWN as a moment": Desire's waking, the class pick, the weapon
## and the eye glow; the lead's rulings 00:53 / 01:22: built from LIGHT and DRAWING, no zoom of any kind). At the waking's hush the yard's
## light drops to violet in three steps (a CanvasModulate: a light, never an alpha fade) and Desire's own kept drawing (its true form's hover,
## assets/bosses/desire_true, 1x, never scaled) dithers in over the yard, hovering beside him and facing him while it asks; when the pick
## sinks back it dithers out and the light comes back up in three steps. No words of its own, no text, no zoom.
## Use: R60Wow.begin(room, hero, floor_y) at the hush; wow.leave() when the pick sinks.

const SHEET: String = "res://assets/bosses/desire_true/desire.png"
const DITHER: String = "res://game/enemies/death_dither.gdshader"
const CELL: Vector2 = Vector2(176.0, 168.0)
const ANCHOR: Vector2 = Vector2(73.0, 156.0)  ## its feet in the cell (desire.json "anchor")
const HOVER: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(0, 1)]
const HOVER_F: int = 8  ## ticks a drawing (7.5 fps; none held over 12)
const STEPS: Array[Color] = [Color(0.90, 0.84, 1.0), Color(0.78, 0.70, 0.96), Color(0.66, 0.58, 0.92)]  ## the violet drop
const STEP_F: int = 8
const DITHER_F: int = 24
const ABOVE_FLOOR: float = 64.0  ## its feet this far over the floor line (over the pick's selves' heads)
const BESIDE_PX: float = 190.0  ## beside him, toward the room's middle

var hero: Node2D = null
var desire: Sprite2D = null
var light: CanvasModulate = null
var f: int = 0
var leaving: bool = false
var leave_f: int = 0
var _mat: ShaderMaterial = null


static func begin(room: Node2D, h: Node2D, floor_y: float, x_min: float, x_max: float) -> R60Wow:
	if room == null or h == null or not ResourceLoader.exists(SHEET):
		return null
	# the figure can be switched off alone (data/config.json r60o.wow_figure; the lead 02:47): the light still drops
	var w: R60Wow = R60Wow.new()
	w.name = "R60Wow"
	w.hero = h
	room.add_child(w)
	var side: float = 1.0 if h.global_position.x < (x_min + x_max) * 0.5 else -1.0
	var x: float = clampf(h.global_position.x + side * BESIDE_PX, x_min + 90.0, x_max - 110.0)
	w.build(Vector2(roundf(x), roundf(floor_y - ABOVE_FLOOR)))
	return w


func build(feet: Vector2) -> void:
	z_index = -1  # behind him and the pick's selves, in front of the yard's bands
	light = CanvasModulate.new()
	light.name = "R60WowLight"
	light.color = Color.WHITE
	add_child(light)
	if not figure_on():
		return
	desire = Sprite2D.new()
	desire.name = "DesireTrue"
	desire.texture = load(SHEET) as Texture2D
	desire.region_enabled = true
	desire.centered = false
	desire.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	desire.flip_h = hero.global_position.x < feet.x  # it faces him (the drawing faces +x)
	desire.offset = -Vector2(CELL.x - ANCHOR.x, ANCHOR.y) if desire.flip_h else -ANCHOR
	desire.global_position = feet
	if ResourceLoader.exists(DITHER):
		_mat = ShaderMaterial.new()
		_mat.shader = load(DITHER) as Shader
		_mat.set_shader_parameter(&"cut", 1.0)
		desire.material = _mat
	add_child(desire)
	_frame()


## data/config.json r60o.wow_figure (default true): Desire's drawing over the yard at the waking.
static func figure_on() -> bool:
	return CombatConfig.get_b("r60o", "wow_figure", true)


func leave() -> void:
	if not leaving:
		leaving = true
		leave_f = 0


func _frame() -> void:
	if desire == null:
		return
	var c: Vector2i = HOVER[(f / HOVER_F) % HOVER.size()]
	desire.region_rect = Rect2(Vector2(c) * CELL, CELL)


func _physics_process(_d: float) -> void:
	f += 1
	_frame()
	_pick_words()
	if not leaving:
		var k: int = mini(f / STEP_F, STEPS.size() - 1)
		light.color = STEPS[k]
		if _mat != null:
			_mat.set_shader_parameter(&"cut", clampf(1.0 - float(f) / float(DITHER_F), 0.0, 1.0))
		return
	leave_f += 1
	if _mat != null:
		_mat.set_shader_parameter(&"cut", clampf(float(leave_f) / float(DITHER_F), 0.0, 1.0))
	var back: int = STEPS.size() - 1 - leave_f / STEP_F
	light.color = STEPS[back] if back >= 0 else Color.WHITE
	_pick_words()
	if leave_f >= maxi(DITHER_F, STEP_F * STEPS.size()) + 2:
		queue_free()


## The pick's words read opal-white under the violet light (the lead 02:47: "dim violet on violet"): the view draws them brighter by the light,
## on its INK band (dim_override set to its own DIM: the band behind each word, no other change).
func _pick_words() -> void:
	var pv: Node = get_parent().get(&"pick_view") as Node if get_parent() != null and &"pick_view" in get_parent() else null
	if pv == null or not is_instance_valid(pv) or not (&"r60_light" in pv):
		return
	pv.set(&"r60_light", light.color)
	if Color(pv.get(&"dim_override")).a <= 0.0:
		pv.set(&"dim_override", ClassPickView.DIM)
	(pv as CanvasItem).queue_redraw()


# ------------------------------------------------------------------ the eye's ignite: lane D's opal burst (pixelfx, picked by eye: data/fx_picks.json R60D1)
const BURST: String = "res://assets/world/tutorial58/r60o_eye_ignite.png"  ## 11 frames of 52 x 52, one row, 12 fps, one shot; its centre (24, 25)
const BURST_PIVOT: Vector2 = Vector2(24.0, 25.0)


## Plays once, centred on his eye, BEHIND him (never over his body), then is gone. `eye` INF = his head's usual place.
static func ignite_burst(room: Node2D, h: Node2D, eye: Vector2) -> void:
	if room == null or h == null or not ResourceLoader.exists(BURST):
		return
	var tex: Texture2D = load(BURST) as Texture2D
	var sf: SpriteFrames = SpriteFrames.new()
	sf.set_animation_loop(&"default", false)
	sf.set_animation_speed(&"default", 12.0)
	for k: int in 11:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(float(k) * 52.0, 0.0, 52.0, 52.0)
		sf.add_frame(&"default", at)
	var b: AnimatedSprite2D = AnimatedSprite2D.new()
	b.name = "R60EyeBurst"
	b.sprite_frames = sf
	b.centered = false
	b.offset = -BURST_PIVOT
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var face: float = float(h.get(&"facing")) if h.get(&"facing") != null else 1.0
	b.global_position = (eye if eye != Vector2.INF else h.global_position + Vector2(4.0 * face, -40.0)).round()
	room.add_child(b)
	room.move_child(b, h.get_index())  # drawn before him: behind his body
	b.animation_finished.connect(b.queue_free)
	b.play(&"default")
