class_name HeroRigVisual
extends HeroVisual
## Morcant on pixelfx's fighter (Day 02). Visual only: never changes gameplay. Two layers from tools/hero_art/export_hero.mjs:
##   Legs   (behind)  the legs, hips, coat tail and satchel: always follow movement, every tick, whatever the hands do
##   Sprite (front)   the upper body: torso, head, arms (later the attack drawings at 16 aim angles). Placed by the hip offset,
##                    so any upper drawing sits on any legs drawing: upper.hip(drawing) lands on legs.hip(drawing).
## Full-body drawings (the dash; later the specials) are in the upper sheet with "full": true and hide the legs.
## Same interface as HeroVisual (hero.gd, HeroCombat, DashTrail, the grapple rope call it).
## Attacks (Build 3): the upper sheet has every sword hit at 16 aim angles ("slash_1@07" = hit 1 at aim index 7, -90 + 12 i deg).
## HeroCombat latches the aim when a move starts (attack_aim); show_drawing() then puts that aim's drawing on the upper layer
## while the legs keep following movement. attack_info() gives combat the aim's hit rects and slash-arc angle / offset.
## Moves with no rig drawings yet (air, up, pogo, dash slash) keep the locomotion upper body.
##
## Night 02 A1 (Terraria rule, GG): when he is not attacking the weapon is put away and the whole body moves naturally: the upper body is
## the legs' own twin drawing (arms swing, hair and coat follow, the sword rides on his back). An attack or cast brings the weapon out;
## the upper body then aims at the mouse for the attack plus F2 "AIM HOLD" (0.35 s), the sword is holstered over 6 ticks, and he is
## natural again. While aiming he faces the mouse, otherwise he faces where he moves. The legs never stop following movement.
## Locomotion drawings come from data/anim/hero_locomotion.json (pose table) via tools/hero_art/hero_anims.mjs.
##
## Run 03 A1: new AIR legs (data/anim/hero_air.json: a_rise / a_apex / a_fall / a_fast / a_dj / a_glide, DRAWN lean variants _f and _b for
## travelling forward or backwards, F2 AIR), a new DASH pose (dash_n: squash, lunge, stretch; F2 DASH) and the AWAKENED look on the rig
## (hair whitening by rank, gold eyes, hand lines and the flash, from the mask sheet upper_awaken*.png and hero_awaken_rig.gdshader; F2 AWAKEN).
##
## Timing: drawings are a pure function of physics ticks (tick_to_frame from the JSON), so tapes and live play match. The run
## plays at the speed of the ground (1.0 at Crisp's 240 px/s) so the planted foot does not slide.

const RIG_DIR: String = "res://assets/approved/hero_rig/"
const LAND_TICKS: int = 7  ## the light land drawings (3 + 4 ticks)
const LAND_MAX_VX: float = 40.0  ## landing faster than this along the ground goes straight into the run
const RUN_MIN_VX: float = 12.0  ## px/s: slower than this on the ground is standing
## Changes that may replace a drawing before it has been up 2 ticks (input response beats the 30 fps rule).
const RIG_URGENT: Array[StringName] = [&"dash", &"rise", &"apex", &"fall", &"land", &"hard_land", &"air_swing", &"skid", &"crouch", &"glide"]
const HOLSTER_TICKS: int = 4  ## the sword goes onto his back: the hand reaches up to the hilt (2 ticks), then comes down (2 ticks)
const JOG_BELOW: float = 0.62  ## below this share of the run speed the upright jog drawings are used (the lean follows speed)
const RUN_ABOVE: float = 0.78  ## and the leaned run from this share up (a hysteresis, so the drawings do not flicker)
const HARD_LAND_DROP_PX: float = 96.0  ## landing 6 tiles or more below the jump's highest point lands hard: deeper squash + dust
const HARD_LAND_TICKS: int = 13  ## the hard land drawings (4 + 4 + 5 ticks)
const AW_SHADER: Shader = preload("res://game/actors/hero_awaken_rig.gdshader")
const WPN_SHADER: Shader = preload("res://game/actors/hero_weapon_tier.gdshader")
const WPN_EDGE_GLOW: float = 2.2  ## HDR of the lit edge of a big weapon (tier 4 and up)
## Awakening stages 0..6 (0 black, 1 one white temple streak, 2 several strands, 3 a third white, 4 mostly white, 5 pure white, 6 pure white
## with gold eyes): the highest whitening rank (0..100) that is white at each stage (tools/hero_art/awaken_mask.mjs STAGE_LIMIT).
const AW_LIMIT: Array[float] = [0.0, 10.0, 25.0, 50.0, 78.0, 100.0, 100.0]
const AW_GLOW: float = 2.2  ## HDR self_modulate of the gold overlay (eyes, hand lines, rim): only emissive things go above 1.0
const AW_FLASH_TICKS: int = 30  ## the gold flash when the awakening grows (the hair goes gold, then fades)
const AW_EYE_TICKS: int = 18  ## the gold eyes flash on a strong attack from stage 3
const HALO_LIFT: Vector2 = Vector2(0.0, -7.0)  ## the halo sheet's ring sits 46 px above the feet: lifted so it floats over the hair, not on it
const AW_EYE_STAGE: int = 3
const AW_VEIN_STAGE: int = 4  ## the faint gold hand lines show from this stage
const AW_STRONG: Array[String] = ["_3", "beam", "burst", "heavy", "plasma", "charge", "blink", "dive", "pogo"]  ## (Run 04B A5: no "dash_slash": nothing gold on a dash)
const DASH_PERIOD: int = 2  ## ticks each lunge drawing of the new dash is up
const SWING_SLOW_RATIO: float = 0.75  ## the swing drawing goes back to the hang below this share of the F2 lean speed (a hysteresis)

