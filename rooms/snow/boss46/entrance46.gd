class_name Entrance46
extends Node2D
## Run 46 lane R: Rimefang's entrance (GG 22 Nov: "an incredible ominous aura filled cutscene at the start"; GG_WANTS Q3: 20-30 s, every beat held >= 1.5 s).
## The beat sheet is data/beats/rimefang_entrance.json, played by Beats (no new cutscene engine); this node acts its `mark` steps in any room that hosts it
## (the new frozen shaft, or Run 45's shaft behind F2 SNOW BOSS > R46 ENTRANCE (OLD FIGHT)):
##   dark    the room's light falls to near black (the LightRig's ambient: a colour multiply, never alpha); the hero keeps his own key
##   heavy   something heavy crosses high in the dark: the boss's own drawing as a black shape with a 1 px cold rim, walking the far ledge, whole pixels
##   crack   ice breaks off above: drawn blocks fall past the camera; one shard drives into the wall by him (it becomes a hook: Arena46.add_spur)
##   eyes    two amber eye lights one by one, then 5 Ichor cracks on its body one every 24 ticks (drawn pixels on a light layer + a small banded light each;
##           amber #c06a14 / #8a4410, never the parry gold)
##   reveal  the light comes back in eighths over 96 ticks (the silhouette goes, the eyes stay)
##   roar    the boss's roar pose if it has one (A's clip through F: `entrance_roar()`), else nothing (the beat's 2x punch-in and shake carry it)
##   fight / short   everything back as the room keeps it; `done` fires on the beat's end (or at once if Beats refuses: headless, BEATS off)
## Hold ANY button 30 ticks to skip (armed after a release); Beats' own 0.6 s Jump/Esc skip stays. A skip lands every mark at once: the last one restores.

const BEAT: StringName = &"rimefang_entrance"
const SKIP_HOLD_F: int = 30
const SKIP_ACTIONS: Array[StringName] = [&"jump", &"attack_a", &"attack_b", &"dash", &"pause", &"parry", &"skill", &"grapple", &"interact", &"vial", &"move_left", &"move_right", &"move_up", &"move_down"]
const DIM: Color = Color(0.55, 0.57, 0.72)  ## beats 0-1: the shaft still reads (its height is the point of the place beat)
const DUSK: Color = Color(0.34, 0.35, 0.5)  ## beats 2-3: something moves in it
const DARK: Color = Color(0.16, 0.17, 0.27)  ## beat 4: the eyes
const REVEAL_F: int = 96
const EYE_HOT: Color = Color("c06a14")
const EYE_DIM: Color = Color("8a4410")
const SIL: Color = Color(0.05, 0.05, 0.09)
const RIM: Color = Color("5a80b0")

signal done(skipped: bool)

var host: Node2D = null
var boss: Node2D = null
var cam: PixelCamera = null
var ctx: Dictionary = {}
var playing: bool = false
var log: Array[String] = []
var rig: LightRig = null
var _ambient_was: Color = Color.WHITE
var _dimmed: bool = false
var _reveal_i: int = -1
var _skip_held: int = 0
var _skip_armed: bool = false
var _layer: CanvasLayer = null
var _marks: Node2D = null  ## the eyes and cracks (drawn on a light layer that the room's darkness does not reach)
var _eyes: Array[Vector2] = []  ## lit points relative to the boss
var _eye_t: int = -1
var _sil: Sprite2D = null
var _sil_t: int = -1
var _sil_off: Vector2 = Vector2.ZERO
var _lights: Array[PointLight2D] = []
var _t: int = 0
## The fog (research: "a dithered fog band rolls in"): a cold band over the floor and over the bridge, drawn with an ordered dither (no alpha) that
## thickens in 16 steps after the heavy beat, drifts 1 px every 4 ticks, and thins away at the reveal.
const FOG: Color = Color("2e4468")
const FOG_HI: Color = Color("3c5a80")
const FOG_MAX: int = 7  ## at most 7 of 16 cells: a veil, never a wall
const FOG_H: int = 46
var _fog: Node2D = null
var _fog_lv: int = 0
var _fog_dir: int = 0
var _fog_rows: Array[float] = []  ## the world y of each band's bottom (the floor, the bridge)
var _fog_tex: Array[ImageTexture] = []
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


