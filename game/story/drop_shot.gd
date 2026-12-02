class_name DropShot
extends CinemaShot
## Run 19 lane B (the brief, the edge and the drag: "the camera tilts down; the drop into the Fall with no edges or cliff column"; the
## walkthrough showed the world's tilt passing the walkway's underside, black void, floating piers and a cloud panel's hard edge): from the
## tick they tip off the broken edge, a DRAWN drop over the world's tilt: the storm sky, the two of them tumbling down through it (the
## Hunger's own tumble drawings, his flailing fall drawings), the storm clouds rushing up past them, rain streaking up, one far lightning,
## then the cloud tops rise and swallow the frame and the cut lands in the Fall on a beat. The world finishes its tilt and snap underneath.
## F2 FINALE > DROP INTO THE FALL (DRAWN) (ON).

const ROW: StringName = &"r19b_drop_drawn"
const LENGTH: int = 130
const DESIRE_SHEET: String = "res://assets/bosses/desire_r15/desire.png"
const HERO: String = "res://assets/approved/hero_pl/fall_reel.png"
const CLOUDS: String = "res://art/arenas/fall/clouds/"
const STORM: Array[Color] = [Color("0d1024"), Color("131833"), Color("1a2142"), Color("222b54"), Color("2c3764"), Color("394572"),
	Color("4a577f"), Color("5e6a90")]
const RAIN: Color = Color("767f9e")
const RAIN_HI: Color = Color("a8949c")

var desire: Sprite2D = null
var hero: Sprite2D = null
var d_i: int = 0
var h_i: int = 0
var flash_f: int = 0
var _tumble: PackedInt32Array = PackedInt32Array()
var _clouds: Array[Texture2D] = []
var _mat: ShaderMaterial = null
var _mat_c: ShaderMaterial = null
var _clouds_c: Control = null
var _cover: float = 0.0  ## 0..1: the cloud tops rising over the frame at the end
## Run 19 B (the lead, B1 stills: "the drop ends on a flat near-white screen"; "use C's sky so it joins the Fall"): lane C's ride sky behind,
## and the swallow is lane C's cloud sea (10_sea_far, 20_sea_near) stacked and rising up through the frame: lit rims, dark undersides.
const BACKDROP: Array[String] = ["res://art/arenas/ride/dawn", "res://art/arenas/ride"]
var _bd: CinemaBackdrop = null
var _sea: Array[Texture2D] = []


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "DROP INTO THE FALL (DRAWN)", "ON (Run 19): from the tick they tip off the broken edge, a drawn drop through the storm (no world edges in the tilt), cut into the Fall on a beat. OFF: the world's own tilt", true)


static var _prepared: DropShot = null


## Build the drop ahead (the Cloister): held, warmed behind the world, hidden.
static func prepare(tree: SceneTree, ticks: int = LENGTH) -> void:
	if is_instance_valid(_prepared) or tree == null or not on():
		return
	_prepared = DropShot.new()
	_prepared.id = &"drop"
	_prepared.set_meta(&"len", ticks)
	_prepared.held = true
	tree.root.add_child(_prepared)


static func play(tree: SceneTree, ticks: int = LENGTH) -> DropShot:
	if not on():
		return null
	if is_instance_valid(_prepared) and _prepared.held:
		var p: DropShot = _prepared
		_prepared = null
		p.shots = PackedInt32Array([ticks])
		p.release()
		return p
	var s: DropShot = DropShot.new()
	s.id = &"drop"
	s.set_meta(&"len", ticks)
	tree.root.add_child(s)
	return s


func _build() -> void:
	shots = PackedInt32Array([int(get_meta(&"len", LENGTH))])
	var meta: Dictionary = DesireVisual.meta()
	var anims: Dictionary = meta.get("animations", {}) as Dictionary
	for clip: String in ["spent_tumble", "fall_back"]:
		if anims.has(clip):
			for v: Variant in ((anims[clip] as Dictionary)["tick_to_frame"] as Array):
				if _tumble.is_empty() or _tumble[_tumble.size() - 1] != int(v):
					_tumble.append(int(v))
	for d: int in 3:
		_clouds.append(load(CLOUDS + "c%d_0.png" % d) as Texture2D)
		_clouds.append(load(CLOUDS + "c%d_1.png" % d) as Texture2D)
	var sh: Shader = load("res://game/story/rim_light.gdshader") as Shader
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter(&"rim_col", Color("a8949c"))
	_mat.set_shader_parameter(&"light_dir", Vector2(0.0, -1.0))
	_mat.set_shader_parameter(&"tint", Color("394572"))
	_mat.set_shader_parameter(&"tint_k", 0.12)
	_mat_c = ShaderMaterial.new()
	_mat_c.shader = sh
	_mat_c.set_shader_parameter(&"rim_col", Color("767f9e"))
	_mat_c.set_shader_parameter(&"light_dir", Vector2(0.0, -1.0))
	_mat_c.set_shader_parameter(&"tint", Color("394572"))
	_mat_c.set_shader_parameter(&"tint_k", 0.35)
	_mat_c.set_shader_parameter(&"lean_flat", 1.0)
	_bd = CinemaBackdrop.load_first(BACKDROP)
	if _bd != null:
		for L: Dictionary in _bd.layers:
			if String(L["file"]).begins_with("10_") or String(L["file"]).begins_with("20_"):
				_sea.append(L["tex"] as Texture2D)
	_clouds_c = _layer_control("Clouds")
	_clouds_c.material = _mat_c
	_clouds_c.draw.connect(_draw_clouds)
	frame.move_child(_clouds_c, stage.get_index())
	var cell: Vector2i = Vector2i(int((meta.get("cell", [160, 128]) as Array)[0]), int((meta.get("cell", [160, 128]) as Array)[1]))
	var an: Vector2i = Vector2i(int((meta.get("anchor", [79, 122]) as Array)[0]), int((meta.get("anchor", [79, 122]) as Array)[1]))
	desire = CinemaShot.strip_sprite(load(DESIRE_SHEET) as Texture2D, cell, an)
	desire.material = _mat
	stage.add_child(desire)
	hero = CinemaShot.strip_sprite(load(HERO) as Texture2D, Vector2i(64, 64), Vector2i(32, 40))
	hero.material = _mat
	stage.add_child(hero)
	cam = Vector2(320.0, 180.0)