var legs: AnimatedSprite2D
var cast_glow: AnimatedSprite2D  ## the hair glowing while he casts: the same drawings, hair pixels only, lifted above 1.0
const CAST_GLOW: float = 2.2  ## HDR self_modulate of the casting glow (only emissive things go above 1.0)
var legs_meta: Dictionary = {}
var _legs_anims: Dictionary[StringName, Dictionary] = {}
var _legs_cell: Vector2i = Vector2i(48, 40)
var _legs_anchor: Vector2i = Vector2i(24, 32)
var _stepped: int = -1  ## physics frame of the last step (hero.gd steps us outside attacks; _physics_process covers attacks)
var _legs_fr: int = 0
var _up_anim: StringName = &"idle"
var _up_fr: int = 0
var _hip_d: Vector2 = Vector2.ZERO  ## px the upper layer is moved so its hip sits on the legs' hip
var _attack_anim: StringName = &""  ## the aimed attack animation on the upper layer ("slash_1@07"), &"" = locomotion
var _attack_fr: int = 0
## Aim index for the next attack drawings (0 = straight down ... 15 = straight up), set by HeroCombat when a move starts.
var attack_aim: int = 7
var _top_y: float = 0.0  ## the highest point (smallest y) since the hero left the ground
var _hard: bool = false  ## the current landing is a hard one
var _land_t: int = 0  ## ticks the landing drawing has been up (input cancels it from the second tick)
var _aim_on: bool = false  ## the upper body is in the weapon-out aim stance (attacking, or inside the F2 hold after it)
var _aim_until: int = -1  ## visual tick when the aim hold ends
var _aim_type: StringName = &"ferrum"  ## the weapon of the last attack (Arcanum = empty hands)
var _holster_until: int = -1  ## visual tick when the holster drawings end
var _jog: bool = false
var _swing_lean: bool = false  ## the grapple swing is in its fast, leaning drawing (hysteresis state)
var _blink_hidden: bool = false  ## the dagger blink strike: both layers hidden for the jump
var _dash_t0: int = 0  ## visual tick the current dash began (the squash drawing)
var _air_tilt: int = 0  ## the air lean: -1 travelling backwards (relative to the way he faces), 0 straight, 1 forward (with a hysteresis)
var awaken_hair: AnimatedSprite2D  ## the white hair overlay (awakening mask, hero_awaken_rig.gdshader mode 0)
var awaken_glow: AnimatedSprite2D  ## the gold overlay: eyes, hand lines, rim and flash (mode 1), HDR
var look_stage: int = 0  ## the awakening stage on screen (0..6); tests read it
## Run 03 A4: the weapon tiers. Two overlays on the upper body drawn from the weapon masks (upper_wpn*.png / upper_wpn4*.png, same cells and pages as
## the upper sheet): the weapon repainted in the tier's palette, and on the big tiers the BIGGER weapon (longer blade, larger recurve, curved
## blades) with a glowing edge. See hero_weapon_tier.gdshader and WeaponTiers.
var weapon_ov: AnimatedSprite2D  ## the whole weapon in the tier's colours
var weapon_edge: AnimatedSprite2D  ## the lit edge only, HDR (big tiers)
var wpn_tier_shown: int = 1  ## the tier on screen (tests read it)
var wpn_big_shown: bool = false  ## the big weapon sprite set is on screen
static var _wpn_frames_cache: Array[SpriteFrames] = []
static var _wpn_pages_cache: Array = []
var _wpn_key: String = ""
var _wpn_set: int = -1
var flash_f: int = 0  ## ticks of the gold flash left
var eye_f: int = 0  ## ticks of the gold eye flash left (a strong attack from stage 3)
var _aw_pages: Array[Texture2D] = []
var _aw_per_page: int = 1 << 30
var _aw_page: int = -1
var _aw_key: String = ""  ## the uniforms last sent to the overlays (they are only rewritten on a change)
var _stage_seen: int = -1
var _eye_data: AttackData = null  ## the move whose eyes were flashed (one flash per move)
var _halo: AnimatedSprite2D = null
static var _cmd_stage: int = -2  ## the `--awaken=N` command-line stage (-2 not read yet, -1 none)
var halos_spawned: int = 0


## Night 02: the animation rows of the F2 menu (tab ANIM). Read live with F2Tunables.get_f / get_b.
static func register_f2() -> void:
	AimMove.register_f2()  # Run 05 lane C: the AIM rows (bow draw, beam root, recoil)
	ProjectileMotion.register_f2()  # Run 05 lane C: the PROJ rows (bolt curve, missiles, chain, bow drop)
	UpgradePaths.register_f2()  # Run 05 lane C: the PATHS rows (the pick at tier 4, paths on / off)
	StatusEffects.register_f2()  # Run 05 lane C (session 2): STATUS ON HITS, and the listener that applies bleeding / burning / shocked
	StatusEffects.connect_events()
	F2Tunables.add_toggle("ANIM", &"a1_weapon_away", "WEAPON AWAY", "ON: the weapon is put away and the body moves naturally unless he attacks (Terraria). OFF: always the aiming stance", true)
	F2Tunables.add_number("ANIM", &"a1_aim_hold_s", "AIM HOLD", "seconds the upper body keeps aiming at the mouse after an attack or cast", 0.0, 1.5, 0.05, 0.35)
	F2Tunables.add_toggle("ANIM", &"a1_holster", "HOLSTER DRAWINGS", "the sword goes over the shoulder onto his back when the aim hold ends", true)
	F2Tunables.add_toggle("ANIM", &"a1_jog", "LEAN FOLLOWS SPEED", "upright jog drawings at low speed, the leaned run at full speed", true)
	F2Tunables.add_toggle("ANIM", &"a5_glide_swing_art", "GLIDE + SWING DRAWINGS", "ON: the glide (arms wide, legs trailing) and the grapple swing / hang have their own drawings. OFF: the fall and apex drawings", true)
	F2Tunables.add_number("ANIM", &"a5_swing_lean_speed", "SWING LEAN SPEED", "rad/s of the grapple swing above which he leans into the swing with his legs trailing (below: hanging)", 0.5, 8.0, 0.5, 1.5)
	# Run 03 A1: the AIR, DASH and AWAKEN tabs (PLAYER section)
	F2Tunables.add_toggle("AIR", &"r3_air_legs", "NEW AIR LEGS", "ON: the legs move through the jump (rise tucks, apex knees high, fall reaches, dive straight, double jump a forward tuck, glide tilted). OFF: the old drawings", true)
	F2Tunables.add_toggle("AIR", &"r3_air_tilt", "LEAN IN THE AIR", "the body leans the way he travels in the air (drawn lean variants, no rotation)", true)
	F2Tunables.add_number("AIR", &"r3_air_tilt_speed", "LEAN FROM SPEED", "px/s of sideways speed (along the way he faces) above which the air pose leans", 20.0, 200.0, 10.0, 60.0)
	F2Tunables.mark_advanced(&"r3_air_tilt_speed")
	F2Tunables.add_toggle("DASH", &"r3_dash_pose", "NEW DASH POSE", "ON: low lean, back leg long, hair and coat straight back, a squash on the first tick and a stretch on the last. OFF: the old lunge", true)
	F2Tunables.add_number("AWAKEN", &"r3_awaken", "AWAKENING", "the awakened look, 0 to 6 (0 = follow the game: the Golem kill adds one). 1 temple streak, 2 strands, 3 a third, 4 mostly, 5 white, 6 white + gold eyes. Visual only", 0.0, 6.0, 1.0, 0.0)
	F2Tunables.add_toggle("AWAKEN", &"r3_awaken_flash", "FLASH ON A STEP", "a gold flash and a halo over the head when the awakening grows", true)
	F2Tunables.add_toggle("AWAKEN", &"r3_awaken_eyes", "GOLD EYES ON STRONG HITS", "from stage 3 the eyes flash gold on finishers, beams, bursts and specials", true)


