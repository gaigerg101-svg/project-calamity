class_name DashTrail
extends Node
## The dash's visual feedback. Visual only: it never touches movement.
##
## Run 03 A1 (GG: "I do not like the little effect that comes out"): the old dust puff and skid puff are gone and the effect is one of 3
## VARIANTS picked in F2 (tab DASH, row DASH FX; 0 = none). Every sheet is a native pixelfx effect (tools/pixelfx/src/fx/calamity/dash-*.js,
## solid pixels, alpha 0 or 255, drawn for a dash to the right and mirrored by flip_h), spawned into /World/Effects:
##   1  a crisp wind streak (dash_wind, at the start and again 5 ticks in) and, on the ground, a dust kick-off (dash_kick, from calamity/dust-puff)
##   2  the dithered after-images below plus speed lines tinted to the active weapon's colour (no sheet: the hero's own drawings)
##   3  an impact-frame burst on the first tick (dash_burst) and a thin trail (dash_thin, a segment every F2 THIN TRAIL EVERY ticks)
## The default is 1 (it never hides the hero, it works in the air and on the ground). Below: the after-images of variant 2 (night doc 6.3):
## pixel-exact after-images of the hero's current drawing,
##
## After-images are solid single-colour silhouettes (dash_trail.gdshader), stepping through 3 shades of a
## ramp over their life, fading by ordered dither (alpha stays 0 or 1). They live in the room's Effects
## layer, never under the hero. Hit-stop pauses them with the hero because Hero._tick drives tick().
##
## Ramp: hero.combat.trail_ramp() when combat has it, else the Ferrum ramp of art/palette.json. Never the Ichor (gold) ramp
## (Run 04B A5: the awakened hero and the Rampart Sigil used to turn the trail gold; they use the weapon's colour now).
##
## (the dust and skid puffs of night 01 are gone: variant 1 has the kick-off now.)
## Day 02 step C: how many after-images are alive at once (fx_dash_images, 4) is a menu number; the life follows from it (one image
## every EVERY_F ticks, so life = images * EVERY_F), and the dither starts eating at about a third of the life. A dash also leaves
## SpeedLines behind it (fx_dash_streak_lines / _len / _f): a few 1 px solid lines, one burst every STREAK_EVERY_F dash ticks.

const SHADER: Shader = preload("res://game/world/dash_trail.gdshader")
const PALETTE_PATH: String = "res://art/palette.json"
const LIFE_F: int = 8  ## ticks an after-image lives with the default 4 images (the live value is life_f())
const EVERY_F: int = 2  ## an after-image every N dash ticks
const FADE_FROM_F: int = 3  ## the dither starts eating the silhouette from this age (the live value is fade_from_f())
const STREAK_EVERY_F: int = 3  ## a burst of speed lines every N dash ticks
const EFFECTS_PATH: NodePath = ^"/root/World/Effects"
const CHEST: Vector2 = Vector2(0.0, -24.0)  ## the hero's body centre above his feet (the origin of dash_wind, dash_burst, dash_thin)

static var _palette: Dictionary = {}


## Night 02 A1 (GG: the gold silhouette and its dither dome hid the hero): F2 rows of the ANIM tab. The number of images and the speed
## lines are the MOVE tab rows (fx_dash_*); this one thins the images from their first tick.
static func register_f2() -> void:
	F2Tunables.add_toggle("FX", IFRAME_ROW, "DASH I-FRAMES GHOST", "ON (Run 19): while the dash makes him untouchable, two faint SOLID darkened copies of his own drawing trail 1 and 3 ticks behind him (no dither); they stop when the i-frames end. The approved dash look is unchanged. OFF: none", true)
	F2Tunables.add_number("ANIM", &"a1_trail_thin", "TRAIL DITHER", "share of an after-image's pixels dropped from its first tick (0 = solid at first)", 0.0, 0.8, 0.05, 0.3)

const IFRAME_ROW: StringName = &"r19b_iframe_ghost"
const IFRAME_SHADER: String = "res://game/bosses/desire_afterimage.gdshader"  ## its solid mode: own colours leaned to a tint, alpha 0 / 255
const IFRAME_TINT: Color = Color("241f36")
const IFRAME_DARK: Array[float] = [0.55, 0.72]  ## the near copy, the far one
var iframe_ghosts: Array[Sprite2D] = []  ## tests: the i-frame copies alive
var _if_hist: Array[Array] = []  ## the body sprites' state of the last ticks (newest first): [[tex, off, flip, centered, global pos], ...]

var hero: Hero
var images: Array[Sprite2D] = []  ## live after-images (tests read this)
var spawned_total: int = 0
var streak: SpeedLines = null  ## the speed lines of the dash, in the Effects layer (made on the first dash)