## Play it in `h` (a room with `hero`, `cam`), with `b` the boss; `extra` adds named points (top, mid, floor) for the beat sheet. Returns the node (its `done` fires once).
static func play_in(h: Node2D, b: Node2D, c: PixelCamera, extra: Dictionary = {}) -> Entrance46:
	var e: Entrance46 = Entrance46.new()
	e.name = "Entrance46"
	e.host = h
	e.boss = b
	e.cam = c
	h.add_child(e)
	e.start(extra)
	return e


## Run 45's shaft (its one hook): with the debug row ON the new entrance replaces its 3.8 s approach; the boss holds until it is over. False = the room keeps its own.
static func old_arena(room: Node2D, b: Node2D, c: PixelCamera) -> bool:
	Arena46.register_f2()
	if not F2Tunables.get_b(Arena46.ENTRANCE_OLD_ROW, false) or Rimefang.result_memory != &"" or Bridge.playing or b == null:
		return false
	b.set(&"intro_f", 99999)
	var e: Entrance46 = Entrance46.new()
	e.name = "Entrance46"
	e.host = room
	e.boss = b
	e.cam = c
	room.add_child(e)
	e.done.connect(func(_s: bool) -> void:
		if is_instance_valid(b):
			b.set(&"intro_f", 30))  # the fight starts on the cut (her first tell 0.5 s later)
	e.start({"top": Vector2(480.0, 200.0), "mid": Vector2(480.0, 700.0), "floor": Vector2(480.0, 760.0), "sil_x0": 120.0, "sil_x1": 860.0, "sil_y": 860.0})
	return true


func start(extra: Dictionary) -> void:
	for c: Node in host.get_children():
		if c is LightRig:
			rig = c as LightRig
	ctx = extra.duplicate()
	if boss != null and is_instance_valid(boss):
		ctx["boss"] = boss
	if not ctx.has("text"):
		ctx["text"] = String(Rimefang.data().get("name", "RIMEFANG"))
	# R62B begin
	if R62Scope.no_dialogue():
		ctx["steps_key"] = "r62_steps"  # Run 62 B (the lead's walk 1: 27.9 s without control): the entrance's best ~7 s (data/beats/rimefang_entrance.json r62_steps)
	# R62B end
	Beats.marked.connect(_on_mark)
	Beats.finished.connect(_on_finished)
	playing = true  # before play(): its first steps (the `dark` mark) run inside the call
	_skip_armed = not _any_down()
	if Beats.play(BEAT, ctx):
		log.append("play")
	else:
		log.append("refused:" + (String(Beats.log.back().get("result", "")) if not Beats.log.is_empty() else "?"))
		_end(false)


func _exit_tree() -> void:
	if Beats.marked.is_connected(_on_mark):
		Beats.marked.disconnect(_on_mark)
	if Beats.finished.is_connected(_on_finished):
		Beats.finished.disconnect(_on_finished)
	_restore()


func _on_mark(id: StringName, m: StringName) -> void:
	if id != BEAT or not playing:
		return
	log.append(String(m))
	match String(m):
		"dark":
			if rig != null and not _dimmed:
				_ambient_was = rig.ambient
				rig.ambient = DIM  # dim, not black yet: the place beat must still show the shaft's height
				_dimmed = true
			# R58B begin: R58 BOSS STANDARD (the critic's worst: ~7 s near black): the den's braziers stay lit through the entrance
			if not R58Scope.boss_std():
				for b: Node in _braziers():
					b.call(&"set_lit", false)  # cold until the reveal
			# R58B end
		"heavy":
			if rig != null and _dimmed:
				# R58B begin: lit, not near black (R58 BOSS STANDARD)
				rig.ambient = r58b_lit(DUSK)
				# R58B end
			_start_fog()
			_start_silhouette()
		"crack":
			_ice_falls()
		"eyes":
			if rig != null and _dimmed:
				# R58B begin: the darkest beat stays readable: both figures and the den's shape (R58 BOSS STANDARD)
				rig.ambient = r58b_lit(DARK)  # the blackest moment: only the amber points
				# R58B end
			_eyes = _eye_points()
			_eye_t = 0
			_make_marks()
		"reveal":
			_reveal_i = 0
			_drop_silhouette()
			_fog_dir = -1  # the fog thins as the light comes back
			var bz: Array[Node] = _braziers()
			bz.sort_custom(func(a: Node, b: Node) -> bool: return (a as Node2D).global_position.distance_to(_boss_at()) < (b as Node2D).global_position.distance_to(_boss_at()))
			for i: int in bz.size():
				bz[i].call(&"ignite_in", 6 + i * 14)  # the braziers catch one by one, nearest the beast first
		"roar":
			if boss != null and is_instance_valid(boss) and boss.has_method(&"entrance_roar"):
				boss.call(&"entrance_roar")  # F's boss plays A's roar itself
			else:
				_start_roar()  # A's roar clip on a stand-in over the held boss (her own drawing hidden meanwhile)
		"fight", "short":
			_restore()