func setup(h: Hero, s: AnimatedSprite2D, _strip: Texture2D, _strip_meta: String, _matid_strip: Texture2D) -> void:
	register_f2()
	hero = h
	sprite = s
	meta = _read_json(RIG_DIR + "upper.json")
	legs_meta = _read_json(RIG_DIR + "legs.json")
	var up_tex: Texture2D = load(RIG_DIR + "upper.png") as Texture2D
	var legs_tex: Texture2D = load(RIG_DIR + "legs.png") as Texture2D
	if meta.is_empty() or legs_meta.is_empty() or up_tex == null or legs_tex == null:
		push_error("HeroRigVisual: missing sheets in %s (run node tools/hero_art/export_hero.mjs)" % RIG_DIR)
		return
	_cell = _vec2i(meta["cell"])
	_anchor = _vec2i(meta["anchor"])
	_legs_cell = _vec2i(legs_meta["cell"])
	_legs_anchor = _vec2i(legs_meta["anchor"])
	sprite.sprite_frames = _frames_from(meta, _pages(meta, "upper", up_tex), _anims)
	sprite.material = null  # the baked hero's awakened shader reads its own material-id sheet
	sprite.centered = true
	sprite.stop()
	legs = AnimatedSprite2D.new()
	legs.name = "Legs"
	legs.centered = true
	legs.texture_filter = sprite.texture_filter
	legs.sprite_frames = _frames_from(legs_meta, _pages(legs_meta, "legs", legs_tex), _legs_anims)
	legs.stop()
	sprite.get_parent().add_child(legs)
	sprite.get_parent().move_child(legs, sprite.get_index())  # behind the upper body
	var glow_tex: Texture2D = load(RIG_DIR + "upper_glow.png") as Texture2D
	if glow_tex != null:
		var unused: Dictionary[StringName, Dictionary] = {}
		cast_glow = AnimatedSprite2D.new()
		cast_glow.name = "CastGlow"
		cast_glow.centered = true
		cast_glow.texture_filter = sprite.texture_filter
		cast_glow.sprite_frames = _frames_from(meta, _pages(meta, "upper_glow", glow_tex), unused)
		cast_glow.self_modulate = Color(CAST_GLOW, CAST_GLOW, CAST_GLOW, 1.0)
		cast_glow.visible = false
		sprite.get_parent().add_child(cast_glow)
		sprite.get_parent().move_child(cast_glow, sprite.get_index() + 1)
	_build_awaken_overlays()
	_build_weapon_overlays()
	process_physics_priority = 100  # after the hero's own tick in the same frame
	GameState.awakening_changed.connect(_on_awakening_changed)
	Events.hero_landed.connect(_on_landed)
	Events.hero_died.connect(_on_died)
	Events.hero_respawned.connect(_on_respawned)
	Bridge.watch(self)  # the Bridge log gets a "Visual" row: which drawings are on screen each tick
	_cur = &"idle"
	_show(&"idle", 0, &"idle", 0)


func _read_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d as Dictionary if d is Dictionary else {}


func _vec2i(v: Variant) -> Vector2i:
	var a: Array = v as Array
	return Vector2i(int(a[0]), int(a[1]))


## A sheet's pages ("upper.png", "upper_1.png" ...): the JSON lists them; `prefix` renames them for a sheet in the same layout.
func _pages(m: Dictionary, prefix: String, first: Texture2D) -> Array[Texture2D]:
	var out: Array[Texture2D] = [first]
	var names: Array = m.get("pages", [])
	for i: int in range(1, names.size()):
		out.append(load(RIG_DIR + "%s_%d.png" % [prefix, i]) as Texture2D)
	return out


## SpriteFrames from a rig sheet: one animation per JSON animation, its drawings cut from the atlas pages; fills `out` with the
## tick tables.
func _frames_from(m: Dictionary, pages: Array[Texture2D], out: Dictionary[StringName, Dictionary]) -> SpriteFrames:
	var cell: Vector2i = _vec2i(m["cell"])
	var cols: int = maxi(1, int(m.get("atlas_cols", 1)))
	var per_page: int = int(m.get("per_page", 1 << 30))
	var sf: SpriteFrames = SpriteFrames.new()
	sf.remove_animation(&"default")
	var anims: Dictionary = m.get("animations", {})
	for an: String in anims.keys():
		var spec: Dictionary = anims[an]
		var anim: StringName = StringName(an)
		var first: int = int(spec["first"])
		var count: int = int(spec["count"])
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 1.0)
		sf.set_animation_loop(anim, false)
		for k: int in count:
			var at: AtlasTexture = AtlasTexture.new()
			var gi: int = first + k
			at.atlas = pages[mini(gi / per_page, pages.size() - 1)]
			var li: int = gi % per_page
			at.region = Rect2((li % cols) * cell.x, (li / cols) * cell.y, cell.x, cell.y)
			sf.add_frame(anim, at)
		var t2f: PackedInt32Array = PackedInt32Array(spec.get("tick_to_frame", [0]) as Array)
		out[anim] = {"first": first, "count": count, "t2f": t2f, "ticks": t2f.size(), "loop": bool(spec.get("loop", false)),
			"full": bool(spec.get("full", false))}
	return sf


func update_locomotion() -> void:
	_step()


## The legs never freeze (GG, Day 02): hero.gd doesn't step the visual during attacks, so the visual steps itself then.
func _physics_process(_delta: float) -> void:
	if hero != null and legs != null and Engine.get_physics_frames() != _stepped:
		_step()


