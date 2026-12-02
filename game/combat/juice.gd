class_name Juice
extends RefCounted
## Run 12 contract 4 (docs/design/R12_CONTRACTS.md, lane C; GG: "powerful attacks shake the screen. Spam never does."): the ONE gate for the
## hero's screen shake and impact frames.
##   * shake(px, ticks, power, source): wraps Events.camera_shake. Ignored when power < BIG (a light or medium hit, a held repeat) or when the
##     same source shook within COOLDOWN_F ticks (a sweeping beam's re-hits, a mashed string): spam never shakes.
##   * impact_frame(ticks, power, source): 2-3 ticks of a two-tone frame over the world (under the HUD): one style only: the bright shapes warm white on ink, the hero a solid white silhouette (critic b2: no inverted full-screen flash). Whole pixels, opaque palette colours, nearest sampling (game/combat/impact_frame.gdshader).
##     Emits Events.impact_frame. Only power >= IMPACT_MIN (a released big move, a big hit), with its own cooldown.
## Power: 0..1 by the move (Impact tier: light 0, medium 0.3, parry 0.6, finisher 0.45, special 0.85; a crit +0.2; a full beam / laser release 1.0).
## F2 rows (tab CAMERA): SPAM NEVER SHAKES (OFF = every shake goes through, the Run 11 way), IMPACT FRAMES (OFF = none).

const BIG: float = 0.5  ## power at or above this may shake
const IMPACT_MIN: float = 0.8  ## power at or above this may also show an impact frame
const COOLDOWN_F: int = 18  ## the same source shakes at most once in this many ticks
const IMPACT_COOLDOWN_F: int = 40
const LAYER: int = 39  ## over the final grade (38), under the HUD (40)
const SHADER_PATH: String = "res://game/combat/impact_frame.gdshader"
const INK: Color = Color("1a1526")
const BEAM_RADIUS: float = 84.0  ## Run 13 lane D (GG: "keep it, smaller"): a beam's release frame is a circle this big round him, not the whole screen
static var _radius: float = 4000.0
const LIGHT: Color = Color("f8f2e0")

static var _last: Dictionary = {}  ## source -> physics frame of its last shake
static var _last_impact: int = -100000
static var log: Array[Dictionary] = []  ## {kind: shake|impact|skip, px, ticks, power, source, tick} (tests, the report)
static var shakes: int = 0
static var skipped: int = 0
static var impacts: int = 0
static var _layer: CanvasLayer = null
static var _rect: ColorRect = null
static var _left: int = 0
static var _total: int = 0


static func register_f2() -> void:
	F2Tunables.add_toggle("CAMERA", &"r12c_impact_frames", "IMPACT FRAMES", "OFF (Run 18, GG: no black-and-white impact frame anywhere, beats and cutscenes included). ON: the Run 12 2-3 tick two-tone frame on a full beam / laser release, a big special hit, a skill and the authored beats", false)


static func reset() -> void:
	_last.clear()
	_last_impact = -100000
	log.clear()
	shakes = 0
	skipped = 0
	impacts = 0
	flashes = 0


static func _now() -> int:
	return Engine.get_physics_frames()


static func _log(kind: String, px: int, ticks: int, power: float, source: StringName) -> void:
	log.append({"kind": kind, "px": px, "ticks": ticks, "power": snappedf(power, 0.01), "source": source, "tick": _now()})
	if log.size() > 200:
		log.pop_front()


## Run 45 W (the shared juice weights; docs/goal45/LANE_RULES.md "Juice"): ONE call for a shake by weight, ONE for a light flash. Lane B's boss_death.gd and every other lane call these.
##   Juice.shake(&"light") 2 px / 6 ticks (an enemy's heavy hit, a slam's dust), Juice.shake(&"heavy") 4 px / 10 (a big hit, a lock closing), Juice.shake(&"boss_kill") 6 px / 20 (a boss's last blow).
##   Juice.flash(at, radius_px, ticks, colour): a short-lived LIGHT (a node in group light_sources, no drawing, never a full-screen flash, never sprite alpha); all arguments optional.
## The numbers live in data/config.json "r45w" (read through CombatConfig, F2 rows later); a weighted shake is an authored decision, so it skips the spam gate below (the camera's own
## SHAKE_GAP_F rule still holds: inside 12 ticks only a bigger shake starts).
const SEC: String = "r45w"
const WEIGHTS: Array[StringName] = [&"light", &"heavy", &"boss_kill"]
const FLASH_LAYER_NAME: String = "JuiceFlash"


