class_name HeroVisual
extends Node
## The hero's drawings. Visual only: never changes gameplay. Owned by the art builder (night 01).
## Loads the baked strip + JSON (hero v2: schema 2), picks the locomotion animation from the hero's movement
## state and physics velocity, shows the exact attack drawing the MoveRunner asks for, and answers socket positions.
##
## Interface (progress.md, "Night 01 hero interface"):
##   update_locomotion()           hero calls it every tick unless an attack drawing is held
##   show_drawing(anim, index)     MoveRunner sets one drawing of an attack strip and holds it
##   release_drawing()             back to locomotion (MoveRunner.exit() calls it)
##   has_anim(anim) -> bool
##   socket(name) -> Vector2       global position of a socket on the current drawing, mirrored by facing
##   current_texture() -> Texture2D, current_offset() -> Vector2   (dash after-images copy these)
##   awakened                      white hair + gold streak (shader on the material-id sheet)
##
## Weapon layer (night 01): the Ferrum sword is its own baked layer in the same 80 x 64 cell per drawing (day 01), shown as a second
## AnimatedSprite2D beside the body sprite (same offset, same flip_h, drawn in front of or behind the body by the drawing's
## weapon_front). It is shown only while an attack drawing that has a weapon drawing is held (Ferrum moves) and hidden in
## locomotion. set_weapon_tier(tier) swaps the texture: 1 Practice Blade (plain steel), 2 and up Kindled Edge (one Ichor line
## lit by game/shaders/ichor_glow.gdshader). Day 01: the Sagitta bow is a second weapon set in the same layer (sagitta.json /
## sagitta.png, one look for both tiers): the Sagitta animations show the bow (string and nocked arrow painted in), the Ferrum
## ones the blade; the animation names never overlap, so the layer always shows the weapon of the move on screen.
##   set_weapon_tier(tier: int)    HeroCombat.set_tier calls it when it exists
##   weapon_tier -> int, weapon_visible() -> bool
##
## Timing: the drawing is a pure function of physics ticks (tick_to_frame from the JSON holds), so tapes and live
## play match. A drawing is held at least 2 ticks (30 fps max). The run plays at the speed of the ground
## (1.0 at the Crisp run speed, 240 px/s) so the planted foot does not slide; faster than that it stays at 1.0
## (the 2-tick rule wins over foot-lock; Momentum's 300 px/s slides about 2 px per drawing).

const V2_STRIP: String = "res://assets/approved/hero/hero_v2.png"
const V2_META: String = "res://assets/approved/hero/hero_v2.json"
const V2_MATID: String = "res://assets/approved/hero/hero_v2_matid.png"
const W_META: String = "res://assets/approved/weapons/ferrum.json"
const W_T1: String = "res://assets/approved/weapons/ferrum_t1.png"
const W_T2: String = "res://assets/approved/weapons/ferrum_t2.png"
const W_T2_MATID: String = "res://assets/approved/weapons/ferrum_t2_matid.png"
const W_BOW_META: String = "res://assets/approved/weapons/sagitta.json"
const W_BOW: String = "res://assets/approved/weapons/sagitta.png"
## The HDR ceiling a glowing sprite carries in self_modulate (a canvas_item shader cannot write above its item's own colour;
## see game/shaders/ichor_glow.gdshader and game/actors/hero_glow.gdshader). The shaders pick values at or below it.
const HDR_CAP: float = 8.0  ## the Kindled Edge's gold line: the gold texture (red 1.0, green 0.58) x cap (a 1 px line needs 24-40 linear to glow)
const HERO_GLOW_CAP: float = 12.0  ## the awakened overlay: its texture is the material-id sheet (grey = id x 20 / 255), x 12
const REST_FEET_DX: float = -2.0  ## the guard stance's feet.x from the anchor column: attack drawings drawn off it (old rig shifts) are moved back
const POGO_BOUNCE_MIN: float = 200.0  ## px/s upward: above any knockback or jump cut, below the pogo bounce
const POGO_STAB_TICKS: int = 5  ## a pogo bounce keeps pogo_slash 1 (2 ticks) then 2, the stab (3 ticks) on screen after the hit
const RUN_REF_SPEED: float = 240.0  ## the speed the run drawings are foot-locked at (px/s)
const HARD_LAND_FRAC: float = 0.7  ## landing faster than this share of the max fall speed = hard land
const LAND_TICKS_CAP: int = 14
const STOP_SKID_TICKS: int = 5  ## a stop or a turn shows skid drawings 0 and 1 (2 + 3 ticks); the hero is standing again by then
const RUN_START_TICKS: int = 4
const TURN_DONE_FRAC: float = 0.9  ## a turn is over once the hero runs the new way at this share of the run speed: no skid or run-start drawing after that
const TURN_BRAKE_TICKS: int = 4  ## a turn holds braking drawing 0 for this long; a longer (Momentum) turn reaches drawing 1
## Animations that may interrupt a drawing before it has been up 2 ticks (input response beats the 30 fps rule).
const URGENT: Array[StringName] = [&"dash", &"dash_air", &"takeoff", &"rise", &"hurt", &"death", &"respawn", &"pogo", &"mantle", &"land", &"hard_land", &"drop_through"]
## States without their own drawings borrow the closest one.
const ALIAS: Dictionary[StringName, StringName] = {
	&"skid": &"skid", &"jumpsquat": &"land", &"walk": &"run", &"run_start": &"run_start", &"roll": &"dash",
	&"attack": &"idle", &"stagger": &"hurt", &"hurt": &"hurt", &"pogo": &"pogo", &"mantle": &"mantle",
}