var look: DashLook = null  ## Run 06 B0: the dash look (DashLook); the only one since Run 09 (retire R4)
var _ages: Array[int] = []
var _streak_f: int = 0
var _dash_f: int = 0  ## ticks of the current dash seen by tick()
var fx_spawned: Dictionary[StringName, int] = {}  ## sheet id -> how many were spawned (tests read it)


func setup(h: Hero) -> void:
	hero = h
	look = DashLook.new(self, h)
	register_f2()
	DashLook.register_f2()
	var acc: AccessoryFx = AccessoryFx.new()  # Run 06 B: accessory looks, wings layer, landing dust (visual only)
	h.add_child(acc)
	acc.setup(h)


## The first tick of a dash. Run 09 (retire R4, GG 9 Nov "the dash is good"): only the Run 06 look (DashLook) is left; the Run 03 variants are gone.
func begin() -> void:
	_dash_f = 0
	look.begin()


## (night 01 left a skid puff here; Run 03 A1 removed it: the variants have their own endings.)
func skid() -> void:
	look.skid()  # Run 06 B0: the skid dust at the end of a ground dash


## One pixelfx sheet into the Effects layer, mirrored by the dash direction. Returns the sprite (null when the id is unknown).
func _spawn_fx(id: StringName, at: Vector2) -> AnimatedSprite2D:
	fx_spawned[id] = int(fx_spawned.get(id, 0)) + 1
	return FxSpawner.spawn_in(get_tree(), id, at, hero.facing)


## Ticks an after-image lives: one image every EVERY_F ticks, so `fx_dash_images` of them are alive at once.
func life_f() -> int:
	return maxi(GameSettings.fx_int(&"fx_dash_images"), 1) * EVERY_F


func fade_from_f() -> int:
	return maxi(life_f() * 3 / 8, 1)


## Called once per hero tick, after the drawing for this tick is chosen.
func tick() -> void:
	var i: int = images.size() - 1
	while i >= 0:
		_ages[i] += 1
		var life: int = int(images[i].get_meta(&"life", life_f())) if is_instance_valid(images[i]) else 0  # Run 03 A2: a blink ghost has its own life
		if _ages[i] >= life or not is_instance_valid(images[i]):
			if is_instance_valid(images[i]):
				images[i].queue_free()
			images.remove_at(i)
			_ages.remove_at(i)
		else:
			_style(images[i], _ages[i])
		i -= 1
	var dashing: bool = hero.state == &"dash"
	look.tick(dashing)  # Run 09 (retire R4): the Run 06 look does its own images, lines and sheets
	_iframe_tick()
	_dash_f = _dash_f + 1 if dashing else 0
	if streak != null and is_instance_valid(streak):
		streak.tick()


func _spawn() -> void:
	var tex: Texture2D = hero.visual.current_texture()
	var layer: Node = _effects_layer()
	if tex == null or layer == null:
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = "DashImage"
	s.texture = tex
	s.centered = true
	s.offset = hero.visual.current_offset()
	s.flip_h = hero.visual.sprite.flip_h
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = -1
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	s.material = mat
	layer.add_child(s)
	s.global_position = hero.global_position.round()
	images.append(s)
	_ages.append(0)
	spawned_total += 1
	_style(s, 0)


## Run 03 A2 (the rogue blink): a dithered silhouette of the hero's current drawing left at `at`, in its own three shades (light to dark) and
## with its own life in ticks. Same shader and layer as the dash after-images; it fades by ordered dither (alpha stays 0 or 1).
func spawn_ghost(at: Vector2, shades: Array[Color], life: int) -> Sprite2D:
	var tex: Texture2D = hero.visual.current_texture()
	var layer: Node = _effects_layer()
	if tex == null or layer == null or shades.size() < 3:
		return null
	var s: Sprite2D = Sprite2D.new()
	s.name = "BlinkGhost"
	s.texture = tex
	s.centered = true
	s.offset = hero.visual.current_offset()
	s.flip_h = hero.visual.sprite.flip_h
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = -1
	s.set_meta(&"life", life)
	s.set_meta(&"shades", shades)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	s.material = mat
	layer.add_child(s)
	s.global_position = at.round()
	images.append(s)
	_ages.append(0)
	spawned_total += 1
	_style(s, 0)
	return s


