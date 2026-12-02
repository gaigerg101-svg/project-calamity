class_name BeatOverlay
extends Node
## Run 13 lane C: everything a beat draws on the screen. UNDER the HUD the smash zoom and the flash (layer 39: over the grade at 38); OVER the HUD and the boss bar the
## letterbox, panels and the name card (55). Whole pixels, opaque colours, hard edges. Headless runs build nothing: the state below is what tests read.

const W: int = 640
const H: int = 360
const UNDER_LAYER: int = 39
const OVER_LAYER: int = 55
const EDGE_LAYER: int = 37
const INK: Color = Color("0b0912")
const CREAM: Color = Color("f8f2e0")
const WINE: Color = Color("6a1f3a")
const SMASH_SHADER: String = "res://game/camera/smash.gdshader"
const EDGE_SHADER: String = "res://game/camera/edge_desat.gdshader"
const PANEL_DIRS: Array[String] = ["res://assets/approved/panels/", "res://assets/wip/panels/"]
const CARD_FONT_SIZE: int = 16

var smash_on: bool = false
var smash_origin: Vector2i = Vector2i.ZERO
var bars_px: int = 0
var flash_f: int = 0
var card_text: String = ""
var card_f: int = 0
var panel_id: String = ""
var panel_f: int = 0
var edge_f: int = 0
var edge_total: int = 0
var silhouette_f: int = 0
## Run 14 lane B (the camera kit): the shockwave ring, the vignette pulse, the cloud bank a cut hides in. State first (headless tests read it), drawings below.
const RING_SHADER: String = "res://game/camera/ring.gdshader"
const VIGNETTE_SHADER: String = "res://game/camera/vignette.gdshader"
const CLOUD_SHADER: String = "res://game/camera/cloud.gdshader"
var ring_f: int = 0
var ring_total: int = 1
var ring_at: Vector2 = Vector2(320, 180)
var ring_max: float = 150.0
var vignette_f: int = 0
var vignette_total: int = 1
var cloud_f: int = 0
var cloud_rise: int = 1
var cloud_hold: int = 0
var cloud_open: int = 1
var cloud_nodes: Callable = Callable()
var _ring: ColorRect = null
var _vig: ColorRect = null
var _cloud: ColorRect = null
var _cloud_copies: Array[Sprite2D] = []

var _drawn: bool = false
var _smash: ColorRect = null
var _flash: ColorRect = null
var _top: ColorRect = null
var _bottom: ColorRect = null
var _panel_ink: ColorRect = null
var _panel: TextureRect = null
var _card: _Card = null
## Run 16 D: a painter for the name card: (canvas item, text, age in ticks, total ticks) -> true when it drew the card itself (BossNameCard paints
## a boss's name in the HUD's style); invalid or false: the plain text card below.
static var card_painter: Callable = Callable()
var _edge: ColorRect = null
var _sil: ColorRect = null
var _sil_mat: ShaderMaterial = null
var _sil_mat_light: ShaderMaterial = null
var _copies: Array[Sprite2D] = []


func _ready() -> void:
	_drawn = DisplayServer.get_name() != "headless"
	if not _drawn:
		return
	_edge = _full(_layer("BeatEdge", EDGE_LAYER), Color.WHITE, EDGE_SHADER)
	var under: CanvasLayer = _layer("BeatUnder", UNDER_LAYER)
	_smash = _full(under, Color.WHITE, SMASH_SHADER)
	_flash = _full(under, CREAM, "")
	_sil = _full(under, CREAM, "")
	_ring = _full(under, Color.WHITE, RING_SHADER)
	_cloud = _full(under, Color.WHITE, CLOUD_SHADER)
	_vig = _full(_layer("BeatVignette", UNDER_LAYER + 1), Color.WHITE, VIGNETTE_SHADER)
	var over: CanvasLayer = _layer("BeatOver", OVER_LAYER)
	_top = _full(over, INK, "")
	_bottom = _full(over, INK, "")
	_panel_ink = _full(over, INK, "")
	_panel = TextureRect.new()
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	over.add_child(_panel)
	_card = _Card.new()
	_card.visible = false
	over.add_child(_card)
	_refresh()