var hero: Hero
var sprite: AnimatedSprite2D
var meta: Dictionary = {}
## Run 06 A (rule 18): the aim direction latched when an attack was pressed (&"fwd", &"upfwd", &"up", &"downfwd", &"down", relative to his facing). HeroCombat sets it; the PixelLab body
## draws the upper-layer clip's strip for it (the closest one when the clip lacks that direction). Never a rotated sprite.
var aim_dir: StringName = &"fwd"
var awakened: bool = false:
	set(v):
		awakened = v
		_apply_awakened()

var glow_overlay: AnimatedSprite2D  ## awakened: the hair, streak and eye pixels again, above 1.0 (hero_glow.gdshader)
var weapon_tier: int = 1
var weapon_sprite: AnimatedSprite2D
var _w_meta: Dictionary = {}
var _w_frames: Dictionary[int, SpriteFrames] = {}  ## tier (1, 2) -> frames named like the hero animations
var _w_front: Dictionary[StringName, PackedByteArray] = {}  ## anim -> weapon_front per drawing
var _w_kind: Dictionary[StringName, StringName] = {}  ## anim -> &"ferrum" / &"sagitta" (which weapon set it comes from)
var _w_glow: ShaderMaterial
var _cell: Vector2i = Vector2i(80, 64)
var _anchor: Vector2i = Vector2i(40, 61)
var _held: bool = false
var _comp_x: float = 0.0  ## px: this attack drawing's feet.x offset from the guard stance, moved back so the feet stay planted in world space
var _pogo_hold_start: int = -1  ## physics frame the stab hold began (a second release in the same frame is the same bounce)
var _pogo_hit: bool = false  ## Events.hero_pogo fired while a drawing was held
var _pogo_hold: int = 0  ## ticks left of the pogo stab hold after the bounce
## name -> {first: int, count: int, t2f: PackedInt32Array, ticks: int, loop: bool}
var _anims: Dictionary[StringName, Dictionary] = {}
var _cur: StringName = &""
var _phase: float = 0.0  ## ticks into the current animation (run advances by ground speed)
var _prev_anim: StringName = &"idle"
var _prev_speed: float = 0.0
var _land_anim: StringName = &""
var _land_until: int = -1
var _mode: StringName = &""  ## &"death" / &"respawn" overrides while the hero is down
var _mode_until: int = -1
var _ticks: int = 0
var _air_t: int = 0
var _shown: int = 0  ## ticks the current drawing has been on screen
var _last_key: int = -1
var _speed_hist: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## |vx| of the last 4 ticks (a stop is judged by the peak, not the last tick)
var _skid_pending: bool = false
var _skid_kind: StringName = &""  ## &"stop" (the stick was let go at speed) or &"turn" (a reversal at speed)


func setup(h: Hero, s: AnimatedSprite2D, strip: Texture2D, strip_meta: String, matid_strip: Texture2D) -> void:
	hero = h
	sprite = s
	var use_strip: Texture2D = strip
	var use_meta: String = strip_meta
	var use_matid: Texture2D = matid_strip
	if ResourceLoader.exists(V2_STRIP) and FileAccess.file_exists(V2_META) and strip_meta.ends_with("hero_v1.json"):
		use_strip = load(V2_STRIP) as Texture2D
		use_meta = V2_META
		use_matid = load(V2_MATID) as Texture2D
	var f: FileAccess = FileAccess.open(use_meta, FileAccess.READ)
	if f == null or use_strip == null:
		return
	meta = JSON.parse_string(f.get_as_text()) as Dictionary
	var cell: Array = meta["cell"]
	_cell = Vector2i(int(cell[0]), int(cell[1]))
	_build_frames(use_strip)
	sprite.centered = true
	var anchor: Array = meta.get("anchor", [_cell.x / 2, _cell.y])
	_anchor = Vector2i(int(anchor[0]), int(anchor[1]))
	_apply_offset()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://game/actors/hero_awaken.gdshader")
	mat.set_shader_parameter(&"matid_tex", use_matid)
	sprite.material = mat
	if Bridge.cmdline().has("awakened"):
		awakened = true
	mat.set_shader_parameter(&"awakened", awakened)
	_setup_glow_overlay(use_strip, use_matid)
	_apply_awakened()
	_setup_weapon()
	Events.hero_landed.connect(_on_landed)
	Events.hero_died.connect(_on_died)
	Events.hero_respawned.connect(_on_respawned)
	Events.hero_skid.connect(_on_skid)
	Events.hero_pogo.connect(_on_pogo)
	Bridge.watch(self)  # the Bridge log gets a "Visual" row: which animation and drawing is on screen each tick
	_play(&"idle")