# R54 begin

		"name":
			_r54_home_pan()

# R54 end


func _on_finished(id: StringName, skipped: bool) -> void:
	if id != BEAT:
		return
	log.append("end:" + ("skip" if skipped else "full"))
	_end(skipped)


func _end(skipped: bool) -> void:
	playing = false
	_restore()
	if Beats.marked.is_connected(_on_mark):
		Beats.marked.disconnect(_on_mark)
	if Beats.finished.is_connected(_on_finished):
		Beats.finished.disconnect(_on_finished)
	done.emit(skipped)


## Everything back as the room keeps it (the shard in the wall stays: it is a hook now).
func _restore() -> void:
# R54 begin

	_r54_home_pan_back()

# R54 end
	if _dimmed and rig != null and is_instance_valid(rig):
		rig.ambient = _ambient_was
	_dimmed = false
	if host != null and is_instance_valid(host):
		for b: Node in _braziers():
			if not bool(b.get(&"lit")):
				b.call(&"set_lit", true)
	_reveal_i = -1
	_drop_silhouette()
	_end_roar()
	_end_fog()
	if host != null and is_instance_valid(host):
		var dv: Variant = host.get(&"debris")
		if dv is Debris46:
			(dv as Debris46).clear_tag("entrance")  # a skipped scene lands every mark at once: its falling ice must not rain on the fight
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_marks = null
	_eye_t = -1
	for l: PointLight2D in _lights:
		if is_instance_valid(l):
			l.queue_free()
	_lights.clear()


func _physics_process(_delta: float) -> void:
	_t += 1
	if playing:
		_skip_tick()
	if _reveal_i >= 0 and rig != null:
		_reveal_i += 1
		var k: float = floorf(8.0 * float(mini(_reveal_i, REVEAL_F)) / float(REVEAL_F)) / 8.0  # in eighths: a step, never a smooth ramp
		# R58B begin
		rig.ambient = r58b_lit(DARK).lerp(_ambient_was, k)
		# R58B end
		if _reveal_i >= REVEAL_F / 2 and _layer != null and is_instance_valid(_layer):
			_layer.visible = false  # the light is back: the eyes are the boss's own drawing again
		if _reveal_i >= REVEAL_F:
			_reveal_i = -1
	if _sil_t >= 0:
		_tick_silhouette()
	_tick_roar()
	_tick_fog()
	if _eye_t >= 0:
		_eye_t += 1
		if _marks != null:
			_marks.queue_redraw()
		_place_marks()


# ------------------------------------------------------------------ fog: a cold dithered band over the floor and the bridge
func _start_fog() -> void:
	if _fog != null:
		return
	_fog_rows.clear()
	for k: String in ["floor_y", "sil_y"]:
		if ctx.has(k):
			_fog_rows.append(float(ctx[k]))
	if _fog_rows.is_empty():
		return
	_fog = Node2D.new()
	_fog.name = "EntranceFog"
	_fog.z_index = -4  # over the painted wall and the kit, under the fighters
	host.add_child(_fog)
	_fog_tex.clear()
	_fog_tex.resize(FOG_MAX + 1)  # one baked picture per thickness, made the tick it is first needed (never a burst of pixel work)
	for base: float in _fog_rows:
		var s: Sprite2D = Sprite2D.new()
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = Vector2(-4.0, base - float(FOG_H))
		_fog.add_child(s)
	_fog_lv = 0
	_fog_dir = 1


