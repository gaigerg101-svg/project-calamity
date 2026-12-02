class_name LocoFx
extends Node
## Run 06 lane B (session 3): the dust and the sounds of lane A's new locomotion drawings. A child of AccessoryFx (so of every hero). Visual and audio only: it never
## touches movement, damage or the loadout, and it reads the PixelLab body without editing it (the old rig draws its own dust, so nothing happens there).
##   skid           the drawing starts when he lets go of a run (HeroPLVisual shows the clip `skid`): a dust roll ahead of the front boot (loco_skid_dust) and the boot scrape (loco_skid)
##   run start      the clip `run_start` begins: a kick of dust thrown back from the rear boot (loco_start_dust) and the push-off step (loco_runstart)
##   double jump    Events.hero_jumped(double): a small ring of air dust under his boots (loco_dj_puff) and the air flip whoosh (loco_dj_air). With the Seraph Wings on, the wings
##                  and the feather burst are the show (AccessoryFx), so the puff stays away
##   landings       AccessoryFx (land_soft, land_hard); the rule for "hard" is lane A's (HeroPLVisual.HARD_LAND_FALL / HARD_LAND_FALL_TICKS), so the dust and the drawing agree
##   grapple        (sound only) the Leviathan Line had no sound at all: hero.grapple_phase is watched, the throw whooshes (grapple_throw), the latch cracks and the pull starts
##                  (grapple_latch, grapple_pull), letting go cloth-whooshes (grapple_release). F2 FX > GRAPPLE SOUNDS NEW (default ON)
##   rope           no rope or creak sound exists in any vetted pack: the rope poses (hang, swing) have no creak
## The sheets play through FxSpawner (scale 1, flip_h only, alpha 0/255, drawn BEHIND him: FxSpawner.BEHIND_HERO has the prefix "loco_"); the sounds come from FxSounds
## (data/fx_sounds_r6b.json maps the sheet to its sound id) and so follow F2 FX > FX SOUNDS NEW. F2 FX > LOCOMOTION FX NEW (default ON) turns the sheets and their sounds off.

const MIN_GAP_F: int = 12  ## the same effect never twice within this many ticks
const SKID_AHEAD: float = 9.0  ## px ahead of his feet: the front boot
const START_BEHIND: float = 5.0  ## px behind: the rear boot (the sheet's own pivot sits on its floor line)

static var spawned: Dictionary[StringName, int] = {}  ## sheet id -> how many (tests read it)

var hero: Hero
var _last_clip: StringName = &""
var _last_tick: Dictionary[StringName, int] = {}
var _f: int = 0
var _grapple_phase: StringName = &"none"


static func register_f2() -> void:
	register_dj_f2()
	F2Tunables.add_toggle("FX", RUN_DUST_ROW, "RUN DUST", "ON (Run 18): at full run a small kick of dust from the rear boot about every third stride (silent). OFF: none", true)
	F2Tunables.add_toggle("FX", JUMP_DUST_ROW, "JUMP DUST", "ON (Run 18): a ground jump kicks a little take-off dust (silent; a soft landing still makes none). OFF: none", true)
	F2Tunables.add_toggle("FX", &"r6b_loco_fx", "LOCOMOTION FX NEW", "ON: skid dust and scrape, run-start dust kick, double-jump air puff (pixelfx, behind him), with their sounds. OFF: none of them", true)


const DJ_BURST_ROW: StringName = &"r18b_dj_burst"


static func register_dj_f2() -> void:
	F2Tunables.add_toggle("FX", DJ_BURST_ROW, "DOUBLE JUMP AIR BURST", "ON (Run 18): the double jump pushes off the air: thin wind streaks torn down from his boots and two small puffs (pixelfx dash wind + dust puff, steel and white). OFF: the Run 06 dust ring", true)