## SpriteFrames from the strip, one SpriteFrames animation per drawing group, plus the tick tables.
func _build_frames(strip: Texture2D) -> void:
	var names: Array = meta.get("frame_names", meta.get("frames", []))
	var anim_fps: Dictionary = meta.get("anim_fps", {})
	var loops: Dictionary = meta.get("loop", {})
	var raw: Dictionary = meta.get("animations", {})
	var cols: int = maxi(1, int(meta.get("atlas_cols", names.size())))
	var sf: SpriteFrames = SpriteFrames.new()
	sf.remove_animation(&"default")
	var i: int = 0
	for fname: String in names:
		var anim: StringName = StringName(fname.rsplit("_", true, 1)[0])
		if not sf.has_animation(anim):
			sf.add_animation(anim)
			sf.set_animation_speed(anim, 1.0)
			sf.set_animation_loop(anim, false)
			_anims[anim] = {"first": i, "count": 0, "t2f": PackedInt32Array(), "ticks": 0, "loop": bool(loops.get(String(anim), false))}
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = strip
		at.region = Rect2((i % cols) * _cell.x, (i / cols) * _cell.y, _cell.x, _cell.y)
		sf.add_frame(anim, at)
		(_anims[anim] as Dictionary)["count"] = int((_anims[anim] as Dictionary)["count"]) + 1
		i += 1
	for anim: StringName in _anims.keys():
		var a: Dictionary = _anims[anim]
		var t2f: PackedInt32Array = PackedInt32Array()
		var spec: Variant = raw.get(String(anim))
		if spec is Dictionary and (spec as Dictionary).has("tick_to_frame"):
			t2f = PackedInt32Array((spec as Dictionary)["tick_to_frame"] as Array)
		else:
			# schema 1 (hero_v1): one uniform hold from the animation's fps
			var hold: int = maxi(2, roundi(60.0 / float(anim_fps.get(String(anim), 12.0))))
			for k: int in int(a["count"]):
				for _h: int in hold:
					t2f.append(k)
		a["t2f"] = t2f
		a["ticks"] = t2f.size()
	sprite.sprite_frames = sf
	sprite.stop()


## Awakened: the shader recolours the hair (white, a gold streak, gold eyes) and the sprite carries the HDR ceiling the glow needs.
func _apply_awakened() -> void:
	if sprite == null or not (sprite.material is ShaderMaterial):
		return
	(sprite.material as ShaderMaterial).set_shader_parameter(&"awakened", awakened)
	_sync_glow()


## The glow overlay: the material-id sheet drawn as a second sprite in the same cells; hero_glow.gdshader keeps only the hair,
## streak and eye pixels and lifts them above 1.0 (self_modulate carries the ceiling).
func _setup_glow_overlay(strip: Texture2D, matid: Texture2D) -> void:
	if matid == null or strip == null:
		return
	var names: Array = meta.get("frame_names", meta.get("frames", []))
	var cols: int = maxi(1, int(meta.get("atlas_cols", names.size())))
	var sf: SpriteFrames = SpriteFrames.new()
	sf.remove_animation(&"default")
	var i: int = 0
	for fname: String in names:
		var anim: StringName = StringName(fname.rsplit("_", true, 1)[0])
		if not sf.has_animation(anim):
			sf.add_animation(anim)
			sf.set_animation_speed(anim, 1.0)
			sf.set_animation_loop(anim, false)
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = matid
		at.region = Rect2((i % cols) * _cell.x, (i / cols) * _cell.y, _cell.x, _cell.y)
		sf.add_frame(anim, at)
		i += 1
	var gm: ShaderMaterial = ShaderMaterial.new()
	gm.shader = preload("res://game/actors/hero_glow.gdshader")
	gm.set_shader_parameter(&"orig_tex", strip)
	gm.set_shader_parameter(&"hdr_cap", HERO_GLOW_CAP)
	glow_overlay = AnimatedSprite2D.new()
	glow_overlay.name = "AwakenedGlow"
	glow_overlay.sprite_frames = sf
	glow_overlay.centered = true
	glow_overlay.visible = false
	glow_overlay.material = gm
	glow_overlay.self_modulate = Color(HERO_GLOW_CAP, HERO_GLOW_CAP, HERO_GLOW_CAP, 1.0)
	glow_overlay.texture_filter = sprite.texture_filter
	sprite.get_parent().add_child(glow_overlay)
	sprite.get_parent().move_child(glow_overlay, sprite.get_index() + 1)
	sprite.frame_changed.connect(_sync_glow)
	sprite.animation_changed.connect(_sync_glow)
	_apply_offset()