func _step() -> void:
	if sprite == null or legs == null:
		return
	_stepped = Engine.get_physics_frames()
	_ticks += 1
	_tick_awaken()
	_update_aim()
	var want: StringName = _pick_rig()
	if not _legs_anims.has(want):
		want = &"idle"
	if want != _cur and _shown < 2 and _cur != &"" and not _urgent(want):
		want = _cur  # a drawing stays up at least 2 ticks (30 fps max) unless the hero must react at once
	if want != _cur:
		var same_feet: bool = ((want == &"run" or want == &"run_jog") and (_cur == &"run" or _cur == &"run_jog")) \
				or (_air_family(want) != &"" and _air_family(want) == _air_family(_cur))  # the air lean variants keep the loop's place
		if want == &"dash_n":
			_dash_t0 = _ticks
		_prev_anim = _cur
		_cur = want
		if not same_feet:
			_phase = 0.0  # run and jog have the same feet: switching between them keeps the step
	var a: Dictionary = _legs_anims[_cur]
	var ticks: int = int(a["ticks"])
	var rate: float = 1.0
	if _cur == &"run" or _cur == &"run_jog":
		# never faster than 1 drawing per 2 ticks: above 240 px/s the feet slide a little instead of the drawings flickering
		rate = clampf(absf(hero.velocity.x) / RUN_REF_SPEED, 0.4, 1.0)
		# he faces the mouse: running away from it plays the run backwards (a backpedal), so the planted foot still holds
		if hero.velocity.x * float(_face()) < 0.0:
			rate = -rate
	if _cur == &"a_dj":
		_phase = float(maxi(hero.tick - hero.double_jump_tick, 0))  # the double jump's drawings follow the tick of the air jump exactly
	var t: int = int(floorf(_phase))
	t = posmod(t, ticks) if bool(a["loop"]) else clampi(t, 0, ticks - 1)
	_phase += rate
	var fr: int = (a["t2f"] as PackedInt32Array)[t]
	if _cur == &"dash_n":
		fr = _dash_frame()
	var key: int = int(a["first"]) + fr
	_shown = 1 if key != _last_key else _shown + 1
	_last_key = key
	# the upper body: an attack's aimed drawing, a full-body drawing (dash), else the stance pointing at the mouse (GG, Day 02)
	if _attack_anim != &"":
		_show(_cur, fr, _attack_anim, _attack_fr)
	elif bool(a.get("full", false)):
		_show(_cur, fr, _natural(_cur), fr)
	elif _aim_on and _anims.has(_stance(fr)):
		_show(_cur, fr, _stance(fr), 0)
	elif _ticks < _holster_until and _anims.has(_natural(&"holster")):
		_show(_cur, fr, _natural(&"holster"), 0 if _holster_until - _ticks > HOLSTER_TICKS / 2 else 1)
	elif _anims.has(_natural(_cur)):
		_show(_cur, fr, _natural(_cur), fr)  # natural: the upper body is the legs' own twin drawing, the weapon put away (Night 02 A4: per weapon)
	else:
		_show(_cur, fr, _stance(fr), 0)


## The stance drawing for the mouse's aim: "aim@07" standing, "aimra@07" / "aimrb@07" running (leaning in, the free arm pumping
## with the legs' step), "aima@07" in the air (hair streaming up).
func _stance(legs_fr: int) -> StringName:
	var grounded: bool = hero.is_on_floor()
	var held: StringName = _weapon_in_hand()
	if held == &"arcanum":  # magic = empty hands
		return StringName("%s@%02d" % ["aimm" if grounded else "aimma", hero.input.aim_index(grounded)])
	if held == &"sagitta":  # Night 02 A4: the bow held out on the aim
		return StringName("%s@%02d" % ["aimb" if grounded else "aimba", hero.input.aim_index(grounded)])
	if held == &"umbra":  # the daggers out, one forward on the aim
		return StringName("%s@%02d" % ["aimd" if grounded else "aimda", hero.input.aim_index(grounded)])
	var set_name: String = "aima"
	if grounded:
		set_name = "aim"
		if _cur == &"run":
			set_name = "aimra" if legs_fr < 4 else "aimrb"
		elif _cur == &"run_start":
			set_name = "aimra" if legs_fr == 0 else "aimrb"
	return StringName("%s@%02d" % [set_name, hero.input.aim_index(grounded)])


## The weapon in hand (the combat's slot A), else the weapon of the last attack: it decides the stance and which weapon rides on him when natural.
func _weapon_in_hand() -> StringName:
	if hero != null and hero.combat != null:
		return hero.combat.weapon
	return _aim_type


## The natural-pose drawing of `anim` with the weapon in hand put away (Night 02 A4): the sword is on his back in the plain drawings, the bow on his
## back ("idle~bow"), the daggers at the belt ("idle~dag"), the magic has empty hands ("idle~none").
func _natural(anim: StringName) -> StringName:
	var suffix: String = ""
	match _weapon_in_hand():
		&"sagitta":
			suffix = "~bow"
		&"umbra":
			suffix = "~dag"
		&"arcanum":
			suffix = "~none"
	var named: StringName = StringName(String(anim) + suffix)
	return named if suffix != "" and _anims.has(named) else anim


## The dagger blink strike hides him while he jumps (the light of the blink covers it): visible = false on both layers.
func set_blink_hidden(on: bool) -> void:
	_blink_hidden = on
	if sprite != null:
		sprite.visible = not on
	if legs != null:
		legs.visible = not on and not bool((_anims.get(_up_anim, {}) as Dictionary).get("full", false))
	if cast_glow != null and on:
		cast_glow.visible = false
	if on:
		for ov: AnimatedSprite2D in [awaken_hair, awaken_glow, weapon_ov, weapon_edge]:
			if ov != null:
				ov.visible = false


## Which way he faces on screen: the swing's facing while attacking or dashing, else the mouse's side.
func _face() -> int:
	if _attack_anim != &"" or hero.state == &"dash" or hero.state == &"attack" or _move_on_rope():
		return hero.facing
	return hero.input.aim_facing() if _aim_on else hero.facing  # aiming: the mouse's side; otherwise where he moves


## Attacking or casting (or inside the F2 aim hold after it) puts the upper body in the aim stance; the end of it holsters the sword.
func _update_aim() -> void:
	var was: bool = _aim_on
	if not F2Tunables.get_b(&"a1_weapon_away", true):
		_aim_on = true  # the old always-aiming stance
		return
	var attacking: bool = _attack_anim != &"" or hero.state == &"attack" or _move_on_rope()
	if attacking:
		_aim_until = _ticks + roundi(F2Tunables.get_f(&"a1_aim_hold_s", 0.35) * 60.0)
		var runner: MoveRunner = hero.combat.runner if hero.combat != null else null
		if runner != null and runner.running and runner.data != null:
			_aim_type = runner.data.type
			if runner.data != _eye_data:
				_eye_data = runner.data  # one eye flash per move
				if look_stage >= AW_EYE_STAGE and F2Tunables.get_b(&"r3_awaken_eyes", true) and _strong(runner.data):
					eye_f = AW_EYE_TICKS
	_aim_on = attacking or _ticks < _aim_until
	if was and not _aim_on and (_aim_type == &"ferrum" or _aim_type == &"sagitta") and F2Tunables.get_b(&"a1_holster", true):
		_holster_until = _ticks + HOLSTER_TICKS  # the hand reaches over the shoulder to the sword or the bow (the daggers and the magic need no reach)


## Run 05 C1: px the upper body kicks back on the 3 ticks after a shot leaves (data/aim_move.json recoil_px, F2 AIM > RECOIL FRAMES). A whole-pixel shift of the
## drawing: the legs and the hero's position do not move.
func _recoil_px() -> int:
	var runner: MoveRunner = hero.combat.runner if hero != null and hero.combat != null else null
	if runner == null or not runner.running:
		return 0
	return AimMove.recoil_px(runner.data, runner.frame)


## Run 03 A3: a move is running while the rope holds him (the hook stays): the upper body does the move, the legs show the rope.
func _move_on_rope() -> bool:
	return hero.state == &"grapple" and hero.combat != null and hero.combat.is_busy()


