class_name LightRig
extends Node2D
## Run 10 lane E (docs/design/R10_CONTRACTS.md section 4): the one light rig of a room, the node /World/Lighting in every room scene.
##
##   GLOW LIGHTS  a pool of banded PointLight2Ds (BandedLight: flat steps + an ordered-dither edge, pixel art, no smooth falloff). Every
##                physics tick each node in group &"light_sources" (fields light_color, light_energy, light_radius_px) gets one: a bolt or
##                an arrow one light that rides with it, a Beam (origin -> end_point) one capsule light along its whole length, so the laser
##                and the magic beam spill light on the floor, the walls and the dummies they cross. A beam flares for 2 ticks, holds,
##                then drops to half for its last third (flat steps, no fade). Every glow has a source: nothing else makes a light.
##                Hanging lanterns (PogoLantern) are glow sources too: each gets one small warm light.
##   HERO KEY     the hero is the clearest thing on screen (Run 08 audit V13, b2 critic): the room's world canvas is dimmed (labs: a
##                CanvasModulate; light rooms: their own), the hero alone gets that darkness back through his own copy of the character
##                material (char_light.gdshader FILL), his colours are lifted (LIFT, capped under the HDR glow so he never blooms) and
##                he gets the 1 px rim on the side towards the room's key. The glow lights still light him on top.
##                Dummies, tiles and props stay at the room's level, so he reads first.
##   SHOT GLOW    Run 11 E-1b: a bolt or an arrow glows along its WHOLE length: round lights from its head back to its tail
##                (lighting the floor and the walls it passes) plus a GlowHalo (an ordered dither of two ramp colours round the shot;
##                its own drawing is the bright core). Both wait until the shot has left his body box. OFF = the Run 10 round light.
## Rows (F2 > LIGHT): GLOW LIGHTS, HERO KEY and SHOT GLOW, each one OFF switch (OFF = the earlier look of that part).

const TAB: String = "LIGHT"
const POOL: int = 40  ## Run 11 E-2: made on demand, one picture each for life (lights never swap pictures: E-1.md)
const ROOM_PARAMS: Array[StringName] = [&"light_on", &"key_color", &"rim_color", &"key_dir", &"key_strength", &"rim_strength", &"shade_strength", &"rim_px", &"rim_bands"]
const MATERIAL_PATH: String = "res://game/shaders/char_light_material.tres"
const LANTERN_COLOR: Color = Color("e08a14")  ## Run 13 (gold audit): ichor_2 amber; gold means parry only
const BEAM_POOL: int = 4
const AFTERGLOW_TICKS: int = 27  ## the magic beam's pieces play 15 frames at 30 fps (30 ticks); its Beam lives 3
const NO_IMPLICIT: Array[String] = ["path_ichor_sigil", "arcanum_ray"]
## Run 11 E-2 (brief 1b): the awakened hair. A light on his head per awakening stage 1-6 (radius px, energy), white (palette
## "white"), gold at stage 6 (the gold eyes, ichor_3). It lights the walls and the floor round his head and NEVER him: its
## range_item_cull_mask is HAIR_MASK, a layer only the room's surfaces carry (his sprites keep layer 1), so there is no halo on his face.
const HAIR_RADIUS: Array[int] = [0, 14, 16, 18, 20, 22, 24]  ## lead (b3): only stone within ~24 px of his head; never a disc on a back wall or the sky
const HAIR_ENERGY: Array[float] = [0.0, 0.12, 0.16, 0.2, 0.24, 0.28, 0.34]  ## stage 1 barely, stage 6 clearly but small
const HAIR_WHITE: Color = Color("f8f2e0")
const HAIR_GOLD: Color = Color("ffc934")
const HAIR_MASK: int = 2
## Run 13 (critic b1, hero clarity 2: "removing his lamp left him unlit"): a light only HIS sprites receive (light layer 3). It shapes him through his
## generated normals (char_light.gdshader) from the room's key side and lights no wall: he reads first without being a lamp.
const HERO_MASK: int = 4
const HERO_KEY_RADIUS: int = 72
const HAIR_HEAD_Y: float = -44.0  ## his hair, from his feet
## Run 11 E-2: weapon tiers 6-8 (bow and magic only; never the sword, GG's lock): a shot's light and halo grow a step per tier.
const TIER_GLOW_FROM: int = 6
## Run 11 E-2 (brief item 5): light catches his blade on a hit: a sword hit puts a small steel-white light at the contact point for
## GLINT_TICKS (flat steps: full, then half). A world light at the hit, never a rim on the sword (GG's lock).
const GLINT_COLOR: Color = Color("b5b4d0")  ## palette steel
const GLINT_TICKS: int = 6
const GLINT_RADIUS: int = 12
const GLINT_ENERGY: float = 0.9
## Ichor glowing faintly in the dark: an Ichor shard on the floor gets a round dithered halo (GlowHalo, ichor ramp) with its light.
const ICHOR_HALO_R: int = 4
  ## drawn beam pieces: the Beam lights them as one line, never a disc each