## The whole pixels of a weight (0 for a name that is not a weight).
static func weight_px(weight: StringName) -> int:
	match weight:
		&"light":
			return CombatConfig.get_i(SEC, "shake_light_px", 2)
		&"heavy":
			return CombatConfig.get_i(SEC, "shake_heavy_px", 4)
		&"boss_kill":
			return CombatConfig.get_i(SEC, "shake_boss_kill_px", 6)
	return 0


## The ticks of a weight (0 for a name that is not a weight).
static func weight_ticks(weight: StringName) -> int:
	match weight:
		&"light":
			return CombatConfig.get_i(SEC, "shake_light_f", 6)
		&"heavy":
			return CombatConfig.get_i(SEC, "shake_heavy_f", 10)
		&"boss_kill":
			return CombatConfig.get_i(SEC, "shake_boss_kill_f", 20)
	return 0


## A shake by weight. Returns true when it was sent to the camera (false for an unknown weight).
static func shake_weight(weight: StringName) -> bool:
	var px: int = weight_px(weight)
	var f: int = weight_ticks(weight)
	if px <= 0 or f <= 0:
		return false
	Events.camera_shake.emit(px, f)
	shakes += 1
	_log("shake_w", px, f, 1.0, StringName("w_" + String(weight)))
	return true


## A short light at `at` (world px; INF = on the hero), `radius_px` and `ticks` < 0 read data (flash_radius_px 96, flash_ticks 8). Returns the node, or null with no world to put it in.
## It carries light_color / light_energy / light_radius_px (the room's LightRig reads them) and fades its energy to 0 over its life, then frees itself. It draws nothing.
static func flash(at: Vector2 = Vector2.INF, radius_px: int = -1, ticks: int = -1, colour: Color = Color(0.0, 0.0, 0.0, 0.0)) -> JuiceFlash:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var where: Vector2 = at
	if not at.is_finite():
		var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
		if hero == null:
			return null
		where = hero.global_position + Vector2(0.0, -24.0)
	var f: JuiceFlash = JuiceFlash.new()
	f.name = FLASH_LAYER_NAME
	f.radius_px = radius_px if radius_px > 0 else CombatConfig.get_i(SEC, "flash_radius_px", 96)
	f.life_f = ticks if ticks > 0 else CombatConfig.get_i(SEC, "flash_ticks", 8)
	f.peak = CombatConfig.get_f(SEC, "flash_energy", 1.6)
	if colour.a > 0.0:
		f.light_color = colour
	f.position = where.round()
	IchorDrop.layer(tree).add_child(f)
	flashes += 1
	_log("flash", f.radius_px, f.life_f, f.peak, &"flash")
	return f


static var flashes: int = 0  ## tests: how many flashes were made


## Shakes the camera when the move is big enough and its source has not shaken within COOLDOWN_F. Returns true when it shook. Run 45 W: `px_or_weight` is the old whole-pixel int
## (power-gated as before) or a StringName weight (&"light", &"heavy", &"boss_kill": shake_weight; ticks, power and source are ignored).
static func shake(px_or_weight: Variant, ticks: int = 0, power: float = 1.0, source: StringName = &"") -> bool:
	if px_or_weight is StringName or px_or_weight is String:
		return shake_weight(StringName(px_or_weight))
	var px: int = int(px_or_weight)
	if px <= 0:
		return false
	var now: int = _now()
	if power < BIG or (_last.has(source) and now - int(_last[source]) < COOLDOWN_F):
		skipped += 1
		_log("skip", px, ticks, power, source)
		return false
	_last[source] = now
	var n: int = clampi(roundi(float(px) * lerpf(0.75, 1.25, clampf((power - BIG) / (1.0 - BIG), 0.0, 1.0))), 1, 6)  # scaled by power
	Events.camera_shake.emit(n, maxi(1, ticks))
	shakes += 1
	_log("shake", n, ticks, power, source)
	return true


## 2-3 ticks of an impact frame (3 at power >= 0.95). Returns true when it showed.
static func impact_frame(ticks: int, power: float, source: StringName = &"") -> bool:
	if power < IMPACT_MIN or not F2Tunables.get_b(&"r12c_impact_frames", false):
		return false
	var now: int = _now()
	if now - _last_impact < IMPACT_COOLDOWN_F:
		_log("skip_impact", 0, ticks, power, source)
		return false
	_last_impact = now
	var n: int = clampi(ticks if ticks > 0 else (3 if power >= 0.95 else 2), 2, 3)
	impacts += 1
	_log("impact", 0, n, power, source)
	Events.impact_frame.emit(n, power)
	if source == &"beam":
		# Run 14 lane B (GG: "on the first frame of a laser shot, the area around it goes black"): the release disc mapped everything under the threshold
		# to ink (a black hole in the Pitch room and the Chamber) and everything over it to cream (a white disc that hid him at sunset). The beam's own
		# light, its muzzle flare and the shake are the release now; nothing is drawn over the world.
		_log("impact_beam_clean", 0, n, power, source)
		return true
	_radius = BEAM_RADIUS if source == &"beam" else 4000.0
	_show(n)
	return true