func _sync_glow() -> void:
	if glow_overlay == null:
		return
	glow_overlay.visible = awakened and sprite.visible
	if not glow_overlay.visible:
		return
	if glow_overlay.animation != sprite.animation and glow_overlay.sprite_frames.has_animation(sprite.animation):
		glow_overlay.animation = sprite.animation
	glow_overlay.frame = sprite.frame
	glow_overlay.flip_h = sprite.flip_h


## The weapon layer: one SpriteFrames per tier from the weapon atlases (same cell, same anchor as the body strip): the Ferrum
## blade (two tiers) and, day 01, the Sagitta bow (one look for both tiers).
func _setup_weapon() -> void:
	var has_blade: bool = FileAccess.file_exists(W_META) and ResourceLoader.exists(W_T1) and ResourceLoader.exists(W_T2)
	var has_bow: bool = FileAccess.file_exists(W_BOW_META) and ResourceLoader.exists(W_BOW)
	if not has_blade and not has_bow:
		return
	for tier: int in [1, 2]:
		var sf0: SpriteFrames = SpriteFrames.new()
		sf0.remove_animation(&"default")
		_w_frames[tier] = sf0
	if has_blade:
		var blade: Dictionary[int, Texture2D] = {1: load(W_T1) as Texture2D, 2: load(W_T2) as Texture2D}
		_w_meta = _add_weapon_set(W_META, blade, &"ferrum")
	if has_bow:
		var bow: Texture2D = load(W_BOW) as Texture2D
		var bows: Dictionary[int, Texture2D] = {1: bow, 2: bow}
		_add_weapon_set(W_BOW_META, bows, &"sagitta")
	if has_blade:
		_w_glow = ShaderMaterial.new()
		_w_glow.shader = preload("res://game/shaders/ichor_glow.gdshader")
		_w_glow.set_shader_parameter(&"matid_tex", load(W_T2_MATID) as Texture2D)
		_w_glow.set_shader_parameter(&"hdr_cap", HDR_CAP)
	weapon_sprite = AnimatedSprite2D.new()
	weapon_sprite.name = "WeaponLayer"
	weapon_sprite.centered = true
	weapon_sprite.visible = false
	weapon_sprite.texture_filter = sprite.texture_filter
	sprite.get_parent().add_child(weapon_sprite)
	_place_weapon(true)
	_apply_offset()
	set_weapon_tier(2 if Bridge.cmdline().has("tier2") else weapon_tier)  # proof captures: -- --tier2 shows the Kindled Edge


## Adds one weapon set (its JSON index + an atlas per tier) to the per-tier SpriteFrames; returns its JSON.
func _add_weapon_set(meta_path: String, tex: Dictionary[int, Texture2D], kind: StringName) -> Dictionary:
	var f: FileAccess = FileAccess.open(meta_path, FileAccess.READ)
	if f == null:
		return {}
	var wm: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	var cols: int = int(wm.get("atlas_cols", 1))
	var index: Dictionary = wm.get("index", {})
	for tier: int in [1, 2]:
		var sf: SpriteFrames = _w_frames[tier]
		for an: String in index.keys():
			var anim: StringName = StringName(an)
			if sf.has_animation(anim):
				continue
			sf.add_animation(anim)
			sf.set_animation_speed(anim, 1.0)
			sf.set_animation_loop(anim, false)
			for gi: Variant in (index[an] as Array):
				var at: AtlasTexture = AtlasTexture.new()
				at.atlas = tex[tier]
				var k: int = int(gi)
				at.region = Rect2((k % cols) * _cell.x, (k / cols) * _cell.y, _cell.x, _cell.y)
				sf.add_frame(anim, at)
	for an3: String in index.keys():
		_w_kind[StringName(an3)] = kind
	for fr: Variant in (wm.get("frames", []) as Array):
		var d: Dictionary = fr as Dictionary
		var an2: StringName = StringName(String(d["anim"]))
		var arr: PackedByteArray = _w_front.get(an2, PackedByteArray())
		arr.append(1 if bool(d.get("weapon_front", true)) else 0)
		_w_front[an2] = arr
	return wm


## 1 = Practice Blade (plain steel), 2 and up = Kindled Edge (gold line lit by ichor_glow). The bow looks the same in both.
## Night 02 light hook: the body layers draw with the hero node's material (Hero.set_light_material). The baked hero has its own
## awakened material on the one sprite, so it ignores a light material.
func set_light_material(_mat: Material) -> void:
	pass


func set_weapon_tier(tier: int) -> void:
	weapon_tier = clampi(tier, 1, 2)
	if weapon_sprite == null:
		return
	var sf: SpriteFrames = _w_frames.get(weapon_tier)
	if sf == null:
		return
	var anim: StringName = weapon_sprite.animation
	var fr: int = weapon_sprite.frame
	weapon_sprite.sprite_frames = sf
	_weapon_look(anim)
	if sf.has_animation(anim):
		weapon_sprite.animation = anim
		weapon_sprite.frame = fr