## Run 03 A3: the pull drawing: straight up the rope, or the drawn lean when the hook is more to the side than above him.
func _pull_pose() -> StringName:
	var g: Grapple = hero.grapple
	var side: bool = absf(g.pull_dir.x) > absf(g.pull_dir.y) * 0.6
	var want: StringName = &"grapple_pull_f" if side else &"grapple_pull"
	return want if _legs_anims.has(want) else &"grapple_pull"


## Which locomotion the hero's state and velocity ask for this tick. Works the same during attacks (legs keep moving).
func _pick_rig() -> StringName:
	if hero.state == &"dash":
		return &"dash_n" if F2Tunables.get_b(&"r3_dash_pose", true) and _legs_anims.has(&"dash_n") else &"dash"
	var vx: float = absf(hero.velocity.x)
	if hero.state == &"jumpsquat" and _legs_anims.has(&"crouch"):
		return &"crouch"
	if not hero.is_on_floor():
		var hang: float = hero.tuning.apex_hang_speed_px_s
		_top_y = minf(_top_y, hero.global_position.y)
		var new_air: bool = F2Tunables.get_b(&"r3_air_legs", true) and _legs_anims.has(&"a_rise")
		# the old drawings tucked the legs under an air swing; the new air legs keep following the jump (the upper body does the swing)
		if not new_air and _attack_anim != &"" and _legs_anims.has(&"air_swing"):
			return &"air_swing"
		if hero.state == &"grapple" and hero.grapple.phase == Grapple.PHASE_PULL and _legs_anims.has(&"grapple_pull"):
			return _pull_pose()  # Run 03 A3: dragged along the rope: hands up, legs trailing (not the rise drawing)
		if F2Tunables.get_b(&"a5_glide_swing_art", true):
			# Night 02 A5: swinging on the rope and the wings' glide have their own drawings (a ring hang keeps the old drawing: the ring sits at his chest)
			if hero.state == &"grapple" and hero.grapple.swinging and _legs_anims.has(&"swing_hang"):
				return _swing_or_hang()
			if hero.is_gliding() and _legs_anims.has(&"glide"):
				return &"a_glide" if new_air and _legs_anims.has(&"a_glide") else &"glide"
		if new_air:
			return _pick_air(hang)
		if hero.velocity.y < -hang:
			return &"rise"
		return &"fall" if hero.velocity.y > hang else &"apex"
	_top_y = hero.global_position.y
	_air_tilt = 0
	if _ticks < _land_until and vx < LAND_MAX_VX:
		_land_t += 1
		# landing never locks control: any move or press ends it from its second tick
		var busy: bool = hero.input.dir_x() != 0
		for act: StringName in InputSampler.ACTIONS:
			busy = busy or hero.input.pressed(act)
		if _land_t > 1 and busy:
			_land_until = -1
		else:
			return &"hard_land" if _hard else &"land"
	if (hero.state == &"skid" or hero.is_braking()) and _legs_anims.has(&"skid"):
		return &"skid"  # braking or turning at speed: weight back, feet forward, arms out
	if vx > RUN_MIN_VX:
		# the push-off: starting a run from a stand or a landing shows run_start's drawings once, then the run
		if _cur == &"idle" or _cur == &"land" or _cur == &"hard_land" or (_cur == &"run_start" and _phase < float(int(_legs_anims[&"run_start"]["ticks"]))):
			return &"run_start" if _legs_anims.has(&"run_start") else &"run"
		return _run_or_jog(vx)
	return &"idle"


## Swinging on the rope: the fast part of the swing leans into it with the legs trailing, the ends of the arc hang upright.
## `_swing_lean` gives the switch a hysteresis so the two drawings do not flicker around the threshold.
func _swing_or_hang() -> StringName:
	var fast_at: float = F2Tunables.get_f(&"a5_swing_lean_speed", 1.5)
	var w: float = absf(hero.grapple.swing_omega) if hero.grapple.swinging else 0.0
	if _swing_lean and w < fast_at * SWING_SLOW_RATIO:
		_swing_lean = false
	elif not _swing_lean and w >= fast_at:
		_swing_lean = true
	return &"swing_fast" if _swing_lean and _legs_anims.has(&"swing_fast") else &"swing_hang"


## The leaned run at speed, the upright jog while he is still building speed (the lean follows speed), with a hysteresis.
func _run_or_jog(vx: float) -> StringName:
	if not _legs_anims.has(&"run_jog") or not F2Tunables.get_b(&"a1_jog", true):
		return &"run"
	var share: float = vx / maxf(hero.tuning.run_speed_px_s, 1.0)
	if _jog and share >= RUN_ABOVE:
		_jog = false
	elif not _jog and share < JOG_BELOW:
		_jog = true
	return &"run_jog" if _jog else &"run"


## Changes that may replace a drawing before it has been up 2 ticks: the hero's reactions, and every air pose (the double jump starts on the jump's tick).
func _urgent(want: StringName) -> bool:
	return RIG_URGENT.has(want) or String(want).begins_with("a_") or want == &"dash_n"


## The family of an air drawing ("a_rise_f" and "a_rise" are the same family): switching between a pose and its lean variant keeps the place in the loop.
static func _air_family(anim: StringName) -> StringName:
	var n: String = String(anim)
	if not n.begins_with("a_"):
		return &""
	if n.ends_with("_f") or n.ends_with("_b"):
		n = n.left(n.length() - 2)
	return StringName(n)


## Run 03 A1: the legs in the air. The double jump plays its drawings from the tick of the air jump; else rise, apex or fall by the vertical speed
## (the dive while Down is held), each with the drawn lean variant for the way he travels.
func _pick_air(hang: float) -> StringName:
	var since_dj: int = hero.tick - hero.double_jump_tick
	if _legs_anims.has(&"a_dj") and since_dj >= 0 and since_dj < int((_legs_anims[&"a_dj"] as Dictionary)["ticks"]):
		return &"a_dj"
	var vy: float = hero.velocity.y
	var base: StringName = &"a_apex"
	if vy < -hang:
		base = &"a_rise"
	elif vy > hang:
		if hero.fast_falling and _legs_anims.has(&"a_fast"):
			return &"a_fast"
		base = &"a_fall"
	var tilted: StringName = StringName(String(base) + _air_tilt_suffix())
	return tilted if _legs_anims.has(tilted) else base


## "_f" travelling the way he faces, "_b" travelling backwards, "" straight: from the sideways speed with a hysteresis (F2 AIR).
func _air_tilt_suffix() -> String:
	if not F2Tunables.get_b(&"r3_air_tilt", true):
		_air_tilt = 0
		return ""
	var thr: float = F2Tunables.get_f(&"r3_air_tilt_speed", 60.0)
	var v: float = hero.velocity.x * float(_face())
	if _air_tilt == 0:
		if v > thr:
			_air_tilt = 1
		elif v < -thr:
			_air_tilt = -1
	elif _air_tilt > 0 and v < thr * 0.5:
		_air_tilt = 0
	elif _air_tilt < 0 and v > -thr * 0.5:
		_air_tilt = 0
	return "_f" if _air_tilt > 0 else ("_b" if _air_tilt < 0 else "")