func _on_shot(n: int) -> void:
	_shot_tick(n, 0)  # the first frame is drawn on the tick it cuts in


func _shot_tick(_n: int, s: int) -> void:
	var L: float = float(shots[0])
	var k: float = clampf(float(s) / L, 0.0, 1.0)
	# they tumble down through the frame's middle, drifting apart a little; the view falls with them
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	if not _tumble.is_empty():
		d_i = _tumble[(s / 5) % _tumble.size()]
		CinemaShot.show_cell(desire, d_i, false, cols)
	desire.position = Vector2(roundf(330.0 + 18.0 * sin(float(s) * 0.05)), roundf(220.0 + 10.0 * k))
	h_i = (s / 5) % maxi(1, hero.texture.get_width() / 64)
	CinemaShot.show_cell(hero, h_i)
	hero.position = Vector2(roundf(270.0 - 20.0 * k + 6.0 * sin(float(s) * 0.09)), roundf(120.0 - 12.0 * k))
	_cover = clampf((k - 0.72) / 0.28, 0.0, 1.0)
	if s == 50:
		flash_f = 6
	if flash_f > 0:
		flash_f -= 1
	_clouds_c.queue_redraw()


func _draw_back() -> void:
	if _bd != null:
		back.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), Color("3b3368"))  # under it: the sky's own lowest colour (drop10: a hole showed)
		# its sky and the far cloud sea below them (drop10: the sky alone stopped at y 290, the bottom of the frame was empty)
		_bd.draw(back, cam, t, 0.0, W, H, 1.0, Color(1.4, 1.4, 1.55, 1.0) if flash_f > 0 else Color.WHITE, "20_")
		return
	var cols: Array[Color] = []
	for i: int in STORM.size():
		cols.append(STORM[mini(i + (2 if flash_f > 0 else 0), STORM.size() - 1)])
	CinemaShot.bands(back, cols, 0.0, 330.0)


## The storm clouds rush UP past them (they fall), two depths; at the end the cloud tops rise over the frame.
func _draw_clouds() -> void:
	for i: int in 6:
		var near: bool = i % 2 == 0
		var spd: float = 9.0 if near else 4.0
		var y: float = fposmod(float(i) * 140.0 - float(t) * spd, 720.0) - 260.0
		_clouds_c.draw_texture(_clouds[i], Vector2(-320.0 + float((i * 211) % 300), roundf(y)))
	if _cover > 0.0:
		if not _sea.is_empty():
			# lane C's cloud sea, stacked, rising up through the frame (lit rims on top of each band, dark undersides): never a flat fill
			var band_h: float = float(_sea[_sea.size() - 1].get_height()) - 40.0
			var top2: float = roundf(lerpf(float(H) + 10.0, -band_h * 2.0, _cover))
			var k2: int = 0
			var y2: float = top2
			while y2 < float(H) + 10.0:
				var tex: Texture2D = _sea[k2 % _sea.size()]
				var x2: float = fposmod(-float(t) * (1.0 + float(k2)), float(tex.get_width())) - float(tex.get_width())
				while x2 < float(W):
					_clouds_c.draw_texture(tex, Vector2(x2, y2))
					x2 += float(tex.get_width())
				y2 += band_h * 0.6
				k2 += 1
		else:
			var top: float = roundf(lerpf(float(H) + 40.0, -200.0, _cover * _cover))
			for x: int in range(-640, W, 1280):
				_clouds_c.draw_texture(_clouds[2], Vector2(float(x), top - 120.0))


func _draw_front() -> void:
	for r: int in 90:
		var rx: int = posmod(r * 97 + t, W + 20) - 10
		var ry: int = posmod(r * 53 - t * 14, H + 40) - 20
		front.draw_line(Vector2(rx, ry), Vector2(rx, ry + 10), RAIN_HI if r % 6 == 0 else RAIN)