func _tick_fog() -> void:
	if _fog == null or not is_instance_valid(_fog):
		return
	if _t % 8 == 0:
		_fog_lv = clampi(_fog_lv + _fog_dir, 0, FOG_MAX)
	if _fog_dir < 0 and _fog_lv == 0:
		_end_fog()
		return
	var drift: float = float((_t / 4) % 4)  # 1 px every 4 ticks (the dither repeats every 4 px)
	var tex: ImageTexture = _fog_bake(_fog_lv)
	for c: Node in _fog.get_children():
		var s: Sprite2D = c as Sprite2D
		s.texture = tex
		s.position.x = -4.0 + drift


## The band at thickness lv (0..FOG_MAX), baked once: 4x4 ordered dither, thickest on the floor, thinning upward; every pixel opaque or empty.
func _fog_bake(lv: int) -> ImageTexture:
	if _fog_tex[lv] != null:
		return _fog_tex[lv]
	var w: int = int(ctx.get("fog_w", 768.0)) + 4
	var img: Image = Image.create(w, FOG_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for r: int in FOG_H:
		var thick: int = lv - (r * FOG_MAX) / FOG_H
		if thick <= 0:
			continue
		var y: int = FOG_H - 1 - r
		for x: int in w:
			if BAYER4[(x & 3) + (y & 3) * 4] < thick * 2:
				img.set_pixel(x, y, FOG_HI if r < 4 else FOG)
	_fog_tex[lv] = ImageTexture.create_from_image(img)
	return _fog_tex[lv]


func _end_fog() -> void:
	if _fog != null and is_instance_valid(_fog):
		_fog.queue_free()
	_fog = null
	_fog_lv = 0
	_fog_dir = 0


# ------------------------------------------------------------------ roar: A's roar clip (RimefangClips), its peak looped on `hold` through the punch-in
const ROAR_F: int = 170  ## ticks the roar fills (the beat's 2x punch-in is 90 of them; the name card follows at 180)
var _roar: Sprite2D = null
var _roar_c: Dictionary = {}
var _roar_t: int = -1
var _roar_hidden: Array[CanvasItem] = []


func _start_roar() -> void:
	_roar_c = RimefangClips.clip(&"roar")
	if _roar_c.is_empty() or boss == null or not is_instance_valid(boss):
		return
	var body: Sprite2D = _boss_body()
	var flip: bool = body.flip_h if body != null else (float(boss.get(&"facing_f")) < 0.0 if boss.get(&"facing_f") != null else false)
	var at: Node2D = Node2D.new()
	at.name = "RoarAt"
	at.position = boss.global_position.round()
	at.z_index = boss.z_index
	host.add_child(at)
	_roar = Sprite2D.new()
	_roar.name = "RoarClip"
	_roar.texture = _roar_c["texture"] as Texture2D
	_roar.centered = false
	_roar.region_enabled = true
	_roar.flip_h = flip
	_roar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roar.position = RimefangClips.origin_offset(_roar_c, flip)
	_roar.region_rect = RimefangClips.region(_roar_c, 0)
	at.add_child(_roar)
	_roar_hidden.clear()
	for c: Node in boss.get_children():
		if c is Sprite2D and (c as Sprite2D).visible:  # her own drawing(s) step aside for the clip
			(c as Sprite2D).visible = false
			_roar_hidden.append(c as CanvasItem)
	_roar_t = 0
	log.append("roar_clip")


## The clip by its own holds; its `hold` frames looped until the roar's time is nearly up; then its last frames.
func _tick_roar() -> void:
	if _roar_t < 0 or _roar == null or not is_instance_valid(_roar):
		return
	_roar_t += 1
	for c: CanvasItem in _roar_hidden:
		if is_instance_valid(c):
			c.visible = false  # her own tick may show her drawing again: it stays aside while the clip plays
	var holds: PackedInt32Array = _roar_c["holds"]
	var f: int = RimefangClips.frame_at(_roar_c, _roar_t)
	if _roar_c.has("hold"):
		var a: int = int((_roar_c["hold"] as Array)[0])
		var b: int = int((_roar_c["hold"] as Array)[1])
		var to_a: int = 0
		for i: int in a:
			to_a += holds[i]
		var loop: int = 0
		for j: int in range(a, b + 1):
			loop += holds[j]
		var tail: int = maxi(0, int(_roar_c["total"]) - to_a - loop)
		if _roar_t >= to_a and _roar_t < ROAR_F - tail:
			var lt: int = (_roar_t - to_a) % maxi(1, loop)
			var acc: int = 0
			f = b
			for j2: int in range(a, b + 1):
				acc += holds[j2]
				if lt < acc:
					f = j2
					break
		elif _roar_t >= ROAR_F - tail:
			f = RimefangClips.frame_at(_roar_c, to_a + loop + (_roar_t - (ROAR_F - tail)))
	_roar.region_rect = RimefangClips.region(_roar_c, f)
	if _roar_t >= ROAR_F:
		_end_roar()


func _end_roar() -> void:
	if _roar != null and is_instance_valid(_roar):
		_roar.get_parent().queue_free()
	_roar = null
	_roar_t = -1
	for c: CanvasItem in _roar_hidden:
		if is_instance_valid(c):
			c.visible = true
	_roar_hidden.clear()


# ------------------------------------------------------------------ the skip: any button held 30 ticks
func _any_down() -> bool:
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the entrance's hold is on the talk key (interact as bound, or Enter) or Esc, never Space
		return TalkKey.down() or Input.is_action_pressed(&"pause")
	# R59F end
	for a: StringName in SKIP_ACTIONS:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			return true
	return false


func _skip_tick() -> void:
	var down: bool = _any_down()
	_skip_armed = _skip_armed or not down
	_skip_held = _skip_held + 1 if (down and _skip_armed) else 0
	# R58F begin
	if R58Scope.flow():  # Run 58 F (FEEL > R58 FLOW): the entrance says it can be skipped: the key cap and HOLD over SkipHold's frame, which fills with this entrance's own 30-tick hold
		SkipHold.offer()
		if _skip_held > 0:
			SkipHold.last_n = mini(SkipHold.HOLD_F, _skip_held * SkipHold.HOLD_F / SKIP_HOLD_F)
			SkipHold.last_frame = Engine.get_physics_frames()
			SkipHold._ensure_mark()
	# R58F end
	if _skip_held >= SKIP_HOLD_F:
		_skip_held = 0
		log.append("skip_hold")
		Beats.skip()


# ------------------------------------------------------------------ heavy: a shape in the dark
func _start_silhouette() -> void:
	var body: Sprite2D = _boss_body()
	if body == null or body.texture == null:
		return
	_sil = Sprite2D.new()
	_sil.name = "Silhouette"
	_sil.texture = body.texture
	_sil.region_enabled = body.region_enabled
	_sil.region_rect = body.region_rect
	_sil.hframes = body.hframes
	_sil.vframes = body.vframes
	_sil.frame = body.frame
	_sil.centered = body.centered
	_sil.offset = body.offset
	_sil.material = _flat(SIL)  # the shape filled flat near-black (alpha untouched: 0 or 255): a silhouette, never a see-through
	_sil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sil.z_index = -20  # behind the chains and the play layer: far back in the dark
	var rim: Sprite2D = _sil.duplicate() as Sprite2D  # its cold rim: the same shape in the rim colour, 1 px up, under the black one
	rim.name = "Rim"
	rim.material = _flat(RIM)
	rim.position = Vector2(0.0, -1.0)
	rim.z_index = -1
	rim.z_as_relative = true
	rim.show_behind_parent = true
	_sil.add_child(rim)
	host.add_child(_sil)
	_sil_t = 0
	_sil_off = body.position.round()  # the drawing's place on the boss (its feet line on the walk line)
	_sil.position = Vector2(float(ctx.get("sil_x0", 60.0)), roundf(float(ctx.get("sil_y", 1060.0)))) + _sil_off


func _tick_silhouette() -> void:
	if _sil == null or not is_instance_valid(_sil):
		_sil_t = -1
		return
	_sil_t += 1
	var x0: float = float(ctx.get("sil_x0", 60.0))
	var x1: float = float(ctx.get("sil_x1", 708.0))
	var f: int = 170
	_sil.position = Vector2(roundf(lerpf(x0, x1, clampf(float(_sil_t) / float(f), 0.0, 1.0))), roundf(float(ctx.get("sil_y", 1060.0)))) + _sil_off  # a walk, whole pixels: ~4 px a tick
	_sil.flip_h = x1 < x0
	var body: Sprite2D = _boss_body()
	if body != null and body.region_enabled:
		_sil.region_rect = body.region_rect  # its own walk drawings, as the boss plays them
		var rim: Sprite2D = _sil.get_node_or_null(^"Rim") as Sprite2D
		if rim != null:
			rim.region_rect = body.region_rect
			rim.flip_h = _sil.flip_h
	if _sil_t >= f + 30:
		_drop_silhouette()


## A flat fill of the drawing's shape (its alpha untouched): the silhouette and its rim.
static func _flat(c: Color) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode unshaded;\nuniform vec4 fill : source_color;\nvoid fragment() {\n\tvec4 t = texture(TEXTURE, UV);\n\tCOLOR = vec4(fill.rgb, t.a);\n}\n"
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"fill", c)
	return m