## The new dash's drawing by the dash tick: 0 the SQUASH (first tick), 1..3 the lunge (the hair and coat flutter, DASH_PERIOD ticks each),
## 4 the STRETCH (last tick).
func _dash_frame() -> int:
	var n: int = maxi(hero.tuning.dash_len_f, 2)
	var f: int = _ticks - _dash_t0
	if f <= 0:
		return 0
	if f >= n - 1:
		return 4
	return 1 + ((f - 1) / DASH_PERIOD) % 3


# ------------------------------------------------------------------ the awakened look (Run 03 A1)
## Two overlays on the upper body, both drawn from the mask sheet (upper_awaken*.png, same cells and pages as the upper sheet):
## the white hair (normal colours) and the gold glow (eyes, hand lines, rim, flash; HDR). See hero_awaken_rig.gdshader.
func _build_awaken_overlays() -> void:
	var tex: Texture2D = load(RIG_DIR + "upper_awaken.png") as Texture2D
	if tex == null:
		return
	_aw_pages = _pages(meta, "upper_awaken", tex)
	_aw_per_page = int(meta.get("per_page", 1 << 30))
	var unused: Dictionary[StringName, Dictionary] = {}
	var frames: SpriteFrames = _frames_from(meta, _aw_pages, unused)
	var parent: Node = sprite.get_parent()
	for mode: int in 2:
		var ov: AnimatedSprite2D = AnimatedSprite2D.new()
		ov.name = "AwakenHair" if mode == 0 else "AwakenGlow"
		ov.centered = true
		ov.texture_filter = sprite.texture_filter
		ov.sprite_frames = frames
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = AW_SHADER
		mat.set_shader_parameter(&"mode", mode)
		ov.material = mat
		ov.visible = false
		ov.stop()
		parent.add_child(ov)
		parent.move_child(ov, sprite.get_index() + 1 + mode)  # hair right over the upper body, the glow over it
		if mode == 0:
			awaken_hair = ov
		else:
			awaken_glow = ov
			ov.self_modulate = Color(AW_GLOW, AW_GLOW, AW_GLOW, 1.0)
	if cast_glow != null:
		parent.move_child(cast_glow, awaken_glow.get_index() + 1)


# ------------------------------------------------------------------ the weapon tiers (Run 03 A4)
func _build_weapon_overlays() -> void:
	if _wpn_frames_cache.is_empty():
		var unused: Dictionary[StringName, Dictionary] = {}
		for set_name: String in ["upper_wpn", "upper_wpn4"]:
			var tex: Texture2D = load(RIG_DIR + set_name + ".png") as Texture2D
			if tex == null:
				_wpn_frames_cache.clear()
				_wpn_pages_cache.clear()
				return  # the masks are not imported yet: the hero shows the plain weapon
			var pages: Array[Texture2D] = _pages(meta, set_name, tex)
			_wpn_pages_cache.append(pages)
			_wpn_frames_cache.append(_frames_from(meta, pages, unused))
	var parent: Node = sprite.get_parent()
	for mode: int in 2:
		var ov: AnimatedSprite2D = AnimatedSprite2D.new()
		ov.name = "WeaponTier" if mode == 0 else "WeaponEdge"
		ov.centered = true
		ov.texture_filter = sprite.texture_filter
		ov.sprite_frames = _wpn_frames_cache[0]
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = WPN_SHADER
		mat.set_shader_parameter(&"mode", mode)
		ov.material = mat
		ov.visible = false
		ov.stop()
		parent.add_child(ov)
		parent.move_child(ov, sprite.get_index() + 1 + mode)  # right over the upper body, under the hair
		if mode == 0:
			weapon_ov = ov
		else:
			weapon_edge = ov
			ov.self_modulate = Color(WPN_EDGE_GLOW, WPN_EDGE_GLOW, WPN_EDGE_GLOW, 1.0)


## Repaints the weapon in hand in its tier's palette, and from tier 4 swaps in the big weapon (the same frame, flip and offset as the upper layer).
func _update_weapon_tier(up_anim: StringName, up_fr: int, flip: bool, uo: Vector2) -> void:
	if weapon_ov == null or weapon_edge == null:
		return
	var w: StringName = _weapon_in_hand()
	var tier: int = WeaponTiers.tier_of(w)
	var big: bool = WeaponTiers.is_big(w)
	wpn_tier_shown = tier
	wpn_big_shown = big and w != &"arcanum"
	var show: bool = sprite.visible and w != &"arcanum" and (big or tier >= 2)
	weapon_ov.visible = show
	weapon_edge.visible = show and big and WeaponTiers.glow(w, tier) > 0.0
	if not show:
		return
	var set_i: int = 1 if big else 0
	var pal_tier: int = tier
	var info: Dictionary = _anims.get(up_anim, {"first": 0}) as Dictionary
	var per_page: int = int(meta.get("per_page", 1 << 30))
	var pages: Array[Texture2D] = _wpn_pages_cache[set_i] as Array[Texture2D]
	var page: int = clampi((int(info["first"]) + up_fr) / per_page, 0, pages.size() - 1)
	var key: String = "%d|%d|%s|%d" % [set_i, page, w, pal_tier]
	if key != _wpn_key:
		_wpn_key = key
		var pal: Array[Color] = WeaponTiers.palette(w, pal_tier)
		for ov: AnimatedSprite2D in [weapon_ov, weapon_edge]:
			if set_i != _wpn_set or ov.sprite_frames != _wpn_frames_cache[set_i]:
				ov.sprite_frames = _wpn_frames_cache[set_i]
			var m: ShaderMaterial = ov.material as ShaderMaterial
			m.set_shader_parameter(&"mask_tex", pages[page])
			for i: int in mini(pal.size(), 12):
				m.set_shader_parameter(StringName("c%d" % i), pal[i])
		_wpn_set = set_i
	var g: float = maxf(1.0, WeaponTiers.glow(w, tier))
	weapon_ov.self_modulate = Color(g, g, g, 1.0)
	for ov: AnimatedSprite2D in [weapon_ov, weapon_edge]:
		if ov.animation != up_anim and ov.sprite_frames.has_animation(up_anim):
			ov.animation = up_anim
		ov.pause()
		ov.frame = up_fr
		ov.flip_h = flip
		ov.offset = uo