## The Kindled Edge's glow material only on Ferrum drawings at tier 2+ (its material-id sheet belongs to the blade atlas).
func _weapon_look(anim: StringName) -> void:
	var glow: bool = weapon_tier >= 2 and _w_glow != null and _w_kind.get(anim, &"ferrum") == &"ferrum"
	weapon_sprite.material = _w_glow if glow else null
	weapon_sprite.self_modulate = Color(HDR_CAP, HDR_CAP, HDR_CAP, 1.0) if glow else Color.WHITE


## Which weapon set an animation's drawings come from: &"ferrum" (the blade), &"sagitta" (the bow) or &"" (none).
func weapon_kind(anim: StringName) -> StringName:
	return _w_kind.get(anim, &"")


func weapon_visible() -> bool:
	return weapon_sprite != null and weapon_sprite.visible


func _hide_weapon() -> void:
	if weapon_sprite != null and weapon_sprite.visible:
		weapon_sprite.visible = false


## Show the weapon drawing that goes with a body drawing (only the Ferrum strips have one), in front of or behind the body.
func _show_weapon(anim: StringName, index: int) -> void:
	if weapon_sprite == null or weapon_sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = weapon_sprite.sprite_frames
	if not sf.has_animation(anim) or index < 0 or index >= sf.get_frame_count(anim):
		_hide_weapon()
		return
	if weapon_sprite.animation != anim:
		weapon_sprite.animation = anim
		_weapon_look(anim)
	weapon_sprite.pause()
	weapon_sprite.frame = index
	weapon_sprite.flip_h = sprite.flip_h
	weapon_sprite.modulate = sprite.modulate
	var arr: PackedByteArray = _w_front.get(anim, PackedByteArray())
	_place_weapon(index >= arr.size() or arr[index] != 0)
	weapon_sprite.visible = sprite.visible


## Draw order inside the hero: [weapon behind] body, awakened glow, [weapon in front].
func _place_weapon(front: bool) -> void:
	var parent: Node = sprite.get_parent()
	var top: Node = glow_overlay if glow_overlay != null else sprite
	if front:
		if weapon_sprite.get_index() < top.get_index():
			parent.move_child(weapon_sprite, top.get_index())
		elif weapon_sprite.get_index() == top.get_index():
			parent.move_child(weapon_sprite, top.get_index() + 1)
	elif weapon_sprite.get_index() > sprite.get_index():
		parent.move_child(weapon_sprite, sprite.get_index())


## The anchor pixel (feet on the floor) sits on the hero's origin in both facings. flip_h mirrors
## the texture inside the same rect, so the offset mirrors too.
func _apply_offset() -> void:
	var off: Vector2 = Vector2(float(_cell.x) * 0.5 - float(_anchor.x) + _comp_x, float(_cell.y) * 0.5 - float(_anchor.y))
	if sprite.flip_h:
		off.x = -off.x
	sprite.offset = off
	if weapon_sprite != null:
		weapon_sprite.offset = off
		weapon_sprite.flip_h = sprite.flip_h
	if glow_overlay != null:
		glow_overlay.offset = off
		glow_overlay.flip_h = sprite.flip_h


func has_anim(a: StringName) -> bool:
	return _anims.has(a)


func _anim_for(a: StringName) -> StringName:
	if _anims.has(a):
		return a
	var b: StringName = ALIAS.get(a, &"idle")
	return b if _anims.has(b) else &"idle"


func _on_landed(_pos: Vector2, fall_speed: float) -> void:
	var hard: bool = fall_speed >= HARD_LAND_FRAC * maxf(hero.tuning.max_fall, 1.0)
	_land_anim = &"hard_land" if hard else &"land"
	_land_until = _ticks + mini(int((_anims.get(_land_anim, {"ticks": 6}) as Dictionary)["ticks"]), LAND_TICKS_CAP)


func _on_died(_pos: Vector2) -> void:
	_pogo_hold = 0
	_mode = &"death"
	_mode_until = _ticks + 1000000


## Crisp / Momentum reversals and the Demo 2 skid state both announce themselves here.
func _on_skid(_pos: Vector2, _facing_before: int) -> void:
	if hero != null and hero.is_on_floor():
		_skid_pending = true
		_skid_kind = &"turn"


## True once the hero runs the way it faces at (nearly) the run speed: the reversal is finished.
func _at_run_speed() -> bool:
	return hero.velocity.x * float(hero.facing) >= TURN_DONE_FRAC * hero.tuning.run_speed_px_s


func _peak4() -> float:
	var m: float = 0.0
	for v: float in _speed_hist:
		m = maxf(m, v)
	return m