## The power of an Impact tier (game/combat/impact.gd).
static func tier_power(tier: StringName) -> float:
	match tier:
		&"special":
			return 0.85
		&"finisher":
			return 0.45  # the 3rd blow of a mashed string is still spam (a crit finisher, 0.65, shakes)
		&"parry":
			return 0.6
		&"medium":
			return 0.3
	return 0.0


static func _show(n: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		_left = n  # headless: counted, never drawn
		_total = n
		return
	if _layer == null or not is_instance_valid(_layer):
		_layer = CanvasLayer.new()
		_layer.name = "JuiceImpact"
		_layer.layer = LAYER
		_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		_rect = ColorRect.new()
		_rect.size = Vector2(640, 360)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = load(SHADER_PATH) as Shader
		mat.set_shader_parameter(&"ink", Vector3(INK.r, INK.g, INK.b))
		mat.set_shader_parameter(&"light", Vector3(LIGHT.r, LIGHT.g, LIGHT.b))
		_rect.material = mat
		_layer.add_child(_rect)
		tree.root.add_child.call_deferred(_layer)
		tree.physics_frame.connect(_tick)
	_left = n
	_total = n
	_rect.visible = true
	var mat2: ShaderMaterial = _rect.material as ShaderMaterial
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	mat2.set_shader_parameter(&"radius", _radius)
	var keep: bool = true
	mat2.set_shader_parameter(&"keep_dark", keep)
	mat2.set_shader_parameter(&"threshold", 0.8 if keep else 0.32)  # Run 14 B: only truly bright shapes go white, or a bright room became a white screen
	if _copy_mat != null:
		_copy_mat.set_shader_parameter(&"outline", keep)
	if hero != null:
		mat2.set_shader_parameter(&"center", hero.get_viewport().get_canvas_transform() * (hero.global_position + Vector2(0.0, -24.0)))
	_solid_hero(tree, true)


static func _tick() -> void:
	if _rect == null or not is_instance_valid(_rect):
		return
	if _left <= 0:
		_rect.visible = false
		return
	_left -= 1  # the frame _show drew counts as the first (pass 1 catch: a 2-tick frame showed 3)
	if _left <= 0:
		_rect.visible = false
		_solid_hero(Engine.get_main_loop() as SceneTree, false)
		return
	_solid_hero(Engine.get_main_loop() as SceneTree, true)  # he may have moved


## Critic b2: his dark coat fell under the threshold, so he came out as broken outlines. His drawings are copied onto the impact layer as one solid white shape
## (HDR modulate lit his light material into a blob, and the materials are re-set every tick by his lighting; a copy touches nothing of his).
static var _copies: Array[Sprite2D] = []
static var _copy_mat: ShaderMaterial = null


static func _solid_hero(tree: SceneTree, on: bool) -> void:
	for c: Sprite2D in _copies:
		if is_instance_valid(c):
			c.queue_free()
	_copies.clear()
	if not on or tree == null or _rect == null:
		return
	if _copy_mat == null:
		_copy_mat = ShaderMaterial.new()
		_copy_mat.shader = load("res://game/combat/impact_silhouette.gdshader") as Shader
		_copy_mat.set_shader_parameter(&"outline", true)
	for n: Node in tree.get_nodes_in_group(&"lit_actor"):
		if not (n is Hero) or (n as Hero).visual == null:
			continue
		var vis: HeroVisual = (n as Hero).visual
		for v: Variant in [vis.get(&"legs"), vis.sprite, vis.get(&"sword")]:
			_copy_of(v as Node2D)
	var seen: Dictionary = {}
	for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):  # critic b3: a dummy thresholded into floating crescents: every body is one solid shape
		var a: Node = (n as Hurtbox).actor
		if a == null or a is Hero or seen.has(a):
			continue
		seen[a] = true
		var t: Variant = a.call(&"feedback_flash_target") if a.has_method(&"feedback_flash_target") else a.get(&"sprite")
		if t is Node2D:
			_copy_of(t as Node2D)


static func _copy_of(n: Node2D) -> void:
	if n == null or not is_instance_valid(n) or not n.is_visible_in_tree():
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
	else:
		c.free()
		return
	c.material = _copy_mat
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect.add_child(c)
	c.position = n.get_global_transform_with_canvas().origin.round()
	_copies.append(c)


## Ticks of impact frame still to show (tests).
static func showing() -> int:
	return _left