## The stage on screen, 0..6: the game's awakening, raised by the F2 AWAKENING slider (0 = follow the game); G / the Open Vial = the full look.
func _look_stage() -> int:
	if _cmd_stage == -2:  # captures: `-- --awaken=4` shows a stage without the F2 menu
		var cl: Dictionary[String, String] = Bridge.cmdline()
		_cmd_stage = clampi(int(cl["awaken"]), 0, 6) if cl.has("awaken") else -1
	var st: int = clampi(GameState.awakening, 0, 6)
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N23, GG 1 Dec: "im sorry no white hair mode"): the F2 slider, --awaken and the awakened cheat (a saved one, G, the Open Vial's pour) never turn his hair white; the story's own awakening (the finale, frozen) stays
		return st
	# R61F end
	st = maxi(st, _cmd_stage)
	st = maxi(st, roundi(F2Tunables.get_f(&"r3_awaken", 0.0)))
	if hero != null and hero.awakened:
		st = 6
	return clampi(st, 0, 6)


func _tick_awaken() -> void:
	var stage: int = _look_stage()
	# Run 04B A5 (GG: "remove the gold thing on the dash"): the flash and the halo come ONLY from the moment the game's awakening grows
	# (_on_awakening_changed). A stage that shows up any other way (the F2 slider, G, the Open Vial, a saved setting) just changes the look.
	_stage_seen = stage
	look_stage = stage
	if flash_f > 0:
		flash_f -= 1
	if eye_f > 0:
		eye_f -= 1
	if _halo != null:
		if is_instance_valid(_halo):
			_halo.global_position = (hero.global_position + HALO_LIFT).round()  # the ring follows his head for its short life
		else:
			_halo = null


## Events: the awakening grew (the Golem kill). The flash and the halo are the same ones a slider step or the G key make.
func _on_awakening_changed(_value: int) -> void:
	_awaken_burst()
	_stage_seen = maxi(_stage_seen, _look_stage())


## A gold flash over the hair and eyes and a gold halo (pixelfx holy/halo, recoloured) over the head.
func _awaken_burst() -> void:
	if hero == null or not F2Tunables.get_b(&"r3_awaken_flash", true):
		return
	flash_f = AW_FLASH_TICKS
	eye_f = maxi(eye_f, AW_FLASH_TICKS)
	if FxSpawner.has_fx(&"awaken_halo") and hero.is_inside_tree():
		_halo = FxSpawner.spawn_in(hero.get_tree(), &"awaken_halo", hero.global_position + HALO_LIFT, 1)
		halos_spawned += 1


## A finisher, a beam, a burst, a charged or special move: the gold eyes flash.
func _strong(d: AttackData) -> bool:
	if d.input_kind == &"dash_attack" or String(d.id).contains("dash"):
		return false  # Run 04B A5: no gold on a dash, not even in the eyes
	if d.crit:
		return true
	var id: String = String(d.id)
	for key: String in AW_STRONG:
		if id.contains(key):
			return true
	return false


## Puts the overlays on the drawing on screen (the same frame, flip and offset as the upper layer) and sends the stage to the shader.
func _update_awaken(up_anim: StringName, up_fr: int, flip: bool, uo: Vector2) -> void:
	if awaken_hair == null or awaken_glow == null:
		return
	var stage: int = look_stage
	var vis: bool = sprite.visible
	var eyes_on: bool = stage >= 6 or eye_f > 0
	var veins_on: bool = stage >= AW_VEIN_STAGE
	awaken_hair.visible = vis and stage >= 1
	awaken_glow.visible = vis and (eyes_on or veins_on or flash_f > 0)
	if not (awaken_hair.visible or awaken_glow.visible):
		return
	var info: Dictionary = _anims.get(up_anim, {"first": 0}) as Dictionary
	var page: int = (int(info["first"]) + up_fr) / _aw_per_page
	page = clampi(page, 0, _aw_pages.size() - 1)
	var key: String = "%d|%d|%d|%d|%d" % [page, stage, 1 if eyes_on else 0, 1 if veins_on else 0, 1 if flash_f > 0 else 0]
	if key != _aw_key:
		_aw_key = key
		for ov: AnimatedSprite2D in [awaken_hair, awaken_glow]:
			var m: ShaderMaterial = ov.material as ShaderMaterial
			m.set_shader_parameter(&"mask_tex", _aw_pages[page])
			m.set_shader_parameter(&"limit", AW_LIMIT[stage])
			m.set_shader_parameter(&"eyes", 1.0 if eyes_on else 0.0)
			m.set_shader_parameter(&"veins", 1.0 if veins_on else 0.0)
			m.set_shader_parameter(&"flash", 1.0 if flash_f > 0 else 0.0)
			m.set_shader_parameter(&"rim", 1.0 if stage >= 6 else 0.0)
	var glow: float = AW_GLOW + 3.0 * float(flash_f) / float(AW_FLASH_TICKS)
	awaken_glow.self_modulate = Color(glow, glow, glow, 1.0)
	for ov: AnimatedSprite2D in [awaken_hair, awaken_glow]:
		if ov.animation != up_anim and ov.sprite_frames.has_animation(up_anim):
			ov.animation = up_anim
		ov.pause()
		ov.frame = up_fr
		ov.flip_h = flip
		ov.offset = uo


func _on_landed(pos: Vector2, _fall_speed: float) -> void:
	_hard = pos.y - _top_y >= HARD_LAND_DROP_PX
	_land_until = _ticks + (HARD_LAND_TICKS if _hard else LAND_TICKS)
	_land_t = 0
	if _hard:
		# pixelfx dust both ways from the feet
		FxSpawner.spawn_in(hero.get_tree(), &"dust_land", pos, 1)
		FxSpawner.spawn_in(hero.get_tree(), &"dust_land", pos, -1)


func _on_died(_pos: Vector2) -> void:
	_land_until = -1


func _on_respawned(_pos: Vector2) -> void:
	_land_until = -1


## Puts one legs drawing and one upper drawing on screen, the upper one moved so the hips meet, both mirrored by facing.
func _show(legs_anim: StringName, legs_fr: int, up_anim: StringName, up_fr: int) -> void:
	var flip: bool = _face() < 0
	var full: bool = bool((_anims.get(up_anim, {}) as Dictionary).get("full", false))
	_legs_fr = legs_fr
	_up_anim = up_anim
	_up_fr = up_fr
	sprite.visible = sprite.visible and not _blink_hidden
	legs.visible = sprite.visible and not full
	if legs.animation != legs_anim and legs.sprite_frames.has_animation(legs_anim):
		legs.animation = legs_anim
	legs.pause()
	legs.frame = legs_fr
	if sprite.animation != up_anim and sprite.sprite_frames.has_animation(up_anim):
		sprite.animation = up_anim
	sprite.pause()
	sprite.frame = up_fr
	_hip_d = Vector2.ZERO
	if not full:
		_hip_d = (_hip(legs_meta, _legs_anims, legs_anim, legs_fr) - Vector2(_legs_anchor)) - (_hip(meta, _anims, up_anim, up_fr) - Vector2(_anchor))
		_hip_d = _hip_d.round()
	var lo: Vector2 = Vector2(float(_legs_cell.x) * 0.5 - float(_legs_anchor.x), float(_legs_cell.y) * 0.5 - float(_legs_anchor.y))
	var uo: Vector2 = Vector2(float(_cell.x) * 0.5 - float(_anchor.x), float(_cell.y) * 0.5 - float(_anchor.y)) + _hip_d
	uo.x -= float(_recoil_px())  # Run 05 C1: a shot kicks the upper body back (before the flip, so it is always against the aim)
	if flip:
		lo.x = -lo.x
		uo.x = -uo.x
	legs.flip_h = flip
	sprite.flip_h = flip
	legs.offset = lo
	sprite.offset = uo
	if cast_glow != null:
		var casting: bool = String(up_anim).begins_with("bolt_") or String(up_anim).begins_with("air_bolt_") or String(up_anim).begins_with("beam_") or _counter_ready()
		cast_glow.visible = casting and sprite.visible
		if casting:
			if cast_glow.animation != up_anim and cast_glow.sprite_frames.has_animation(up_anim):
				cast_glow.animation = up_anim
			cast_glow.pause()
			cast_glow.frame = up_fr
			cast_glow.flip_h = flip
			cast_glow.offset = uo
	_update_awaken(up_anim, up_fr, flip, uo)
	_update_weapon_tier(up_anim, up_fr, flip, uo)


## A drawing's hip in its cell (JSON "hip" by frame name).
func _hip(m: Dictionary, anims: Dictionary[StringName, Dictionary], anim: StringName, fr: int) -> Vector2:
	var names: Array = m.get("frame_names", [])
	var gi: int = int((anims.get(anim, {"first": 0}) as Dictionary)["first"]) + fr
	if gi < 0 or gi >= names.size():
		return Vector2.ZERO
	var p: Variant = (m.get("hip", {}) as Dictionary).get(String(names[gi]))
	return Vector2(float((p as Array)[0]), float((p as Array)[1])) if p is Array else Vector2.ZERO


func _aimed(anim: StringName, aim: int) -> StringName:
	return StringName("%s@%02d" % [anim, clampi(aim, 0, 15)])


## Attacks: the MoveRunner says which drawing (it owns the timing); the upper layer shows it at the latched aim right away.
func show_drawing(anim: StringName, index: int) -> void:
	var a: StringName = _aimed(anim, attack_aim)
	if not _anims.has(a) and _anims.has(anim):
		a = anim  # Night 02 A3: the parry drawings ("parry_ferrum") are not aimed, they face the way he faces
	_held = true
	_attack_anim = a if _anims.has(a) else &""
	_attack_fr = clampi(index, 0, int((_anims.get(a, {"count": 1}) as Dictionary)["count"]) - 1)
	if _attack_anim != &"" and legs != null:
		var lf: Dictionary = _legs_anims.get(_cur, _legs_anims[&"idle"])
		_show(_cur if _legs_anims.has(_cur) else &"idle", _legs_fr if _legs_fr < int(lf["count"]) else 0, _attack_anim, _attack_fr)


func release_drawing() -> void:
	_held = false
	_attack_anim = &""


## What combat needs about a move at an aim: {hit_rects: Array[Rect2] (feet origin, facing right; empty for casts), fx_angle_deg,
## fx_offset, proj_angle_deg (casts: the bolt's flight, clockwise on screen)}. Empty when the move has no aimed rig drawings.
func attack_info(anim: StringName, aim: int) -> Dictionary:
	var spec: Variant = (meta.get("animations", {}) as Dictionary).get(String(_aimed(anim, aim)))
	if not (spec is Dictionary) or not (spec as Dictionary).has("move"):
		return {}
	var rects: Array[Rect2] = []
	for r: Variant in ((spec as Dictionary).get("hit_rects", []) as Array):
		var a: Array = r as Array
		rects.append(Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3])))
	var fx: Dictionary = (spec as Dictionary).get("fx", {})
	var off: Array = fx.get("offset", [0.0, 0.0])
	return {"hit_rects": rects, "fx_angle_deg": float(fx.get("angle_deg", 0.0)), "fx_offset": Vector2(float(off[0]), float(off[1])),
		"proj_angle_deg": float((spec as Dictionary).get("proj_angle_deg", 0.0))}