static func register_grapple_f2() -> void:
	F2Tunables.add_toggle("FX", &"r6b_grapple_snd", "GRAPPLE SOUNDS NEW", "ON: the grapple whooshes on the throw, cracks when it latches, whooshes on the pull and on letting go (Pixel Combat files). OFF: silent, as before", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r6b_loco_fx", true)


func setup(h: Hero) -> void:
	hero = h
	name = "LocoFx"
	process_physics_priority = 102  # after the hero's tick and its visual (100) and RunTrail (101): the clip on screen is this tick's
	register_f2()
	register_grapple_f2()
	Events.hero_jumped.connect(_on_jumped)


func _exit_tree() -> void:
	if Events.hero_jumped.is_connected(_on_jumped):
		Events.hero_jumped.disconnect(_on_jumped)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	_f += 1
	_grapple_sounds()
	var vis: Object = hero.visual
	if not vis is HeroPLVisual:
		_last_clip = &""
		return
	_run_dust_tick()
	var clip: StringName = StringName(str(vis.get(&"_shown_clip")))  # the legs / full clip this tick (lane A's visual; read, never written)
	if clip == _last_clip:
		return
	var prev: StringName = _last_clip
	_last_clip = clip
	if not on() or hero.hitstop_f > 0:
		return
	if clip == &"skid" and prev != &"skid":
		var side: int = int(vis.get(&"_skid_face"))
		side = side if side != 0 else hero.facing
		_spawn(&"loco_skid_dust", hero.global_position + Vector2(SKID_AHEAD * float(side), 0.0), side)
	elif clip == &"run_start" and prev != &"run_start":
		var side2: int = hero.facing
		_spawn(&"loco_start_dust", hero.global_position + Vector2(-START_BEHIND * float(side2), 0.0), side2)


## The grapple's phases (none | throw | pull | hold | retract | release) play their sounds on each change. Read-only: lane C's Grapple is not touched.
func _grapple_sounds() -> void:
	var gp: StringName = hero.grapple_phase
	if gp == _grapple_phase:
		return
	var was: StringName = _grapple_phase
	_grapple_phase = gp
	if not F2Tunables.get_b(&"r6b_grapple_snd", true):
		return
	var tree: SceneTree = hero.get_tree()
	match gp:
		&"throw":
			SoundCues.play_id(tree, &"grapple_throw")
		&"pull":
			if was == &"throw":
				SoundCues.play_id(tree, &"grapple_latch")
			SoundCues.play_id(tree, &"grapple_pull")
		&"release":
			SoundCues.play_id(tree, &"grapple_release")


## Run 18 B (stretch, movement feel): run dust. At full run on the floor, every RUN_DUST_PX of ground a small kick of puffs is shoved back
## from the rear boot (pixelfx dash-kick, steel). Silent (no new sound). F2 FX > RUN DUST.
const RUN_DUST_ROW: StringName = &"r18b_run_dust"
const JUMP_DUST_ROW: StringName = &"r18b_jump_dust"
const RUN_DUST_PX: float = 132.0  ## about every third stride: a touch, never a trail
const RUN_DUST_SPEED_K: float = 0.92  ## of his run speed
var _run_px: float = 0.0
var _run_prev_x: float = NAN


func _run_dust_tick() -> void:
	var x: float = hero.global_position.x
	var dx: float = 0.0 if is_nan(_run_prev_x) else absf(x - _run_prev_x)
	_run_prev_x = x
	var fast: bool = hero.is_on_floor() and absf(hero.velocity.x) >= hero.tuning.run_speed_px_s * RUN_DUST_SPEED_K and hero.state != &"dash"
	if not fast or not on() or not F2Tunables.get_b(RUN_DUST_ROW, true) or dx > 24.0:
		_run_px = 0.0
		return
	_run_px += dx
	if _run_px >= RUN_DUST_PX:
		_run_px = 0.0
		var side: int = 1 if hero.velocity.x > 0.0 else -1
		_spawn(&"loco_run_dust", hero.global_position + Vector2(-START_BEHIND * float(side), 0.0), side)


## Events.hero_jumped: the air jump. Not with the wings (their flap and the feather burst are the effect). Run 18 B: a ground jump kicks a
## little take-off dust (F2 FX > JUMP DUST; silent). A soft landing still makes none (locked).
func _on_jumped(pos: Vector2, kind: StringName) -> void:
	if kind != &"double" and hero != null and is_instance_valid(hero) and on() and F2Tunables.get_b(JUMP_DUST_ROW, true) and hero.global_position.distance_to(pos) <= 64.0 and hero.fall_frame == null:
		_spawn(&"loco_jump_dust", pos, hero.facing)
		return
	if kind != &"double" or hero == null or not is_instance_valid(hero) or not on():
		return
	if hero.global_position.distance_to(pos) > 64.0 or AccessoryFx.worn(&"seraph_wings"):
		return
	if hero.last_air_jump_source != &"" and hero.last_air_jump_source != &"sigh":
		return  # Run 09 B5: an accessory's air jump has its own puff (AccessoryFx._jump_puff)
	if F2Tunables.get_b(DJ_BURST_ROW, true) and FxSpawner.has_fx(&"loco_dj_streaks"):
		_spawn(&"loco_dj_streaks", pos, hero.facing)  # Run 18 B (GG's Run 17 note): a real air burst: 1 px wind streaks torn down from his boots ...
		_spawn(&"loco_dj_puffs", pos, hero.facing)  # ... and two small round puffs where he pushed off the air (no ring, no gold specks)
		return
	_spawn(&"loco_dj_puff", pos, hero.facing)


func _spawn(id: StringName, at: Vector2, face: int) -> void:
	if not FxSpawner.has_fx(id):
		return
	if _f - int(_last_tick.get(id, -1000)) < MIN_GAP_F:
		return
	_last_tick[id] = _f
	FxSpawner.spawn_in(hero.get_tree(), id, at, face, 0.0)
	spawned[id] = int(spawned.get(id, 0)) + 1