## True while a stop or a turn drawing should be up (ground only). Any input other than the turn itself ends a stop.
func _wants_skid(vx: float) -> bool:
	if not hero.is_on_floor():
		_skid_pending = false
		return false
	if _skid_kind == &"turn" and _at_run_speed():
		_skid_pending = false
		return false
	if _skid_pending:
		return true
	if _cur == &"skid" and _skid_kind != &"" and _phase < float(STOP_SKID_TICKS):
		return _skid_kind == &"turn" or hero.input.dir_x() == 0
	if hero.input.dir_x() == 0 and (_cur == &"run" or _cur == &"run_start") and _peak4() > 110.0 and (vx < _prev_speed - 4.0 or vx < 1.0):
		_skid_kind = &"stop"
		return true
	return false


## The get-up drawings play only while the hero is really still: a move, jump, dash, attack or any press ends them.
func _respawn_holds() -> bool:
	if hero.state != &"idle" or absf(hero.velocity.x) > 1.0:
		return false
	for a: StringName in InputSampler.ACTIONS:
		if hero.input.pressed(a):
			return false
	return true


func _on_respawned(_pos: Vector2) -> void:
	if _mode == &"death":
		_mode = &"respawn"
		_mode_until = _ticks + int((_anims.get(&"respawn", {"ticks": 18}) as Dictionary)["ticks"])
		_phase = 0.0
		_cur = &""


## Which animation the hero's state and velocity ask for this tick.
func _pick() -> StringName:
	if _mode == &"death":
		return &"death"
	if _mode == &"respawn":
		if _ticks < _mode_until and _respawn_holds():
			return &"respawn"
		_mode = &""
	var vx: float = absf(hero.velocity.x)
	var grounded: bool = hero.is_on_floor()
	match hero.state:
		&"dash":
			return &"dash" if grounded else &"dash_air"
		&"air":
			if hero._drop_until > hero.tick and hero.velocity.y < 90.0 and _air_t < 8:
				return &"drop_through"
			if _air_t < 5 and hero.velocity.y < 0.0 and _prev_anim != &"rise" and _prev_anim != &"apex":
				return &"takeoff"
			var hang: float = hero.tuning.apex_hang_speed_px_s
			if hero.velocity.y < -hang:
				return &"rise"
			return &"fall" if hero.velocity.y > hang else &"apex"
		&"pogo":
			return &"pogo"
		&"mantle":
			return &"mantle"
		&"stagger", &"hurt":
			return &"hurt"
		&"skid":
			_skid_pending = false
			return &"skid"
		&"walk", &"run", &"run_start":
			if _ticks < _land_until and vx < 40.0:
				return _land_anim
			if _wants_skid(vx):
				return &"skid"
			if _skid_kind == &"turn" and (_cur == &"skid" or _cur == &"run_start") and _at_run_speed():
				return &"run"  # the turn is over at full speed: straight into the run, no run-start drawings
			if _cur == &"skid" and hero.input.dir_x() == 0:
				return &"idle"
			if _cur == &"run_start" and _phase < float(RUN_START_TICKS):
				return &"run_start"
			if _cur == &"idle" or _cur == &"land" or _cur == &"hard_land" or _cur == &"skid":
				return &"run_start"
			return &"run"
		&"jumpsquat":
			return &"land"
		_:
			# idle and anything else on the ground: finish a landing, a skid-stop, else breathe
			if _ticks < _land_until and _cur == _land_anim:
				return _land_anim
			if _ticks < _land_until and _land_anim != &"":
				return _land_anim
			if _wants_skid(vx):
				return &"skid"
			return hero.state if _anims.has(hero.state) else &"idle"


func _play(a: StringName) -> void:
	_cur = a
	_phase = 0.0
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(a):
		sprite.animation = a


## Locomotion: a state machine over physics ticks that sets which drawing the AnimatedSprite2D shows.
func update_locomotion() -> void:
	if _pogo_hold > 0:
		_pogo_hold -= 1
		if _pogo_hold == POGO_STAB_TICKS - 2:
			_show_held(&"pogo_slash", 2)  # the stab
		elif _pogo_hold == 0:
			_pogo_hit = false
			_finish_release()
		return
	if sprite == null or sprite.sprite_frames == null or _held:
		return
	_hide_weapon()
	_ticks += 1
	var grounded: bool = hero.is_on_floor()
	if grounded:
		_air_t = 0
	else:
		_air_t += 1
	var want: StringName = _anim_for(_pick())
	# a drawing stays up at least 2 ticks (30 fps max) unless the hero must react at once (jump, dash, hit, death)
	var turn_handoff: bool = want == &"run" and _skid_kind == &"turn" and (_cur == &"skid" or _cur == &"run_start")
	if want != _cur and _shown < 2 and _cur != &"" and not URGENT.has(want) and not turn_handoff:
		want = _cur
	if want != _cur:
		# a cancelled landing never comes back
		if _cur == _land_anim and want != _land_anim:
			_land_until = -1
		_prev_anim = _cur if _cur != &"" else &"idle"
		_play(want)
		if want == &"skid":
			_skid_pending = false
		elif want != &"run_start":
			_skid_kind = &""
	var a: Dictionary = _anims[_cur]
	var ticks: int = int(a["ticks"])
	var rate: float = 1.0
	if _cur == &"run":
		# never faster than 1 drawing per 2 ticks: above 240 px/s the feet slide a little instead of the drawings flickering
		rate = clampf(absf(hero.velocity.x) / RUN_REF_SPEED, 0.4, 1.0)
	var t: int = int(_phase)  # the first tick of an animation shows tick 0 of its table
	if bool(a["loop"]):
		t = t % ticks
	else:
		t = mini(t, ticks - 1)
	_phase += rate
	_set_facing(hero.facing)
	var fr: int = (a["t2f"] as PackedInt32Array)[t]
	if _cur == &"skid" and _skid_kind == &"turn" and t < TURN_BRAKE_TICKS:
		fr = 0  # while the hero is really reversing the braking drawing stays up (no 1-tick second drawing)
	if sprite.frame != fr:
		sprite.frame = fr
	var key: int = (int(a["first"]) + fr)
	_shown = 1 if key != _last_key else _shown + 1
	_last_key = key
	_prev_speed = absf(hero.velocity.x)
	_speed_hist.remove_at(0)
	_speed_hist.append(_prev_speed)
	_sync_glow()


