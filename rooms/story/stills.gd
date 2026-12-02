class_name StoryStills
extends Node2D
## Run 27 T, beat 1: four stills about the world (lines.json still_world, still_ichor, still_cost, still_academy). Each is lane W's
## rooms/story/spaces/still_<id>.tscn (2-3 Parallax2D layers, Marker2D CamLeft / CamRight) in its own SubViewport, its camera drifting slowly
## from CamLeft to CamRight (whole px); one line each, typed in at the bottom. A still gives way to the next by an ordered-dither
## cross-dissolve (a 4 x 4 Bayer threshold: every pixel is the old still's or the new one's, never a mix), started on a bar line of the
## Lullaby. Any key: the line whole, a second key the next still. Esc: all of them (ink from the edges into home).
## Until lane W's stills land each is a crop of the opening's sky (a placeholder).

var IDS: Array[String] = []  ## from data/story/lines.json "stills" (the judge's cuts live there); read in _ready
const STILL_F: int = 330  ## ticks a still stands before it gives way (5.5 s; the next bar line after it)
const DISSOLVE_F: int = 32  ## the cross-dissolve: 16 dither steps, one every 2 ticks
const TYPE_F: int = 2
const MAX_WAIT_BAR_F: int = 70
const SPACE: String = "res://rooms/story/spaces/still_%s.tscn"
const PLACE_SKY: String = "res://art/arenas/opening/sky.png"
const DITHER_SHADER: String = """
shader_type canvas_item;
uniform int level = 16;
const int B[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	if (B[p.y * 4 + p.x] >= level) { discard; }
}
"""

var index: int = -1
var f: int = 0  ## ticks of the current still
var shown: int = 0  ## letters of the line shown
var text: String = ""
var dissolve_f: int = -1  ## -1 = none; else ticks into the dissolve to the next still
var done: bool = false
var placeholder: bool = false
var log: Array[String] = []  ## tests
var _views: Array[SubViewport] = []
var _rects: Array[TextureRect] = []
var _cams: Array[Camera2D] = []
var _from: Array[Vector2] = []
var _to: Array[Vector2] = []
var _mat: ShaderMaterial = null
var _layer: CanvasLayer = null
var _face: Control = null


static func ids() -> Array[String]:
	var out: Array[String] = []
	var key: String = "shots" if Story.route28() else "stills"  # Run 28 O: the R28 route's opening shots (OPENING.md), shot 1 = the world still
	var optional: Array = StoryLines.data().get("shots_r31", []) as Array  # Run 31 S: shots that play only when their space is in and R31 LORE is ON
	for v: Variant in (StoryLines.data().get(key, ["world", "academy"]) as Array):
		if optional.has(str(v)) and (not Lore.on() or not ResourceLoader.exists(SPACE % str(v))):
			continue
		out.append(str(v))
	return out


func _ready() -> void:
	IDS = ids()
	if IDS.is_empty():
		Story.next.call_deferred(get_tree(), step_id())  # no still left: straight on
		done = true
		return
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_mat = dither_material()
	_build(0)  # the first still now; the others one a frame after it (the walk measured 1.1 s for all four in one frame)
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	_layer.add_child(_face)
	_show(0)


static var _shader: Shader = null


## The dissolve's material (its shader made once: the title's name card warms it, so the first dissolve does not compile it).
static func dither_material() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = DITHER_SHADER
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"level", 16)
	return m


## The name card (title) draws one pixel through the dither material so the shader is compiled before the stills (no hitch at a dissolve).
static func warm(host: CanvasItem) -> void:
	var r: ColorRect = ColorRect.new()
	r.name = "StillsWarm"
	r.size = Vector2(1.0, 1.0)
	r.color = Color(0, 0, 0, 1)
	var m: ShaderMaterial = dither_material()
	m.set_shader_parameter(&"level", 0)  # every pixel discarded: drawn, never seen
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(r)
	if ResourceLoader.exists(PLACE_SKY):
		_keep = load(PLACE_SKY)
	for id: String in ids():
		if ResourceLoader.exists(SPACE % id):
			_keep_spaces.append(load(SPACE % id))


static var _keep: Resource = null
static var _keep_spaces: Array[Resource] = []