const SHOT_POOL: int = 10
const SHOT_TAIL_K: float = 0.7  ## the glow reaches this much of the shot sheet's pivot behind the head (its drawn trail)
const SHOT_AHEAD: int = 3
const SHOT_HALF: Dictionary = {&"arcanum": 6, &"sagitta": 5}   ## the capsule light's half thickness (dithered band edges)
const HALO_R: Dictionary = {&"arcanum": 5, &"sagitta": 4}      ## the dithered halo's reach from the shot's line
const SHOT_LIGHT_WITH_GLOW: float = 0.45  ## the glow itself carries the shot now: its pool on the wall drops back to a hint
const SHOT_ENERGY_K: float = 0.5   ## the lights behind the head: they overlap, so each is fainter
const SHOT_STEP: int = 4           ## capsule lengths in 4 px steps (kept for session 2's long shot light; tests)
const SHOT_CLEAR: int = 10        ## critic b1: a shot's glow starts this far past where it left (the bow tip is ~6 px past the nock)
const SHOT_LIGHT_GAP: float = 12.0 ## one round light every this many px from the head back to the tail
const ARM_REACH: float = 12.0      ## his arm and the bow reach this far past the body box: a shot's tail waits until it is clear
const ICHOR_LIGHT: Color = Color("e08a14")  ## ichor_2: Ichor lights deep amber, never the parry's pale gold
const ICHOR_ENERGY: float = 0.5
const ICHOR_RADIUS: int = 12
const SHOT_ENERGY: float = 0.6
const SHOT_RADIUS: int = 20
const FX_ENERGY: float = 0.6
const FX_RADIUS: int = 32
const BODY_REACH_K: float = 1.0  ## a light counts as reaching him when any band of it (its whole radius) touches his body box
const PROJ_RADIUS_K: float = 0.5  ## a projectile's light is this much of its light_radius_px (arrow 18 -> 9, bolt 24 -> 12)
const BODY_HALF_W: float = 10.0
const BODY_H: float = 48.0
const MUZZLE_SKIP: float = 8.0  ## a beam's light starts this far (+ half its radius) past the muzzle: it never sits on his body
const BEAM_HALF_PX: int = 7  ## a beam's light reaches this far either side of its line: about twice the drawn beam, a tight band
const LANTERN_RADIUS: int = 36
const LANTERN_ENERGY: float = 0.45
const SURFACE_SHADER: String = "res://game/shaders/lit_surface.gdshader"
const WALL_WASH: float = 0.3   ## how strongly a light tints the labs' dark back wall
const STONE_WASH: float = 0.12
const ROOM_WALL_ALBEDO_K: float = 0.55
const ROOM_WALL_WASH: float = 0.08  ## a light room's own back wall (E-4): a faint tint of the light's colour, not a second disc

@export var ambient: Color = Color(0.66, 0.68, 0.78)  ## the world canvas in a room that has no LightRoom (the labs)
@export var hero_fill: float = 1.0  ## how much of the room's darkness the hero gets back (1 = he is drawn at full colour)
@export var hero_rim_strength: float = 1.0  ## Run 19 C: the finale's lit-side rim a little under full (no aura)
@export var lift: float = 0.2       ## his colours x (1 + lift), capped (char_light LIFT); E-4: 0.45 washed his coat pale
@export var rim_color: Color = Color("b5b4d0")  ## a cool pale rim in the labs (light rooms keep their own rim colour)
@export var key_dir: Vector2 = Vector2(-0.7, -0.7)
@export var hero_rim: Color = Color(0, 0, 0, 0)  ## a light room's hero rim colour instead of the room's (alpha 0 = keep the room's)
## Run 11 E-2 (brief item 3): any room marks wet floor here: world x ranges of puddles on the floor he starts on. The rig adds a
## WetFloor (the rain room's mirror: him, the shots and the lights, flipped, dithered, darker, rippled) once he stands on that floor.
@export var wet_puddles: Array[Vector2] = []
## Critic b2 (Desire's arena: "a large disc" round him): a room's own old light that rides on the hero (a child named HeroLight) is
## switched off while HERO KEY is on: the key does its job without a disc on the wall behind him.
@export var hush_hero_light: bool = false
## Critic b2 (the rain room: he was dark on the dark tree line): a 1 px cool rim all round him (char_light outline), this strong.
@export var hero_outline: float = 0.0
@export var hero_outline_color: Color = Color("b5b4d0")  ## palette steel
@export var glow_scale: float = 1.0  ## energy of every glow light x this (dark rooms want less: their CanvasModulate is near black)
## Run 13: the energy of his own key (0 = none: bright rooms already show him at full colour, and more would push him past the glow threshold).
@export var hero_key_energy: float = 0.0
@export var hero_key_color: Color = Color("c8d4ff")
## Run 13: a room whose own script owns the CanvasModulate (the finale's `dim`): the rig never makes a second one.
@export var room_modulate: CanvasModulate = null
@export var no_back_wall: bool = false  ## a room with its own sky behind the world (the mood room): the labs' flat lit wall would hide it