func _set_facing(f: int) -> void:
	var flip: bool = f < 0
	if sprite.flip_h != flip:
		sprite.flip_h = flip
		_apply_offset()


## Show one exact drawing (attacks: the MoveRunner owns which drawing, frame by frame).
func show_drawing(anim: StringName, index: int) -> void:
	_pogo_hold = 0
	_pogo_hit = false
	_show_held(anim, index)


func _show_held(anim: StringName, index: int) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	_held = true
	var a: StringName = _anim_for(anim)
	_set_facing(hero.facing)
	if sprite.animation != a:
		sprite.animation = a
	sprite.pause()
	sprite.frame = clampi(index, 0, sprite.sprite_frames.get_frame_count(a) - 1)
	if a == anim:
		_show_weapon(a, sprite.frame)
	else:
		_hide_weapon()
	_set_comp(_attack_comp(a, sprite.frame) if weapon_visible() else 0.0)
	_sync_glow()


## The rig draws lunges and dashes shifted inside the cell (room for the blade); the cell is only a texture window, so
## the figure goes back by that shift: a drawing's feet stay where the guard stance's feet are in world space.
func _attack_comp(anim: StringName, index: int) -> float:
	# the bake writes comp_x per drawing (0 since the day 01 in-place re-key); it lives in the JSON animations, not in _anims
	var spec: Variant = (meta.get("animations", {}) as Dictionary).get(String(anim))
	var drawings: Array = (spec as Dictionary).get("drawings", []) if spec is Dictionary else []
	if index >= 0 and index < drawings.size() and (drawings[index] as Dictionary).has("comp_x"):
		return float((drawings[index] as Dictionary)["comp_x"])
	var fx: float = _feet_x(anim, index)
	if is_nan(fx):
		return 0.0
	return clampf(roundf(float(_anchor.x) + REST_FEET_DX - fx), -24.0, 24.0)


func _feet_x(anim: StringName, index: int) -> float:
	var names: Array = meta.get("frame_names", [])
	var gi: int = int((_anims.get(anim, {"first": -1}) as Dictionary)["first"]) + index
	if gi < 0 or gi >= names.size():
		return NAN
	var fr: Dictionary = (meta.get("sockets", {}) as Dictionary).get(String(names[gi]), {})
	if not fr.has("feet"):
		return NAN
	return float((fr["feet"] as Array)[0])


func _set_comp(c: float) -> void:
	if not is_equal_approx(_comp_x, c):
		_comp_x = c
		_apply_offset()


func _on_pogo(_pos: Vector2) -> void:
	if _held and sprite != null and sprite.animation == &"pogo_slash":
		_pogo_hit = true


## The hero is moving up faster than any jump-cut or knockback does: a pogo bounce (tuning pogo speed is about 335 px/s up).
func _bounced_up() -> bool:
	return hero != null and hero.velocity.y < -POGO_BOUNCE_MIN


func release_drawing() -> void:
	if not _held:
		return
	if _pogo_hold > 0:
		if Engine.get_physics_frames() == _pogo_hold_start:
			return  # the same bounce releases twice in one tick (move exit, then end_attack): only a LATER release ends the stab
		_pogo_hold = 0  # a second release (hurt, dash) ends the stab hold
	elif sprite.animation == &"pogo_slash" and sprite.frame < 2 and (_pogo_hit or _bounced_up()):
		# the bounce ended the swing before its strike and stab were drawn: show them after the hit. Hero.set_state releases the
		# drawing BEFORE Events.hero_pogo fires (round 2 capture: tick 5 went straight to takeoff), so the upward bounce speed
		# already on the body counts as the hit as well
		_pogo_hit = false
		_pogo_hold = POGO_STAB_TICKS
		_pogo_hold_start = Engine.get_physics_frames()
		_show_held(&"pogo_slash", 1)
		return
	_pogo_hit = false
	_finish_release()