func _build(i: int) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.snap_2d_transforms_to_pixel = true
	add_child(vp)
	var root: Node2D = null
	var p: String = SPACE % IDS[i]
	var kept: Array = StoryLines.data().get("shots_kept", []) as Array  # R28: the shots the lead's judge kept show their art
	var art_ok: bool = not Story.route28() or IDS[i] == "world" or Story.shots_art() or kept.has(IDS[i])
	if art_ok and ResourceLoader.exists(p):
		root = (load(p) as PackedScene).instantiate() as Node2D
	else:
		placeholder = true
		root = _placeholder(i)
	vp.add_child(root)
	var a: Marker2D = root.get_node_or_null(^"CamLeft") as Marker2D
	var b: Marker2D = root.get_node_or_null(^"CamRight") as Marker2D
	var from: Vector2 = a.position if a != null else Vector2(320.0, 180.0)
	var to: Vector2 = b.position if b != null else from + Vector2(72.0, 0.0)
	var cam: Camera2D = Camera2D.new()
	cam.position_smoothing_enabled = false
	cam.position = from
	vp.add_child(cam)
	cam.enabled = true
	var r: TextureRect = TextureRect.new()
	r.texture = vp.get_texture()
	r.size = Vector2(640.0, 360.0)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	_layer.add_child(r)
	_views.append(vp)
	_rects.append(r)
	_cams.append(cam)
	_from.append(from)
	_to.append(to)


## A crop of the opening's sky, a different part and tint for each (the placeholder until lane W's still lands).
func _placeholder(i: int) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = "Still_%s" % IDS[i]
	var s: Sprite2D = Sprite2D.new()
	s.texture = load(PLACE_SKY) as Texture2D
	s.centered = false
	s.modulate = [Color(0.75, 0.75, 0.9), Color(0.9, 0.7, 0.5), Color(0.8, 0.8, 0.95)][i % 3]
	n.add_child(s)
	var a: Marker2D = Marker2D.new()
	a.name = "CamLeft"
	var b: Marker2D = Marker2D.new()
	b.name = "CamRight"
	var y0: float = [180.0, 300.0, 180.0][i % 3]
	a.position = Vector2(320.0, y0)
	b.position = Vector2(320.0, y0 + (300.0 if IDS[i] == "academy" else 70.0))  # the academy drifts down toward the town's roofs
	n.add_child(a)
	n.add_child(b)
	return n


## The lines a still carries (lines.json "still_lines": id -> [line ids]; else its own still_<id>): the world still says two (the lead,
## 16 Nov: the Ichor still was cut, its line moved onto the world).
static func lines_of(id: String) -> Array[String]:
	var out: Array[String] = []
	var key: String = "shot_lines" if Story.route28() else "still_lines"
	for v: Variant in ((StoryLines.data().get(key, {}) as Dictionary).get(id, ["still_" + id]) as Array):
		out.append(str(v))
	return out


const LINE_HOLD_F: int = 150  ## a line stands this long once typed (2.5 s), then the next types in its place
var _lines: Array[String] = []
var _li: int = 0
var _line_f: int = 0
var still_f: int = STILL_F  ## this still's time (its lines' typing and holds, at least STILL_F)


func _show(i: int) -> void:
	index = i
	f = 0
	shown = 0
	_lines = lines_of(IDS[i])
	_li = 0
	_line_f = 0
	still_f = STILL_F
	var need: int = 0
	for l: String in _lines:
		need += StoryLines.text(l).length() * TYPE_F + LINE_HOLD_F
	still_f = maxi(min_f(IDS[i]), need)
	text = StoryLines.text(_lines[0]) if not _lines.is_empty() else ""
	log.append(IDS[i])
	for k: int in _rects.size():
		_rects[k].visible = k == i
		_rects[k].material = null
		_views[k].render_target_update_mode = SubViewport.UPDATE_ALWAYS if k == i else SubViewport.UPDATE_DISABLED


func _physics_process(_d: float) -> void:
	if _views.size() < IDS.size():
		_build(_views.size())  # one still built a frame
	f += 1
	if index == 0 and f == 20:
		Story.preload_step(&"home")  # a calm tick, not the first frame
	_drift(index)  # it keeps drifting under the ink
	if done:
		return
	_line_f += 1
	if shown < text.length() and f % TYPE_F == 0:
		shown += 1
	var more: bool = _li + 1 < _lines.size()
	var key: bool = f > 8 and (Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"attack_a") or Input.is_action_just_pressed(&"interact"))
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the words move on with the talk key (interact as bound, or Enter); Space and attack do nothing
		key = f > 8 and TalkKey.just_pressed()
	# R59F end
	if Input.is_action_just_pressed(&"pause") and f > 8:
		_finish()
		return
	if dissolve_f >= 0:
		_tick_dissolve()
	elif key and shown < text.length():
		shown = text.length()
	elif more and (key or (shown >= text.length() and _line_f >= text.length() * TYPE_F + LINE_HOLD_F)):
		_li += 1  # the still's next line types in where the last one stood
		_line_f = 0
		shown = 0
		text = StoryLines.text(_lines[_li])
	elif not more and (key or (f >= still_f and _on_bar())):
		_next()
	_face.queue_redraw()


## A still gives way on a bar line of the Lullaby (or MAX_WAIT_BAR_F ticks after its time, whatever the music).
func _on_bar() -> bool:
	if f >= still_f + MAX_WAIT_BAR_F or not Music.conductor_playing():
		return true
	return Music.ticks_to_next_downbeat() <= 1