func set_weapon_tier(tier: int) -> void:
	weapon_tier = clampi(tier, 1, 2)


## The dash's after-images copy the current drawing: never the 1-frame smear (its streaks would become a silhouette), the lunge instead.
func current_texture() -> Texture2D:
	if sprite == null or sprite.sprite_frames == null:
		return null
	if String(sprite.animation).begins_with("dash") and sprite.frame == 0 and sprite.sprite_frames.get_frame_count(sprite.animation) > 1:
		return sprite.sprite_frames.get_frame_texture(sprite.animation, 1)  # "dash", "dash~bow", "dash~dag", "dash~none": all keep the lunge, never the smear
	return sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)


## Night 02 light hook (Hero.set_light_material sets the material on the hero node): the legs and the upper body use their
## parent's material while a light material is set; the cast glow (hair) keeps its own, so it stays above 1.0 and unlit.
func set_light_material(mat: Material) -> void:
	var lit: bool = mat != null
	if sprite != null:
		sprite.use_parent_material = lit
	if legs != null:
		legs.use_parent_material = lit


## Night 02 A3: the counter window of a perfect parry is open: the hair rim glows gold (the same rim as the casting glow) so the player
## sees the next hit is the strong one.
func _counter_ready() -> bool:
	return hero != null and hero.combat != null and hero.combat.riposte_open()


func weapon_visible() -> bool:
	return false


func weapon_kind(_anim: StringName) -> StringName:
	return &""


func debug_state() -> Dictionary:
	return {"anim": String(_cur), "frame": _legs_fr, "upper": String(_up_anim), "upper_frame": _up_fr, "phase": snappedf(_phase, 0.01),
		"hip_d": [int(_hip_d.x), int(_hip_d.y)], "flip": sprite.flip_h if sprite != null else false, "attack": String(_attack_anim), "weapon": false, "tier": weapon_tier, "awaken": look_stage}


## Global position of a named socket on the current upper drawing (hand_r, hand_l, chest, head, hip, feet, foot_r, foot_l),
## moved with the upper layer and mirrored by facing. Unknown names fall back to the chest height in front of him.
func socket(socket_name: StringName) -> Vector2:
	var names: Array = meta.get("frame_names", [])
	var gi: int = int((_anims.get(_up_anim, {"first": 0}) as Dictionary)["first"]) + _up_fr
	if gi >= 0 and gi < names.size():
		var fr: Dictionary = (meta.get("sockets", {}) as Dictionary).get(String(names[gi]), {})
		if fr.has(String(socket_name)):
			var p: Array = fr[String(socket_name)]
			var local: Vector2 = Vector2(float(p[0]) - float(_anchor.x), float(p[1]) - float(_anchor.y)) + _hip_d
			return hero.global_position + Vector2(local.x * _face(), local.y)
	return hero.global_position + Vector2(8.0 * _face(), -28.0)