func _finish_release() -> void:
	_held = false
	_pogo_hold = 0
	_cur = &""
	_hide_weapon()
	_set_comp(0.0)
	if sprite != null:
		sprite.pause()
	update_locomotion()


func is_holding_drawing() -> bool:
	return _held


## What is on screen: for tests and Bridge logs.
func debug_state() -> Dictionary:
	var shown: String = String(sprite.animation) if sprite != null and _held else String(_cur)
	return {"anim": shown, "frame": sprite.frame if sprite != null else -1, "phase": snappedf(_phase, 0.01),
		"weapon": weapon_sprite != null and weapon_sprite.visible, "tier": weapon_tier}


func log_state() -> Dictionary:
	return debug_state()


## Global position of a named socket on the current drawing (hand_r, hand_l, weapon_tip, feet,
## head, chest ...), mirrored by facing. Falls back to the hero's chest height.
func socket(socket_name: StringName) -> Vector2:
	var key: String = ""
	if sprite != null:
		var first: int = int((_anims.get(sprite.animation, {"first": 0}) as Dictionary)["first"])
		var names: Array = meta.get("frame_names", [])
		var gi: int = first + sprite.frame
		if gi >= 0 and gi < names.size():
			key = String(names[gi])
	var socks: Dictionary = meta.get("sockets", {})
	var fr: Dictionary = socks.get(key, {})
	if fr.has(String(socket_name)):
		var p: Array = fr[String(socket_name)]
		var local: Vector2 = Vector2(float(p[0]) - float(_anchor.x) + _comp_x, float(p[1]) - float(_anchor.y))
		return hero.global_position + Vector2(local.x * hero.facing, local.y)
	return hero.global_position + Vector2(8.0 * hero.facing, -28.0)


## Run 06 contract (main, Step 0): every sprite that draws the hero's BODY this tick (legs + upper, or full). tests/r6_vanish_test.gd sums their
## opaque pixels on every tick of every move (at least 300). A visual with body layers overrides this.
func body_sprites() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	if sprite != null:
		out.append(sprite)
	return out


## Run 07 contract (main, Step 0; V3_RUN_07.md rule 1): the sword is ONE drawing on its own layer, pre-rotated offline (RotSprite, 32 angles,
## 11.25 degrees apart; tiers 4 and 8 are other drawings in the same sheet). The clip JSON stores, per drawing, `sword: [{frame, x, y, angle,
## front}]` (frame = drawing index, x / y = the hand socket in cell px, angle = degrees, 0 = the blade points forward, clockwise on screen, so
## 90 = straight down; front = drawn in front of the body). Clips without a sword (magic: hands free) have `sword: []`.
## Returns {} when no sword is on screen, else {"hand": Vector2, "tip": Vector2 (hero-local px, mirrored by facing), "angle": float (degrees,
## on screen after the facing mirror), "front": bool, "len": float (hand to tip, px), "tier": int}. Arcs (AttackData.arc_follow) and hit
## effects read it. The base (old rig) has no sword layer.
func sword_pose() -> Dictionary:
	return {}


## Run 09 contract (lead, Step 0; lane B implements it in game/hero/paperdoll/ and HeroPLVisual): put on the gear looks.
## `looks` = Inventory.looks(): one Dictionary per equipped item, the item's `look` from data/gear.json plus "id" and "tier":
##   {"id", "tier", "layer": {sprite, socket, z, anim}}  a socket layer (wings, bow, lantern, orb) pinned to the socket of EVERY drawing:
##        sockets per drawing in data/anim/hero_pl/<clip>_sockets.json (hand, hand_back, back, head, foot_l, foot_r, cell px);
##        the layer's root pixel sits exactly on the socket (0 px gap), flips with facing (flip_h only), z behind | front | by_key.
##   {"id", "tier", "dye": {region: ramp}, "glow": {region: rim|sole}}  a worn piece: the region masks in
##        assets/approved/hero_pl/masks/<clip>.png (one per strip, same cells) say which pixel is boots / coat / trousers / ...;
##        the region is remapped to the art/palette.json ramp (shader or baked at load), alpha stays 0/255, no scaling.
## Draw order, back to front: back layers, the body with its dyes, the weapon / front layers. Calling it again replaces every look
## (an empty array = the bare drawings). The change shows on the same physics tick. The base (old rig) ignores it.
## `gear_debug()` reports what is on: {"layers": [{id, socket, gap_px, z}], "dyes": {region: ramp}} (tests and the Grimoire portrait read it).
func set_gear(_looks: Array) -> void:
	pass


func gear_debug() -> Dictionary:
	return {"layers": [], "dyes": {}}


func current_texture() -> Texture2D:
	if sprite == null or sprite.sprite_frames == null:
		return null
	return sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)


func current_offset() -> Vector2:
	return sprite.offset if sprite != null else Vector2.ZERO
