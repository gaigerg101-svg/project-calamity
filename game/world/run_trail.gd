class_name RunTrail
extends Node
## Speed juice for running (Day 02 step C). Visual only: it reads the hero and never touches movement, input or timing.
##   * Afterimages: at top speed on the floor (|vx| >= fx_run_speed_pct % of the preset run speed) a copy of BOTH rig layers (the legs and
##     the upper body, or only the upper body when the legs are hidden) is left in the Effects layer every fx_run_gap_f ticks, as a
##     dark-violet silhouette (palette arcanum_1) of solid pixels, thinned by a 2x2 ordered dither so it reads lighter, and gone after
##     fx_run_life_f ticks. At most fx_run_images are alive at once.
##   * Footfall dust (pixelfx dust_jump) on the run's planted feet: frame 0 (near foot) and frame count/2 (far foot) are the plants; a puff
##     comes on every fx_dust_run_every-th plant, counted so that 2 means the near foot only.
##   * Turn dust (pixelfx dust_land) on Events.hero_skid, a reversal at speed.
## Jump takeoff dust already comes from the labs (rooms/*: dust_jump on Events.hero_jumped), so it is not repeated here.
## Every number is a GameSettings value (section SpeedFx) with a row in the F2 menu's MOVE tab.
## The dash has its own, stronger version in DashTrail (4 afterimages and the speed lines).

const SHADER: Shader = preload("res://game/world/speed_trail.gdshader")
const INK: Color = Color("2e2273")  ## palette arcanum_1, the dark violet
const EFFECTS_PATH: NodePath = ^"/root/World/Effects"

static var _mats: Array[ShaderMaterial] = []  ## [level * 2 + parity], shared by every afterimage

var hero: Hero
var images: Array[Array] = []  ## live afterimages, each the Sprite2D layers of one copy (tests read this)
var spawned_total: int = 0
var puffs_total: int = 0  ## footfall + turn dust puffs asked for (tests read this)
var last_puff: StringName = &""  ## the pixelfx effect id of the last puff (tests read this)

var _ages: Array[int] = []
var _parity: Array[int] = []
var _fast_ticks: int = 0
var _spawn_n: int = 0
var _last_frame: int = -1
var _cycle: int = 0  ## near-foot plants counted so far in this run


func setup(h: Hero) -> void:
	hero = h
	process_physics_priority = 101  # after the hero's tick and its visual (priority 100) in the same physics frame
	Events.hero_skid.connect(_on_skid)
	Events.hero_died.connect(_on_reset)
	Events.hero_respawned.connect(_on_reset)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	if hero.hitstop_f > 0:
		return  # frozen with the hero
	tick()


## One hero tick.
func tick() -> void:
	_age_images()
	var n_images: int = 0 if EyeTrail.burning(hero) or not Kit.has(&"run_trail") else GameSettings.fx_int(&"fx_run_images")  # Run 12 D (GG: "not the sprint trail"): the aura replaced it; Run 16 D: the eye trail does (the violet dither next to a white trail broke his colour rule)
	var fast: bool = n_images > 0 and is_fast()
	_fast_ticks = _fast_ticks + 1 if fast else 0
	if fast and images.size() < n_images and (_fast_ticks - 1) % maxi(GameSettings.fx_int(&"fx_run_gap_f"), 1) == 0:
		_spawn()
	_footfalls()


## At or above the threshold speed, on the floor, running (a dash has its own trail).
func is_fast() -> bool:
	if hero.state == &"dash" or not hero.is_on_floor() or not hero.visible:
		return false
	if AccessoryFx.greaves_trail_on(hero):
		return false  # Run 09 B3 (GG's screenshot: a purple dither trail behind the greaves): the Ember Greaves have their own heel flame instead
	var want: float = hero.tuning.run_speed_px_s * float(GameSettings.fx_int(&"fx_run_speed_pct")) * 0.01
	return absf(hero.velocity.x) >= want