var lights: Array[BandedLight] = []
var used: int = 0  ## lights on this tick (tests)
## Run 25 L: the most glow + beam lights this rig may light at once (a Trials room holds it to its cap minus its own lights on screen;
## the shots come before the Ichor shards in _update_glows, so the shards drop first).
var pool_cap: int = POOL
var beam_lights: Array[PointLight2D] = []
var beams_used: int = 0
var halos: Array[GlowHalo] = []
var shots_used: int = 0
var _shot_from: Dictionary[int, Vector2] = {}
var wet: WetFloor = null
var hair_light: BandedLight = null
var hair_stage: int = 0  ## the stage the hair light shows (tests)
var _afterglows: Array[Dictionary] = []
var _glints: Array[Dictionary] = []  ## {at, left}  ## Run 11 E-2: a beam's light outlives its 3-tick Beam while its drawn pieces play
var cost_us: int = 0  ## CPU time of the last tick of this rig (the frame-time check reads it)
var canvas_mod: CanvasModulate = null  ## only when the room has no LightRoom
var room_light: LightRoom = null
var hero_mat: ShaderMaterial = null  ## the hero's material in a room without a LightRoom
var hero: Hero = null
var back_wall: ColorRect = null
var surface_mat: ShaderMaterial = null
var stone_mat: ShaderMaterial = null
var _setup: bool = false
var _t: int = 0
var _lanterns: Dictionary[int, BandedLight] = {}
var _key_was_on: bool = false
var world_env: Environment = null  ## the room's built-in glow: off while TRUE GLOW is on (one glow, never two)
var ichor_points: PackedVector2Array = PackedVector2Array()  ## this tick's Ichor shards: the true glow's point lights
var post: PostGrade = null
var trim: TrimGlow = null
var hero_key: PointLight2D = null
static var _key_tex: Texture2D = null


static func register_f2() -> void:
	TrimGlow.register_f2()
	PostGrade.register_f2()
	PlaceLights.register_f2()  # Run 42 L


## The rig of the current scene, or null.
static func of(tree: SceneTree) -> LightRig:
	return tree.get_first_node_in_group(&"light_rig") as LightRig if tree != null else null


func _ready() -> void:
	add_to_group(&"light_rig")
	Events.hit_landed.connect(_on_hit_landed)
	register_f2()
	process_physics_priority = 100  # after the bolts and beams moved this tick
	for i: int in BEAM_POOL:
		var bl: PointLight2D = PointLight2D.new()
		bl.name = "BeamGlow%d" % i
		bl.blend_mode = Light2D.BLEND_MODE_ADD
		bl.shadow_enabled = false
		bl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bl.enabled = false
		add_child(bl)
		beam_lights.append(bl)
	for i: int in SHOT_POOL:
		var h: GlowHalo = GlowHalo.new()
		h.name = "ShotHalo%d" % i
		h.z_index = -1  # behind the shot's own drawing (and the actors), over the room's back
		h.visible = false
		add_child(h)
		halos.append(h)