func _drop_silhouette() -> void:
	if _sil != null and is_instance_valid(_sil):
		_sil.queue_free()
	_sil = null
	_sil_t = -1


func _boss_body() -> Sprite2D:
	if boss == null or not is_instance_valid(boss):
		return null
	var b: Variant = boss.get(&"body")
	if b is Sprite2D:
		return b as Sprite2D
	for c: Node in boss.get_children():
		if c is Sprite2D and (c as Sprite2D).visible:
			return c as Sprite2D
	return null


# ------------------------------------------------------------------ crack: ice falls, one shard becomes a hook
func _ice_falls() -> void:
	var dv: Variant = host.get(&"debris")
	var d: Debris46 = dv as Debris46 if dv is Debris46 else null
	var top: Vector2 = ctx.get("top", Vector2(384.0, 200.0)) as Vector2
	if d != null:
		for i: int in 5:
			d.drop(Rect2(220.0 + float(i) * 70.0, top.y + 440.0 + float(i % 2) * 24.0, 18.0 + float(i % 3) * 6.0, 10.0), &"ice", "entrance")
	if host.has_method(&"add_spur") and ctx.has("spur"):
		host.call(&"add_spur", ctx["spur"] as Vector2, 900)


# ------------------------------------------------------------------ eyes: amber, one by one, then the cracks
## The eye and five crack points on the boss, relative to its position: its `eye` socket when it has one (A's clips through F), else read off the
## drawing it shows now: the box of its opaque pixels, the eye a little in from its front and 0.42 down, the cracks spread over its flank.
func _eye_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var face: float = 1.0
	if boss != null and is_instance_valid(boss) and boss.get(&"facing_f") != null:
		face = signf(float(boss.get(&"facing_f"))) if float(boss.get(&"facing_f")) != 0.0 else 1.0
	var bb: Rect2 = _body_box()
	var eye: Vector2 = Vector2(30.0 * face, -62.0)
	var clip_eye: Variant = _clip_eye()
	if clip_eye is Vector2:
		eye = clip_eye as Vector2  # A's own `eye` socket of the drawing she shows now (RimefangClips)
	elif boss != null and is_instance_valid(boss) and boss.has_method(&"socket") and boss.call(&"socket", &"eye") is Vector2:
		eye = (boss.call(&"socket", &"eye") as Vector2) - boss.global_position
	elif bb.size.x > 0.0:
		var front: float = bb.end.x if face > 0.0 else bb.position.x
		eye = Vector2(front - face * bb.size.x * 0.12, bb.position.y + bb.size.y * 0.42)
	out.append(eye.round())
	out.append((eye - Vector2(4.0 * face, 0.0)).round())
	if bb.size.x <= 0.0:
		bb = Rect2(-75.0, -100.0, 150.0, 100.0)
	for k: Vector2 in [Vector2(0.62, 0.38), Vector2(0.45, 0.30), Vector2(0.30, 0.45), Vector2(0.52, 0.55), Vector2(0.22, 0.32)]:
		var kx: float = k.x if face > 0.0 else 1.0 - k.x
		out.append(Vector2(roundf(bb.position.x + kx * bb.size.x), roundf(bb.position.y + k.y * bb.size.y)))
	return out