func _age_images() -> void:
	var life: int = maxi(GameSettings.fx_int(&"fx_run_life_f"), 1)
	var i: int = images.size() - 1
	while i >= 0:
		_ages[i] += 1
		if _ages[i] >= life:
			_free_image(i)
		else:
			var level: int = 0 if _ages[i] * 2 < life else 1  # the older half of its life: one texel in four
			for s: Variant in images[i]:
				(s as Sprite2D).material = _material(level, _parity[i])
		i -= 1


func _free_image(i: int) -> void:
	for s: Variant in images[i]:
		if is_instance_valid(s):
			(s as Sprite2D).queue_free()
	images.remove_at(i)
	_ages.remove_at(i)
	_parity.remove_at(i)


func _spawn() -> void:
	var layer: Node = _effects_layer()
	if layer == null or hero.visual == null:
		return
	var sources: Array[AnimatedSprite2D] = []
	var legs: Variant = hero.visual.get(&"legs")
	if legs is AnimatedSprite2D and (legs as AnimatedSprite2D).visible:
		sources.append(legs as AnimatedSprite2D)  # behind first
	var up: AnimatedSprite2D = hero.visual.sprite
	if up != null and up.visible:
		sources.append(up)
	var copies: Array[Sprite2D] = []
	var parity: int = _spawn_n % 2
	_spawn_n += 1
	for src: AnimatedSprite2D in sources:
		if src.sprite_frames == null or not src.sprite_frames.has_animation(src.animation):
			continue
		var tex: Texture2D = src.sprite_frames.get_frame_texture(src.animation, src.frame)
		if tex == null:
			continue
		var s: Sprite2D = Sprite2D.new()
		s.name = "RunImage"
		s.texture = tex
		s.centered = src.centered
		s.offset = src.offset
		s.flip_h = src.flip_h
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_index = -1
		s.material = _material(0, parity)
		layer.add_child(s)
		s.global_position = src.global_position.round()
		copies.append(s)
	if copies.is_empty():
		return
	images.append(copies)
	_ages.append(0)
	_parity.append(parity)
	spawned_total += 1


static func _material(level: int, parity: int) -> ShaderMaterial:
	if _mats.is_empty():
		for lv: int in 2:
			for par: int in 2:
				var m: ShaderMaterial = ShaderMaterial.new()
				m.shader = SHADER
				m.set_shader_parameter(&"ink", INK)
				m.set_shader_parameter(&"level", lv)
				m.set_shader_parameter(&"parity", par)
				_mats.append(m)
	return _mats[level * 2 + parity]


## Footfall dust: a puff on the run's plants. Plant 0 of every cycle is the near foot (run frame 0), plant 1 the far foot (the middle).
func _footfalls() -> void:
	var every: int = GameSettings.fx_int(&"fx_dust_run_every")
	var legs: Variant = hero.visual.get(&"legs") if hero.visual != null else null
	if every <= 0 or not (legs is AnimatedSprite2D) or not hero.is_on_floor() or (legs as AnimatedSprite2D).animation != &"run":
		_last_frame = -1
		return
	var l: AnimatedSprite2D = legs as AnimatedSprite2D
	var fr: int = l.frame
	if fr == _last_frame:
		return
	_last_frame = fr
	var half: int = l.sprite_frames.get_frame_count(&"run") / 2
	var plant: int = -1
	if fr == 0:
		plant = _cycle * 2
		_cycle += 1
	elif fr == half:
		plant = maxi(_cycle * 2 - 1, 1)
	if plant >= 0 and plant % every == 0:
		puffs_total += 1
		last_puff = &"dust_jump"
		FxSpawner.spawn_in(get_tree(), &"dust_jump", hero.global_position + Vector2(float(-hero.facing * 6), 0.0), hero.facing)


func _on_skid(pos: Vector2, facing: int) -> void:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree() or not bool(GameSettings.value(&"fx_dust_turn")):
		return
	puffs_total += 1
	last_puff = &"dust_land"
	FxSpawner.spawn_in(get_tree(), &"dust_land", pos + Vector2(float(facing * 6), 0.0), facing)


func _on_reset(_pos: Vector2) -> void:
	clear()


func clear() -> void:
	for i: int in range(images.size() - 1, -1, -1):
		_free_image(i)
	_fast_ticks = 0
	_last_frame = -1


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


func _exit_tree() -> void:
	clear()