func _layer(n: String, at: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = n
	l.layer = at
	add_child(l)
	return l


func _full(parent: Node, c: Color, shader_path: String) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.size = Vector2(W, H)
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	if shader_path != "":
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(shader_path) as Shader
		r.material = m
	parent.add_child(r)
	return r


## Called once per tick by Beats.
func tick() -> void:
	if flash_f > 0:
		flash_f -= 1
	if card_f > 0:
		card_f -= 1
		if _card != null:
			_card.age += 1
			_card.queue_redraw()
		if card_f == 0:
			card_text = ""
	if panel_f > 0:
		panel_f -= 1
		if panel_f == 0:
			panel_id = ""
	if edge_f > 0:
		edge_f -= 1
	if silhouette_f > 0:
		silhouette_f -= 1
		if silhouette_f == 0:
			_clear_copies()
	if ring_f > 0:
		ring_f -= 1
	if vignette_f > 0:
		vignette_f -= 1
	if cloud_f > 0:
		cloud_f -= 1
		_cloud_fighters()
	_refresh()


func set_smash(on: bool, origin: Vector2i) -> void:
	smash_on = on
	smash_origin = origin
	_refresh()


func set_bars(px: int) -> void:
	bars_px = clampi(px, 0, H / 2)
	_refresh()


func flash(c: Color, f: int) -> void:
	flash_f = maxi(flash_f, f)
	if _flash != null:
		_flash.color = c
	_refresh()


func card(text: String, f: int) -> void:
	card_text = text
	card_f = f
	if _card != null:
		_card.text = text
		_card.age = 0
		_card.total = f
		_card.queue_redraw()
	_refresh()


func panel(id: String, f: int) -> void:
	panel_id = id
	panel_f = f
	if _panel != null:
		_panel.texture = _panel_texture(id)
		var size: Vector2 = _panel.texture.get_size()
		_panel.size = size
		_panel.position = ((Vector2(W, H) - size) * 0.5).floor()
	_refresh()


func edge(f: int) -> void:
	edge_f = f
	edge_total = maxi(f, 1)
	_refresh()


## The shockwave ring: grows from `at` (screen px) to `max_r` over `f` ticks, pushing the picture outward by whole pixels as it passes.
func ring(at: Vector2, f: int, max_r: float) -> void:
	ring_at = at.round()
	ring_f = maxi(f, 1)
	ring_total = ring_f
	ring_max = max_r
	_refresh()


## The vignette pulse: dithered ink at the edge of the screen, in at once and out in whole steps over `f` ticks.
func vignette(f: int) -> void:
	vignette_f = maxi(f, 1)
	vignette_total = vignette_f
	_refresh()


## The cloud bank: rises over `rise` ticks, covers the frame for `hold`, tears open upward over `open`. `nodes` returns the fighters' drawings: they stay
## on the cloud as ink shapes, so he is never out of the picture.
func cloud(rise: int, hold: int, open: int, nodes: Callable) -> void:
	cloud_rise = maxi(rise, 1)
	cloud_hold = maxi(hold, 0)
	cloud_open = maxi(open, 1)
	cloud_f = cloud_rise + cloud_hold + cloud_open
	cloud_nodes = nodes
	_refresh()


## True while the bank covers the whole frame (the cut happens here).
func cloud_covering() -> bool:
	return cloud_f > cloud_open and cloud_f <= cloud_hold + cloud_open


func _cloud_fighters() -> void:
	for c: Sprite2D in _cloud_copies:
		if is_instance_valid(c):
			c.queue_free()
	_cloud_copies.clear()
	if _cloud == null or cloud_f <= 0 or not cloud_nodes.is_valid():
		return
	if _sil_mat == null:
		_sil_mat = _sil_material(INK)
		_sil_mat_light = _sil_material(CREAM)
	var before: int = _copies.size()
	for n: Variant in cloud_nodes.call() as Array:
		if n is Node2D:
			_copy(n as Node2D, _sil_mat_light, _cloud)  # pale shapes on the mid-value cloud (critic: black on navy did not read)
	while _copies.size() > before:
		_cloud_copies.append(_copies.pop_back() as Sprite2D)


## The silhouette frame (b2 critic: a full-screen flash hid him; this replaces every flash): the world one flat colour, the fighters solid in the other, for `f` ticks.
## inverse = false: ink fighters on white (a flash, the lightning). inverse = true: light fighters on ink (a blackout he can still be seen in).
func silhouette(f: int, nodes: Array[Node2D], inverse: bool = false) -> void:
	silhouette_f = f
	_clear_copies()
	if _sil == null:
		return
	if _sil_mat == null:
		_sil_mat = _sil_material(INK)
		_sil_mat_light = _sil_material(CREAM)
	_sil.color = INK if inverse else CREAM
	for n: Node2D in nodes:
		_copy(n, _sil_mat_light if inverse else _sil_mat)
	_refresh()


func _sil_material(c: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/combat/impact_silhouette.gdshader") as Shader
	m.set_shader_parameter(&"light", Vector3(c.r, c.g, c.b))
	return m


func _copy(n: Node2D, mat: ShaderMaterial, parent: Node = null) -> void:
	if not is_instance_valid(n) or not n.is_visible_in_tree() or _copies.size() >= 96:
		return
	var c: Sprite2D = Sprite2D.new()
	if n is AnimatedSprite2D:
		var a: AnimatedSprite2D = n as AnimatedSprite2D
		if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation):
			c.free()
			return
		c.texture = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		c.centered = a.centered
		c.offset = a.offset
		c.flip_h = a.flip_h
	elif n is Sprite2D:
		var s2: Sprite2D = n as Sprite2D
		c.texture = s2.texture
		c.centered = s2.centered
		c.offset = s2.offset
		c.flip_h = s2.flip_h
		c.region_enabled = s2.region_enabled
		c.region_rect = s2.region_rect
		c.hframes = s2.hframes
		c.vframes = s2.vframes
		c.frame = s2.frame
	else:
		c.free()
		return
	if c.texture == null:
		c.free()
		return
	c.material = mat
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(parent if parent != null else _sil).add_child(c)
	c.position = n.get_global_transform_with_canvas().origin.round()
	_copies.append(c)


func _clear_copies() -> void:
	for c: Sprite2D in _copies:
		if is_instance_valid(c):
			c.queue_free()
	_copies.clear()


## Everything off at once (a scene change, the master switch).
func clear() -> void:
	smash_on = false
	bars_px = 0
	flash_f = 0
	card_text = ""
	card_f = 0
	panel_id = ""
	panel_f = 0
	edge_f = 0
	silhouette_f = 0
	ring_f = 0
	vignette_f = 0
	cloud_f = 0
	_cloud_fighters()
	_clear_copies()
	_refresh()


func _refresh() -> void:
	if not _drawn:
		return
	_smash.visible = smash_on
	if smash_on:
		(_smash.material as ShaderMaterial).set_shader_parameter(&"origin", Vector2(smash_origin))
	_flash.visible = flash_f > 0
	_sil.visible = silhouette_f > 0
	_ring.visible = ring_f > 0
	if ring_f > 0:
		var u: float = 1.0 - float(ring_f) / float(ring_total)
		var rk: Dictionary = PixelCamera.kit().get("ring", {}) as Dictionary
		var rm: ShaderMaterial = _ring.material as ShaderMaterial
		rm.set_shader_parameter(&"center", ring_at)
		rm.set_shader_parameter(&"radius", roundf(8.0 + (ring_max - 8.0) * (1.0 - (1.0 - u) * (1.0 - u))))
		rm.set_shader_parameter(&"push", roundf(lerpf(float(rk.get("push_px", 5)), 1.0, u)))
		rm.set_shader_parameter(&"width", float(rk.get("width", 14)))
		rm.set_shader_parameter(&"edge", 1.0 if u < 0.7 else 0.0)
	_vig.visible = vignette_f > 0
	if vignette_f > 0:
		var vk: Dictionary = PixelCamera.kit().get("vignette", {}) as Dictionary
		var steps: float = float(vk.get("steps", 4))
		(_vig.material as ShaderMaterial).set_shader_parameter(&"amount", ceilf(float(vignette_f) / float(vignette_total) * steps) / steps)
		(_vig.material as ShaderMaterial).set_shader_parameter(&"reach", float(vk.get("reach", 0.55)))
	_cloud.visible = cloud_f > 0
	if cloud_f > 0:
		var done: int = cloud_rise + cloud_hold + cloud_open - cloud_f
		var cm: ShaderMaterial = _cloud.material as ShaderMaterial
		var kr: float = clampf(float(done) / float(cloud_rise), 0.0, 1.0)
		var ko: float = clampf(float(done - cloud_rise - cloud_hold) / float(cloud_open), 0.0, 1.0)
		cm.set_shader_parameter(&"top", roundf(lerpf(400.0, -70.0, kr)))
		cm.set_shader_parameter(&"bottom", roundf(lerpf(470.0, -70.0, ko * ko)))
	_top.visible = bars_px > 0
	_bottom.visible = bars_px > 0
	if bars_px > 0:
		_top.size = Vector2(W, bars_px)
		_bottom.position = Vector2(0, H - bars_px)
		_bottom.size = Vector2(W, bars_px)
	_panel.visible = panel_f > 0
	_panel_ink.visible = false  # Run 14 B (critic: small insets on a black screen): the panel sits over the frozen scene
	_card.visible = card_f > 0
	_edge.visible = edge_f > 0
	if edge_f > 0:  # in whole steps: full, then thinner
		var a: float = ceilf(float(edge_f) / float(edge_total) * 4.0) / 4.0
		(_edge.material as ShaderMaterial).set_shader_parameter(&"amount", a)


## A panel's drawing (lane B's), or a plain stand-in until it arrives.
func _panel_texture(id: String) -> Texture2D:
	var r15: String = "res://assets/panels_r15/" + id + ".png"  # Run 15 C (tiny edit in lane B's file): her new body's panels while DESIRE LOOK R15 is on
	if DesireVisual.is_r15() and ResourceLoader.exists(r15):
		return load(r15) as Texture2D
	for d: String in PANEL_DIRS:
		var p: String = d + id + ".png"
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	var img: Image = Image.create_empty(320, 180, false, Image.FORMAT_RGBA8)
	img.fill(Color("1a1526"))
	img.fill_rect(Rect2i(0, 0, 320, 1), WINE)
	img.fill_rect(Rect2i(0, 179, 320, 1), WINE)
	return ImageTexture.create_from_image(img)


class _Card:
	extends Control
	## The name card, lower right, pixel font at native size.
	var text: String = ""
	var age: int = 0  ## ticks since card() (Run 16 D: the painter animates on it)
	var total: int = 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(640, 360)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if BeatOverlay.card_painter.is_valid() and bool(BeatOverlay.card_painter.call(self, text, age, total)):
			return
		var font: Font = DamageNumber.pixel_font()
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BeatOverlay.CARD_FONT_SIZE).x
		var x: int = 640 - 20 - int(w)
		var y: int = 360 - 44
		draw_string(font, Vector2(x + 1, y + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, BeatOverlay.CARD_FONT_SIZE, BeatOverlay.INK)
		draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, BeatOverlay.CARD_FONT_SIZE, BeatOverlay.CREAM)
		draw_rect(Rect2(x, y + 5, int(w), 1), BeatOverlay.WINE)