## When her body shows one of A's clips (its texture is that clip's sheet): that frame's `eye` socket, in the boss's coordinates; else null.
func _clip_eye() -> Variant:
	var body: Sprite2D = _boss_body()
	if body == null or body.texture == null or not body.region_enabled:
		return null
	# R52 begin: lane R (Run 52, W's den walk: a 722 ms frame in the "eyes" mark, boss tick 840): the loop below asks RimefangClips.clip() for EVERY clip id until one's sheet is the body's,
	# and each ask loads that clip's 16384 px sheet (about 15 of them). During the entrance the held boss wears Run 45's idle strip, which is no clip's sheet: nothing matches, every sheet was
	# loaded for a null. A clip is asked only when ITS sheet's path is the body's texture path (the same answer: a resource has one path), so that case loads nothing.
	if F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT):
		for r52_id: String in RimefangClips.ids():
			if RimefangClips._dir_for(r52_id) + r52_id + ".png" != body.texture.resource_path:
				continue
			var r52_c: Dictionary = RimefangClips.clip(StringName(r52_id))
			if not r52_c.is_empty() and r52_c["texture"] == body.texture:
				return _clip_eye_of(r52_c, body)
		return null
	# R52 end
	for id: String in RimefangClips.ids():
		var c: Dictionary = RimefangClips.clip(StringName(id))
		if c.is_empty() or c["texture"] != body.texture:
			continue
		return _clip_eye_of(c, body)
	return null