func _physics_process(_delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t += 1
	if not _setup:
		_do_setup()
	_update_hero_key()
	_update_glows()
	_update_hair()
	_update_emissive()  # after _update_glows, which collects this tick's Ichor shards
	if wet == null and not wet_puddles.is_empty() and hero != null and is_instance_valid(hero) and hero.is_on_floor():
		wet = WetFloor.mark(get_parent(), hero.global_position.y, wet_puddles)
	cost_us = Time.get_ticks_usec() - t0


## Runs on the first physics tick: the room's own _ready (which makes its LightRoom) has run by then.
func _do_setup() -> void:
	_setup = true
	hero = get_parent().get_node_or_null(^"Hero") as Hero
	if hero == null:
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
	for we: Node in get_parent().find_children("*", "WorldEnvironment", true, false):
		world_env = (we as WorldEnvironment).environment
	if get_tree().get_first_node_in_group(&"post_grade") == null:  # the boss arenas have no grade: the glow pass alone
		var pg: PostGrade = PostGrade.new()
		pg.name = "PostGrade"
		pg.grade_only_glow = true
		get_parent().add_child(pg)
	room_light = get_tree().get_first_node_in_group(&"light_room") as LightRoom
	if room_light == null and room_modulate != null:
		canvas_mod = room_modulate
		hero_mat = (load(MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
		hero_mat.set_shader_parameter(&"rim_color", rim_color)
		hero_mat.set_shader_parameter(&"key_color", Color.WHITE)
		hero_mat.set_shader_parameter(&"key_dir", key_dir)
		hero_mat.set_shader_parameter(&"key_strength", 0.0)
		hero_mat.set_shader_parameter(&"rim_strength", 1.0)
		hero_mat.set_shader_parameter(&"shade_strength", 0.0)
		hero_mat.set_shader_parameter(&"rim_px", 1)
		hero_mat.set_shader_parameter(&"rim_bands", 1)
	elif room_light == null:
		canvas_mod = CanvasModulate.new()
		canvas_mod.name = "Ambient"
		canvas_mod.color = Color.WHITE
		add_child(canvas_mod)
		hero_mat = (load(MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
		hero_mat.set_shader_parameter(&"rim_color", rim_color)
		hero_mat.set_shader_parameter(&"key_color", Color.WHITE)
		hero_mat.set_shader_parameter(&"key_dir", key_dir)
		hero_mat.set_shader_parameter(&"key_strength", 0.0)
		hero_mat.set_shader_parameter(&"rim_strength", 1.0)
		hero_mat.set_shader_parameter(&"shade_strength", 0.0)
		hero_mat.set_shader_parameter(&"rim_px", 1)
		hero_mat.set_shader_parameter(&"rim_bands", 1)
		if not no_back_wall:
			_make_back_wall()
	else:
		hero_mat = room_light.material.duplicate() as ShaderMaterial  # his own copy: the dummies keep the room's material
		hero_mat.set_meta(&"copy_of", room_light.material)
		# E-4: a light room's own back wall (the Pitch room's bricks) washes in each light's colour, so a pool is gold, not grey
		var wall: CanvasItem = get_parent().get_node_or_null(^"BackWall") as CanvasItem
		if wall != null and wall.material == null:
			surface_mat = ShaderMaterial.new()
			surface_mat.shader = load(SURFACE_SHADER) as Shader
			surface_mat.set_shader_parameter(&"wash", ROOM_WALL_WASH)
			surface_mat.set_shader_parameter(&"albedo_k", ROOM_WALL_ALBEDO_K)  # less of the grey brick, more of the light's own colour
			wall.material = surface_mat


## Run 11 E-2: the room's surfaces (tiles, back walls, props drawn under the actors) also carry HAIR_MASK, so the hair light reaches them.
func _mark_surfaces() -> void:
	var stack: Array[Node] = [get_parent()]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Hero or n is Actor:
			continue
		for c: Node in n.get_children():
			stack.append(c)
		var ci: CanvasItem = n as CanvasItem
		# stone and props only: a flat back wall behind him would show the light as a disc round his head (a halo, GG's "never")
		if ci != null and (n is TileMapLayer or n is Sprite2D and ci.z_index < 0 and n.name != &"BackWall"):
			ci.light_mask = ci.light_mask | HAIR_MASK


## The awakening stage on screen: F2 AWAKEN > AWAKENING when set, else the game's (GameState.awakening), 0..6.
func awaken_stage() -> int:
	var f: int = int(F2Tunables.get_f(&"r3_awaken", 0.0))
	if f > 0:
		return clampi(f, 0, 6)
	return clampi(GameState.awakening, 0, 6)


func _update_hair() -> void:
	hair_stage = awaken_stage() if hero != null and is_instance_valid(hero) else 0
	if hair_stage <= 0:
		if hair_light != null:
			hair_light.enabled = false
		return
	var r: int = HAIR_RADIUS[hair_stage]
	if hair_light == null:
		hair_light = BandedLight.make(r, 3, HAIR_WHITE, 0.0)
		hair_light.name = "HairGlow"
		hair_light.range_item_cull_mask = HAIR_MASK
		add_child(hair_light)
		_mark_surfaces()
	elif hair_light.radius_px != r:
		hair_light.rebuild(r, 3)
	if _t % 60 == 0:
		_mark_surfaces()  # a room that builds props later
	hair_light.color = HAIR_GOLD if hair_stage >= 6 else HAIR_WHITE
	hair_light.energy = HAIR_ENERGY[hair_stage] * glow_scale
	hair_light.global_position = (hero.global_position + Vector2(0.0, HAIR_HEAD_Y)).round()
	hair_light.enabled = true


## The labs (no LightRoom) draw their backdrop on a screen layer, where no light can reach. The rig lays the same colour as a flat
## wall in the world at z -20 (behind the tiles, the motes and every actor) and puts lit_surface.gdshader on it and on the stone, so
## a bolt, the laser or a lantern washes the wall and the floor in its own colour. Nothing else about the room changes.
func _make_back_wall() -> void:
	var col: Color = Color(0.11, 0.12, 0.16)
	for c: Node in get_parent().get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer <= -60:
			for r: Node in c.get_children():
				if r is ColorRect:
					col = (r as ColorRect).color
	var cam: Camera2D = get_parent().get_node_or_null(^"Camera") as Camera2D
	var rect: Rect2 = Rect2(-640, -360, 4000, 1400)
	if cam != null and cam.limit_right - cam.limit_left < 100000:
		rect = Rect2(cam.limit_left - 64, cam.limit_top - 64, cam.limit_right - cam.limit_left + 128, cam.limit_bottom - cam.limit_top + 128)
	surface_mat = ShaderMaterial.new()
	surface_mat.shader = load(SURFACE_SHADER) as Shader
	surface_mat.set_shader_parameter(&"wash", WALL_WASH)
	back_wall = ColorRect.new()
	back_wall.name = "BackWall"
	back_wall.color = col
	back_wall.position = rect.position
	back_wall.size = rect.size
	back_wall.z_index = -20
	back_wall.z_as_relative = false
	back_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_wall.material = surface_mat
	add_child(back_wall)
	stone_mat = ShaderMaterial.new()
	stone_mat.shader = surface_mat.shader
	stone_mat.set_shader_parameter(&"wash", STONE_WASH)
	for c: Node in get_parent().get_children():
		if c is TileMapLayer and (c as TileMapLayer).material == null:
			(c as TileMapLayer).material = stone_mat


# ------------------------------------------------------------------ hero key
func key_on() -> bool:
	return true


## The room's ambient (its CanvasModulate colour) right now.
func room_ambient() -> Color:
	if room_light != null and room_light.canvas_mod != null:
		return room_light.canvas_mod.color
	if canvas_mod != null:
		return canvas_mod.color
	return Color.WHITE


## What the hero's material multiplies by so he shows (1 - hero_fill) of the room's darkness: mix(ambient, 1, k) / ambient per channel.
func fill_comp(mod: Color, k: float) -> Vector3:
	var out: Array[float] = []
	for c: float in [mod.r, mod.g, mod.b]:
		out.append(lerpf(c, 1.0, k) / maxf(c, 0.02))
	return Vector3(out[0], out[1], out[2])


func _update_hero_key() -> void:
	var on: bool = key_on() and hero != null and is_instance_valid(hero)
	if canvas_mod != null and canvas_mod != room_modulate:
		canvas_mod.color = ambient if on else Color.WHITE
	_update_key_light(on)
	var mod: Color = room_ambient()
	if hero_mat == null:
		return
	if room_light != null:
		for p: StringName in ROOM_PARAMS:
			hero_mat.set_shader_parameter(p, room_light.material.get_shader_parameter(p))
	if on and hero_rim.a > 0.5:
		hero_mat.set_shader_parameter(&"rim_color", hero_rim)
		hero_mat.set_shader_parameter(&"rim_strength", hero_rim_strength)
	if hero_rim_strength < 0.999:  # Run 19 C: under the room's own rim too (the room light's params are copied above)
		hero_mat.set_shader_parameter(&"rim_strength", hero_rim_strength)
		hero_mat.set_shader_parameter(&"rim_px", 1)
	if hero != null and is_instance_valid(hero):
		var own: Light2D = hero.get_node_or_null(^"HeroLight") as Light2D
		if own != null:
			own.enabled = false
	hero_mat.set_shader_parameter(&"lift", lift if on else 0.0)
	var ol: float = hero_outline if on else 0.0
	hero_mat.set_shader_parameter(&"outline_strength", ol)
	if ol > 0.0:
		var oc: Color = hero_outline_color
		hero_mat.set_shader_parameter(&"outline_color", Vector3(oc.r / maxf(mod.r, 0.05), oc.g / maxf(mod.g, 0.05), oc.b / maxf(mod.b, 0.05)))
	hero_mat.set_shader_parameter(&"fill_comp", fill_comp(mod, clampf(hero_fill, 0.0, 1.0)) if on else Vector3.ONE)
	# R63A begin
	R63CharLight.apply(self, on, mod)  # Run 63 A (A1, WORLD > R63 LIGHT): the place's light on him (data/light_<area>.json "char"); OFF sets nothing
	# R63A end
	if hero != null and is_instance_valid(hero):
		if on and (hero.material != hero_mat or not _key_was_on or _t % 10 == 0):  # every 10 ticks too: a weapon swap rebuilds his sprites
			hero.set_light_material(hero_mat)
		elif not on and _key_was_on:
			hero.set_light_material(room_light.material if room_light != null else null)
	_key_was_on = on


## His own key: a soft light on the room's key side of him, seen only by his sprites (HERO_MASK).
func _update_key_light(on: bool) -> void:
	var want: bool = on and hero_key_energy > 0.0
	if not want:
		if hero_key != null:
			hero_key.enabled = false
		return
	if hero_key == null:
		hero_key = PointLight2D.new()
		hero_key.name = "HeroKey"
		hero_key.texture = key_texture()
		hero_key.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hero_key.range_item_cull_mask = HERO_MASK
		hero_key.height = 28.0
		hero_key.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(hero_key)
	if _t % 20 == 1:
		_mask_hero(hero)
	var kd: Vector2 = key_dir
	if room_light != null:
		kd = room_light.material.get_shader_parameter(&"key_dir") as Vector2
	kd = kd.normalized() if kd.length() > 0.01 else Vector2(-0.6, -0.8)
	hero_key.global_position = (hero.global_position + Vector2(0.0, -26.0) + kd * 30.0).round()
	hero_key.color = hero_key_color
	hero_key.energy = hero_key_energy
	hero_key.enabled = true


static func _mask_hero(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).light_mask = (n as CanvasItem).light_mask | HERO_MASK
	for c: Node in n.get_children():
		_mask_hero(c)


## A soft round picture for his key (it only ever lands on him; his shader steps the result).
static func key_texture() -> Texture2D:
	if _key_tex != null:
		return _key_tex
	var r: int = HERO_KEY_RADIUS
	var s: int = r * 2 + BandedLight.PAD * 2
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var c: float = float(s - 1) * 0.5
	for y: int in s:
		for x: int in s:
			var d: float = Vector2(float(x) - c, float(y) - c).length() / float(r)
			var v: float = clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_key_tex = ImageTexture.create_from_image(img)
	return _key_tex


# ------------------------------------------------------------------ glow lights
func glows_on() -> bool:
	return true


func _update_glows() -> void:
	used = 0
	beams_used = 0
	shots_used = 0
	var long_shots: bool = true
	if glows_on():
		for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
			if full():
				break
			var n2: Node2D = n as Node2D
			if n2 == null or not n2.is_visible_in_tree() and not (n is Beam):
				continue
			var e: float = float(n.get(&"light_energy")) * glow_scale
			if e <= 0.0:
				continue
			var col: Color = n.get(&"light_color") as Color
			var r: int = maxi(8, int(n.get(&"light_radius_px")))
			if n is Beam:
				Emissive.mark_beam(n as Beam, PostGrade.glow_on())
				_beam(n as Beam, col, e, r)
			elif n is Projectile and long_shots:
				Emissive.mark_shot(n as Projectile, PostGrade.glow_on())
				_shot(n as Projectile, col, e)
			elif n is Projectile:
				# a bolt or an arrow in flight: a small 2-band light, about 1.5x the projectile (never a bubble round it)
				_put(n2.global_position, col, e, maxi(8, int(float(r) * PROJ_RADIUS_K)), 2)
			elif not in_body_box(n2.global_position):
				_put(n2.global_position, col, e, r)
		_beam_afterglows()
		_update_glints()
		_implicit_sources()
		_update_lanterns(true)
		if _t % 60 == 0:
			for id: int in _shot_from.keys():
				if not is_instance_valid(instance_from_id(id)):
					_shot_from.erase(id)
	else:
		_update_lanterns(false)
	for i: int in range(used, lights.size()):
		lights[i].enabled = false
	for i: int in range(beams_used, BEAM_POOL):
		beam_lights[i].enabled = false
	for i: int in range(shots_used, SHOT_POOL):
		halos[i].visible = false


## Run 25 L: no light left this tick (the pool, or a room's cap: glow and beam lights together).
func full() -> bool:
	return used >= POOL or used + beams_used >= pool_cap


## True inside the hero's body box (his feet at his position, 48 px tall): no light is ever made there (a bolt on its first tick).
func in_body_box(at: Vector2) -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	var p: Vector2 = hero.global_position
	return at.x > p.x - BODY_HALF_W and at.x < p.x + BODY_HALF_W and at.y > p.y - BODY_H and at.y < p.y + 1.0


## True when a light of radius r at `at` would reach his body box: such a light waits until its source has left him (a bolt, an
## arrow, a cast flash at his hand): no glow ever tints his body.
func near_body(at: Vector2, r: float) -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	var p: Vector2 = hero.global_position
	return at.x > p.x - BODY_HALF_W - r and at.x < p.x + BODY_HALF_W + r and at.y > p.y - BODY_H - r and at.y < p.y + 1.0 + r


func _put(at: Vector2, col: Color, e: float, r: int, bands: int = 3) -> void:
	if full() or near_body(at, float(r) * BODY_REACH_K):
		return
	var rq: int = (r + 3) / 4 * 4  # radii in 4 px steps: a handful of cached textures
	var l: BandedLight = _take(rq, bands)
	l.global_position = at.round()
	l.color = col
	l.base_energy = e
	l.energy = e
	l.enabled = true


## Run 11 E-1b: a bolt or an arrow glows along its whole length. The shot's position is its head (its sheet's pivot); its drawn trail
## reaches SHOT_TAIL_K x the pivot behind it. One capsule light (BandedLight.capsule_texture, hard bands) runs from the tail to
## SHOT_AHEAD px past the head, rotated to the flight, and a GlowHalo (dithered ramp colours) sits on the same line. Neither is made
## while any part of the shot is near his body box (its first ticks at his hand): no glow on him.
func _shot(p: Projectile, col: Color, e: float) -> void:
	if shots_used >= SHOT_POOL or p.data == null:
		return
	var d: Vector2 = p.vel.normalized() if p.vel.length() > 0.01 else Vector2.RIGHT
	var entry: Dictionary = FxSpawner.fx_entry(WeaponTiers.fx_id(p.data.projectile_id))
	var piv: Array = entry.get("pivot", [24, 0])
	var behind: int = clampi(roundi(float(piv[0]) * SHOT_TAIL_K), 8, 48)
	var br: int = int(SHOT_HALF.get(p.data.type, 6))
	var head: Vector2 = p.global_position.round()
	var id: int = p.get_instance_id()
	if not _shot_from.has(id) or p.age <= 1:
		_shot_from[id] = head  # the first place the rig saw it: the bow's nock or his hand (lane A's shots leave from there)
	var travelled: float = (head - (_shot_from[id] as Vector2)).dot(d)
	behind = mini(behind, int(travelled) - SHOT_CLEAR)  # the glow starts SHOT_CLEAR px past where it left: never on the bow or the hand
	if behind < 0:
		return
	var tail: Vector2 = head - d * float(behind)
	if near_body(head, float(br) + ARM_REACH) or near_body(tail, float(br) + ARM_REACH) or near_body((head + tail) * 0.5, float(br) + ARM_REACH):
		return
	var h: GlowHalo = halos[shots_used]
	shots_used += 1
	# the floor and the walls: round lights along the shot (head, then every SHOT_LIGHT_GAP px back to its tail), all the one
	# verified 2-band texture (a capsule texture drew the glow box again on the lab wall at some sizes: E-1.md, open item)
	var r: int = maxi(8, int(float(p.light_radius_px) * PROJ_RADIUS_K))
	var over: int = maxi(0, WeaponTiers.tier_of(p.data.type) - TIER_GLOW_FROM + 1) if p.data.type != &"ferrum" else 0
	e *= 1.0 + 0.25 * float(over)  # tiers 6, 7, 8: +25 % light each
	if PostGrade.glow_on():
		e *= SHOT_LIGHT_WITH_GLOW
	var k: float = 0.0
	while k <= float(behind) + 0.5:
		_put((head - d * k).round(), col, e * (SHOT_ENERGY_K if k > 0.0 else 1.0), r, 2)
		k += SHOT_LIGHT_GAP
	var rp: Array[Color] = PaperDoll.ramp(String(p.data.type))
	var inner: Color = rp[mini(2, rp.size() - 1)] if not rp.is_empty() else col
	var outer: Color = rp[mini(1, rp.size() - 1)] if not rp.is_empty() else col
	h.setup(d, behind, SHOT_AHEAD, int(HALO_R.get(p.data.type, 5)) + over, inner, outer)
	h.global_position = head
	h.visible = not PostGrade.glow_on()  # the true glow replaces the dithered halo


## Run 11 E-2: a light of this picture for this tick. A free light that already wears it is moved up to slot `used`; else a new one
## is made (up to POOL); only when the pool is full does a light change its picture. Lights keep one picture for life, so the
## shared light atlas does not churn (the glow box, E-1.md).
func _take(rq: int, bands: int) -> BandedLight:
	var pick: int = -1
	for i: int in range(used, lights.size()):
		if lights[i].radius_px == rq and lights[i].bands == bands:
			pick = i
			break
	if pick < 0 and lights.size() < POOL:
		var nl: BandedLight = BandedLight.make(rq, bands, Color.WHITE, 0.0)
		nl.enabled = false
		nl.name = "Glow%d" % lights.size()
		add_child(nl)
		lights.append(nl)
		pick = lights.size() - 1
	if pick < 0:
		pick = used
		lights[pick].rebuild(rq, bands)
	var l: BandedLight = lights[pick]
	if pick != used:
		lights[pick] = lights[used]
		lights[used] = l
	used += 1
	return l


## One capsule light along the whole beam (origin -> end_point; BandedLight.capsule_texture), rotated to the beam: it flares for
## 2 ticks, holds, then drops to half for its last third (flat steps, no fade). It is BEAM_HALF_PX thick either side (hard bands)
## and its round end stops MUZZLE_SKIP px ahead of the muzzle, so it never lights his hand or body.
func _beam(b: Beam, col: Color, e: float, r: int) -> void:
	var life: int = maxi(1, b.spec.life_f) if b.spec != null else 10
	var k: float = 1.0
	if b.ticks <= 2:
		k = 1.35
	elif b.ticks > life * 2 / 3:
		k = 0.5
	var d: Vector2 = b.dir.normalized()
	var from: Vector2 = b.origin + d * (MUZZLE_SKIP + float(BEAM_HALF_PX))  # the round end stops MUZZLE_SKIP px ahead of the muzzle
	var to: Vector2 = b.end_point if b.end_point != Vector2.ZERO else b.origin + d * b.length
	_beam_light(from, to, d, col, e * k)
	# Run 11 E-2: the drawn beam (its pieces) plays on after the 3-tick Beam is gone: its light stays with it, stepping down
	var id: int = b.get_instance_id()
	for g: Dictionary in _afterglows:
		if int(g["id"]) == id:
			_afterglows.erase(g)
			break
	if b.line == null:  # Run 12 C1: a drawn BeamLine has no pieces playing on after it: an afterglow there was a wide dull band with no beam in it
		_afterglows.append({"id": id, "from": from, "to": to, "d": d, "col": col, "e": e, "left": AFTERGLOW_TICKS, "seen": _t})


## A sword hit by the hero: a glint at the contact point.
func _on_hit_landed(attacker: Node, _victim: Node, pos: Vector2, _damage: int) -> void:
	if attacker == null or not (attacker is Hero):
		return
	var h: Hero = attacker as Hero
	if h.combat == null or h.combat.weapon != &"ferrum":
		return
	_glints.append({"at": pos.round(), "left": GLINT_TICKS})


func _update_glints() -> void:
	var keep: Array[Dictionary] = []
	for g: Dictionary in _glints:
		var left: int = int(g["left"])
		_put(g["at"] as Vector2, GLINT_COLOR, GLINT_ENERGY * (1.0 if left > GLINT_TICKS / 2 else 0.5) * glow_scale, GLINT_RADIUS, 2)
		g["left"] = left - 1
		if left - 1 > 0:
			keep.append(g)
	_glints = keep


## The beams that ended a moment ago: their light holds 2/3, then 1/3, then 1/6 (flat steps) for AFTERGLOW_TICKS.
func _beam_afterglows() -> void:
	var keep: Array[Dictionary] = []
	for g: Dictionary in _afterglows:
		if int(g["seen"]) == _t:
			keep.append(g)  # the Beam itself lit it this tick
			continue
		var left: int = int(g["left"]) - 1
		if left <= 0:
			continue
		g["left"] = left
		var k: float = 0.66 if left > AFTERGLOW_TICKS * 2 / 3 else (0.33 if left > AFTERGLOW_TICKS / 3 else 0.16)
		_beam_light(g["from"] as Vector2, g["to"] as Vector2, g["d"] as Vector2, g["col"] as Color, float(g["e"]) * k)
		keep.append(g)
	_afterglows = keep


## One capsule light along a beam line (BandedLight.capsule_texture, hard bands, BEAM_HALF_PX thick), rotated to the beam.
func _beam_light(from: Vector2, to: Vector2, d: Vector2, col: Color, e: float) -> void:
	if beams_used >= beam_lights.size() or full():
		return
	var length: float = maxf(0.0, (to - from).dot(d))
	var l: PointLight2D = beam_lights[beams_used]
	beams_used += 1
	# the capsule is worked out at the beam's angle (BandedLight.capsule_at_texture): no node is ever rotated (PixelGuard, rule 2)
	var tex: Texture2D = BandedLight.capsule_at_texture(int(length), BEAM_HALF_PX, 3, rad_to_deg(d.angle()), 0.0)
	if l.texture != tex:
		l.texture = tex
	var lq: float = float((int(length) + 15) / 16 * 16)
	l.global_position = (from + d * lq * 0.5).round()
	l.color = col
	l.energy = e
	l.enabled = true


## Glows that carry no light_sources fields: an Ichor shard (gold), an enemy's gold shot or a shot sent back by a parry (gold), and in a
## room without a LightRoom (the labs) every gold or violet effect playing under /World/Effects (hits, the parry flash, casts), its
## light stepping down by thirds as it plays. A LightRoom already lights those itself, so the rig never doubles them.
func _implicit_sources() -> void:
	var fx_root: Node = FxSpawner.fx_root(get_tree())
	if fx_root == null:
		return
	var labs: bool = room_light == null
	for c: Node in fx_root.get_children():
		if full():
			return
		if c is IchorDrop:
			if (c as Node2D).is_visible_in_tree():
				_put((c as Node2D).global_position, ICHOR_LIGHT, ICHOR_ENERGY * glow_scale, ICHOR_RADIUS)
				if PostGrade.glow_on():
					ichor_points.append((c as Node2D).global_position)
				else:
					_ichor_halo((c as Node2D).global_position)
		elif not labs:
			continue
		elif c is Projectile:
			var p: Projectile = c as Projectile
			if p.active and p.data == null and (p.kind == &"gold" or p.kind == &"reflected"):
				Emissive.mark_parry_shot(p, PostGrade.glow_on())
			if p.active and p.data == null and (p.kind == &"gold" or p.kind == &"reflected") and not p.is_in_group(&"light_sources"):
				_put(p.global_position, LANTERN_COLOR, SHOT_ENERGY * glow_scale, SHOT_RADIUS / 2 if p.kind == &"reflected" else SHOT_RADIUS, 2)  # Run 12 C2 (critic b1): a full disc round the fast shot read as a drifting lantern
		elif c is AnimatedSprite2D:
			var spr: AnimatedSprite2D = c as AnimatedSprite2D
			if not spr.visible or not spr.is_playing() or spr.sprite_frames == null:
				continue
			if _no_implicit(spr):
				continue
			var col: Color = LightRoom._light_color_for(spr.sprite_frames)
			if col.a < 0.5:
				continue
			var count: int = maxi(1, spr.sprite_frames.get_frame_count(spr.animation))
			var third: int = mini(2, int(float(spr.frame) / float(count) * 3.0))
			var at: Vector2 = spr.global_position
			if spr.centered == false:
				var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, 0)
				if tex != null:
					at += (spr.offset + tex.get_size() * 0.5)
			if not in_body_box(at):
				_put(at, col, FX_ENERGY * [1.0, 0.66, 0.33][third] * glow_scale, FX_RADIUS)


## Run 13: what is marked above 1.0 each tick that the glow lights above do not see: his weapons and his armour's trim.
func _update_emissive() -> void:
	var glow: bool = PostGrade.glow_on()
	if world_env != null:
		world_env.glow_enabled = not glow
	if post == null or not is_instance_valid(post) or not post.is_inside_tree():
		post = get_tree().get_first_node_in_group(&"post_grade") as PostGrade
	if post != null and post.is_inside_tree() and post.get_viewport() != null:
		post.set_points(ichor_points, Emissive.ICHOR_POINT_ENERGY)  # Ichor's art is locked: its amber is a point light, no pixels of its own
	ichor_points.clear()
	if hero == null or not is_instance_valid(hero) or hero.visual == null:
		return
	Emissive.mark_weapons(hero.visual, glow)
	var v: Node = hero.visual
	var spr: Variant = v.get(&"sprite")
	if not (spr is AnimatedSprite2D):
		return
	var doll: Variant = v.get(&"paper_doll")
	var dyes: Dictionary = (doll as PaperDoll)._dyes if doll is PaperDoll else {}
	if trim == null or not is_instance_valid(trim):
		trim = TrimGlow.attach(v, spr as AnimatedSprite2D)
	trim.refresh(String(dyes.get("coat", "")) if glow else "", doll as PaperDoll if doll is PaperDoll else null)
	if post != null and post.mat != null:
		var tc: Color = trim.color
		var tm: float = maxf(tc.r, maxf(tc.g, tc.b))
		post.mat.set_shader_parameter(&"own_hue", Vector3(tc.r / tm, tc.g / tm, tc.b / tm) if tc.a > 0.5 and tm > 0.0 else Vector3(-1.0, -1.0, -1.0))


## A faint round dithered halo round an Ichor shard (ichor ramp steps 2 and 1), from the shot halo pool.
func _ichor_halo(at: Vector2) -> void:
	if shots_used >= SHOT_POOL or near_body(at, float(ICHOR_HALO_R) + 4.0):
		return
	var h: GlowHalo = halos[shots_used]
	shots_used += 1
	h.setup(Vector2.RIGHT, 0, 0, ICHOR_HALO_R + 2, Color("e08a14"), Color("8a4410"))
	h.global_position = at.round()
	h.visible = true


## True for a drawn beam piece (its sheet path or node name holds one of NO_IMPLICIT): the beam's own line light covers it.
func _no_implicit(spr: AnimatedSprite2D) -> bool:
	var path: String = spr.sprite_frames.resource_path
	for k: String in NO_IMPLICIT:
		if path.contains(k) or String(spr.name).begins_with(k):
			return true
	return false


## Every PogoLantern (the hanging lanterns) carries one small warm light while the glow lights are on.
func _update_lanterns(on: bool) -> void:
	if _t % 30 == 1:
		for n: Node in get_tree().get_nodes_in_group(&"pogo"):
			if n is PogoLantern and not _lanterns.has(n.get_instance_id()):
				var l: BandedLight = BandedLight.make(LANTERN_RADIUS, 3, LANTERN_COLOR, LANTERN_ENERGY * glow_scale)
				l.rebuild(LANTERN_RADIUS, 3)
				l.name = "LanternGlow"
				n.add_child(l)
				_lanterns[n.get_instance_id()] = l
	for id: int in _lanterns.keys():
		var l: BandedLight = _lanterns[id]
		if is_instance_valid(l):
			l.enabled = on