## Run 06 B0: one dithered silhouette of EVERY sprite that draws the body this tick (lane A's legs layer + upper layer, or the one full sprite), each in
## its own current drawing, shifted by `shift` px and lasting `life` ticks, in three shades (light to dark). Same shader and layer as the after-images above,
## so it fades by ordered dither and ages with the hero's ticks. Returns how many sprites were made.
func spawn_body_ghosts(shift: Vector2, shades: Array[Color], life: int, solid: bool = false) -> int:
	var layer: Node = _effects_layer()
	if layer == null or shades.size() < 3 or hero.visual == null:
		return 0
	var made: int = 0
	for src: CanvasItem in hero.visual.body_sprites():
		if not is_instance_valid(src) or not src.is_visible_in_tree():
			continue
		var tex: Texture2D = null
		var off: Vector2 = Vector2.ZERO
		var flip: bool = false
		var centered: bool = true
		if src is AnimatedSprite2D:
			var a: AnimatedSprite2D = src as AnimatedSprite2D
			if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
				tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
			off = a.offset
			flip = a.flip_h
			centered = a.centered
		elif src is Sprite2D:
			var sp: Sprite2D = src as Sprite2D
			tex = sp.texture
			if sp.region_enabled and tex != null:  # a layer cut from a sheet by region_rect
				var at: AtlasTexture = AtlasTexture.new()
				at.atlas = tex
				at.region = sp.region_rect
				tex = at
			off = sp.offset
			flip = sp.flip_h
			centered = sp.centered
		if tex == null:
			continue
		var g: Sprite2D = Sprite2D.new()
		g.name = "BodyGhost"
		g.texture = tex
		g.centered = centered
		g.offset = off
		g.flip_h = flip
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		g.z_index = -1
		g.set_meta(&"life", life)
		g.set_meta(&"shades", shades)
		if solid:
			g.set_meta(&"solid", true)  # Run 30 F (R30 OPAL DASH): never dithered
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = SHADER
		g.material = mat
		layer.add_child(g)
		g.global_position = (src.global_position + shift).round()
		images.append(g)
		_ages.append(0)
		spawned_total += 1
		_style(g, 0)
		made += 1
	return made


## Run 06 B0: the Effects layer (DashLook draws its chain and spawns its sheets into it).
func effects_layer() -> Node:
	return _effects_layer()


## Run 06 B0: a burst of speed lines behind the hero in the given two colours (new, old); the SpeedLines node is made on the first call.
func streak_burst(lines: int, len_px: int, life: int, new_c: Color, old_c: Color) -> void:
	if lines <= 0 or len_px <= 0 or life <= 0:
		return
	if streak == null or not is_instance_valid(streak):
		var layer: Node = _effects_layer()
		if layer == null:
			return
		streak = SpeedLines.new()
		layer.add_child(streak)
	streak.new_c = new_c
	streak.old_c = old_c
	streak.burst(hero.global_position, hero.facing, lines, len_px, life)


func _style(s: Sprite2D, age: int) -> void:
	var mat: ShaderMaterial = s.material as ShaderMaterial
	var own: bool = s.has_meta(&"shades")
	var shades: Array[Color] = s.get_meta(&"shades") as Array[Color] if own else shades_now()
	var life: int = int(s.get_meta(&"life", life_f()))
	var from: int = mini(fade_from_f(), maxi(life / 3, 1)) if own else fade_from_f()
	var step: int = clampi(floori(float(age) * 3.0 / float(life)), 0, 2)
	mat.set_shader_parameter(&"ink", shades[step])
	var fade: float = clampf(float(age - from + 1) / float(life - from + 1), 0.0, 1.0)
	fade = maxf(fade, clampf(F2Tunables.get_f(&"a1_trail_thin", 0.3), 0.0, 0.95))  # thinned from the first tick (the dither stays)
	if s.has_meta(&"solid"):
		fade = 0.0
	if s.has_meta(&"dissolve"):
		fade = clampf(float(age + 1) / float(life), 0.0, 1.0)  # Run 10 B3: the warp's dissolve starts whole and is eaten evenly
	mat.set_shader_parameter(&"fade", fade)


## Three colours, light to dark: skip the brightest of the ramp (the hero stays the brightest thing).
func shades_now() -> Array[Color]:
	var ramp: Array[Color] = []
	# Run 04B A5 (GG: "remove the gold thing on the dash"): never the Ichor ramp. HeroCombat.trail_ramp() answers gold for the awakened
	# hero, so then the active weapon's own school ramp is read here instead.
	if hero.combat != null:
		var slots: Variant = hero.combat.get(&"slots")
		var active: Variant = hero.combat.get(&"active_slot")
		if hero.awakened and slots is Dictionary and active != null:
			ramp = _palette_ramp((slots as Dictionary).get(active, &"ferrum"))
		elif hero.combat.has_method(&"trail_ramp"):
			ramp = _to_colors(hero.combat.call(&"trail_ramp"))
	if ramp.size() < 3 or ramp == _palette_ramp(&"ichor") or ramp == _palette_ramp(&"mercy"):
		ramp = _palette_ramp(&"ferrum")
	ramp.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var n: int = ramp.size()
	if n >= 4:
		return [ramp[n - 2], ramp[n - 3], ramp[n - 4]]
	return [ramp[n - 1], ramp[maxi(n - 2, 0)], ramp[maxi(n - 3, 0)]]