# R52 begin
## The `eye` socket of the frame on the body, in the boss's coordinates, for the clip `c` (the body's sheet).
func _clip_eye_of(c: Dictionary, body: Sprite2D) -> Vector2:
	var cell: Vector2i = c["cell"] as Vector2i
	var f: int = int(body.region_rect.position.x) / maxi(1, cell.x)
	var at_body: Vector2 = body.position - RimefangClips.origin_offset(c, body.flip_h)  # where the body's origin (feet, anchor) sits on the boss
	return (at_body + RimefangClips.socket(c, f, &"eye", body.flip_h)).round()
# R52 end


## The box of the opaque pixels of the drawing the boss shows now, in the boss's own coordinates (empty when it cannot be read).
func _body_box() -> Rect2:
	var body: Sprite2D = _boss_body()
	if body == null or body.texture == null:
		return Rect2()
	var img: Image = body.texture.get_image()
	if img == null:
		return Rect2()
	var reg: Rect2i = Rect2i(body.region_rect) if body.region_enabled else Rect2i(Vector2i.ZERO, img.get_size())
	var sub: Image = img.get_region(reg)
	var used: Rect2i = sub.get_used_rect()
	if used.size.x <= 0:
		return Rect2()
	var size: Vector2 = Vector2(reg.size)
	var tl: Vector2 = body.position + body.offset - (size * 0.5 if body.centered else Vector2.ZERO)
	var x0: float = float(used.position.x)
	if body.flip_h:
		x0 = size.x - float(used.end.x)
	return Rect2(tl + Vector2(x0, float(used.position.y)), Vector2(used.size))


func _boss_at() -> Vector2:
	return boss.global_position if boss != null and is_instance_valid(boss) else Vector2.ZERO


func _braziers() -> Array[Node]:
	var out: Array[Node] = []
	if host == null or not is_instance_valid(host):
		return out
	for c: Node in host.get_children():
		if c is Brazier46:
			out.append(c)
	return out


func _make_marks() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "EntranceLight"
	_layer.layer = 1
	_layer.follow_viewport_enabled = true  # world coordinates: the marks sit on the boss, the room's darkness (layer 0) does not reach them
	host.add_child(_layer)
	_marks = Node2D.new()
	_marks.name = "Marks"
	_marks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_place_marks()


func _place_marks() -> void:
	if _marks == null or boss == null or not is_instance_valid(boss):
		return
	_marks.position = boss.global_position.round()  # the points only: no light pool round them (a banded disc reads as an orb: Run 37's lesson)


## Eye 1 at once, eye 2 after 30 ticks, then a crack every 24 ticks.
func _lit(i: int) -> bool:
	var at: int = 0 if i == 0 else (30 if i == 1 else 30 + 24 * (i - 1))
	return _eye_t >= at