func _drift(i: int) -> void:
	if i < 0 or i >= _cams.size():
		return
	var k: float = clampf(float(f) / float(still_f + DISSOLVE_F), 0.0, 1.0)
	_cams[i].position = _from[i].lerp(_to[i], k).round()


func _next() -> void:
	while _views.size() <= index + 1 and _views.size() < IDS.size():
		_build(_views.size())
	if index + 1 >= IDS.size():
		_finish()
		return
	dissolve_f = 0
	var n: int = index + 1
	_views[n].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cams[n].position = _from[n]
	_rects[n].move_to_front()
	_face.move_to_front()
	if Story.route28():  # the joins critic: the dither read as a screen-door mesh: a short fade through dark instead (no transparency)
		_rects[n].visible = false
		_rects[n].self_modulate = Color(FADE_LOW, FADE_LOW, FADE_LOW, 1.0)
	else:
		_rects[n].visible = true
		_rects[n].material = _mat
		_mat.set_shader_parameter(&"level", 0)
	log.append("dissolve")
	Story.marks.append("still_%s__%s" % [IDS[index], IDS[n]])


const FADE_F: int = 14  ## R28: the old still darkens over this many ticks, then the new one brightens over as many
const FADE_LOW: float = 0.06


func _tick_dissolve() -> void:
	if Story.route28():
		dissolve_f += 1
		var n: int = index + 1
		if dissolve_f <= FADE_F:
			var k: float = float(dissolve_f) / float(FADE_F)
			var v: float = lerpf(1.0, FADE_LOW, k * k * (3.0 - 2.0 * k))
			_rects[index].self_modulate = Color(v, v, v, 1.0)
		else:
			_rects[index].visible = false
			_rects[n].visible = true
			var k2: float = float(dissolve_f - FADE_F) / float(FADE_F)
			var v2: float = lerpf(FADE_LOW, 1.0, k2 * k2 * (3.0 - 2.0 * k2))
			_rects[n].self_modulate = Color(v2, v2, v2, 1.0)
		if dissolve_f >= FADE_F * 2:
			_rects[index].self_modulate = Color.WHITE
			_rects[n].self_modulate = Color.WHITE
			dissolve_f = -1
			_show(index + 1)
		return
	dissolve_f += 1
	var lvl: int = clampi(dissolve_f / 2, 0, 16)
	_mat.set_shader_parameter(&"level", lvl)
	if lvl >= 16:
		dissolve_f = -1
		_show(index + 1)


## The last still (or Esc): ink from the edges, into home.
func _finish() -> void:
	if done:
		return
	done = true
	log.append("finish")
	var sid: StringName = step_id()
	if Story.route28():  # the critic: the iris ate the line mid-word: the line goes first, then the ink
		text = ""
		shown = 0
		_face.queue_redraw()
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			return
	if Story.route28() and index >= 0 and index < IDS.size():  # OPENING.md: the town shot closes on its home's lit window, the home opens from its lamp
		var fc: Variant = (StoryLines.data().get("shot_focus", {}) as Dictionary).get(IDS[index], null)
		if fc is Array and (fc as Array).size() == 2:
			StoryInk.focus_close = Vector2(float(fc[0]), float(fc[1]))
			StoryInk.focus_open = Vector2(573.0, 306.0)  # home28's hearth fire at the camera's left stop: 20 px from the town shot's window
	StoryInk.close(get_tree(), 40, func() -> void: Story.next(get_tree(), sid), 40)


## The story step this scene is: Run 27's stills, or the R28 route's shots.
static func step_id() -> StringName:
	return &"shots" if Story.route28() else &"stills"


## A still's least time in ticks (R28: lines.json "shot_f" per shot, OPENING.md's 8-13 s; else STILL_F).
static func min_f(id: String) -> int:
	if not Story.route28():
		return STILL_F
	return int((StoryLines.data().get("shot_f", {}) as Dictionary).get(id, 540))


func _draw_face() -> void:
	if text == "" or shown <= 0 or dissolve_f >= 0:
		return
	var part: String = text.substr(0, shown)
	var w: int = UiStyle.width(text)
	if Story.route28():  # the critic: a dark band + a 1 px dark outline so no prop ever crosses a word
		_face.draw_rect(Rect2(float(320 - w / 2 - 4), 329.0, float(w + 8), float(UiStyle.LINE) + 2.0), UiStyle.INK)
		UiStyle.text_outline(_face, Vector2(float(320 - w / 2), 330.0 + float(UiStyle.BODY_ASCENT)), part, UiStyle.CREAM)
		return
	UiStyle.text(_face, Vector2(float(320 - w / 2), 330.0), part, UiStyle.CREAM)