func _to_colors(v: Variant) -> Array[Color]:
	var out: Array[Color] = []
	if v is Array or v is PackedColorArray or v is PackedStringArray:
		for e: Variant in v:
			if e is Color:
				out.append(e)
			elif e is String:
				out.append(Color.html(e))
	return out


func _palette_ramp(ramp_name: StringName) -> Array[Color]:
	if _palette.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PALETTE_PATH))
		_palette = parsed if parsed is Dictionary else {"ramps": {}}
	var ramps: Dictionary = _palette.get("ramps", {})
	return _to_colors(ramps.get(String(ramp_name), []))


func _effects_layer() -> Node:
	var tree: SceneTree = get_tree()
	var layer: Node = tree.root.get_node_or_null(EFFECTS_PATH)
	if layer == null:
		layer = tree.get_first_node_in_group(&"fx_layer")
	if layer == null and tree.current_scene != null:
		layer = tree.current_scene.get_node_or_null("Effects")
	if layer == null and hero.get_parent() != null:
		layer = hero.get_parent().get_node_or_null("Effects")
	return layer


func clear() -> void:
	for s: Sprite2D in images:
		if is_instance_valid(s):
			s.queue_free()
	images.clear()
	_ages.clear()
	if streak != null and is_instance_valid(streak):
		streak.queue_free()
	streak = null
	_streak_f = 0
	if look != null:
		look.clear()


func _exit_tree() -> void:
	clear()


## Run 19 B (the brief's polish item 1, hero feel, visuals only): the dash's i-frames SHOWN. While hero.dash_iframes, two solid darkened
## copies of every body sprite's drawing of 1 and 3 ticks ago stand where he was (own colours leaned to night dusk, never dithered, behind
## him). Gone the tick the i-frames end. F2 FX > DASH I-FRAMES GHOST (ON).
func _iframe_tick() -> void:
	var snap: Array = []
	if hero.visual != null:
		for src: CanvasItem in hero.visual.body_sprites():
			if not is_instance_valid(src) or not src.is_visible_in_tree():
				continue
			var tex: Texture2D = null
			var off: Vector2 = Vector2.ZERO
			var flip: bool = false
			var centered: bool = true
			if src is AnimatedSprite2D:
				var a: AnimatedSprite2D = src as AnimatedSprite2D
				if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
					tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
				off = a.offset
				flip = a.flip_h
				centered = a.centered
			elif src is Sprite2D:
				var sp: Sprite2D = src as Sprite2D
				tex = sp.texture
				if sp.region_enabled and tex != null:
					var at: AtlasTexture = AtlasTexture.new()
					at.atlas = tex
					at.region = sp.region_rect
					tex = at
				off = sp.offset
				flip = sp.flip_h
				centered = sp.centered
			if tex != null:
				snap.append([tex, off, flip, centered, (src as Node2D).global_position if src is Node2D else hero.global_position])
	_if_hist.push_front(snap)
	if _if_hist.size() > 5:
		_if_hist.resize(5)
	var on: bool = hero.dash_iframes and hero.state == &"dash" and F2Tunables.get_b(IFRAME_ROW, true)
	var want: Array = []
	if on:
		for k: int in 2:
			var i: int = 1 + 2 * k  # 1 and 3 ticks ago (the i-frames last dash_invuln_f = 4 ticks)
			if i < _if_hist.size():
				for e: Variant in (_if_hist[i] as Array):
					want.append([k, e])
	for j0: int in range(iframe_ghosts.size() - 1, -1, -1):
		if not is_instance_valid(iframe_ghosts[j0]):
			iframe_ghosts.remove_at(j0)  # its room's Effects layer went with a scene change
	while iframe_ghosts.size() < want.size():
		var layer: Node = _effects_layer()
		if layer == null:
			break
		var g: Sprite2D = Sprite2D.new()
		g.name = "IFrameGhost"
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		g.z_index = -1
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = load(IFRAME_SHADER) as Shader
		mat.set_shader_parameter(&"solid", true)
		mat.set_shader_parameter(&"tint", IFRAME_TINT)
		g.material = mat
		layer.add_child(g)
		iframe_ghosts.append(g)
	for j: int in iframe_ghosts.size():
		var g2: Sprite2D = iframe_ghosts[j]
		if not is_instance_valid(g2):
			continue
		if j >= want.size():
			g2.visible = false
			continue
		var w: Array = want[j] as Array
		var e2: Array = w[1] as Array
		g2.texture = e2[0] as Texture2D
		g2.offset = e2[1] as Vector2
		g2.flip_h = bool(e2[2])
		g2.centered = bool(e2[3])
		g2.global_position = (e2[4] as Vector2).round()
		(g2.material as ShaderMaterial).set_shader_parameter(&"dark", IFRAME_DARK[int(w[0])])
		g2.visible = true