func _draw_marks() -> void:
	for i: int in _eyes.size():
		if not _lit(i):
			continue
		var p: Vector2 = _eyes[i]
		if i < 2:
			_marks.draw_rect(Rect2(p, Vector2(2.0, 1.0)), EYE_HOT)  # an eye: 2 px of amber light
		else:
			var flick: bool = ((_eye_t / 9) + i) % 5 == 0
			_marks.draw_rect(Rect2(p, Vector2(1.0, 1.0)), EYE_HOT if not flick else EYE_DIM)
			_marks.draw_rect(Rect2(p + Vector2(1.0, 1.0), Vector2(2.0, 1.0)), EYE_DIM)
			_marks.draw_rect(Rect2(p + Vector2(-1.0, 2.0), Vector2(1.0, 1.0)), EYE_DIM)


# R54 begin: lane B (S3; R54 BOSS POLISH; the den only: R54Scope.boss_polish() is never the finale). The beat sheet's last pan (`pan target home f 30`,
# data/beats/rimefang_entrance.json) was sized for the 768-wide shaft; in the 1920-wide den the boss stands ~445 px from the framed follow point, so the
# eased pan peaked at 27 px a tick (the follow's own cap is 18): 14 CAMSNAPs in every den walk. At the `name` mark (the pan comes 180 ticks later) the
# step's ticks grow with that distance so the pan peaks at most R54_PAN_PEAK px a tick (the sheet's 30 stay the floor; the shaft is untouched), and the
# step is put back at `fight` (or on any end). The camera's pan home follows the follow point, so a pan that runs past the hand-back still lands on him.
const R54_PAN_PEAK: float = 14.0  ## px a tick at the pan's fastest (smoothstep peaks at 1.5x its mean)
const R54_PAN_MAX_F: int = 90
var _r54_step: Dictionary = {}
var _r54_step_f: int = -1


func _r54_home_pan() -> void:
	if not R54Scope.boss_polish() or cam == null or host == null or not is_instance_valid(host) or not host.has_method(&"is_den"):
		return
	var def: Dictionary = Beats.book.get(BEAT, {}) as Dictionary
	# R62B begin
	var list_key: String = String(ctx.get("steps_key", "steps")) if def.get(String(ctx.get("steps_key", "")), null) is Array else "steps"  # Run 62 B: the list in use (r62_steps with NO DIALOGUE ON: its home pan too)
	for v: Variant in (def.get(list_key, []) as Array):
	# R62B end
		var s: Dictionary = v as Dictionary
		if String(s.get("op", "")) != "pan" or String(s.get("target", "")) != "home":
			continue
		var home: Vector2 = Vector2(cam._x, cam._y)  # the follow point the pan heads for (PixelCamera: the view's middle without the beat)
		var dist: float = Vector2(cam.base_pos()).distance_to(home)
		var f0: int = int(s.get("f", 30))
		var f: int = clampi(ceili(dist * 1.5 / R54_PAN_PEAK), f0, R54_PAN_MAX_F)
		if f != f0:
			_r54_step = s
			_r54_step_f = f0
			s["f"] = f
		log.append("r54_home_f:%d" % f)
		return


func _r54_home_pan_back() -> void:
	if _r54_step_f >= 0 and not _r54_step.is_empty():
		_r54_step["f"] = _r54_step_f
	_r54_step = {}
	_r54_step_f = -1

# R54 end
# R58B begin


## Run 58 lane B (the lead's 13:58 item 2; the critic's worst thing of all three bosses: ~7 s near black, the baseline's ticks 841-1121): with
## BOSS STANDARD ON every beat and its length stay (GG_WANTS Q3), but the darkness is LIT: the ambient never falls under 0.42 of the den's light (DUSK
## and DARK lifted toward DIM) and the braziers stay lit, so her drawing and his read through the eyes' beat. OFF: Run 46's colours exactly.
const R58B_FLOOR: float = 0.42


static func r58b_lit(c: Color) -> Color:
	if not R58Scope.boss_std():
		return c
	return Color(maxf(c.r, R58B_FLOOR + 0.02), maxf(c.g, R58B_FLOOR + 0.03), maxf(c.b, R58B_FLOOR + 0.18), c.a)
# R58B end
