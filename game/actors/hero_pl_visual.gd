class_name HeroPLVisual
extends HeroVisual
## Run 05 lane A: Morcant drawn by PixelLab (F2 BODY > HERO BODY NEW, default OFF until GG says "reopen"). Visual only: never changes gameplay.
## PixelLab frames ONLY, never rig frames. Same interface as HeroVisual (hero.gd, HeroCombat, MoveRunner, DashTrail call it).
##
## Clips (data/anim/hero_pl/<clip>.json + assets/approved/hero_pl/<clip>.png, one strip per clip, written by tools/pixellab/assemble.py):
##   idle        5 drawings, held 10 ticks each, loops
##   run         the run v2 loop, 8 drawings, 3 + 2 ticks each (2.4 ticks per drawing = the planted boot moves back 4 px per tick at the Crisp
##               run speed, 240 px/s); the phase advances with the ground speed like the rig's run, so the feet do not slide
##   sword_hit1  Ferrum slash 1 (forward): 9 drawings with the holds of data/attacks/ferrum_slash_1_pl.tres (body_holds)
##   sword_hit2  Ferrum slash 2 (the rising cut): 9 drawings, ferrum_slash_2_pl.tres
##   sword_hit3  Ferrum slash 3 (the rooted finisher, overhead chop into a crouch): 9 drawings, ferrum_slash_3_pl.tres
##   sword_air   Ferrum air hit (hit 1 drawings floating 6 px), sword_up the up slash (hit 2 drawings), sword_down the down-air / pogo (hit 3 crouch drawings floating 8 px)
##   jump_rise   take-off squash (2 ticks), launch, two tucked drawings, the apex drawing (16 ticks, then the apex drawing holds)
##   jump_fall   falling, legs stretching down (7 ticks, then the last drawing holds)
##   jump_land   touch, squash, squash, rise, rise, stand (14 ticks; plays after Events.hero_landed unless the hero runs on)
##   dash        the low lunge with the coat streaming (18 ticks, then the last drawing holds; ground and air, one clip)
##   hurt        the flinch (12 ticks, holds the last drawing while he is staggered)
##   death       staggers, falls back, lies still (30 ticks, then holds lying until the respawn)
## Drawings are a pure function of physics ticks (the holds), so tapes and live play match.
##
## Sounds (A-s2, lane B fills the streams): cloth_jump on Events.hero_jumped, cloth_land on Events.hero_landed (SoundCues.play_id, silent until a stream exists);
## Events.hero_footstep(pos, foot, kind) fires on the run's contact drawings (3 and 7, the boot that comes down after a flight drawing) and on landing (kind land).
##
## States with no PixelLab clip yet HOLD the nearest PixelLab drawing, never a rig frame: respawn, mantle, drop-through, hang and the moves that have no PixelLab body yet (air hit, up slash, pogo, parry, bow, casts) hold idle on the ground and the apex
## drawing in the air. The list is in docs/reports/run05/A-s2.md.

## Run 06 A (rule 16, two body layers): `legs` (a Sprite behind `sprite`) shows a locomotion clip cut at the belt, `sprite` the upper body: the cut of
## an action clip (hit 1, 2, air, up: layer upper) or of the run itself. He runs at full speed while he swings and the legs never stop; a committed move
## (hit 3, pogo: layer full) shows one full drawing, after a plant (speed eased to 0 in 6 ticks; the legs slow down with him) when he was running.
## The cut and the hip point of every drawing: tools/pixellab/split_layers.py -> data/anim/hero_pl/layers.json + assets/approved/hero_pl/layers/.
## Run 06 A (rule 17, distance-driven feet): the run drawing follows the metres run, not the time, and the legs are shifted back inside a drawing so the
## planted boot stays on the floor (RUN_STRIDE, FOOT_LOCK). tests/r6_a1_test.gd measures the boot's slide per tick.
const CLIP_DIR: String = "res://data/anim/hero_pl/"
const LAYER_DIR: String = "res://assets/approved/hero_pl/layers/"
const LAYERS_JSON: String = "res://data/anim/hero_pl/layers.json"
const LEGS_CLIPS: Array[StringName] = [&"idle", &"run", &"jump_rise", &"jump_fall", &"jump_land", &"apex", &"run_start", &"sprint"]
const UP_CLIPS: Array[StringName] = [&"run", &"sprint", &"sword_hit1", &"sword_hit2", &"sword_hit3", &"sword_air", &"sword_up", &"run_start", &"sword_hit1_upfwd", &"sword_hit2_upfwd", &"sword_air_upfwd", &"sword_air_downfwd"]
const RUN_STRIDE: Array[float] = [9.5, 9.5, 9.5, 8.5, 9.5, 8.5, 9.5, 10.0]  ## px of ground the planted boot travels back over each run drawing (from the strip's boot x)
const UPPER_FOLLOW: float = 0.5  ## share of the legs' foot-lock shift the torso takes (1 = the whole body steps, 0 = the legs tear off the belt by up to 5 px)
const PLANT_MIN_SPEED: float = 40.0  ## px/s: a planted move that starts slower than this shows its full drawing at once
const STRIP_DIR: String = "res://assets/approved/hero_pl/"
## Run 07 A (the sword layer, rule 1; the full body, rule 2). The sword is ONE drawing pre-rotated offline (tools/pixellab/sword_layer.py: RotSprite, 32 angles, tiers 1 / 4 / 8) drawn on its own
## sprite at the hand socket every sword clip stores per drawing (`sword: [{frame, x, y, angle, front}]`, tools/pixellab/sword_socket.py). Same angle = the same pixels on every frame of every
## clip; never rotated or scaled in the game. An attack plays ONE full-body drawing per tick (no belt cut) in NEW (F2 BODY > ATTACK BODY): any clip an AttackData names in `body_clip`
## (clips are discovered in data/anim/hero_pl/, no list to edit), its `<body_clip>_run` version when he runs into it and its `<body_clip>_air` version in the air (picked at the move's start).
const SWORD_JSON: String = "res://data/anim/hero_pl/sword.json"
const NON_ACTION_CLIPS: Array[StringName] = [&"idle", &"run", &"jump_rise", &"jump_fall", &"jump_fall_old", &"jump_land", &"dash", &"dash_air", &"hurt", &"hurt_air", &"death", &"skid", &"run_start",
	&"land_hard", &"double_jump", &"apex", &"hang", &"swing", &"wall_slide", &"wall_jump", &"wall_cling", &"grapple_hang_wall", &"grapple_hang_ledge", &"sprint", &"float", &"fall_idle", &"fall_dive", &"fall_dive_hold", &"fall_flare", &"fall_drift", &"fall_tumble", &"fall_reel", &"clash", &"reach_out", &"final_blow", &"push_flail", &"push_flail_loop", &"hard_land"]  ## locomotion: never an attack's drawing (Run 12 B: + the move-state clips)
## Run 12 B: the move-state clips (R12_CONTRACTS 1). Lane A's hero.gd emits Events.hero_move_state; this table maps a state to its drawing.
## Wall clips are drawn facing right with the wall BEHIND him (slide, cling, jump: he faces away from it) or IN FRONT (the grapple wall hug).
const R13_FINALE_CLIPS: Array[StringName] = [&"fall_idle", &"fall_dive", &"fall_flare", &"fall_drift", &"fall_tumble", &"fall_reel", &"clash", &"reach_out", &"final_blow", &"push_flail", &"hard_land"]  ## Run 13 B (R13_CONTRACTS 6): lane A sets the state, this names the drawing
const R12_MOVE_CLIPS: Array[StringName] = [&"wall_slide", &"wall_jump", &"wall_cling", &"grapple_hang_wall", &"grapple_hang_ledge", &"sprint", &"float"]
const R12_FOOT_LOCK_MAX: float = 2.0  ## px: a full-body drawing moves whole, so its foot lock is kept small (a stride-sized shift would shake the torso at every drawing)
const R12_HANG_DROP_MAX: float = 28.0  ## px: a hang drawing hangs at most this far below his body so the rope fist (clip `grip`) sits on the hook
var _move_state: StringName = &""  ## Run 12 B: the last Events.hero_move_state (lane A)
var _move_t: int = 0  ## ticks since _move_state changed
var _clip_face: int = 0  ## Run 12 B: != 0 while a wall clip decides the facing (away from / toward the wall)
var _wall_face: int = 1  ## the side facing away from the last wall he touched (+1: the wall is on his left)
var _sprint_dist: float = 0.0
var _hang_dy: float = 0.0  ## px the hang drawing is lowered this tick (rope fist on the hook)
var _hang_dx: float = 0.0  ## Run 12 A: px the hang drawing is moved sideways: the wall hug's wall-side edge on the wall face, the ledge hang's fist under the hook
var _hang_edge: Dictionary = {}  ## clip -> the rightmost opaque cell column over all its drawings (facing right)
const R12_AIM_BOW: Array[StringName] = [&"bow_draw", &"bow_draw_run", &"bow_charge_full", &"bow_loose", &"bow_loose_run"]  ## the forward band of the bow: its legs run under it
const R13_AIM_BOW_UP: Array[StringName] = [&"bow_draw_upfwd", &"bow_loose_upfwd"]  ## Run 13 B (item 6): the up-forward band runs too (forward only; a back-pedal keeps the standing drawing)
const R13_AIM_BOW_DOWN: Array[StringName] = [&"bow_draw_downfwd", &"bow_loose_downfwd"]  ## and the down-forward band
## Run 21 A (P2, the bow audit; F2 BODY > R21 BOW BANDS FINISHED): the up band runs too (bow_run_aim_up, forward only), the air shots of the
## up / up-forward / down-forward bands loose in their own air drawings (before: the standing loose drawing in the air), and the up, down
## and air-forward looses have their release drawing. Always on since Run 22 (RETIRE_LIST R22-A1: the OFF side is retired).
const R21_AIM_BOW_UPBAND: Array[StringName] = [&"bow_draw_up", &"bow_loose_up"]
## Run 21 A (leftover: the charged shot): the braced full-power drawings (bow_charge_full / _air, Run 10) were drawn but never shown. Once the
## right-click charge nears full (sagitta_charge, its last data/feel.json charge_brace.lead ticks), the forward band holds them until the release.
## Always on since Run 22 (RETIRE_LIST R22-A1).
## Run 21 E (GG_WANTS A1, GG 20:53: "find the clunkiest moves ... pops, long holds, snaps ... and fix the worst"): a sword drawing whose body
## jumps from the last one (tools/r21/e_jumps.py measured every pair once: the whole-body shift that best lays one silhouette on the other)
## starts where the old body was and slides home in a few ticks: entries (standing / jumping into a swing), chains, and the recovery after
## the blow (never on a wind-up, smear or contact drawing: the blade and its arc stay where they were drawn). On the floor only sideways.
const R21E_ROW: StringName = &"r21e_smoother_moves"
const R21E_JUMPS: String = "res://data/anim/hero_pl/r21e_jumps.json"
const R21E_STEP_MIN: float = 2.0  ## px melted each tick at least ...
const R21E_STEP_MAX: float = 4.0  ## ... and at most (a 14 px entry is home in 5 ticks, before hit 1's blow on tick 6)
static var _r21e_jumps: Dictionary = {}
var _r21e_d: Vector2 = Vector2.ZERO  ## px added to the sword drawing this tick (facing right: + x = forward, + y = down)
var _r21e_last: String = ""  ## the sword drawing shown last ("clip:i"), "" when none
var _r21e_loco_a: StringName = &""  ## the movement drawing on screen last tick (clip, drawing)
var _r21e_loco_f: int = 0
var r21e_eased: int = 0  ## tests: transitions eased
var _r21e_set_f: int = -1  ## the physics frame a jump was laid (it melts from the next tick on)
## Run 22 A (GG_WANTS A1, item 1: "the running swings' foot re-plants 9-12 px, idle -> hit 1 12 px"): two more F2 BODY rows on top of R21 SMOOTHER MOVES.
##   R22 PLANT SLIDE   the boot re-plant of a running swing (the body stepped forward 8 px in one tick when the planted boot ran out of ground, and a
##                     chained swing started 9 px ahead of the last one) now slides: the drawing's held-back lag may fall at most `r22a_slide_step`
##                     px a tick (default 3: an 8 px step is 3 ticks, the boot skids forward a little instead of the body popping).
##   R22 SOFTER STRIKES  the jump INTO a smear / contact drawing (data/anim/hero_pl/r22a_strike_jumps.json, tools/r22/a_jumps.py), and any jump a lag
##                     step adds to it, is cut to at most `r22a_strike_cap` px a tick (default 4): the drawing starts that far back and melts in 2 ticks.
##                     The blade follows the drawing; the arc and the hit box are the hero's own, so the blade is at most `cap` px behind them for 1 tick.
const R22_SLIDE_ROW: StringName = &"r22a_plant_slide"
const R22_SLIDE_STEP_ROW: StringName = &"r22a_slide_step"
const R22_STRIKE_ROW: StringName = &"r22a_soft_strikes"
const R22_STRIKE_CAP_ROW: StringName = &"r22a_strike_cap"
const R22_STRIKE_JUMPS: String = "res://data/anim/hero_pl/r22a_strike_jumps.json"
const R22_CARRY_F: int = 3  ## ticks between two running swings (a chain) in which the lag of the last drawing is carried into the next
static var _r22_jumps: Dictionary = {}
var _r22_shown: float = 0.0  ## the lag shown on the last tick of a running swing (px, facing right, unrounded)
var _r22_prev: float = 0.0  ## ... the one before this physics frame
var _r22_frame: int = -100  ## the physics frame the lag was last set
var _r22_slide: float = 0.0  ## px the shown lag is above the planted lag this tick (tests, the audit)
var r22_slid: int = 0  ## tests: ticks the slide held the lag back
const R12_AIM_MAGIC_STAND: Array[StringName] = [&"magic_cast_r", &"magic_cast_l", &"magic_cast_two"]  ## forward casts with a standing body
const R12_AIM_MAGIC_RUN: Array[StringName] = [&"magic_cast_r_run", &"magic_cast_l_run"]  ## forward casts drawn running: kept running forward, back-pedal when he moves backward
const R12_AIM_FWD_PHASE0: float = 19.0  ## the run distance whose drawing the forward aim cycles start on (run drawing 2)
var _aim_src: StringName = &""  ## the attack drawing the MoveRunner asked for ...
var _aim_src_i: int = 0
var _aim_on: bool = false  ## ... replaced this tick by a run-aim drawing
var _aim_prev_x: float = 0.0
var _aim_dist: float = 0.0  ## px back-pedalled
const NOT_CLIP_FILES: Array[String] = ["layers", "upper_clips", "sword"]
const RUN_ATTACK_MIN_SPEED: float = 60.0  ## px/s: running faster than this at the move's start picks the `_run` version
## Run 18 B (Step 0, GG's Run 17 notes): a sword swing follows him between the floor and the air. A ground slash he jumps out of shows its air
## drawing at once (GROUND_TO_AIR, the same move tick mapped by time), and an air swing he lands in plays its last drawings on the floor
## (AIR_TO_GROUND, the carry) instead of snapping to idle. F2 BODY > SWING FLOOR/AIR SWAP and AIR SWING CARRY.
const SWAP_ROW: StringName = &"r18b_swing_swap"
const CARRY_ROW: StringName = &"r18b_air_carry"
const GROUND_TO_AIR: Dictionary[StringName, StringName] = {&"sword_hit1": &"sword_air_air", &"sword_hit1_run": &"sword_air_air", &"sword_hit1_upfwd": &"sword_air_upfwd",
	&"sword_hit2": &"sword_up_air", &"sword_hit2_run": &"sword_up_air", &"sword_hit2_upfwd": &"sword_up_air", &"sword_hit3": &"sword_air_air", &"sword_hit3_run": &"sword_air_air"}
const AIR_TO_GROUND: Dictionary[StringName, StringName] = {&"sword_air": &"sword_hit1", &"sword_air_air": &"sword_hit1", &"sword_air_downfwd": &"sword_hit1",
	&"sword_air_upfwd": &"sword_hit1_upfwd", &"sword_up_air": &"sword_up", &"sword_up": &"sword_up"}
const CARRY_MAX_F: int = 12  ## the carry never lasts longer than this (it is the swing's own recovery, played on the floor)
## Run 07 A (foot slide, GG: "accept a little slide, up to 1.5 px per tick"): while a running version plays, the drawing is shifted back by the ground he has covered since THAT drawing began (whole pixels,
## at most ATT_LOCK_MAX), so its planted boot stays where it touched down and the body steps forward when the next drawing comes. F2 BODY > ATTACK FOOT LOCK.
const ATT_LOCK_MAX: float = 11.0  ## Run 07 A (s3): was 9; the planted boot follows the ground for up to 11 px (3 ticks at full run speed)
const ATT_LOCK_MIN: float = -4.0  ## the body may be at most 4 px ahead of where he is when the next drawing's boot sits further back
const ATT_LOCK_STEP: float = 8.0  ## the re-plant when the ground ran out: the body steps forward this far
## Run 06 A (session 2, DATA-DRIVEN upper clips): data/anim/hero_pl/upper_clips.json lists the upper-layer action clips (casts, beams, later bow and throw); each clip's
## JSON (tools/pixellab/adopt_upper.py) has one strip per aim direction, the belt row and hip x of every drawing, the hand point of every drawing (the shot's socket)
## and `for`: the moves (AttackData.sprite_anim names) that play it, each with the holds that fit that move. A new clip needs no code here.
const UPPER_MANIFEST: String = "res://data/anim/hero_pl/upper_clips.json"
const AIM_FALLBACK: Dictionary = {  ## the aim direction -> the directions to try, closest first (a missing direction is the closest one, never a rotated sprite)
	&"fwd": [&"fwd"], &"up": [&"up", &"upfwd", &"fwd"], &"upfwd": [&"upfwd", &"up", &"fwd"], &"down": [&"down", &"downfwd", &"fwd"], &"downfwd": [&"downfwd", &"down", &"fwd"],
}
const CLIPS: Array[StringName] = [&"idle", &"run", &"sword_hit1", &"sword_hit2", &"sword_hit3", &"jump_rise", &"jump_fall", &"jump_land", &"dash", &"hurt", &"death", &"sword_air", &"sword_up", &"sword_down",
	&"skid", &"run_start", &"land_hard", &"double_jump", &"apex", &"hurt_air", &"jump_fall_old", &"hang", &"swing",
	&"sword_hit1_upfwd", &"sword_hit2_upfwd", &"sword_air_upfwd", &"sword_air_downfwd", &"sword_down_down", &"parry_ferrum", &"parry_arcanum", &"dash_slash", &"dash_air", &"parry_ferrum_r11"]  ## Run 06 A s2: the last nine are the new locomotion drawings (jump_fall is now a 4 drawing loop, jump_fall_old the Run 05 two; hang and swing are the rope)
## Run 06 A (session 2, A1 locomotion): skid when he lets go of a run, run start from a standstill, hard landing (a long fall), apex hang, a falling loop, a real double jump flip, air hurt.
## Each has an F2 BODY OLD / NEW row (default NEW); OLD gives the Run 05 drawing.
const SKID_MIN_SPEED: float = 110.0  ## px/s: braking from at least this fast plays the skid
const SKID_TICKS: int = 14
const SKID_MIN_SHOW: int = 6  ## Run 10 A: a turn shows the skid at least this many ticks before the run takes over
const START_TICKS: int = 16
const START_MAX_SPEED: float = 150.0  ## px/s: the run start plays only while he is still picking up speed
## Run 06 A (session 3, rule 17 for the run start): with F2 RUN BY DISTANCE on, the start's 8 drawings follow the ground covered, like the run. START_STRIDE = px of floor each drawing owns
## (the planted boot of drawings 3, 4, 5 moves back 7.5, 10 and 7 px across the strip; 0 to 2 are the crouch and push, 6 and 7 the lift and the contact). The clip ends when the
## strides are used up (43.5 px), or after START_MAX_TICKS if he creeps; the legs are shifted back inside a drawing (foot lock) so the planted boot stays on the floor.
const START_STRIDE: Array[float] = [2.0, 3.0, 6.0, 7.5, 10.0, 7.0, 3.0, 5.0]
const START_MAX_TICKS: int = 30
const START_MIN_TICKS: int = 3  ## Run 10 A: the run start plays at least this many ticks ...
const START_FULL_SPEED: float = 216.0  ## ... and hands over to the run as soon as he moves this fast (90% of the Crisp run speed)
var _start_t: int = 0
const START_HANDOFF_DIST: float = 28.5  ## px: the run start ends on a drawing that matches run drawing 3, so the distance-driven run carries on from there (the sum of RUN_STRIDE[0..2])
const HARD_LAND_FALL: float = 600.0  ## px/s: a landing this fast (only a fast fall, down held: the plain fall tops out at 504) squashes deep
const HARD_LAND_FALL_TICKS: int = 36  ## ... or after this many ticks of falling (a drop of about 200 px, 4 body heights); a full jump back to the same floor is a soft landing
const HARD_LAND_TICKS: int = 18
const ATTACK_CLIPS: Array[StringName] = [&"sword_hit1", &"sword_hit2", &"sword_hit3", &"sword_air", &"sword_up", &"sword_down"]  ## the clips a move can ask for (HeroCombat / MoveRunner)
## Run 06 A (session 3): moves that ask for a full drawing by their fallback / sprite_anim name: the parry (guard, deflect, catch hold, recovery: 7 drawings, the move's drawing_map picks them;
## Ferrum's is the hit 2 body with the blade raised, Arcanum's a bare-handed guard from take s2_parry_a) and the RMB dash slash (2 lunge drawings). F2 BODY > PARRY + DASH SLASH.
const BODY_MOVE_CLIPS: Array[StringName] = [&"parry_ferrum", &"parry_arcanum", &"dash_slash", &"parry_ferrum_r11", &"bow_parry", &"dash_slash_r11"]  # Run 11 A6: + the new sword guard
const RUN_CONTACT_DRAWINGS: Dictionary[int, int] = {3: 0, 7: 1}  ## run drawing -> foot: the boot that comes down after a flight drawing (2 and 6)
const CLOTH_LAND_MIN_SPEED: float = 140.0  ## px/s: a slower landing (a step off a stair) makes no cloth sound
const LAND_CAP_TICKS: int = 14
const RUN_MIN_VX: float = 12.0  ## px/s: slower than this on the ground is standing
const RISE_VY: float = -40.0  ## px/s: moving up faster than this is the rise
const SOCKETS: Dictionary[StringName, Vector2] = {
	&"chest": Vector2(8.0, -28.0), &"head": Vector2(6.0, -42.0), &"hip": Vector2(2.0, -20.0), &"feet": Vector2(0.0, 0.0),
	&"hand_r": Vector2(16.0, -28.0), &"hand_l": Vector2(10.0, -26.0), &"weapon_tip": Vector2(44.0, -27.0), &"weapon_base": Vector2(18.0, -27.0),
	&"foot_r": Vector2(6.0, 0.0), &"foot_l": Vector2(-6.0, 0.0),
}

var _clips: Dictionary[StringName, Dictionary] = {}  ## animation -> {cell: Vector2i, anchor: Vector2i}
var _loaded: bool = false
var legs: AnimatedSprite2D  ## Run 06 A: the legs layer (behind `sprite`), visible while the body is split
var _layer_rows: Dictionary = {}  ## "<clip>_legs" | "<clip>_up" | "hold_apex_legs" -> Array of {belt_y, hip_x}
var _lclips: Dictionary[StringName, Dictionary] = {}  ## legs animation -> {cell, anchor}
var _split: bool = false  ## legs + upper on screen
var _att_layered: bool = false  ## the held attack drawing is an upper cut (the legs run on)
var _stepped: int = -1  ## physics frame of the last locomotion step (hero.gd steps us outside attacks; _physics_process covers attacks)
var _loco_fr: int = 0  ## the locomotion drawing (frame of _cur) of the last step
var _prev_x: float = 0.0
var _run_dist: float = 0.0  ## px run since the run began: the run drawing is a function of it
var _run_k: int = 0
var _foot_dx: float = 0.0  ## px the legs are shifted back inside the current run drawing so the planted boot stays on the floor (facing right)
var _acts: Dictionary = {}  ## move drawing name (sprite_anim) or clip id -> {clip, dirs: Array[StringName], fixed: StringName, tips: {dir: [[x, y]]}, release}
var _act_tips: Dictionary = {}  ## "<clip>@<dir>" -> Array of [x, y]: the hand point of every drawing, cell px
var _upper_d: Vector2 = Vector2.ZERO  ## px the upper cut is shifted onto the legs this tick (facing right): _apply_offset sets it, the hand sockets read it
var _dj_active: bool = false  ## a double jump flip is on (until the flip has played and he falls, or he lands)
var _dj_t: int = 0
var _land_hard: bool = false
var _fall_t: int = 0  ## ticks spent falling since the last rise or landing
var _hurt_air: bool = false  ## the hit that is on screen landed while he was in the air (a hit on the ground knocks him up, but it stays a flinch)
var _was_hurt: bool = false
var _floor_prev: bool = true
var _skid_left: int = 0
var _skid_face: int = 1
var _start_left: int = 0
var _rs_dist: float = 0.0  ## px run since the run start began (Run 06 A s3): the start's drawing is a function of it
var _start_pending: bool = false  ## the run start just ended: the run begins at START_HANDOFF_DIST
var _run_dist_start: float = 0.0
var _ge_prev_speed: float = 0.0
var _prev_clip: StringName = &""  ## the clip of the previous locomotion tick (idle, run, ...)
var _rise_restart: int = 0  ## 1: start jump_rise from its first drawing on the next tick, 2: from the launch drawing (double jump)
var sword: Sprite2D  ## Run 07 A: the sword layer (a cell of the pre-rotated sheet at the hand socket)
var _sword_keys: Dictionary[StringName, Array] = {}  ## clip -> [{frame, x, y, angle, front}] (the hand socket of every drawing)
var _sword_sheets: Dictionary[int, Texture2D] = {}  ## tier (1, 4, 8) -> the 32 cell sheet
var _sword_info: Dictionary = {}  ## data/anim/hero_pl/sword.json
var _sword_shown: bool = false
var _sword_front: bool = true
var _sword_pose: Dictionary = {}
var _r18_air_t: int = 0  ## Run 18 B: ticks off the floor (a ground slash swaps to its air drawing after a jump)
var _last_move_f: int = -1  ## the move tick of the last attack drawing shown
var _carry_clip: StringName = &""  ## Run 18 B: the air swing's ground drawing playing out after a landing ("" = none)
var _carry_t: int = 0
var _carry_left: int = 0
var carries_total: int = 0  ## tests
var swaps_total: int = 0  ## tests
var _bow_full_at: int = -1  ## Run 09 A3: physics frame the draw reached full charge (-1: not there)
const BOW_FLASH_F: int = 8  ## Run 09 A3: ticks of the white rim on the bow when the charge is full
var bow_layer: BowLayer = null  ## Run 09 A1: the bow, its arrow and the bow-hand fist (game/actors/bow_layer.gd)
var _att_ver: StringName = &""  ## the clip version latched at the move's start (the standing clip, `_run` or `_air`)
var _att_lag: float = 0.0  ## px the running version's drawing is shifted back this tick (facing right; the planted boot stays on the floor)
var _att_lock_idx: int = -1
var _att_lock_x: float = 0.0
var _att_plant_on: bool = false  ## Run 07 A (s3): a boot is planted for this move
var _att_plant_p: float = 0.0  ## its forward coordinate in the world
var _plant_cache: Dictionary = {}  ## "anim:frame" -> the planted boot's x in the drawing (facing right)
## Run 10 A (item 1, GG: "movement still feels a little choppy and clunky"): the TRANSITION EASE. tools/pixellab/pops/ measured every tick of 16 movement
## tapes: 54 ticks where the body's centroid jumped more than 6 px, almost all where one locomotion clip hands over to another (run -> skid 7-13 px,
## skid -> idle 14 px, a running swing back into the run 27 px, run start -> idle 7 px, the jump into the apex 7 px). On such a change the new
## drawing starts where the old one was (an offset, whole pixels, never a scale) and the offset melts away at EASE_RATE per tick (at most
## EASE_STEP px a tick), so the body moves at most a few px a tick more than the hero. Locomotion drawings only: an attack drawing is never
## shifted (its sword, bow and arc follow the drawing exactly); the release of an attack eases from where its drawing was. Up / down only in the
## air (on the floor the boots stay on the floor). F2 BODY > TRANSITION EASE.
const LAND_INTO_RUN_FROM: Array[StringName] = [&"jump_fall", &"jump_fall_old", &"apex", &"hold_apex", &"jump_rise", &"double_jump", &"dash", &"dash_air", &"jump_land", &"land_hard", &"hurt", &"hurt_air"]
## Run 10 A (item 5): the specials' running versions stride at PixelLab's own pace over long holds (4-9 ticks a drawing), so the foot lock
## would re-plant inside them every few ticks (measured: 5-11 pops a special). They run with the hero (the legs stride, nothing locks).
const NO_LOCK_RUN: Array[StringName] = [&"parry_ferrum_r11_run", &"parry_arcanum_run", &"bow_parry_run"]  # Run 25 A: the magic and bow running guards  ## (empty since the 16-drawing versions: their 1-3 tick holds let the lock hold the boot)
## Run 24 A: the guard's running version is a 4-pose stride held 4-5 ticks a pose (a run cycle's own cadence): it moves with him like the run
## does; the foot lock on 5-tick holds made a 30 Hz judder (0 / 6 px a tick).
const ATT_LOCK_MAX_SOFT: float = 7.0  ## Run 10 A: the specials' 16-drawing running versions re-plant sooner and step less (steps of 8 px read as pops)
const ATT_LOCK_STEP_SOFT: float = 5.0
var _att_soft: bool = false
const ENTRY_LEAD: float = 12.0  ## px: how far ahead of its planted boot a running swing's first drawing may start (the ease of an attack's entry)
var _att_lock_lo: float = -4.0  ## the lowest lag before the boot re-plants (below ATT_LOCK_MIN only while the entry lead is used up)
const EASE_MIN: float = 3.0  ## px: a smaller centroid change is left alone
const EASE_MAX: float = 28.0  ## px: the largest offset a change may start with (a running swing hands back to the run up to 27 px behind)
const EASE_RATE: float = 0.4  ## share of the offset removed each tick
const EASE_STEP_RUN: float = 2.0  ## px: on the run (whose foot lock already steps the body up to 6 px) the offset melts slower
const EASE_STEP: float = 3.0  ## px: at most this much each tick (with the run's own foot-lock step the body stays under the 6 px pop line)
## Run 23 A (item 1, the air dash snap 9 px, jump_rise -> dash_air:0): the centroid ease seated the flat flying body 7 px below the upright one,
## which is itself the snap the audit sees (best overlay 9 px). These air entries start with this offset (facing right, px) instead: the
## drawings' own overlay (tools/r23/a_pairshift.py) is a smaller step than the centroid seat.
const R23_AIR_ENTRY: Dictionary[String, Vector2] = {"dash_air:0": Vector2(0.0, 0.0)}
var _ease: Vector2 = Vector2.ZERO  ## px added to the body drawing this tick (facing right: + x = forward, + y = down)
var _ease_fkey: String = ""  ## Run 22 A: "clip:drawing" on screen last tick
var _ease_key: String = ""  ## the clips on screen last tick
var _ease_c: Vector2 = Vector2.INF  ## the body's visible centroid last tick (hero-local, facing right)
var _ease_face: int = 0
var _ease_lfr: int = -1  ## the legs drawing last tick (the run steps on a change)
var _ease_frame: int = -1
var _cent_cache: Dictionary = {}  ## "<frames id>|<anim>|<frame>" -> [sum x, sum y, opaque px, w, h]


## Run 06 A: the F2 rows of the body (OLD / NEW, defaults NEW). BODY LAYERS: legs + upper (NEW) or one full drawing per tick (OLD, Run 05).
## RUN BY DISTANCE and FOOT LOCK: the run drawing follows the ground covered and the planted boot stays on the floor (NEW) or the Run 05 timing (OLD).
## AIM ONLY WHEN AIMED lives in HeroCombat (Aim.when_aimed()): the hero faces where he moves; an attack press goes toward the mouse.
## Run 15 C: the fall clips with a rim light (tools/r15/fall_polish.py: recolour only, the silhouette and the doll's masks unchanged). They live in their
## own folder (assets/approved/ is GG's approved set); always on since Run 22 (RETIRE_LIST R22-A6: F2 HERO > FALL RIM LIGHT and its OFF side are retired).
const FALL_RIM_DIR: String = "res://assets/hero_fall_r15/"
const FALL_RIM_CLIPS: Array[StringName] = [&"fall_idle", &"fall_dive", &"fall_dive_hold", &"fall_flare", &"fall_drift", &"fall_tumble", &"fall_reel"]


## Run 28 F: the empty-handed kit's strips (unarmed_*: punch, punch, kick, air kick) live in their own folder, like the fall's rim clips.
const UNARMED_DIR: String = "res://assets/hero/unarmed/"


## The strip a clip is drawn from.
static func strip_path(clip: StringName) -> String:
	if FALL_RIM_CLIPS.has(clip) and ResourceLoader.exists(FALL_RIM_DIR + "%s.png" % clip):
		return FALL_RIM_DIR + "%s.png" % clip
	if String(clip).begins_with("unarmed_") and ResourceLoader.exists(UNARMED_DIR + "%s.png" % clip):
		return UNARMED_DIR + "%s.png" % clip
	return STRIP_DIR + "%s.png" % clip


static func register_f2() -> void:
	F2Tunables.add_toggle("BODY", &"r6a_layers", "BODY LAYERS", "NEW: legs and upper body are two layers, so he runs, jumps and falls at full speed under a swing and a committed move plants with the legs slowing down. OLD: one full drawing per tick (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r6a_run_dist", "RUN BY DISTANCE", "NEW: the run drawing follows the ground covered, not the time. OLD: by time (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r6a_room_light", "ROOM LIGHT ON HIM", "NEW: in the lit rooms the room's character light (key and rim) falls on both body layers, as on the old rig. OFF: he is drawn unlit (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r6a_skid", "SKID / TURN", "NEW: letting go of a run plays a drawn skid (the front boot slides, he leans back, then stands). OLD: the run drawing until he stops", true)
	F2Tunables.add_toggle("BODY", &"r6a_runstart", "RUN START", "NEW: leaving a standstill plays 8 drawings (lean, push, first strides) before the run. OLD: the run from its first drawing", true)
	F2Tunables.add_toggle("BODY", &"r6a_landhard", "HARD LAND", "NEW: a long fall lands in a deep crouch (18 ticks). OLD: the soft landing for every fall", true)
	F2Tunables.add_toggle("BODY", &"r6a_apex", "APEX + FALL LOOP", "NEW: a drawn apex hang (the tuck opens, arms drift out) and a 4 drawing falling loop with the coat flapping. OLD: the Run 05 two fall drawings", true)
	F2Tunables.add_toggle("BODY", SWAP_ROW, "SWING FLOOR/AIR SWAP", "ON (Run 18): a sword slash he jumps out of shows its air drawing at once (and an air drawing that reaches the floor its ground one). OFF: the drawing picked when the swing began stays", true)
	F2Tunables.add_toggle("BODY", CARRY_ROW, "AIR SWING CARRY", "ON (Run 18): a sword air swing he lands in finishes on the floor (its blow still lands, its ground drawing shows, he runs freely under it, its cancel frame as before). OFF: it ends the moment he lands (Run 05 M4) and snaps to idle", true)
	F2Tunables.add_toggle("BODY", &"r6a_dj", "DOUBLE JUMP FLIP", "NEW: the air jump is a tucked somersault (7 drawings). OLD: the jump rise drawings again", true)
	F2Tunables.add_toggle("BODY", &"r6a_hurtair", "AIR HURT", "NEW: a hit in the air throws him back horizontally (6 drawings). OLD: the standing flinch", true)
	F2Tunables.add_toggle("BODY", &"r6a_grapple", "ROPE POSES", "NEW: pulled in on the grapple he leans toward the anchor, hanging or swinging on it he dangles from one raised arm. OLD: the run / air drawing", true)
	F2Tunables.add_toggle("BODY", &"r6a_sword_dirs", "SWORD DIRECTIONS", "NEW: the sword hits aimed up-forward (ground and air), down-forward (air) and the down-air pogo have their own drawings (the PixelLab hit with the blade re-aimed to 45 degrees or straight down, baked offline). OLD: the forward drawing and a tilted arc (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r6a_parry", "PARRY + DASH SLASH", "NEW: the parry has its own drawings (Ferrum: the blade comes up in a guard, snaps up on the catch; Arcanum: a bare-handed guard) and he plants while he guards; the RMB dash slash shows a lunge. OLD: he keeps his running / falling drawing under them (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r11a_run_specials", "RUN SPECIALS R11", "ON (Run 11): the running specials whose legs keep the run's pace (a full stride cycle over the move; less boot slide). OFF: the Run 10 running drawings", true)
	F2Tunables.add_toggle("BODY", &"r6a_parry_plant", "PARRY PLANTS HIM", "ON: the parry plants his feet (speed eases to 0 in 6 ticks, Run 06 rule 16). OFF: a parry keeps his speed, as GG asked on Day 01 (\"do not let any attack stop momentum\"); GG to confirm", false)
	F2Tunables.add_toggle("BODY", HOOK_ROW, "HOOK THROW", "ON (Run 16): firing the grapple flings his arm out along the throw for 12 ticks (a tick of wind-up, the throw, the arm bending back in) (standing, running or in the air, aimed with the hook), then he is back in his run, jump or fall. OFF: no pose (Run 15)", true)
	F2Tunables.add_toggle("BODY", &"r12b_moves", "R12 MOVE DRAWINGS", "ON (Run 12): wall slide / cling / wall jump, a real wall hug and a two-handed ledge hang on the grapple, the sprint and the float have their own drawings. OFF: the Run 11 drawings (fall, apex, the one-arm hang)", true)
	F2Tunables.add_toggle("BODY", &"r12b_run_aim", "R12 FIRING WHILE MOVING", "ON (Run 12): holding the bow or casting on the move, his legs keep running under the aiming body, and moving backward he back-pedals (drawings follow the ground covered). OFF: the Run 11 frozen stride / standing drawing", true)
	F2Tunables.add_toggle("BODY", R21E_ROW, "R21 SMOOTHER MOVES", "ON (Run 21): a sword swing that starts from a stand or a jump, a combo chain and the recovery after each blow start where your body was and slide home in a few ticks (hit 3's lunge back to standing, hit 2's recovery, standing into hit 1): no body pop. OFF: Run 20 (the drawings snap)", true)
	F2Tunables.add_toggle("BODY", R22_SLIDE_ROW, "R22 PLANT SLIDE", "ON (Run 22, GG: the running swings still pop): when the planted boot of a running sword swing runs out of ground, or a chained swing starts, the body slides to its new place over about 3 ticks (the boot skids forward a little) instead of stepping 8-12 px in one tick. OFF: Run 21 (one big step)", true)
	F2Tunables.add_number("BODY", R22_SLIDE_STEP_ROW, "R22 SLIDE STEP (PX/TICK)", "how many px a running swing's held-back body may move forward in one tick when it re-plants (3: an 8 px step takes 3 ticks; 8 = Run 21's step)", 1.0, 12.0, 0.5, 3.0)
	F2Tunables.add_toggle("BODY", R22_STRIKE_ROW, "R22 SOFTER STRIKES", "ON (Run 22): the lunge into a sword blow's smear / contact drawing (hit 2 and 3 standing, the running swings) and a swing's entry from a stand are cut to a few px a tick: the drawing starts a little behind and melts home in 2-3 ticks. OFF: Run 21 (the body lunges 7-10 px in one tick)", true)
	F2Tunables.add_number("BODY", R22_STRIKE_CAP_ROW, "R22 STRIKE LUNGE CAP (PX)", "the most the body may move in one tick into a blow (4; Run 21 allowed 7-10)", 2.0, 12.0, 1.0, 4.0)
	F2Tunables.add_toggle("BODY", PaperDoll.OFF_GOLD_ROW, "R22 GEAR OFF GOLD", "ON (Run 22, the critic: gold means parry only): the Ember Greaves are dyed soul-ink blue with a pale sole instead of ember orange (the Seraph Wings are dusk violet already) and the grapple's latch burst is steel and white, not Ichor gold. The boots take effect when you put them on. OFF: Run 21 (orange boots, gold latch)", true)
	F2Tunables.add_toggle("BODY", WingPose.BEAT_ROW, "R22 WING BEAT ALIVE", "ON (Run 22, GG: the wings should look alive): in flight the beat has a quick down-stroke and a slow recovery (not five even drawings) and the wings dip 1 px at the bottom of the stroke and lift 1 px at the top. OFF: Run 21 (an even beat)", true)
	F2Tunables.add_toggle("BODY", WingPose.ALIVE_ROW, "R21 GEAR ALIVE", "ON (Run 21): Seraph Wings follow your motion (swept back on a dash, raised on the rise, spread at the top and on the fall, folding down after a landing, trailing your body by a pixel) and the boot dye (Ember Greaves and the other boots) covers every boot on every drawing. OFF: Run 20 (the wings folded unless they beat or glide; some drawings kept one brown boot)", true)
	F2Tunables.add_toggle("BODY", &"r12b_dash_slash", "R12 DASH SLASH", "ON (Run 12): the redone dash slash (a deep coil, one long lunge, back up into the run). OFF: the Run 07 drawings", true)
	F2Tunables.add_toggle("BODY", &"r6a_dashair", "AIR DASH BODY", "NEW: an air dash is a flat flying drawing (body level, arm forward, coat streaming back; 4 drawings, 12 ticks). OLD: the ground dash lunge in the air (Run 05)", true)
	F2Tunables.add_toggle("BODY", &"r7a_attack_body", "ATTACK BODY", "NEW: every sword attack is ONE full-body drawing per tick (no cut at the belt), the sword is its own layer (same blade on every drawing), running and air versions are picked at the move's start. OLD: the Run 06 upper body over the running legs, the blade painted into the drawing", true)
	F2Tunables.add_toggle("BODY", &"r7a_keep_momentum", "ATTACK KEEPS MOMENTUM", "ON (GG, 9 Nov): a sword hit on the ground never slows or stops him: full run speed through the swing, hit 3 does not plant. OFF: the Run 07 A1 behaviour (his speed eases to 70% on the active frames of a running swing, hit 3 plants his feet)", true)
	F2Tunables.add_toggle("BODY", &"r7a_attack_lock", "ATTACK FOOT LOCK", "NEW: while he runs into a sword swing the drawing is held back by the ground he has covered since it began (at most 9 px), so the planted boot stays on the floor and the body steps forward on the next drawing: less foot slide. OFF: the drawing glides with him", true)
	F2Tunables.add_toggle("BODY", &"r10a_ease", "TRANSITION EASE", "NEW (Run 10): when one movement drawing hands over to another (run to skid, skid to stand, a running swing back into the run, a jump into the apex) the new drawing starts where the old one was and slides into place over a few ticks: no body pop. OFF: the drawings snap (Run 09)", true)
	F2Tunables.add_toggle("BODY", &"r6a_foot_lock", "FOOT LOCK", "NEW: inside a run drawing the legs are shifted back so the planted boot stays on the floor. OFF: the boot slides", true)


func setup(h: Hero, s: AnimatedSprite2D, _strip: Texture2D, _strip_meta: String, _matid_strip: Texture2D) -> void:
	register_f2()
	hero = h
	sprite = s
	# self-contained: main may call setup() on a hero that already ran (F2 swaps the body live), after the old visual's nodes were freed
	_clips.clear()
	_anims.clear()
	_held = false
	_mode = &""
	_land_until = -1
	_rise_restart = 0
	_ticks = 0
	_split = false
	_att_layered = false
	_stepped = -1
	_run_dist = 0.0
	_run_k = 0
	_foot_dx = 0.0
	_dj_active = false
	_land_hard = false
	_fall_t = 0
	_hurt_air = false
	_was_hurt = false
	_floor_prev = true
	_skid_left = 0
	_start_left = 0
	_start_pending = false
	_run_dist_start = 0.0
	_ge_prev_speed = 0.0
	_prev_clip = &""
	_layer_rows.clear()
	_lclips.clear()
	_acts.clear()
	_act_tips.clear()
	_upper_d = Vector2.ZERO
	_sword_keys.clear()
	_att_ver = &""
	_ease = Vector2.ZERO
	_ease_key = ""
	_ease_c = Vector2.INF
	_ease_frame = -1
	_sword_shown = false
	_sword_pose = {}
	# R58F begin
	var sf: SpriteFrames = null
	var anims: Dictionary = {}
	if r58f_cache_on and not _r58f_bundle.is_empty():  # Run 58 F: the body's frames as the first hero of this run built them (read only after the build)
		sf = _r58f_bundle["sf"] as SpriteFrames
		anims = (_r58f_bundle["anims"] as Dictionary).duplicate(true)
		_clips.assign((_r58f_bundle["clips"] as Dictionary).duplicate(true))
		_anims.assign((_r58f_bundle["anims_t"] as Dictionary).duplicate(true))
		_sword_keys.assign((_r58f_bundle["sword_keys"] as Dictionary).duplicate(true))
		_layer_rows = (_r58f_bundle["layer_rows"] as Dictionary).duplicate(true)
		_lclips.assign((_r58f_bundle["lclips"] as Dictionary).duplicate(true))
		_act_tips = (_r58f_bundle["act_tips"] as Dictionary).duplicate(true)
		_acts = (_r58f_bundle["acts"] as Dictionary).duplicate(true)
		_r58f_hits += 1
		if _r58f_bundle["legs_sf"] != null:
			_r58f_legs_node(_r58f_bundle["legs_sf"] as SpriteFrames)
	else:
		sf = SpriteFrames.new()
		sf.remove_animation(&"default")
		var clip_list: Array[StringName] = CLIPS.duplicate()
		clip_list.append_array(_discover_clips())  # Run 07 A: any clip an AttackData names in body_clip (no hard-coded list)
		for clip: StringName in clip_list:
			var info: Dictionary = _read_json(CLIP_DIR + "%s.json" % clip)
			var tex: Texture2D = load(strip_path(clip)) as Texture2D
			if info.is_empty() or tex == null:
				push_error("HeroPLVisual: missing clip %s (python tools/pixellab/assemble.py tools/pixellab/recipes/%s.json)" % [clip, clip])
				continue
			var cell: Array = info["cell"]
			var anchor: Array = info["anchor"]
			_register(sf, clip, tex, Vector2i(int(cell[0]), int(cell[1])), Vector2i(int(anchor[0]), int(anchor[1])), PackedInt32Array(info["holds"] as Array), bool(info.get("loop", false)), anims)
			if info.has("sword") and not (info["sword"] as Array).is_empty():
				_sword_keys[clip] = info["sword"] as Array
		if _clips.has(&"jump_rise"):
			var jc: Dictionary = _clips[&"jump_rise"]
			var jtex: Texture2D = load(STRIP_DIR + "jump_rise.png") as Texture2D
			_register_hold(sf, &"hold_apex", jtex, jc["cell"] as Vector2i, jc["anchor"] as Vector2i, int((_anims[&"jump_rise"] as Dictionary)["count"]) - 1)
		_build_layers(sf)
		_build_actions(sf, anims)
		if r58f_cache_on:
			_r58f_bundle = {"sf": sf, "legs_sf": legs.sprite_frames if legs != null else null, "anims": anims.duplicate(true), "clips": _clips.duplicate(true),
				"anims_t": _anims.duplicate(true), "sword_keys": _sword_keys.duplicate(true), "layer_rows": _layer_rows.duplicate(true), "lclips": _lclips.duplicate(true),
				"act_tips": _act_tips.duplicate(true), "acts": _acts.duplicate(true)}
	# R58F end
	_build_sword()
	if bow_layer != null:
		bow_layer.free_nodes()
	bow_layer = BowLayer.new()
	bow_layer.build(sprite)
	_build_sword_sparks()
	meta ={"animations": anims, "frame_names": [], "schema": "hero_pl"}
	sprite.sprite_frames = sf
	if F2Tunables.get_b(&"r10a_ease", true) and sprite.get_parent() != null:  # Run 10 A: every body sheet on the GPU before the first run / jump / skid (lane B: a 20-55 ms hitch)
		var sets: Array[SpriteFrames] = [sf]
		if legs != null and legs.sprite_frames != null:
			sets.append(legs.sprite_frames)
		var extra: Array[Texture2D] = []
		for t: Texture2D in _sword_sheets.values():
			extra.append(t)
		HeroWarmup.attach(sprite.get_parent(), sets, extra)
	sprite.material = null
	sprite.centered = true
	sprite.stop()
	_loaded = _clips.has(&"idle")
	process_physics_priority = 100
	if not Events.hero_jumped.is_connected(_pl_on_jumped):
		Events.hero_jumped.connect(_pl_on_jumped)
	if not Events.hero_landed.is_connected(_pl_on_landed):
		Events.hero_landed.connect(_pl_on_landed)
	if not Events.hero_died.is_connected(_pl_on_died):
		Events.hero_died.connect(_pl_on_died)
	if not Events.hero_respawned.is_connected(_pl_on_respawned):
		Events.hero_respawned.connect(_pl_on_respawned)
	if not Events.hero_move_state.is_connected(_pl_on_move_state):
		Events.hero_move_state.connect(_pl_on_move_state)
	if not Events.hook_fired.is_connected(_pl_on_hook_fired):
		Events.hook_fired.connect(_pl_on_hook_fired)
	_hook_left = 0
	_move_state = &""
	_clip_face = 0
	_hang_dy = 0.0
	Bridge.watch(self)
	_cur = &""
	_prev_x = hero.global_position.x if hero != null else 0.0
	_play(&"idle")
	_show_loco(&"idle", 0)


# R58F begin
## Run 58 F (lane F item 1, the lead's yes at 10:17): the hero's build at every room's cut (~85 ms of the 200-300 ms cut frame). The body's
## SpriteFrames (body and legs) and the tables built with them are made once per run by the first hero and shared by every later one (nothing
## changes a frame after the build); each hero gets its own copy of the tables. Same clips, names, frame counts, holds and sheets
## (tests/r58_f_hero_cache_test.gd compares a fresh build with the cached one). `r58f_cache_on = false`: every hero builds its own, as before.
static var r58f_cache_on: bool = true
static var _r58f_bundle: Dictionary = {}
static var _r58f_hits: int = 0  ## tests: setups served from the cache
static var _r58f_discovered: Array[StringName] = []  ## _discover_clips' answer (the folder's files do not change in a run)
static var _r58f_discovered_ok: bool = false
static var _r58f_sheets: Dictionary = {}  ## the sword's tier sheets held for the run (each new hero loaded them again: they died with the last one)


static func r58f_forget() -> void:
	_r58f_bundle = {}
	_r58f_hits = 0
	_r58f_discovered.clear()
	_r58f_discovered_ok = false


## The legs layer's node exactly as _build_layers makes it, on the shared legs frames.
func _r58f_legs_node(legs_sf: SpriteFrames) -> void:
	legs = AnimatedSprite2D.new()
	legs.name = "BodyLegs"
	legs.centered = true
	legs.texture_filter = sprite.texture_filter
	legs.sprite_frames = legs_sf
	legs.visible = false
	legs.stop()
	sprite.get_parent().add_child(legs)
	sprite.get_parent().move_child(legs, sprite.get_index())  # behind the upper body
# R58F end


## Run 24 B (the joins: every new hero, i.e. every room change, parsed ~180 clip files twice: ~250 ms): parsed once per path, a deep copy
## handed out (nothing a caller changes reaches the cache).
static var _file_json_cache: Dictionary = {}


func _read_json(path: String) -> Dictionary:
	if _file_json_cache.has(path):
		return (_file_json_cache[path] as Dictionary).duplicate(true)
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var d: Dictionary = v as Dictionary if v is Dictionary else {}
	_file_json_cache[path] = d
	return d.duplicate(true)


## Run 07 A: the full-body clips in data/anim/hero_pl/ that are not in CLIPS (a new sword clip, lane B's magic clips and every `_run` / `_air` version): a JSON with a cell, an anchor and holds
## (no `dirs`: those are the upper-layer clips of upper_clips.json) and its strip. Sorted, so the order is the same on every machine.
func _discover_clips() -> Array[StringName]:
	# R58F begin
	if r58f_cache_on and _r58f_discovered_ok:
		return _r58f_discovered.duplicate()
	# R58F end
	var out: Array[StringName] = []
	var files: PackedStringArray = DirAccess.get_files_at(CLIP_DIR)
	var names: Array[String] = []
	for f: String in files:
		if f.ends_with(".json"):
			names.append(f.get_basename())
	names.sort()
	for n: String in names:
		if NOT_CLIP_FILES.has(n) or CLIPS.has(StringName(n)):
			continue
		var info: Dictionary = _read_json(CLIP_DIR + "%s.json" % n)
		if info.has("cell") and info.has("anchor") and info.has("holds") and not info.has("dirs") and ResourceLoader.exists(strip_path(StringName(n))):  # Run 28 F: strip_path (the unarmed folder too)
			out.append(StringName(n))
	# R58F begin
	if r58f_cache_on:
		_r58f_discovered = out.duplicate()
		_r58f_discovered_ok = true
	# R58F end
	return out


## Run 07 A: the sword layer: one Sprite2D beside the body (a child of the same node), a cell of sheet sword_t<tier>.png chosen by angle, never rotated or scaled.
func _build_sword() -> void:
	_sword_info = _read_json(SWORD_JSON)
	_sword_sheets.clear()
	if sword != null and is_instance_valid(sword):
		sword.queue_free()
	sword = null
	if _sword_info.is_empty() or sprite == null:
		return
	for tk: Variant in (_sword_info.get("tiers", {}) as Dictionary).keys():
		var t: Dictionary = (_sword_info["tiers"] as Dictionary)[tk] as Dictionary
		var tex: Texture2D = load(STRIP_DIR + String(t["sheet"])) as Texture2D
		if tex != null:
			_sword_sheets[int(String(tk))] = tex
			_r58f_sheets[tex.resource_path] = tex  # R58F: held for the run (the next hero's load() finds it cached)
	if _sword_sheets.is_empty():
		return
	sword = Sprite2D.new()
	sword.name = "BodySword"
	sword.centered = false
	sword.region_enabled = true
	sword.texture_filter = sprite.texture_filter
	sword.visible = false
	sprite.get_parent().add_child(sword)
	sprite.get_parent().move_child(sword, sprite.get_index() + 1)


## Run 24 B (the joins: every new hero, i.e. every room change, made ~1,500 AtlasTextures again): one AtlasTexture per sheet and cell, made
## once and shared (nothing changes a body frame after it is made).
static var _atlas_cache: Dictionary = {}


static func _atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	var key: String = "%d|%d|%d|%d|%d" % [tex.get_instance_id(), int(region.position.x), int(region.position.y), int(region.size.x), int(region.size.y)]
	var at: AtlasTexture = _atlas_cache.get(key, null) as AtlasTexture
	if at == null:
		at = AtlasTexture.new()
		at.atlas = tex
		at.region = region
		_atlas_cache[key] = at
	return at


func _register(sf: SpriteFrames, clip: StringName, tex: Texture2D, cell: Vector2i, anchor: Vector2i, holds: PackedInt32Array, loop: bool, anims: Dictionary) -> void:
	sf.add_animation(clip)
	sf.set_animation_speed(clip, 1.0)
	sf.set_animation_loop(clip, false)
	for i: int in holds.size():
		sf.add_frame(clip, _atlas(tex, Rect2(i * cell.x, 0, cell.x, cell.y)))
	var t2f: PackedInt32Array = PackedInt32Array()
	for i: int in holds.size():
		for _k: int in holds[i]:
			t2f.append(i)
	_anims[clip] = {"first": 0, "count": holds.size(), "t2f": t2f, "ticks": t2f.size(), "loop": loop}
	_clips[clip] = {"cell": cell, "anchor": anchor}
	anims[String(clip)] = {"tick_to_frame": Array(t2f), "frames": holds.size(), "ticks": t2f.size()}  # HeroCombat._tick_map reads this


func _register_hold(sf: SpriteFrames, alias: StringName, tex: Texture2D, cell: Vector2i, anchor: Vector2i, drawing: int) -> void:
	sf.add_animation(alias)
	sf.set_animation_speed(alias, 1.0)
	sf.set_animation_loop(alias, false)
	sf.add_frame(alias, _atlas(tex, Rect2(drawing * cell.x, 0, cell.x, cell.y)))
	_clips[alias] = {"cell": cell, "anchor": anchor}


## Run 06 A: the two layers. Reads tools/pixellab/split_layers.py's output: the legs cuts of the locomotion clips go on a second sprite behind the body,
## the upper cuts of the action clips (and of the run) join the body's own SpriteFrames as `U_<clip>`.
func _build_layers(sf: SpriteFrames) -> void:
	var lc: Dictionary = (_read_json(LAYERS_JSON).get("clips", {}) as Dictionary)
	if lc.is_empty() or sprite == null:
		return
	var legs_sf: SpriteFrames = SpriteFrames.new()
	legs_sf.remove_animation(&"default")
	for clip: StringName in LEGS_CLIPS:
		var key: String = "%s_legs" % clip
		var tex: Texture2D = load(LAYER_DIR + "%s.png" % key) as Texture2D
		if not lc.has(key) or tex == null:
			continue
		var info: Dictionary = lc[key] as Dictionary
		var cell: Vector2i = Vector2i(int((info["cell"] as Array)[0]), int((info["cell"] as Array)[1]))
		var anchor: Vector2i = Vector2i(int((info["anchor"] as Array)[0]), int((info["anchor"] as Array)[1]))
		var rows: Array = info["drawings"] as Array
		_add_frames(legs_sf, clip, tex, cell, rows.size(), 0)
		_layer_rows[key] = rows
		_lclips[clip] = {"cell": cell, "anchor": anchor}
		if clip == &"jump_rise":  # the apex drawing (hold_apex) is the rise's last
			_add_frames(legs_sf, &"hold_apex", tex, cell, 1, rows.size() - 1)
			_layer_rows["hold_apex_legs"] = [rows[rows.size() - 1]]
			_lclips[&"hold_apex"] = {"cell": cell, "anchor": anchor}
	for clip: StringName in UP_CLIPS:
		var key2: String = "%s_up" % clip
		var tex2: Texture2D = load(LAYER_DIR + "%s.png" % key2) as Texture2D
		if not lc.has(key2) or tex2 == null:
			continue
		var info2: Dictionary = lc[key2] as Dictionary
		var cell2: Vector2i = Vector2i(int((info2["cell"] as Array)[0]), int((info2["cell"] as Array)[1]))
		var anchor2: Vector2i = Vector2i(int((info2["anchor"] as Array)[0]), int((info2["anchor"] as Array)[1]))
		var rows2: Array = info2["drawings"] as Array
		var an: StringName = StringName("U_%s" % clip)
		_add_frames(sf, an, tex2, cell2, rows2.size(), 0)
		_layer_rows[key2] = rows2
		_clips[an] = {"cell": cell2, "anchor": anchor2}
	legs = AnimatedSprite2D.new()
	legs.name = "BodyLegs"
	legs.centered = true
	legs.texture_filter = sprite.texture_filter
	legs.sprite_frames = legs_sf
	legs.visible = false
	legs.stop()
	sprite.get_parent().add_child(legs)
	sprite.get_parent().move_child(legs, sprite.get_index())  # behind the upper body


func _add_frames(sf: SpriteFrames, anim: StringName, tex: Texture2D, cell: Vector2i, count: int, first: int) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, 1.0)
	sf.set_animation_loop(anim, false)
	for i: int in count:
		sf.add_frame(anim, _atlas(tex, Rect2((first + i) * cell.x, 0, cell.x, cell.y)))


## Run 06 A (session 2): the data-driven upper clips. Each direction strip joins the body's SpriteFrames as `U_<clip>@<dir>`; every move name in `for` (and the clip's own
## id) gets a tick map (`meta.animations`) with the holds that fit that move, which is how MoveRunner picks the drawing. Needs the layers (an upper cut has no legs).
func _build_actions(sf: SpriteFrames, anims: Dictionary) -> void:
	var man: Dictionary = _read_json(UPPER_MANIFEST)
	if man.is_empty() or sprite == null:
		return
	for cn: Variant in (man.get("clips", []) as Array):
		var clip: String = String(cn)
		var info: Dictionary = _read_json(CLIP_DIR + "%s.json" % clip)
		if info.is_empty() or not info.has("dirs"):
			push_error("HeroPLVisual: upper clip %s listed in the manifest but its JSON is missing (python tools/pixellab/adopt_upper.py %s)" % [clip, clip])
			continue
		var cell: Vector2i = Vector2i(int((info["cell"] as Array)[0]), int((info["cell"] as Array)[1]))
		var anchor: Vector2i = Vector2i(int((info["anchor"] as Array)[0]), int((info["anchor"] as Array)[1]))
		var have: Array[StringName] = []
		var count: int = 0
		for dn: Variant in (info["dirs"] as Dictionary).keys():
			var d: String = String(dn)
			var tex: Texture2D = load(STRIP_DIR + String((info["dirs"] as Dictionary)[dn])) as Texture2D
			var rows: Array = (info["rows"] as Dictionary).get(d, []) as Array
			if tex == null or rows.is_empty():
				continue
			count = rows.size()
			var an: StringName = StringName("U_%s@%s" % [clip, d])
			_add_frames(sf, an, tex, cell, count, 0)
			_layer_rows["%s@%s_up" % [clip, d]] = rows
			_act_tips["%s@%s" % [clip, d]] = ((info.get("tips", {}) as Dictionary).get(d, []) as Array)
			_clips[an] = {"cell": cell, "anchor": anchor}
			have.append(StringName(d))
		if have.is_empty():
			continue
		var holds_of: Dictionary = {String(clip): info["holds"]}
		var fixed_of: Dictionary = {}
		for k: Variant in (info.get("for", {}) as Dictionary).keys():
			var v: Variant = (info["for"] as Dictionary)[k]
			if v is Dictionary:
				holds_of[String(k)] = (v as Dictionary)["holds"]
				if (v as Dictionary).has("dir"):
					fixed_of[String(k)] = StringName(String((v as Dictionary)["dir"]))
			else:
				holds_of[String(k)] = v
		for name: Variant in holds_of.keys():
			var holds: Array = holds_of[name] as Array
			var t2f: Array = []
			for i: int in holds.size():
				for _k: int in int(holds[i]):
					t2f.append(mini(i, count - 1))
			anims[String(name)] = {"tick_to_frame": t2f, "frames": count, "ticks": t2f.size()}  # HeroCombat._tick_map reads this
			_acts[StringName(String(name))] = {"clip": StringName(clip), "dirs": have, "fixed": fixed_of.get(String(name), &""), "tips": info.get("tips", {}), "release": int(info.get("release", 0))}


## The aim direction this move's drawing uses: the move's own fixed direction, else the aim latched at the press (`aim_dir`), else the closest one the clip has.
func _act_anim(anim: StringName) -> StringName:
	var act: Dictionary = _acts[anim]
	var want: StringName = act["fixed"] if act["fixed"] != &"" else aim_dir
	var have: Array = act["dirs"] as Array
	for d: StringName in (AIM_FALLBACK.get(want, [&"fwd"]) as Array):
		if have.has(d):
			return StringName("U_%s@%s" % [act["clip"], d])
	return StringName("U_%s@%s" % [act["clip"], have[0]])


func layers_ready() -> bool:
	return legs != null and legs.sprite_frames != null and not _layer_rows.is_empty()


## OLD / NEW (F2 BODY > BODY LAYERS): OLD draws one full drawing per tick like Run 05.
func layers_on() -> bool:
	return layers_ready() and F2Tunables.get_b(&"r6a_layers", true)


func _row(key: String, i: int) -> Dictionary:
	var rows: Array = _layer_rows.get(key, []) as Array
	if rows.is_empty():
		return {}
	return rows[clampi(i, 0, rows.size() - 1)] as Dictionary


## Where the belt sits on a legs drawing / an upper drawing, in px from the feet anchor (facing right).
func _hip_legs() -> Vector2:
	var r: Dictionary = _row("%s_legs" % String(legs.animation), legs.frame)
	var c: Dictionary = _lclips.get(legs.animation, {})
	if r.is_empty() or c.is_empty():
		return Vector2.ZERO
	var a: Vector2i = c["anchor"]
	return Vector2(float(r["hip_x"]) - float(a.x), float(r["belt_y"]) - float(a.y))


func _hip_upper() -> Vector2:
	var clip: String = String(sprite.animation).trim_prefix("U_")
	var r: Dictionary = _row("%s_up" % clip, sprite.frame)
	var c: Dictionary = _clips.get(sprite.animation, {})
	if r.is_empty() or c.is_empty():
		return Vector2.ZERO
	var a: Vector2i = c["anchor"]
	return Vector2(float(r["hip_x"]) - float(a.x), float(r["belt_y"]) - float(a.y))


func _apply_offset() -> void:
	if sprite == null:
		return
	if _split and legs != null:
		var lcl: Dictionary = _lclips.get(legs.animation, {})
		var ucl: Dictionary = _clips.get(sprite.animation, {})
		if lcl.is_empty() or ucl.is_empty():
			return
		var lcell: Vector2i = lcl["cell"]
		var lanc: Vector2i = lcl["anchor"]
		var lo: Vector2 = Vector2(float(lcell.x) * 0.5 - float(lanc.x) + _foot_dx, float(lcell.y) * 0.5 - float(lanc.y))
		var d: Vector2 = (_hip_legs() - _hip_upper()) + Vector2(_foot_dx * UPPER_FOLLOW, 0.0)  # the upper's belt lands on the legs' belt
		d = Vector2(roundf(d.x), roundf(d.y))
		_upper_d = d
		var ucell: Vector2i = ucl["cell"]
		var uanc: Vector2i = ucl["anchor"]
		var uo: Vector2 = Vector2(float(ucell.x) * 0.5 - float(uanc.x) + d.x, float(ucell.y) * 0.5 - float(uanc.y) + d.y)
		var ev: Vector2 = Vector2(roundf(_ease.x), roundf(_ease.y))  # Run 10 A: the transition ease moves both layers together
		lo += ev
		uo += ev
		legs.flip_h = sprite.flip_h
		if sprite.flip_h:
			lo.x = -lo.x
			uo.x = -uo.x
		legs.offset = lo
		sprite.offset = uo
		return
	var c: Dictionary = _clips.get(sprite.animation, {})
	if c.is_empty():
		return
	var cell: Vector2i = c["cell"]
	var anchor: Vector2i = c["anchor"]
	var off: Vector2 = Vector2(float(cell.x) * 0.5 - float(anchor.x), float(cell.y) * 0.5 - float(anchor.y))
	if sprite.flip_h:
		off.x = -off.x
	off.x -= _att_lag * (-1.0 if sprite.flip_h else 1.0)  # Run 07 A: the running version held back on its planted boot (0 for every other drawing)
	var hanging: bool = sprite.animation == &"grapple_hang_ledge" or sprite.animation == &"grapple_hang_wall"
	if not hanging:  # Run 12 A (critic b3): a hang holds one stable place from its first tick (the ease put him 10 px into the wall at first)
		off += Vector2(roundf(_ease.x) * (-1.0 if sprite.flip_h else 1.0), roundf(_ease.y))  # Run 10 A: the transition ease (0 on attack drawings)
	off += Vector2(roundf(_r21e_d.x) * (-1.0 if sprite.flip_h else 1.0), roundf(_r21e_d.y))  # Run 21 E: the smoother sword drawings (0 otherwise)
	if _aim_on:
		var kick: float = -2.0 if String(sprite.animation) == "magic_run_aim_fwd" and _aim_src_i == 2 else (-1.0 if String(sprite.animation) == "magic_run_aim_fwd" and _aim_src_i == 3 else 0.0)  # the cast's release (drawing 2) knocks him back 1-2 px
		off.x += (_foot_dx + kick) * (-1.0 if sprite.flip_h else 1.0)  # Run 12 B: the planted boot stays on the floor (as the run's legs layer)
	elif hanging:
		off.y += _hang_dy  # Run 12 B: the rope fist on the hook
		off.x += _hang_dx  # Run 12 A: the wall face / the hook
	sprite.offset = off


## The clip changes: its phase restarts. What is on screen is set by _show_loco.
func _play(a: StringName) -> void:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(a):
		return
	_cur = a
	_phase = 0.0
	if a == &"jump_land" and _settle_phase >= 0:
		_phase = float(_settle_phase)  # Run 20 A: the swing settle starts the landing clip at its half-risen drawing
	_settle_phase = -1
	if a == &"run":
		_run_dist = _run_dist_start
		_run_dist_start = 0.0
		_run_k = 0
	_set_facing(_face())


## Puts the locomotion drawing `fr` of clip `clip` on screen: one full drawing, or (the run, or an attack on the upper layer) the legs layer
## with the upper body on top.
func _show_loco(clip: StringName, fr: int) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if clip == &"":
		clip = &"idle"
	_loco_fr = fr
	_aim_on = false
	_aim_src = &""
	_sword_off()
	_att_lag = 0.0
	_att_lock_idx = -1
	_att_plant_on = false
	var lclip: StringName = clip
	if legs != null and not legs.sprite_frames.has_animation(clip):
		lclip = &"hold_apex" if not hero.is_on_floor() else &"idle"
	if _att_layered and layers_on():
		_split = true
		legs.visible = true
		legs.animation = lclip
		legs.frame = clampi(fr if lclip == clip else 0, 0, legs.sprite_frames.get_frame_count(lclip) - 1)
		legs.pause()
		_set_facing(_face())
		_apply_offset()  # the upper (the attack drawing) is already on `sprite`
		return
	if (clip == &"run" or clip == &"sprint" or (clip == &"run_start" and F2Tunables.get_b(&"r6a_run_dist", true))) and layers_on() and sprite.sprite_frames.has_animation(StringName("U_%s" % clip)):
		_split = true  # Run 06 A s3: the distance-driven run start is two layers like the run (the foot lock shifts the legs, the torso follows by half)
		legs.visible = true
		legs.animation = clip
		legs.frame = fr
		legs.pause()
		sprite.animation = StringName("U_%s" % clip)
		sprite.frame = fr
		sprite.pause()
		_set_facing(_face())
		_apply_offset()
		return
	_split = false
	_foot_dx = 0.0
	if legs != null:
		legs.visible = false
	if sprite.animation != clip:
		sprite.animation = clip
	sprite.frame = clampi(fr, 0, sprite.sprite_frames.get_frame_count(clip) - 1)
	sprite.pause()
	_set_facing(_face())
	_apply_offset()
	if clip == &"final_blow":
		_update_sword()  # Run 13 B: the one locomotion clip that carries the blade


## The facing the body is drawn with: the skid keeps the side he was running to (the hero may already face the other way on a turn).
func _face() -> int:
	if _clip_face != 0 and R12_MOVE_CLIPS.has(_cur):
		return _clip_face  # Run 12 B: a wall clip faces away from the wall (the hug faces it)
	return _skid_face if _skid_left > 0 else (hero.facing if hero != null else 1)


func _on(row: StringName, clip: StringName) -> bool:
	return _clips.has(clip) and F2Tunables.get_b(row, true)


## Run 16 B (GG: "a brief animation when firing the hook"): on Events.hook_fired his hand draws back for a tick, his arm is flung out along the throw and bends back in (HOOK_THROW_TICKS in all), then
## he is back in his run, jump or fall (or on the rope). No new body drawings (the method is frozen): the throw is the arm-thrust drawings he
## already has for standing, running and in the air, in the band the hook flies in (forward, up-forward, up, and in the air down-forward and down),
## from the drawing where the arm is already out. F2 BODY > HOOK THROW.
const HOOK_THROW_TICKS: int = 12
## Session 3 (Build 2 critic: 3, "no anticipation, no recoil"): the throw's own order of the clip's 7 drawings, one a tick: the hand still back at
## his side for one tick (the anticipation), the arm whipped out, held out, then the last drawing, the arm bent back in (the recoil), for 3 ticks.
const HOOK_THROW_FRAMES: Array[int] = [0, 1, 2, 2, 3, 3, 4, 4, 5, 6, 6, 6]
const HOOK_ROW: StringName = &"r16b_hook_throw"
var _hook_left: int = 0
var _hook_clip: StringName = &""


func _pl_on_hook_fired(pos: Vector2, dir: Vector2) -> void:
	if hero == null or not _loaded or not F2Tunables.get_b(HOOK_ROW, true) or pos.distance_to(hero.global_position) > 96.0:
		return
	var air: bool = not hero.is_on_floor()
	var up: float = -dir.y
	var band: String = ""
	if up > 0.92:
		band = "_up"
	elif up > 0.38:
		band = "_upfwd"
	elif air and up < -0.92:
		band = "_down"
	elif air and up < -0.38:
		band = "_downfwd"
	var ctx: String = "_air" if air else ("_run" if absf(hero.velocity.x) > RUN_ATTACK_MIN_SPEED else "")
	_hook_clip = &""
	for n: String in ["magic_cast_r%s%s" % [band, ctx], "magic_cast_r%s" % ctx, "magic_cast_r%s" % band, "magic_cast_r"]:
		if _clips.has(StringName(n)):
			_hook_clip = StringName(n)
			break
	if _hook_clip == &"":
		return
	_hook_left = HOOK_THROW_TICKS
	if _cur == _hook_clip:
		_cur = &""  # a second throw starts the pose again


## The throw pose now on him, or &"" (tests, the rope's hand socket).
func hook_throw_clip() -> StringName:
	return _hook_clip if _hook_left > 0 else &""


func _pick_pl() -> StringName:
	if _mode == &"death" and _clips.has(&"death"):
		return &"death"
	var attacking: bool = hero.state == &"attack"
	if _hook_left > 0:
		_hook_left -= 1
		if not attacking and hero.state != &"stagger" and hero.state != &"hurt" and hero.state != &"dash" and _clips.has(_hook_clip):
			return _hook_clip
	if hero.state == &"stagger" or hero.state == &"hurt":
		if hero.get(&"move_state") == &"fall_tumble" and _clips.has(&"fall_tumble"):
			return &"fall_tumble"  # Run 13 B: a hit in the fall tumbles
		if _hurt_air and _on(&"r6a_hurtair", &"hurt_air"):
			return &"hurt_air"
		return &"hurt" if _clips.has(&"hurt") else &"idle"
	if hero.state == &"dash" and _clips.has(&"dash"):
		if not hero.is_on_floor() and _on(&"r6a_dashair", &"dash_air"):
			return &"dash_air"  # Run 06 A s3: an air dash flies flat (the ground dash's lunge looked like he was running on nothing)
		return &"dash"
	var mc: StringName = _r12_move_clip(attacking)
	if mc != &"":
		return mc
	if hero.state == &"grapple" and not attacking and _on(&"r6a_grapple", &"hang"):
		# the rope holds him: pulled in = the swing drawings (leaning toward the anchor, boots trailing), hanging or swinging on it = one arm up, body dangling
		return &"swing" if hero.grapple_phase == &"pull" and _clips.has(&"swing") else &"hang"
	if hero.is_on_floor():
		if _ticks < _land_until and absf(hero.velocity.x) < 40.0 and _clips.has(&"jump_land"):
			if _land_hard and not attacking and _on(&"r6a_landhard", &"land_hard"):
				return &"land_hard"
			return &"jump_land"
		if _skid_left > 0 and not attacking and _on(&"r6a_skid", &"skid"):
			return &"skid"
		var moving: bool = absf(hero.velocity.x) > RUN_MIN_VX and _clips.has(&"run")
		if moving and _start_left > 0 and not attacking and _on(&"r6a_runstart", &"run_start"):
			return &"run_start"
		return &"run" if moving else &"idle"
	_land_until = -1
	if not _clips.has(&"jump_rise"):
		return &"idle"
	var hang: float = hero.tuning.apex_hang_speed_px_s
	if _dj_active and _on(&"r6a_dj", &"double_jump"):
		_dj_t += 1
		if hero.velocity.y <= hang or _dj_t <= int((_anims.get(&"double_jump", {"ticks": 15}) as Dictionary)["ticks"]):
			return &"double_jump"  # the whole flip (it is not cut short when he starts to fall), then its open drawing while he keeps rising
		_dj_active = false
	if hero.velocity.y < -hang:
		_fall_t = 0
		return &"jump_rise"
	var new_air: bool = _on(&"r6a_apex", &"apex")
	if hero.velocity.y > hang:
		_fall_t += 1
	if hero.velocity.y > hang and _clips.has(&"jump_fall"):
		return &"jump_fall" if new_air else (&"jump_fall_old" if _clips.has(&"jump_fall_old") else &"jump_fall")
	return &"apex" if new_air else &"hold_apex"


## Run 06 A (session 2): the ground events that start a drawn clip, read once per locomotion tick before the clip is picked: a skid when he lets go of a run fast, a run start
## when he leaves a standstill. Never during a swing (the legs keep the run), never in the air.
func _ground_events(vx: float) -> void:
	var hurt_now: bool = hero.state == &"stagger" or hero.state == &"hurt"
	if hurt_now and not _was_hurt:
		_hurt_air = not _floor_prev  # where the hit found him: the tick before
	_was_hurt = hurt_now
	_floor_prev = hero.is_on_floor()
	var attacking: bool = hero.state == &"attack"
	var floor_ok: bool = hero.is_on_floor() and not attacking and hero.state != &"dash" and hero.state != &"stagger" and hero.state != &"hurt"
	if not floor_ok:
		_skid_left = 0
		_start_left = 0
		_ge_prev_speed = vx
		return
	var dir_in: int = hero.input.dir_x()
	var sgn: int = int(signf(hero.velocity.x))
	if _skid_left > 0:
		_skid_left -= 1
		var snap: bool = Hero.snap_turn_on()  # Run 13 B: a turn is over in turn_ticks: the skid ends with it (it would slide on for 10 ticks at full speed)
		var going: bool = vx > _ge_prev_speed + 4.0 or (snap and vx >= hero.run_speed() * 0.9)
		if going and dir_in == sgn and sgn != 0 and (SKID_TICKS - _skid_left >= (mini(SKID_MIN_SHOW, hero.tuning.turn_ticks) if snap else SKID_MIN_SHOW) or not F2Tunables.get_b(&"r10a_ease", true)):  # he got going again: no skid
			_skid_left = 0  # Run 10 A (lane B's probe): a turn showed the skid for 2 ticks, then the run: now the skid turn shows at least SKID_MIN_SHOW ticks
	elif vx < _ge_prev_speed - 1.0 and _ge_prev_speed >= SKID_MIN_SPEED and (dir_in == 0 or dir_in != sgn) and _on(&"r6a_skid", &"skid") and (_prev_clip == &"run" or _prev_clip == &"sprint"):
		_skid_left = SKID_TICKS
		_skid_face = sgn if sgn != 0 else hero.facing
		_start_left = 0
	if _skid_left == 0 and _start_left == 0 and vx > RUN_MIN_VX and vx < START_MAX_SPEED and _ge_prev_speed < START_MAX_SPEED and (_prev_clip == &"idle" or _prev_clip == &"jump_land" or _prev_clip == &"land_hard" or _prev_clip == &"skid") and _on(&"r6a_runstart", &"run_start"):
		_start_left = START_MAX_TICKS if F2Tunables.get_b(&"r6a_run_dist", true) else START_TICKS
		_rs_dist = 0.0
		_start_t = 0
	elif _start_left > 0:
		_start_left -= 1
		_start_t += 1
		if _start_t >= START_MIN_TICKS and vx >= START_FULL_SPEED and F2Tunables.get_b(&"r10a_ease", true):
			_start_left = 0  # Run 10 A (lane B's probe): he is at full speed from tick 3; the run start played 7-12 ticks. Into the run cycle now (the ease covers the hand-over)
		if F2Tunables.get_b(&"r6a_run_dist", true) and _rs_dist >= _start_total():  # the strides are used up: the run carries on
			_start_left = 0
		if _start_left == 0:
			_start_pending = true
		if vx <= RUN_MIN_VX:
			_start_left = 0
	_ge_prev_speed = vx


func has_anim(a: StringName) -> bool:
	if _acts.has(a) and not (attack_body_new() and _anims.has(a) and not NON_ACTION_CLIPS.has(a)):
		return layers_on()  # an upper clip has no full-body drawing: with BODY LAYERS OLD the move shows his normal drawing
	if BODY_MOVE_CLIPS.has(a):
		return _anims.has(a) and F2Tunables.get_b(&"r6a_parry", true)
	if attack_body_new():
		return _anims.has(a) and not NON_ACTION_CLIPS.has(a)  # Run 07 A: ANY clip a move names in body_clip (HeroCombat / MoveRunner ask this for a move's drawing)
	return ATTACK_CLIPS.has(a) and _anims.has(a)  # only the attack clips: HeroCombat asks this for a move's drawing


## Run 07 A: F2 BODY > ATTACK BODY. NEW = one full-body drawing per tick for every attack; OLD = the Run 06 upper body over the legs.
func attack_body_new() -> bool:
	return F2Tunables.get_b(&"r7a_attack_body", true)


## Run 07 A: true while the move on screen plays its running version (`<body_clip>_run`: the legs drawn mid-stride into the swing). HeroCombat eases his run speed on its active frames.
func run_version_on() -> bool:
	return _held and String(_att_ver).ends_with("_run")


## Run 07 A: "_run" / "_air" while the move on screen plays that version, else "": the arc of that version is the one that follows its blade (MoveRunner._spawn_arc).
func arc_suffix() -> String:
	if WeaponForms.form_of(&"ferrum") == &"whisper_rapier":
		return "_rapier"  # Run 13 B (critic 3): the Rapier's blade is 7 px longer than the longsword's: its own arcs (MoveRunner falls back to the base arc where none exists)
	if not _held:
		return ""
	var v: String = String(_att_ver)
	return "_run" if v.ends_with("_run") else ("_air" if v.ends_with("_air") else "")


## Run 07 A: the version of `anim` for a move that starts now: `<anim>_run` when he runs into it, `<anim>_air` in the air, else the clip itself (a missing version is the standing clip).
func _pick_version(anim: StringName) -> StringName:
	if hero == null or not attack_body_new():
		return anim
	var run_v: StringName = StringName("%s_run" % anim)
	var air_v: StringName = StringName("%s_air" % anim)
	if hero.is_on_floor():
		if absf(hero.velocity.x) > RUN_ATTACK_MIN_SPEED and _anims.has(run_v):
			var old_v: StringName = StringName("%s_r10" % run_v)  # Run 11 A7: the Run 10 running special drawings, F2 BODY > RUN SPECIALS R11 OFF
			if not F2Tunables.get_b(&"r11a_run_specials", true):
				if _anims.has(old_v):
					return old_v
				if run_v == &"sword_cleave_charge_run":
					return anim  # Run 11: the charge's running drawing is new; OFF = the standing charge (Run 10)
			return run_v
	elif _anims.has(air_v):
		return air_v
	return anim


## Run 12 B: Events.hero_move_state (lane A): wall_slide, wall_cling, wall_jump, grapple_hang_wall, grapple_hang_ledge, sprint, float, bhop, or "" / none.
func _pl_on_move_state(state: StringName) -> void:
	if state != _move_state:
		_move_t = 0
		var info: Dictionary = _read_json_cached(&"sprint")
		var p0: float = float(info.get("run_phase0", 0.0))  # the run distance whose drawing the sprint's drawing 0 matches
		var sc: float = 0.0
		for s: Variant in (info.get("stride", []) as Array):
			sc += float(s)
		var rc: float = 0.0
		for s: float in RUN_STRIDE:
			rc += s
		if sc > 0.0 and state == &"sprint":
			_sprint_dist = fposmod(_run_dist - p0, rc) * sc / rc  # the sprint picks up the stride where the run is
		elif sc > 0.0 and _move_state == &"sprint":
			_run_dist_start = fposmod(p0 + fposmod(_sprint_dist, sc) * rc / sc, rc)  # and hands it back
	_move_state = state


## Run 12 B: the drawing of a move state, or "" (the Run 11 pick goes on). Also sets _clip_face (wall clips face away from / toward the wall)
## and _hang_dy (a hang drawing lowered so the rope fist sits on the hook). The grapple hold picks its own hang even when lane A sends no state:
## against a wall = the wall hug, under a tile / platform / ring = the two-handed hang (a swing keeps the one-arm hang).
func _r12_move_clip(attacking: bool) -> StringName:
	_clip_face = 0
	_hang_dy = 0.0
	_hang_dx = 0.0
	_move_t += 1
	if hero == null or not F2Tunables.get_b(&"r12b_moves", true):
		return &""
	var ms: Variant = hero.get(&"move_state")  # lane A: the sub-state (hero.state stays air / run / grapple); it also sets his facing (away from a slid wall, toward a hung wall)
	var a_faces: bool = ms != null
	if ms is StringName and ms != _move_state:
		_pl_on_move_state(ms as StringName)
	if hero.is_on_wall():
		var n: Vector2 = hero.get_wall_normal()
		if absf(n.x) > 0.5:
			_wall_face = 1 if n.x > 0.0 else -1
	if attacking:
		return &""
	if R13_FINALE_CLIPS.has(_move_state) and _clips.has(_move_state):  # Run 13 B: the fall and the finale (R13_CONTRACTS 6): before the grapple's own pick, so a reel in the fall shows the reel
		if _move_state == &"fall_dive" and _clips.has(&"fall_dive_hold") and _move_t > int((_anims[&"fall_dive"] as Dictionary)["ticks"]):
			return &"fall_dive_hold"  # the pitch into the dive plays once; then the held line, the coat whipping
		if _move_state == &"push_flail" and _clips.has(&"push_flail_loop") and _move_t > int((_anims[&"push_flail"] as Dictionary)["ticks"]):
			return &"push_flail_loop"  # the shove plays once; then he flails until he catches himself
		return _move_state
	if hero.state == &"grapple":
		var g: Grapple = hero.grapple
		if hero.grapple_phase != &"hold" or g == null or g.swinging:
			return &""
		var on_wall: bool = _move_state == &"grapple_hang_wall" or (_move_state != &"grapple_hang_ledge" and hero.is_on_wall() and absf(hero.get_wall_normal().x) > 0.5)
		var c: StringName = &"grapple_hang_wall" if on_wall else &"grapple_hang_ledge"
		if not _clips.has(c):
			return &""
		if on_wall:
			var dxa: float = g.anchor.x - hero.global_position.x
			if not a_faces:
				_clip_face = -_wall_face if hero.is_on_wall() else (1 if dxa >= 0.0 else -1)  # he hugs the wall: faces it
		_hang_dy = _hang_drop(c, g.anchor)
		_hang_dx = _hang_side(c, g, on_wall)
		return c
	var floor_on: bool = hero.is_on_floor()
	match _move_state:
		&"wall_slide", &"wall_cling":
			if not floor_on and _clips.has(_move_state):
				_clip_face = 0 if a_faces else _wall_face  # the wall at his back
				return _move_state
		&"wall_jump":
			var wj: Dictionary = _anims.get(&"wall_jump", {}) as Dictionary
			if not floor_on and not wj.is_empty() and _move_t <= int(wj["ticks"]) + 6:
				_clip_face = 0 if a_faces else _wall_face
				return &"wall_jump"
		&"sprint":
			if floor_on and absf(hero.velocity.x) > RUN_MIN_VX and _clips.has(&"sprint") and _skid_left == 0:
				return &"sprint"
		&"float":
			if not floor_on and _clips.has(&"float"):
				return &"float"
	return &""


## Run 12 A (critic b3): px to move a hang drawing sideways. On a wall the drawing's wall-side edge sits on the wall face, the same on every tick and every drawing (his boots, once
## they are the part nearest the wall); under a ledge the fist sits under the hook. Hero.global_position never moves: he hangs still.
func _hang_side(clip: StringName, g: Grapple, on_wall: bool) -> float:
	var c: Dictionary = _clips.get(clip, {}) as Dictionary
	if c.is_empty():
		return 0.0
	var s: float = float(_clip_face if _clip_face != 0 else hero.facing)
	var want: float = 0.0
	if on_wall:
		if g.hang_side == 0:
			return 0.0
		var edge: int = _clip_edge(clip)
		if edge < 0:
			return 0.0
		var anchor: Vector2i = c["anchor"]
		var face: float = g.anchor.x + float(g.hang_side)  # the hook sits 1 px out from the wall
		want = face - (hero.global_position.x + s * float(edge + 1 - anchor.x))
	else:
		var grips: Array = _read_json_cached(clip).get("grip", []) as Array
		if grips.is_empty():
			return 0.0
		want = g.anchor.x - (hero.global_position.x + s * float((grips[0] as Array)[0]))
	return clampf(roundf(want), -R12_HANG_DROP_MAX, R12_HANG_DROP_MAX)


## The rightmost opaque cell column over all the drawings of `clip` (-1 when the image is not readable, as in a headless run).
func _clip_edge(clip: StringName) -> int:
	if _hang_edge.has(clip):
		return int(_hang_edge[clip])
	var best: int = -1
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(clip):
		for i: int in sprite.sprite_frames.get_frame_count(clip):
			var tex: Texture2D = sprite.sprite_frames.get_frame_texture(clip, i)
			var img: Image = tex.get_image() if tex != null else null
			if img != null and not img.is_empty():
				var used: Rect2i = img.get_used_rect()
				if used.size.x > 0:
					best = maxi(best, used.end.x - 1)
	_hang_edge[clip] = best
	return best


## px to move a hang drawing so its rope fist (clip `grip`) sits on the hook: at most R12_HANG_DROP_MAX down, 12 up.
func _hang_drop(clip: StringName, anchor: Vector2) -> float:
	var c: Dictionary = _clips.get(clip, {}) as Dictionary
	var info: Dictionary = _read_json_cached(clip)
	if c.is_empty() or not info.has("grip"):
		return 0.0
	var grips: Array = info["grip"] as Array
	if grips.is_empty():
		return 0.0
	var gy: float = float((grips[0] as Array)[1])
	var want: float = (anchor.y - hero.global_position.y) - gy
	return clampf(roundf(want), -12.0, R12_HANG_DROP_MAX)  # a tucked hang is shorter than lane A's 50 px: it may rise a little too


var _json_cache: Dictionary = {}


func _read_json_cached(clip: StringName) -> Dictionary:
	if not _json_cache.has(clip):
		_json_cache[clip] = _read_json(CLIP_DIR + "%s.json" % clip)
	return _json_cache[clip] as Dictionary


## Run 12 B: drawing k of a stride table at ground distance d: [k, px inside it].
func _stride_at(st: Array, d: float) -> Array:
	var cycle: float = 0.0
	for s: Variant in st:
		cycle += float(s)
	var m: float = fposmod(d, cycle)
	var acc: float = 0.0
	for i: int in st.size():
		if m < acc + float(st[i]):
			return [i, m - acc]
		acc += float(st[i])
	return [st.size() - 1, float(st[st.size() - 1])]


## Run 12 B: the sprint drawing by the ground covered (like the run): drawing k owns the clip's `stride`[k] px; inside it the drawing is shifted back so the
## planted boot stays put (_foot_dx).
func _sprint_frame(dx: float) -> int:
	var st: Array = _read_json_cached(&"sprint").get("stride", []) as Array
	if st.is_empty():
		return 0
	_sprint_dist += absf(dx)
	var at: Array = _stride_at(st, _sprint_dist)
	var k: int = int(at[0])
	var fwd: float = 1.0 if dx * float(hero.facing) >= 0.0 else -1.0
	var mean_st: float = 0.0
	for s: Variant in st:
		mean_st += float(s)
	mean_st /= float(st.size())
	# measured from the drawing's start: drawing k+1's boot is stride[k] behind drawing k's, so the boot is continuous even when strides differ. The legs layer takes all of it, the torso half (UPPER_FOLLOW)
	_foot_dx = -roundf(float(at[1]) - mean_st * 0.5) * fwd if F2Tunables.get_b(&"r6a_foot_lock", true) else 0.0
	_phase = float(k)
	return k


## Run 21 A (the charged shot): the braced full-power drawing for the last `lead` ticks of the right-click charge and while it is held full, forward band only (its own drawing has the
## forward aim); in the air its air twin. Latched as the move's version so the next ticks keep it. Else `anim`.
func _r21_charge_clip(anim: StringName) -> StringName:
	if anim != &"bow_draw" or (aim_dir != &"fwd" and aim_dir != &"") or hero == null or hero.combat == null:
		return anim
	var rn: MoveRunner = hero.combat.runner
	var lead: int = int(HeroFeel.cfg("charge_brace", "lead", 10))  # the brace settles in before full: the auto-fire looses ON the full tick (a 1-tick brace was a flash)
	if rn == null or not rn.running or rn.data == null or not String(rn.data.id).begins_with("sagitta_charge") or rn.frame < rn.data.hold_f - lead:
		return anim
	var c: StringName = &"bow_charge_full" if hero.is_on_floor() else &"bow_charge_full_air"
	if not _anims.has(c):
		return anim
	_att_ver = c
	return c


## Run 12 B: which run-aim clip replaces attack drawing `src` now, or "" (the drawing stays). Only the forward aim band: the other bands keep their own drawings.
func _r12_aim_clip(src: StringName, index: int) -> StringName:
	if src == &"" or not hero.is_on_floor() or absf(hero.velocity.x) <= RUN_ATTACK_MIN_SPEED or not F2Tunables.get_b(&"r12b_run_aim", true):
		return &""
	var back: bool = signf(hero.velocity.x) != float(hero.facing)
	var c: StringName = &""
	if R21_AIM_BOW_UPBAND.has(src):
		c = &"bow_run_aim_back_up" if back else &"bow_run_aim_up"  # Run 21 A: the up band's legs run, forward and back-pedalling
	elif R13_AIM_BOW_UP.has(src) or R13_AIM_BOW_DOWN.has(src):
		if back:  # Run 21 A: back-pedalling while aiming up-forward / down-forward (Run 20: the standing drawing slid backward)
			c = &"bow_run_aim_back_upfwd" if R13_AIM_BOW_UP.has(src) else &"bow_run_aim_back_downfwd"
		else:
			c = &"bow_run_aim_upfwd" if R13_AIM_BOW_UP.has(src) else &"bow_run_aim_downfwd"
	elif R12_AIM_BOW.has(src):
		c = &"bow_run_aim_back" if back else &"bow_run_aim_fwd"
	elif index >= 1 and R12_AIM_MAGIC_STAND.has(src):
		c = &"magic_run_aim_back" if back else &"magic_run_aim_fwd"
	elif R12_AIM_MAGIC_RUN.has(src) and back:  # Run 13 B: drawing 0 too: it is a forward sprint, and flashed at every bolt on a back-pedal
		c = &"magic_run_aim_back"
	return c if _clips.has(c) else &""


## Run 12 B: while a bow or cast drawing is held on the move, its legs keep going: the drawing is swapped each tick for the run-aim drawing of the ground covered
## (forward it shares the run's distance, so the stride carries on into the run afterwards; backward it is the back-pedal). The bow keeps the state of the drawing asked for.
func _r12_aim_step() -> void:
	var dx: float = hero.global_position.x - _aim_prev_x
	_aim_prev_x = hero.global_position.x
	var c: StringName = _r12_aim_clip(_aim_src, _aim_src_i)
	if c == &"":
		if _aim_on:
			_aim_on = false
			_foot_dx = 0.0
			sprite.animation = _aim_src
			sprite.frame = _aim_src_i
			_apply_offset()
			_update_bow()
			_update_hand_glow()
		return
	var st: Array = _read_json_cached(c).get("stride", []) as Array
	if st.is_empty():
		return
	if absf(dx) > 32.0:
		dx = 0.0  # a teleport or the first tick
	var back: bool = String(c).contains("_aim_back")  # Run 21 A: + the band back-pedals (bow_run_aim_back_<band>)
	var rc: float = 0.0
	for s: float in RUN_STRIDE:
		rc += s
	var sc: float = 0.0
	for s: Variant in st:
		sc += float(s)
	if not back and (not _aim_on or sprite.animation != c):
		_aim_dist = fposmod(_run_dist - R12_AIM_FWD_PHASE0, rc) * sc / rc  # the stride picks up where the run is
	_aim_dist += absf(dx)  # the legs cover the ground they are drawn covering
	if not back:
		_run_dist += absf(dx) * rc / sc  # and the run carries on from the same phase afterwards
	var at: Array = _stride_at(st, _aim_dist)
	var k: int = int(at[0])
	var fwd: float = -1.0 if back else 1.0
	_foot_dx = clampf(-roundf(float(at[1]) - sc / float(st.size()) * 0.5) * fwd, -R12_FOOT_LOCK_MAX, R12_FOOT_LOCK_MAX) if F2Tunables.get_b(&"r6a_foot_lock", true) else 0.0
	_att_lag = 0.0
	_aim_on = true
	if sprite.animation != c:
		sprite.animation = c
	sprite.pause()
	sprite.frame = k
	_apply_offset()
	_update_bow()
	_update_hand_glow()


## Events.hero_jumped: the rise restarts from its first drawing (a double jump from the launch drawing: no second squash) and the cloth rustles.
func _pl_on_jumped(_pos: Vector2, kind: StringName) -> void:
	_rise_restart = 2 if kind == &"double" else 1
	if kind == &"double" and _on(&"r6a_dj", &"double_jump"):
		_dj_active = true
		_dj_t = 0
		_cur = &""  # the flip starts from its first drawing
	else:
		_dj_active = false
	SoundCues.play_id(hero.get_tree(), &"cloth_jump")


## Events.hero_landed: the landing drawings play (cut short by a run), the cloth rustles, both boots touch (footstep kind land).
func _pl_on_landed(pos: Vector2, fall_speed: float) -> void:
	_dj_active = false
	_land_hard = (fall_speed >= HARD_LAND_FALL or _fall_t >= HARD_LAND_FALL_TICKS) and _on(&"r6a_landhard", &"land_hard")
	_fall_t = 0
	_land_until = _ticks + (HARD_LAND_TICKS if _land_hard else mini(int((_anims.get(&"jump_land", {"ticks": 6}) as Dictionary)["ticks"]), LAND_CAP_TICKS))
	if fall_speed >= CLOTH_LAND_MIN_SPEED:
		SoundCues.play_id(hero.get_tree(), &"cloth_land")  # Run 10 (GG: no wing sounds): the wings' own landing is gone, the plain cloth landing stays
	Events.hero_footstep.emit(pos, 0, &"land")


## Death: the death clip plays once and holds its last drawing (lying) until the respawn.
func _pl_on_died(_pos: Vector2) -> void:
	_mode = &"death"


func _pl_on_respawned(_pos: Vector2) -> void:
	_mode = &""


func update_locomotion() -> void:
	if not _loaded or sprite == null or sprite.sprite_frames == null or _held:
		return
	_r18_air_t = 0 if hero.is_on_floor() else _r18_air_t + 1
	if _carry_step():
		return
	_loco_step()


## Run 18 B: the drawing a swing swaps to when he left the floor (a jump out of a ground slash) or reached it (an air drawing on the floor), or "".
func _swing_swap(anim: StringName) -> StringName:
	if hero == null:
		return &""
	if not hero.is_on_floor() and GROUND_TO_AIR.has(anim) and (hero.velocity.y < -20.0 or _r18_air_t >= 3):
		return GROUND_TO_AIR[anim]
	if hero.is_on_floor() and AIR_TO_GROUND.has(anim):
		return _ground_of(AIR_TO_GROUND[anim])
	return &""


## The ground drawing of a swing at his speed now: the running version when he runs and it has one.
func _ground_of(clip: StringName) -> StringName:
	var run_v: StringName = StringName("%s_run" % clip)
	if absf(hero.velocity.x) > RUN_ATTACK_MIN_SPEED and _anims.has(run_v):
		return run_v
	return clip


## Run 18 B: an air swing ended by the landing (MoveRunner.exit on Hero landed): its ground drawing plays out the rest of the swing.
func _carry_start() -> void:
	_carry_clip = &""
	if hero == null or not F2Tunables.get_b(CARRY_ROW, true) or not hero.is_on_floor() or _last_move_f < 0:
		return
	var cur: StringName = sprite.animation if sprite != null else &""
	if not AIR_TO_GROUND.has(cur) or not AIR_TO_GROUND.has(_att_ver if _att_ver != &"" else cur):
		return
	var g: StringName = _ground_of(AIR_TO_GROUND[cur])
	if not _anims.has(g) or hero.state == &"dash" or hero.state == &"hurt" or hero.state == &"dead":
		return
	var ticks: int = int((_anims[g] as Dictionary)["ticks"])
	var from_ticks: int = int((_anims[cur] as Dictionary)["ticks"]) if _anims.has(cur) else ticks
	var t: int = int(float(_last_move_f + 1) * float(ticks) / float(maxi(from_ticks, 1)))
	if t >= ticks - 1:
		return
	_carry_clip = g
	_carry_t = t
	_carry_left = mini(ticks - t, CARRY_MAX_F)
	carries_total += 1


## One tick of the carry: true while it shows (the locomotion pick waits). Cut by a jump, a dash, a hurt, or a run start on a clip with no running drawing.
func _carry_step() -> bool:
	if _carry_clip == &"":
		return false
	var st: StringName = hero.state
	if _carry_left <= 0 or not hero.is_on_floor() or st == &"dash" or st == &"hurt" or st == &"dead" or st == &"death" or st == &"attack" or not _anims.has(_carry_clip):
		_carry_clip = &""
		_sword_off()
		return false
	var want: StringName = _ground_of(_carry_clip.trim_suffix("_run"))
	if absf(hero.velocity.x) > RUN_ATTACK_MIN_SPEED and not String(want).ends_with("_run"):
		_carry_clip = &""  # he runs off and this swing has no running drawing: the run takes over at once
		_sword_off()
		return false
	_carry_clip = want
	_stepped = Engine.get_physics_frames()
	_prev_x = hero.global_position.x
	var t2f: PackedInt32Array = (_anims[_carry_clip] as Dictionary)["t2f"]
	_split = false
	_foot_dx = 0.0
	if legs != null:
		legs.visible = false
	if sprite.animation != _carry_clip:
		sprite.animation = _carry_clip
	sprite.pause()
	sprite.frame = clampi(t2f[clampi(_carry_t, 0, t2f.size() - 1)], 0, sprite.sprite_frames.get_frame_count(_carry_clip) - 1)
	_set_facing(hero.facing)
	_apply_offset()
	_update_sword()
	_carry_t += 1
	_carry_left -= 1
	if _carry_left <= 0:
		_cur = &""  # the locomotion clip starts fresh on the next tick
		_settle_start(_carry_clip)  # Run 20 A: and rises out of the swing's stance instead of popping to the standing drawing
	return true


## The legs never stop (rule 16): hero.gd does not step the visual during attacks, so the visual steps itself then. An attack with no drawing of its
## own (a cast, a shot) holds nothing: he keeps moving in his normal drawing.
func _physics_process(_delta: float) -> void:
	_r21e_tick()
	_step_sparks()
	_r20_swap_now()
	if _loaded and hero != null and sprite != null and _held and not _att_layered:
		_r12_aim_step()
	if not _loaded or hero == null or sprite == null or Engine.get_physics_frames() == _stepped:
		return
	if _held and _att_layered:
		_loco_step()
	elif not _held and hero.state == &"attack":
		_loco_step()


## Run 20 A (HeroFeel SWING TO AIR AT ONCE): the move's drawing is chosen inside combat.tick(), before the jump out of the swing moves him,
## so on the take-off tick the ground slash still showed. After his move (this runs at priority 100), a ground slash he has just left the
## floor in is drawn again: _swing_swap() now sees him in the air and picks the air drawing on the same tick.
func _r20_swap_now() -> void:
	if not _loaded or hero == null or sprite == null or not _held or hero.is_on_floor() or hero.velocity.y >= -20.0:
		return
	if not GROUND_TO_AIR.has(sprite.animation) or not F2Tunables.get_b(SWAP_ROW, true) or not HeroFeel.on(&"r20a_swing_swap_now"):
		return
	var rn: MoveRunner = hero.combat.runner if hero.combat != null else null
	if rn == null or not rn.running or rn._drawn == &"":
		return
	show_drawing(rn._drawn, rn._drawn_idx)


## One locomotion tick: which clip, which drawing (the run by the distance run), and the foot lock.
func _loco_step() -> void:
	_stepped = Engine.get_physics_frames()
	_ticks += 1
	var dx: float = hero.global_position.x - _prev_x
	_prev_x = hero.global_position.x
	if _cur == &"run_start" and F2Tunables.get_b(&"r6a_run_dist", true):
		_rs_dist += absf(dx)
	_ground_events(absf(hero.velocity.x))
	var want: StringName = _pick_pl()
	if _start_pending and want == &"run":
		_run_dist_start = START_HANDOFF_DIST  # the run start ended on a drawing that is run drawing 3: carry on from there
		_cur = &""
		_start_pending = false
	elif _start_pending and want != &"run_start":
		_start_pending = false
	if want == &"run" and _cur != &"run" and LAND_INTO_RUN_FROM.has(_cur) and F2Tunables.get_b(&"r10a_ease", true):
		_run_dist_start = START_HANDOFF_DIST  # Run 10 A: a landing (or a dash) runs on from a contact drawing (3: the front boot comes down), not from drawing 0 mid-stride
	if _att_layered and want != &"idle" and want != &"run" and want != &"jump_rise" and want != &"jump_fall" and want != &"jump_land" and want != &"hold_apex" and want != &"apex":
		want = &"hold_apex" if not hero.is_on_floor() else &"idle"  # a dash, a hurt or a death ends the swing on the next tick: the legs just stand
	if _rise_restart > 0 and want == &"jump_rise":
		_cur = &""  # force the clip to start again
	if want != _cur:
		_play(want)
		if want == _hook_clip and _hook_left > 0:
			_phase = 0.0
		if _rise_restart > 1 and want == &"jump_rise":
			_phase = 2.0  # skip the take-off squash (a double jump)
	if want == &"jump_rise":
		_rise_restart = 0
	if _anims.has(_cur):
		var a: Dictionary = _anims[_cur]
		var ticks: int = int(a["ticks"])
		var fr: int = 0
		if _cur == &"run":
			fr = _run_frame(dx)
		elif _cur == &"sprint":
			fr = _sprint_frame(dx)
		elif _cur == &"run_start" and F2Tunables.get_b(&"r6a_run_dist", true) and _lclips.has(&"run"):
			fr = _start_frame()
		else:
			var t: int = int(_phase)
			t = t % ticks if bool(a["loop"]) else mini(t, ticks - 1)
			_phase += 1.0
			fr = (a["t2f"] as PackedInt32Array)[t]
			if _cur == _hook_clip and _hook_left > 0:  # Run 16 B: the hook throw plays the clip's drawings in its own order
				fr = mini(HOOK_THROW_FRAMES[clampi(int(_phase) - 1, 0, HOOK_THROW_FRAMES.size() - 1)], sprite.sprite_frames.get_frame_count(_cur) - 1)
			_foot_dx = 0.0
		var prev_fr: int = _loco_fr
		var prev_clip: StringName = _shown_clip
		_shown_clip = _cur
		_prev_clip = _cur
		_show_loco(_cur, fr)
		if _cur == &"run" and (fr != prev_fr or prev_clip != &"run") and RUN_CONTACT_DRAWINGS.has(fr):
			Events.hero_footstep.emit(hero.global_position, RUN_CONTACT_DRAWINGS[fr], &"run")
	else:
		_foot_dx = 0.0
		_shown_clip = _cur
		_prev_clip = _cur
		_show_loco(_cur, 0)
	_ease_update()


var _shown_clip: StringName = &""


## Run 20 A (HeroFeel SWING SETTLE; GG live 11:05, "polish the basic attack animations"): a ground swing that ends in a wide stance and hands
## over to standing used to pop from the stance to the standing drawing in one tick (sword_up, the sword chain's first two blows, the air
## swing's carry, the down-air's landing drawing). Now he rises out of it: the landing clip's half-risen drawings (jump_land 3..5, SETTLE_TICKS ticks) play first. Only
## standing still on the floor: a run, a jump, a dash or the next swing cut it at once (the landing pick needs |vx| < 40).
const SETTLE_FROM: Array[StringName] = [&"sword_up", &"sword_hit1", &"sword_hit2", &"sword_hit1_upfwd", &"sword_hit2_upfwd", &"sword_down_down", &"sword_down"]
const SETTLE_PHASE: int = 7  ## jump_land holds [2, 2, 3, 3, 2, 2]: tick 7 is its drawing 3 (half risen)
const SETTLE_TICKS: int = 7
## Run 23 A (item 1, the pogo landing snap 9 px): the pogo's stretched drawings (51 px tall) rise straight into jump_land drawing 4 (6 px or less by the
## audit's overlay), not drawing 3 (9-10 px). Other swings keep SETTLE_PHASE.
const SETTLE_PHASE_BY: Dictionary[StringName, int] = {&"sword_down_down": 10}
var _settle_phase: int = -1
var settles_total: int = 0  ## tests


func _settle_start(from_clip: StringName) -> void:
	if hero == null or not hero.is_on_floor() or absf(hero.velocity.x) >= 40.0 or not _clips.has(&"jump_land"):
		return
	if not SETTLE_FROM.has(StringName(String(from_clip).trim_suffix("_run"))) or not HeroFeel.on(&"r20a_swing_settle"):
		return
	_land_hard = false
	_land_until = _ticks + SETTLE_TICKS + 1
	_settle_phase = int(SETTLE_PHASE_BY.get(StringName(String(from_clip).trim_suffix("_run")), SETTLE_PHASE))
	_cur = &""  # the landing clip starts on the next locomotion tick, at the half-risen drawing
	settles_total += 1


## Rule 17: the run drawing is a function of the ground covered. Each drawing owns RUN_STRIDE[k] px of floor; inside it the legs are shifted back so the
## planted boot stays where it touched down (_foot_dx, whole pixels, facing right; forward is +).
func _run_frame(dx: float) -> int:
	if not F2Tunables.get_b(&"r6a_run_dist", true):
		# OLD: by time, the speed only scales the rate (Run 05)
		var a: Dictionary = _anims[&"run"]
		var rate: float = clampf(absf(hero.velocity.x) / RUN_REF_SPEED, 0.4, 1.0)
		var t: int = int(_phase) % int(a["ticks"])
		_phase += rate
		_foot_dx = 0.0
		return (a["t2f"] as PackedInt32Array)[t]
	_run_dist += absf(dx)
	var cycle: float = 0.0
	for s: float in RUN_STRIDE:
		cycle += s
	var d: float = fposmod(_run_dist, cycle)
	var acc: float = 0.0
	var k: int = RUN_STRIDE.size() - 1
	for i: int in RUN_STRIDE.size():
		if d < acc + RUN_STRIDE[i]:
			k = i
			break
		acc += RUN_STRIDE[i]
	_run_k = k
	var inside: float = d - acc
	var fwd: float = 1.0 if dx * float(hero.facing) >= 0.0 else -1.0
	_foot_dx = -roundf(inside - RUN_STRIDE[k] * 0.5) * fwd if F2Tunables.get_b(&"r6a_foot_lock", true) else 0.0
	_phase = float(k)
	return k


## Run 06 A (session 3): the run start by distance. Same maths as _run_frame with START_STRIDE: drawing k owns START_STRIDE[k] px of floor, inside it the legs shift back
## so the planted boot stays where it touched the floor. The last drawing holds until the clip ends.
func _start_total() -> float:
	var t: float = 0.0
	for v: float in START_STRIDE:
		t += v
	return t


func _start_frame() -> int:
	var d: float = _rs_dist
	var acc: float = 0.0
	var k: int = START_STRIDE.size() - 1
	for i: int in START_STRIDE.size():
		if d < acc + START_STRIDE[i]:
			k = i
			break
		acc += START_STRIDE[i]
	var inside: float = minf(d - acc, START_STRIDE[k])
	_foot_dx = -roundf(inside - START_STRIDE[k] * 0.5) if F2Tunables.get_b(&"r6a_foot_lock", true) else 0.0
	_phase = float(k)
	return k


## The MoveRunner says which drawing of which clip (it owns the timing). On the upper layer the legs keep running under the swing; a full drawing
## replaces the whole body. A move with no PixelLab drawing of its own asks for a rig animation name: nothing is held then, he keeps moving normally.
func show_drawing(anim: StringName, index: int) -> void:
	if not _loaded or sprite == null or sprite.sprite_frames == null:
		return
	if not has_anim(anim):
		_bow_off()
		if _held:
			_held = false
			_att_layered = false
			_show_loco(_cur, _loco_fr)
		return
	var brace: StringName = _r21_charge_clip(anim)
	if brace != anim:
		anim = brace
		index = 0
	anim = _dir_variant(anim)  # Run 06 A s3: the aimed sword hit's own drawings (up-forward, down-forward, the pogo straight down)
	if anim == &"dash_slash" and not F2Tunables.get_b(&"r12b_dash_slash", true) and _anims.has(&"dash_slash_r11"):
		anim = &"dash_slash_r11"  # Run 12 B: the OFF row
	_ease = Vector2.ZERO  # Run 10 A: an attack drawing is never shifted (its sword, bow and arc follow it); _ease_update records where it is
	var full_new: bool = attack_body_new() and _anims.has(anim) and not NON_ACTION_CLIPS.has(anim)
	if full_new:
		if not _held:
			_att_ver = _pick_version(anim)  # Run 07 A: latched at the move's start (running into it, in the air, standing)
		elif NO_LOCK_RUN.has(_att_ver) and (not hero.is_on_floor() or absf(hero.velocity.x) <= RUN_ATTACK_MIN_SPEED):
			_att_ver = anim  # Run 24 A: the running guard stops running with him (blocked, braked, off a ledge): the standing guard from here
		if _anims.has(_att_ver) and String(_att_ver).begins_with(String(anim)):
			var base_n: int = int((_anims[anim] as Dictionary)["count"]) if _anims.has(anim) else 0
			anim = _att_ver
			var va: Dictionary = _anims[anim]
			_att_soft = base_n > 0 and int(va["count"]) != base_n
			if _att_soft:  # Run 10 A (item 5): a version with more drawings than the standing clip is drawn by the move's own tick
				var rn: MoveRunner = hero.combat.runner if hero.combat != null else null
				if rn != null and rn.running:
					var vt: PackedInt32Array = va["t2f"]
					index = vt[clampi(rn.frame, 0, vt.size() - 1)]
	_carry_clip = &""  # Run 18 B: a new attack drawing ends a carry
	if _settle_phase >= 0 or _land_until > _ticks:
		_land_until = -1  # Run 20 A: a new swing ends a settle (or a landing) at once
		_settle_phase = -1
	if full_new and F2Tunables.get_b(SWAP_ROW, true):
		var sw: StringName = _swing_swap(anim)
		if sw != &"" and _anims.has(sw):
			var rn0: MoveRunner = hero.combat.runner if hero.combat != null else null
			var from_ticks: int = int((_anims[anim] as Dictionary)["ticks"])
			var st: PackedInt32Array = (_anims[sw] as Dictionary)["t2f"]
			var mf: int = rn0.frame if rn0 != null and rn0.running else 0
			index = st[clampi(int(float(mf) * float(st.size()) / float(maxi(from_ticks, 1))), 0, st.size() - 1)]
			anim = sw
			_att_ver = sw
			_att_soft = false
			swaps_total += 1
	var rn1: MoveRunner = hero.combat.runner if hero.combat != null else null
	_last_move_f = rn1.frame if rn1 != null and rn1.running else -1
	var lag_before: float = _att_lag if _held else (roundf(_r22_shown) if Engine.get_physics_frames() - _r22_frame <= R22_CARRY_F else 0.0)  # Run 22 A: the lag on screen last tick (a chain: the last swing's)
	_att_lag = 0.0
	if full_new and String(_att_ver).ends_with("_run") and not NO_LOCK_RUN.has(_att_ver) and F2Tunables.get_b(&"r7a_attack_lock", true):  # Run 10 A: from the first tick (run_version_on() waits for _held)
		# Run 07 A (session 3): the plant follows the BOOT, not the drawing. P = where the planted boot touched the floor (forward coordinate); each tick the drawing is held back by
		# hx + its own planted boot - P, so the same boot stays put across drawings (hit 2's one-tick swing drawings glided 4 px a tick before). When the lag leaves the range
		# (the drawing shows the other boot, or the ground ran out) the boot re-plants: the body steps forward ATT_LOCK_STEP px, like a run stride.
		var hxf: float = hero.global_position.x * float(hero.facing)
		var bx: float = _plant_boot_x(anim, index)
		var lag: float = 0.0
		if not _att_plant_on:
			_att_plant_on = true
			# Run 10 A (item 1): the running swing's first drawing starts where the run drawing was (it sat up to 11 px behind: a pop). The boot plants
			# that far ahead and the hero catches up with it, which is the foot lock's own motion; never more than ENTRY_LEAD px.
			lag = _entry_lag(anim, index)
			_att_lock_lo = minf(ATT_LOCK_MIN, lag)
			_att_plant_p = hxf + bx - lag
		else:
			lag = hxf + bx - _att_plant_p
			if lag >= ATT_LOCK_MIN:
				_att_lock_lo = ATT_LOCK_MIN
			var lmax: float = ATT_LOCK_MAX_SOFT if _att_soft else ATT_LOCK_MAX
			var lstep: float = ATT_LOCK_STEP_SOFT if _att_soft else ATT_LOCK_STEP
			if lag > lmax + 0.01 or lag < _att_lock_lo - 0.01:
				lag = lmax - lstep if lag > lmax else 0.0  # ran out of ground: step forward and plant again with 3 ticks of room
				_att_plant_p = hxf + bx - lag
		var shown: float = lag
		if F2Tunables.get_b(R22_SLIDE_ROW, true):
			var pf: int = Engine.get_physics_frames()
			if pf != _r22_frame:
				_r22_prev = _r22_shown if pf - _r22_frame <= R22_CARRY_F else lag  # a chain carries the last swing's lag, a fresh swing starts at its own
				_r22_frame = pf
			shown = maxf(lag, _r22_prev - F2Tunables.get_f(R22_SLIDE_STEP_ROW, 3.0))  # Run 22 A: the lag may fall only a few px a tick (the boot re-plants as a slide)
			_r22_slide = shown - lag
			if _r22_slide > 0.0:
				r22_slid += 1
			_r22_shown = shown
		_att_lag = roundf(shown)
	else:
		_att_lock_idx = -1
		_att_plant_on = false
	var up_anim: StringName = StringName("U_%s" % anim)
	var layered: bool = layers_on() and sprite.sprite_frames.has_animation(up_anim) and _wants_layered() and not full_new
	if _acts.has(anim) and not full_new:  # Run 06 A (session 2): a data-driven upper clip, in the direction latched at the press
		up_anim = _act_anim(anim)
		layered = true
	var was_split: bool = _att_layered
	_held = true
	_att_layered = layered
	_set_facing(hero.facing)
	if layered:
		_sword_off()  # the upper cut of the Run 06 body has its blade painted in
		_bow_off()
		sprite.animation = up_anim
		sprite.frame = clampi(index, 0, sprite.sprite_frames.get_frame_count(up_anim) - 1)
		sprite.pause()
		if not was_split:
			_show_loco(_cur, _loco_fr)  # the legs appear this very tick (the visual's own step may already have run)
		else:
			_apply_offset()
		_ease_update()
		return
	_split = false
	_foot_dx = 0.0
	if legs != null:
		legs.visible = false
	if sprite.animation != anim:
		sprite.animation = anim
	sprite.pause()
	sprite.frame = clampi(index, 0, sprite.sprite_frames.get_frame_count(anim) - 1)
	_aim_src = anim  # Run 12 B: _r12_aim_step may replace this drawing later this tick
	_aim_src_i = sprite.frame
	_aim_on = false
	_r21e_smooth(anim, sprite.frame, _att_lag - lag_before)
	_apply_offset()
	_update_sword()
	_update_bow()
	_update_hand_glow()
	_ease_update()


## Run 07 A (session 3): the x of the planted boot in drawing `index` of clip `anim` (facing right): the centre of the run of opaque pixels that holds the lowest row
## (runs split by gaps of 3 columns or more). The same measure tests/r7_a2_test.gd uses for the foot slide. Cached per drawing.
func _plant_boot_x(anim: StringName, index: int) -> float:
	var key: String = "%s:%d" % [String(anim), index]
	if _plant_cache.has(key):
		return float(_plant_cache[key])
	var res: float = 0.0
	var sf: SpriteFrames = sprite.sprite_frames
	if sf != null and sf.has_animation(anim) and index >= 0 and index < sf.get_frame_count(anim):
		var img: Image = HeroWarmup.frame_image(sf.get_frame_texture(anim, index))  # Run 11 D: one sheet read per session, not per drawing
		var low: int = -1
		for y: int in range(img.get_height() - 1, -1, -1):
			for x: int in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					low = y
					break
			if low >= 0:
				break
		if low >= 1:
			var cols: Array[int] = []
			for x: int in img.get_width():
				for y: int in range(low - 1, low + 1):
					if img.get_pixel(x, y).a > 0.5:
						cols.append(x)
						break
			var lowest_x: int = -1
			for x: int in img.get_width():
				if img.get_pixel(x, low).a > 0.5:
					lowest_x = x
					break
			var lo: int = lowest_x
			var hi: int = lowest_x
			var changed: bool = true
			while changed:
				changed = false
				for c: int in cols:
					if c >= lo - 3 and c < lo:
						lo = c
						changed = true
					if c > hi and c <= hi + 3:
						hi = c
						changed = true
			res = (float(lo) + float(hi)) * 0.5
	_plant_cache[key] = res
	return res


## Run 06 A (session 3, A2 sword): the drawing set of an aimed sword move. Up-forward and down-forward (latched at the press, `aim_dir`) swap the clip for its
## `<clip>_upfwd` / `<clip>_downfwd` twin (same drawings and holds, the blade re-aimed offline: tools/pixellab/reaim_clip.py), the down-air pogo / slam shows
## `sword_down_down` (blade straight down). A clip with no twin keeps its own drawings; F2 BODY > SWORD DIRECTIONS OLD turns all of it off.
func _dir_variant(anim: StringName) -> StringName:
	if sprite == null or sprite.sprite_frames == null or not F2Tunables.get_b(&"r6a_sword_dirs", true):
		return anim
	var v: StringName = anim
	if anim == &"sword_down":
		v = &"sword_down_down"
	elif aim_dir == &"upfwd" or aim_dir == &"downfwd":
		v = StringName("%s_%s" % [anim, aim_dir])
	elif (aim_dir == &"up" or aim_dir == &"down") and (String(anim).begins_with("magic_") or String(anim).begins_with("bow_")):  # Run 09: the bow's up / down bands too  # Run 07 B: the magic casts have drawings for up and down too
		v = StringName("%s_%s" % [anim, aim_dir])
	return v if v != anim and sprite.sprite_frames.has_animation(v) else anim


## The running move is on the upper layer: an `upper` move always; a committed one (plant) while he still runs into it (its legs slow down with him).
func _wants_layered() -> bool:
	var d: AttackData = hero.combat.runner.data if hero.combat != null and hero.combat.runner != null else null
	if d == null:
		return false
	if d.layer == &"upper":
		return true
	return d.plant and hero.is_on_floor() and absf(hero.velocity.x) > PLANT_MIN_SPEED


func release_drawing() -> void:
	if not _held:
		return
	var last: StringName = sprite.animation if sprite != null else &""
	_carry_start()
	if _carry_clip == &"":
		_settle_start(last)
	_held = false
	_att_layered = false
	_att_ver = &""
	_bow_off()
	_show_loco(_cur, _loco_fr)  # the locomotion drawing carries on (no restart from the first drawing)
	_ease_update()  # Run 10 A: eases from where the attack drawing was (a running swing's drawing is held back on its planted boot)


## What the camera, the dash images and the tests ask: every sprite that draws the body this tick (legs first, then the upper / full).
func body_sprites() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	if legs != null and legs.visible:
		out.append(legs)
	if sprite != null:
		out.append(sprite)
	return out


## Night 02 light hook (Hero.set_light_material puts the room's character light on the hero node): both body layers use their parent's material while a
## light material is set, as the old rig's did. Run 05 left this empty, so the PixelLab hero stood unlit (and dark on a dark wall) in the lit rooms.
func set_light_material(mat: Material) -> void:
	var lit: bool = mat != null and F2Tunables.get_b(&"r6a_room_light", true)
	if sprite != null:
		sprite.use_parent_material = lit
	if legs != null:
		legs.use_parent_material = lit
	if sword != null:
		sword.use_parent_material = lit


func set_weapon_tier(tier: int) -> void:
	weapon_tier = clampi(tier, 1, 8)  # Run 07 A: the tier picks the sword sheet (1 to 3 the steel blade, 4 to 7 the big blade, 8 the Ichor blade); the body does not change


func weapon_visible() -> bool:
	return _sword_shown


func weapon_kind(_anim: StringName) -> StringName:
	return &""


## Run 07 A: which sheet the weapon tier draws (the contract: tiers 4 and 8 are other drawings in the same layer; 5 to 7 use the big blade).
func _sword_tier_sheet() -> int:
	return 1  # Run 09 A4 (brief: weapon tiers are recolour + glow + particle, never new drawings): the tier-1 blade, recoloured by WeaponLook (Run 22 B1: the Run 07 tier sheets are retired)


func _sword_off() -> void:
	if _sword_shown and sword != null:
		sword.visible = false
	_sword_shown = false
	_sword_pose = {}


## Run 07 A (rule 1): puts the sword layer on the hand socket of the drawing on screen. The cell is the sheet's, picked by the stored angle (a multiple of 11.25 degrees); the grip pixel of the cell
## lands on the hand pixel of the drawing (mirrored by facing like the body is), so the same angle is the same pixels on every frame of every clip. Nothing is rotated or scaled.
func _update_sword() -> void:
	if sword == null or sprite == null or _sword_sheets.is_empty() or (EmptyHands.on() and EmptyHands.story_unarmed()):  # Run 28 F: no blade before the awakening
		_sword_off()
		return
	var clip: StringName = sprite.animation
	if not _sword_keys.has(clip) or not _clips.has(clip):
		_sword_off()
		return
	var keys: Array = _sword_keys[clip]
	var key: Dictionary = keys[clampi(sprite.frame, 0, keys.size() - 1)] as Dictionary
	var c: Dictionary = _clips[clip]
	var anchor: Vector2i = c["anchor"]
	var step: float = float(_sword_info.get("step", 11.25))
	var n: int = int(_sword_info.get("angles", 32))
	var k: int = posmod(roundi(float(key["angle"]) / step), n)
	var cell: int = int((_sword_info["cell"] as Array)[0])
	var grip: Array = _sword_info["grip"] as Array
	var tier: int = _sword_tier_sheet()
	if not _sword_sheets.has(tier):
		tier = 1
	var left: bool = sprite.flip_h
	var s: float = -1.0 if left else 1.0
	var hx: float = float(key["x"]) - float(anchor.x)
	var hy: float = float(key["y"]) - float(anchor.y)
	var base: Vector2 = sprite.position + Vector2(-_att_lag * s, 0.0) + Vector2(roundf(_r21e_d.x) * s, roundf(_r21e_d.y))  # the sword stays in the hand of the held-back (Run 21 E: or eased) drawing
	sword.texture = _sword_sheets[tier]
	var form_sheet: Texture2D = WeaponForms.sword_sheet()  # Run 12 D: a sword form: its own drawing, the same cell and grip
	if form_sheet != null:
		sword.texture = form_sheet
	var cols: int = int(_sword_info.get("columns", 16))
	sword.region_rect = Rect2(float((k % cols) * cell), float(floori(float(k) / float(cols)) * cell), float(cell), float(cell))  # 2 rows of 16 cells
	sword.flip_h = left
	# the grip pixel (index g) of the cell sits on the hand pixel: right-facing the cell's left edge is hx - g, mirrored it is -hx - (cell - g)
	var px: float = (-hx - float(cell - int(grip[0]))) if left else (hx - float(int(grip[0])))
	sword.position = base + Vector2(px, hy - float(int(grip[1])))
	sword.use_parent_material = sprite.use_parent_material
	WeaponLook.apply(sword, &"ferrum", WeaponTiers.tier_of(&"ferrum"))  # Run 09 A4
	sword.visible = true
	var front: bool = bool(key.get("front", true))
	if front != _sword_front or not _sword_shown:
		_sword_front = front
		var par: Node = sprite.get_parent()
		var at: int = sprite.get_index() + 1 if front else (legs.get_index() if legs != null else sprite.get_index())
		par.move_child(sword, clampi(at, 0, par.get_child_count() - 1))
	_sword_shown = true
	# the contract's pose (HeroVisual.sword_pose): hero-local, mirrored by facing
	var len_px: float = float(((_sword_info["tiers"] as Dictionary)[str(tier)] as Dictionary).get("len", 34.0))
	var ang: float = float(key["angle"])
	var screen_ang: float = 180.0 - ang if left else ang
	var hand: Vector2 = base + Vector2(s * (hx + 0.5), hy + 0.5)
	var dirv: Vector2 = Vector2(cos(deg_to_rad(screen_ang)), sin(deg_to_rad(screen_ang)))
	_sword_pose = {"hand": hand, "tip": hand + dirv * len_px, "angle": fposmod(screen_ang, 360.0), "front": front, "len": len_px, "tier": tier}


## Run 09 A1: the bow layer on the bow hand of the ranger drawing on screen (game/actors/bow_layer.gd), turned to the aim (HeroCombat.bow_aim_k).
func _update_bow() -> void:
	if bow_layer == null or sprite == null or not bow_layer.has_clip(sprite.animation) or not _clips.has(sprite.animation):
		_bow_off()
		return
	var aim_k: int = int(hero.combat.call(&"bow_aim_k")) if hero != null and hero.combat != null and hero.combat.has_method(&"bow_aim_k") else 0
	var rn: MoveRunner = hero.combat.runner if hero != null and hero.combat != null else null
	var full: bool = rn != null and rn.running and rn.data != null and rn.data.type == &"sagitta" and rn.data.is_hold() and rn.frame >= rn.data.hold_f
	var now: int = Engine.get_physics_frames()
	if full and _bow_full_at < 0:
		_bow_full_at = now
	elif not full:
		_bow_full_at = -1
	var flash: bool = full and now - _bow_full_at < BOW_FLASH_F  # the runner waits on the hold frame: count ticks since it got there
	bow_layer.update(sprite.animation, sprite.frame, (_clips[sprite.animation] as Dictionary)["anchor"] as Vector2i, sprite, aim_k, _att_lag, flash, bow_layer.key_of(_aim_src, _aim_src_i) if _aim_on else {})


## Run 09 A4: the tier-6+ sparks of the sword (WeaponSparks, behind the body) and the bow (BowLayer.sparks), stepped every physics tick.
var _sword_sparks: WeaponSparks = null


func _build_sword_sparks() -> void:
	if _sword_sparks != null and is_instance_valid(_sword_sparks):
		_sword_sparks.queue_free()
	_sword_sparks = null
	if sword == null or sprite == null:
		return
	_sword_sparks = WeaponSparks.new()
	_sword_sparks.name = "SwordSparks"
	_sword_sparks.weapon = &"ferrum"
	_sword_sparks.source = sword
	sprite.get_parent().add_child(_sword_sparks)
	sprite.get_parent().move_child(_sword_sparks, sprite.get_index())


func _step_sparks() -> void:
	var f: int = Engine.get_physics_frames()
	if _sword_sparks != null and is_instance_valid(_sword_sparks):
		_sword_sparks.tier = WeaponTiers.tier_of(&"ferrum")
		_sword_sparks.step(f, _sword_shown)
	if bow_layer != null and bow_layer.sparks != null and is_instance_valid(bow_layer.sparks):
		bow_layer.sparks.tier = WeaponTiers.tier_of(&"sagitta")
		bow_layer.sparks.step(f, bow_layer.shown)


func _bow_off() -> void:
	if bow_layer != null and bow_layer.shown:
		bow_layer.off()
	if _hand_glow != null and is_instance_valid(_hand_glow):
		_hand_glow.hide_glow()


## Run 09 A4: the magic tier's hand glow (HandGlow) on a magic drawing from tier 4 (data/weapon_looks.json arcanum glow).
var _hand_glow: HandGlow = null


func _update_hand_glow() -> void:
	if sprite == null:
		return
	if _hand_glow == null or not is_instance_valid(_hand_glow):
		_hand_glow = HandGlow.new()
		sprite.get_parent().add_child(_hand_glow)
		sprite.get_parent().move_child(_hand_glow, sprite.get_index() + 1)
	var clip: StringName = sprite.animation
	var tier: int = WeaponTiers.tier_of(&"arcanum")
	var glow: String = String(WeaponLook.look(&"arcanum", tier).get("glow", ""))
	if not String(clip).begins_with("magic_") or tier < 4 or glow == "" or not _clips.has(clip):
		_hand_glow.hide_glow()
		return
	var tip: Vector2 = MagicTips.tip(clip, sprite.frame)
	var anchor: Vector2i = (_clips[clip] as Dictionary)["anchor"]
	_hand_glow.show_on(sprite, clip, sprite.frame, tip + Vector2(anchor) if tip != Vector2.INF else Vector2.INF, glow)


## Run 10 A: the transition ease, run after every change of the drawing on screen (several times a tick is fine: it decays once a tick).
## Reads the visible body's centroid (hero-local, facing right) and compares it with last tick's; a change of clip that moves it more than
## EASE_MIN starts an offset that keeps the body where it was, then the offset melts away.
func _ease_update() -> void:
	if sprite == null or sprite.sprite_frames == null or hero == null:
		return
	var f: int = Engine.get_physics_frames()
	var face: int = -1 if sprite.flip_h else 1
	var key: String = String(sprite.animation) + ("|" + String(legs.animation) if _split and legs != null and legs.visible else "")
	var fkey: String = "%s:%d" % [sprite.animation, sprite.frame]  # Run 22 A: the drawing on screen (a jump inside one clip)
	var on: bool = F2Tunables.get_b(&"r10a_ease", true) and not _held
	var old: Vector2 = _ease
	var c_vis: Vector2 = _body_centroid()
	if c_vis == Vector2.INF:
		return
	var c_raw: Vector2 = c_vis - Vector2(roundf(_ease.x), roundf(_ease.y))
	if not on:
		_ease = Vector2.ZERO
	elif key != _ease_key and _ease_c != Vector2.INF:
		var want: Vector2 = _ease_c - c_raw
		if face != _ease_face:  # a turn (skid -> run the other way): keep the body where it was in the world, not in his own facing
			want.x = (float(_ease_face) * _ease_c.x - float(face) * c_raw.x) * float(face)
		want.x = clampf(want.x, -EASE_MAX, EASE_MAX)
		want.y = clampf(want.y, -EASE_MAX, EASE_MAX) if not hero.is_on_floor() else 0.0  # on the floor the boots stay on the floor
		_ease = want if want.length() > EASE_MIN else Vector2.ZERO
		if on and not hero.is_on_floor() and R23_AIR_ENTRY.has(fkey):  # Run 23 A: an air entry whose centroid seat is the snap (the air dash: 9 px)
			_ease = R23_AIR_ENTRY[fkey]
		if on and hero.is_on_floor() and F2Tunables.get_b(R22_STRIKE_ROW, true):  # Run 22 A: the ground dash's lunge: the centroid ease leaves 7 px of it (best overlay)
			var gj: Variant = (r22_jumps().get("generic", {}) as Dictionary).get("*>" + fkey)
			if gj is Array and (gj as Array).size() == 2:
				var gp: Vector2 = Vector2(float((gj as Array)[0]), 0.0)
				var gc: float = F2Tunables.get_f(R22_STRIKE_CAP_ROW, 4.0)
				if absf(gp.x) > gc:
					_ease.x -= gp.x * (absf(gp.x) - gc) / absf(gp.x)
	elif f != _ease_frame:
		var l: float = _ease.length()
		var lstep: bool = _split and legs != null and legs.frame != _ease_lfr  # the run's foot lock steps the body this tick: do not add the ease's own step to it
		if l > 0.0 and not lstep:
			var step: float = clampf(l * EASE_RATE, 1.0, EASE_STEP if not _split else EASE_STEP_RUN)
			_ease = _ease * (maxf(0.0, l - step) / l)
		if on and fkey != _ease_fkey and not _split and F2Tunables.get_b(R22_STRIKE_ROW, true):
			var lj: Variant = (r22_jumps().get("loco", {}) as Dictionary).get(_ease_fkey + ">" + fkey)  # Run 22 A: a jump between two drawings of one clip (skid 0 -> 1: 8 px)
			if lj is Array and (lj as Array).size() == 2:
				var pop: Vector2 = Vector2(float((lj as Array)[0]), float((lj as Array)[1]))
				if hero.is_on_floor():
					pop.y = 0.0
				var m: float = maxf(absf(pop.x), absf(pop.y))
				var cap: float = F2Tunables.get_f(R22_STRIKE_CAP_ROW, 4.0)
				if m > cap:
					_ease = (_ease - pop * ((m - cap) / m)).clamp(Vector2(-EASE_MAX, -EASE_MAX), Vector2(EASE_MAX, EASE_MAX))
		if hero.is_on_floor():
			_ease.y = 0.0
	if bow_layer != null and bow_layer.shown:
		_ease = Vector2.ZERO  # the bow layer has its own socket on the drawing
	if not _ease.is_equal_approx(old):
		_apply_offset()
	_ease_c = c_raw + Vector2(roundf(_ease.x), roundf(_ease.y))
	_ease_key = key
	_ease_fkey = fkey
	_ease_lfr = legs.frame if legs != null else -1
	_ease_face = face
	_ease_frame = f


## Run 10 A: the lag that puts a running swing's first drawing where the body was last tick (negative = shown ahead of its planted boot), 0 when
## there is nothing to match (a turn, the first tick, TRANSITION EASE off).
func _entry_lag(anim: StringName, index: int) -> float:
	if not F2Tunables.get_b(&"r10a_ease", true) or _ease_c == Vector2.INF or _ease_face != hero.facing or not _clips.has(anim):
		return 0.0
	var sf: SpriteFrames = sprite.sprite_frames
	if sf == null or not sf.has_animation(anim) or index < 0 or index >= sf.get_frame_count(anim):
		return 0.0
	var key: String = "%d|%s|%d" % [sf.get_instance_id(), String(anim), index]
	var st: Array = _cent_cache.get(key, []) as Array
	if st.is_empty():
		var tmp_a: StringName = sprite.animation
		var tmp_f: int = sprite.frame
		sprite.animation = anim
		sprite.frame = index
		st = _frame_stats(sprite)
		sprite.animation = tmp_a
		sprite.frame = tmp_f
	if float(st[2]) <= 0.0:
		return 0.0
	var anchor: Vector2i = (_clips[anim] as Dictionary)["anchor"]
	var cx: float = float(st[0]) / float(st[2]) - float(anchor.x)  # facing right, hero-local (a full drawing's offset puts its anchor on the origin)
	return clampf(roundf(cx - _ease_c.x), -ENTRY_LEAD, 0.0)


## The opaque pixels' centroid of the body sprites on screen, hero-local px, facing right (Vector2.INF when nothing is drawn).
func _body_centroid() -> Vector2:
	var sx: float = 0.0
	var sy: float = 0.0
	var n: float = 0.0
	for ci: CanvasItem in body_sprites():
		var s: AnimatedSprite2D = ci as AnimatedSprite2D
		if s == null or not s.visible or s.sprite_frames == null or not s.sprite_frames.has_animation(s.animation):
			continue
		var st: Array = _frame_stats(s)
		if float(st[2]) <= 0.0:
			continue
		var ox: float = -s.offset.x if s.flip_h else s.offset.x
		var x0: float = (-s.position.x if s.flip_h else s.position.x) + ox - float(st[3]) * 0.5
		var y0: float = s.position.y + s.offset.y - float(st[4]) * 0.5
		sx += float(st[0]) + x0 * float(st[2])
		sy += float(st[1]) + y0 * float(st[2])
		n += float(st[2])
	if n <= 0.0:
		return Vector2.INF
	return Vector2(sx / n, sy / n)


func _frame_stats(s: AnimatedSprite2D) -> Array:
	var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
	if _cent_cache.has(key):
		return _cent_cache[key] as Array
	var out: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	var img: Image = HeroWarmup.frame_image(tex)  # Run 11 D: was tex.get_image() (a whole-sheet GPU read per new drawing: 18-25 ms ticks)
	if img != null:
		if img.is_compressed():
			img.decompress()
		var sx: float = 0.0
		var sy: float = 0.0
		var n: float = 0.0
		for y: int in img.get_height():
			for x: int in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					sx += float(x)
					sy += float(y)
					n += 1.0
		out = [sx, sy, n, float(img.get_width()), float(img.get_height())]
	_cent_cache[key] = out
	return out


## Run 07 contract (HeroVisual.sword_pose): the sword on screen this tick, or {}.
func sword_pose() -> Dictionary:
	return _sword_pose.duplicate() if _sword_shown else {}


func debug_state() -> Dictionary:
	var shown: String = String(sprite.animation).trim_prefix("U_") if sprite != null else String(_cur)  # the clip, whichever layer draws it
	var d: Dictionary = {"anim": shown, "frame": sprite.frame if sprite != null else -1, "phase": snappedf(_phase, 0.01), "weapon": false, "tier": weapon_tier, "body": "pixellab",
		"split": _split, "legs": String(legs.animation) if legs != null and legs.visible else "", "legs_frame": legs.frame if legs != null and legs.visible else -1, "foot_dx": _foot_dx}
	if _sword_shown:
		d["sword"] = {"angle": snappedf(float(_sword_pose.get("angle", 0.0)), 0.01), "front": _sword_front, "tier": int(_sword_pose.get("tier", 1))}
	if _held and _att_ver != &"":
		d["ver"] = String(_att_ver)
	var snd: Array = _new_sounds()
	if not snd.is_empty():
		d["sound"] = snd  # the engine's own sound calls of this tick (SoundCues.id_log), for the proof mixes: a Movie Maker audio track is unusable (saturated)
	return d


var _snd_seen: Dictionary = {}  ## "tick|id" of sound calls already reported
var _snd_floor: int = 0


## Sound calls logged by SoundCues since the last row: {id, files, pitches, db, tick}.
func _new_sounds() -> Array:
	var out: Array = []
	for e: Dictionary in SoundCues.id_log:
		var t: int = int(e["tick"])
		if t < _snd_floor:
			continue
		var key: String = "%d|%s" % [t, String(e["id"])]
		if _snd_seen.has(key):
			continue
		_snd_seen[key] = true
		out.append({"id": String(e["id"]), "files": e["files"], "pitches": e["pitches"], "db": e["db"], "tick": t})
	_snd_floor = maxi(0, Engine.get_physics_frames() - 2)
	if _snd_seen.size() > 96:
		_snd_seen.clear()
	return out


## Global position of a named socket, mirrored by facing (fixed offsets for now; per-drawing sockets are a next step).
func socket(socket_name: StringName) -> Vector2:
	if socket_name == &"hand_r" and sprite != null and (sprite.animation == &"grapple_hang_ledge" or sprite.animation == &"grapple_hang_wall"):
		var grips: Array = _read_json_cached(sprite.animation).get("grip", []) as Array  # Run 12 B: the rope leaves the raised fist of the hang, not the hip
		if not grips.is_empty():
			var g: Array = grips[clampi(sprite.frame, 0, grips.size() - 1)] as Array
			return hero.global_position + Vector2(float(g[0]) * (-1.0 if sprite.flip_h else 1.0) + _hang_dx, float(g[1]) + _hang_dy)
	if (socket_name == &"bow_string" or socket_name == &"bow_hand") and bow_layer != null and bow_layer.shown:  # Run 09 A1: the arrow leaves the bow hand
		return hero.global_position + bow_layer.hand_local()
	if _sword_shown and not _sword_pose.is_empty():  # Run 07 A: the blade on screen is the weapon: its hand, tip and base
		if socket_name == &"weapon_tip":
			return hero.global_position + (_sword_pose["tip"] as Vector2)
		if socket_name == &"sword_hand" or socket_name == &"weapon_base":
			return hero.global_position + (_sword_pose["hand"] as Vector2)
	if (socket_name == &"cast_r" or socket_name == &"cast_l") and _held and _att_layered and sprite != null:
		# Run 06 A (session 2): the shot leaves the hand of the drawing on screen (the clip's own hand point, shifted like the cut is)
		var key: String = String(sprite.animation).trim_prefix("U_")
		var tips: Array = _act_tips.get(key, []) as Array
		var c: Dictionary = _clips.get(sprite.animation, {})
		if not tips.is_empty() and not c.is_empty():
			var tp: Array = tips[clampi(sprite.frame, 0, tips.size() - 1)] as Array
			var an: Vector2i = c["anchor"]
			var local: Vector2 = Vector2(float(tp[0]) - float(an.x) + _upper_d.x, float(tp[1]) - float(an.y) + _upper_d.y)
			return hero.global_position + Vector2(local.x * float(hero.facing), local.y)
	if (socket_name == &"cast_r" or socket_name == &"cast_l") and _held and not _att_layered and sprite != null:  # Run 07 B: the shot leaves the hand of the full-body drawing on screen
		var mt: Vector2 = MagicTips.tip(sprite.animation, sprite.frame)
		if mt != Vector2.INF:
			return hero.global_position + Vector2(mt.x * float(hero.facing), mt.y)
	var p: Vector2 = SOCKETS.get(socket_name, SOCKETS[&"chest"])
	return hero.global_position + Vector2(p.x * float(hero.facing), p.y)


## Run 22 A: the strike table (tools/r22/a_jumps.py + a_calibrate.py), loaded once: {"strikes": {pair: [dx, dy]}, "entries": {pair: [dx, dy]}}.
static func r22_jumps() -> Dictionary:
	if _r22_jumps.is_empty():
		_r22_jumps = {"strikes": {}, "entries": {}}
		if FileAccess.file_exists(R22_STRIKE_JUMPS):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(R22_STRIKE_JUMPS))
			if d is Dictionary:
				_r22_jumps = d as Dictionary
	return _r22_jumps


## Run 22 A: the lag a running swing shows when its planted lag is `lag`, the last tick showed `prev` and the slide may drop `step` px a tick (pure: tests call it).
static func r22_slide_shown(prev: float, lag: float, step: float) -> float:
	return maxf(lag, prev - step)


## Run 21 E: the jump table (tools/r21/e_jumps.py), loaded once.
static func r21e_jumps() -> Dictionary:
	if _r21e_jumps.is_empty() and FileAccess.file_exists(R21E_JUMPS):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(R21E_JUMPS))
		if d is Dictionary:
			_r21e_jumps = ((d as Dictionary).get("jumps", {}) as Dictionary)
		if _r21e_jumps.is_empty():
			_r21e_jumps = {"": []}
	return _r21e_jumps


## Run 21 E: a sword drawing is shown: when the body jumped from the drawing before (a measured pair), start it where the body was.
## Run 22 A (F2 BODY > R22 SOFTER STRIKES): `dlag` = how far the held-back body's lag moved this tick (px, facing right, + = further back): the pop on screen is
## the drawing's own jump minus that. A pair from the Run 22 table `entries` is laid exactly (the Run 21 way, calibrated by tools/r22/a_calibrate.py); a pair from `strikes`
## (the lunge into a smear / contact drawing) or any lag step keeps at most `r22a_strike_cap` px of its pop, the rest melts away.
func _r21e_smooth(anim: StringName, index: int, dlag: float = 0.0) -> void:
	var key: String = "%s:%d" % [anim, index]
	var lunge: bool = anim == &"dash_slash" and F2Tunables.get_b(R22_STRIKE_ROW, true)  # Run 22 A: the right-click dash slash starts 7 px ahead of the stand
	if not (String(anim).begins_with("sword_") or lunge) or not F2Tunables.get_b(R21E_ROW, true):
		_r21e_last = ""
		_r21e_d = Vector2.ZERO
		return
	var prev: String = _r21e_last if _r21e_last != "" else "%s:%d" % [_r21e_loco_a, _r21e_loco_f]
	if key == prev:
		return
	_r21e_last = key
	var jk: String = prev + ">" + key
	var soft: bool = F2Tunables.get_b(R22_STRIKE_ROW, true)
	var jv: Vector2 = Vector2.ZERO
	var exact: bool = false
	var ent: Variant = (r22_jumps().get("entries", {}) as Dictionary).get(jk) if soft else null
	if ent is Array and (ent as Array).size() == 2:
		jv = Vector2(float((ent as Array)[0]), float((ent as Array)[1]))
		exact = true
	else:
		var j: Variant = r21e_jumps().get(jk)
		if j is Array and (j as Array).size() == 2:
			jv = Vector2(float((j as Array)[0]), float((j as Array)[1]))
			exact = true
		elif soft:
			var st: Variant = (r22_jumps().get("strikes", {}) as Dictionary).get(jk)
			if st == null and lunge:
				st = (r22_jumps().get("generic", {}) as Dictionary).get("*>" + key)  # any drawing into the dash slash's first
			if st is Array and (st as Array).size() == 2:
				jv = Vector2(float((st as Array)[0]), float((st as Array)[1]))
	var d: Vector2 = Vector2.ZERO
	if not soft:
		if not exact:
			return
		d = -jv + _r21e_d  # Run 21
	else:
		var pop: Vector2 = Vector2(jv.x - dlag, jv.y)  # what the body would move on screen this tick
		if hero != null and hero.is_on_floor():
			pop.y = 0.0
		if exact:
			d = -pop + _r21e_d
		else:
			var cap: float = F2Tunables.get_f(R22_STRIKE_CAP_ROW, 4.0)
			var m: float = maxf(absf(pop.x), absf(pop.y))
			if m <= cap:
				return
			d = -pop * ((m - cap) / m) + _r21e_d
	if hero != null and hero.is_on_floor():
		d.y = 0.0  # the boots stay on the floor
	_r21e_d = d.clamp(Vector2(-24.0, -24.0), Vector2(24.0, 24.0))
	_r21e_set_f = Engine.get_physics_frames()
	r21e_eased += 1


## Run 21 E: once a physics tick: the offset melts; the movement drawing on screen is remembered (a swing's entry is measured from it).
func _r21e_tick() -> void:
	if sprite == null:
		return
	if not _held:
		_r21e_last = ""
		_r21e_loco_a = sprite.animation
		_r21e_loco_f = sprite.frame
		if _r21e_d != Vector2.ZERO:
			_r21e_d = Vector2.ZERO
			_apply_offset()
		return
	var l: float = _r21e_d.length()
	if l <= 0.0 or _r21e_set_f == Engine.get_physics_frames():
		return
	var st: float = clampf(l * 0.4, R21E_STEP_MIN, R21E_STEP_MAX)
	_r21e_d = _r21e_d * (maxf(0.0, l - st) / l)
	if _r21e_d.length() < 0.5:
		_r21e_d = Vector2.ZERO
	if hero != null and hero.is_on_floor():
		_r21e_d.y = 0.0
	_apply_offset()
	if sword != null and _sword_shown:
		_update_sword()


## Run 09 B (lane B, the paper doll): gear looks go on through game/hero/paperdoll/paper_doll.gd (a child of this visual). Lane A: please keep this block last.
var paper_doll: PaperDoll


func set_gear(looks: Array) -> void:
	if paper_doll == null or not is_instance_valid(paper_doll):
		paper_doll = PaperDoll.new()
		paper_doll.name = "PaperDoll"
		add_child(paper_doll)
		paper_doll.attach(self)
	paper_doll.set_looks(looks)


func gear_debug() -> Dictionary:
	if paper_doll == null or not is_instance_valid(paper_doll):
		return {"layers": [], "dyes": {}}
	return paper_doll.debug()


## The paper doll's socket on the drawing on screen (hero-local px, top-left of the socket pixel), Vector2.INF when this drawing has none.
func gear_socket(socket_name: StringName) -> Vector2:
	if paper_doll == null or not is_instance_valid(paper_doll):
		var tmp: PaperDoll = PaperDoll.new()
		tmp.visual = self
		var p: Vector2 = tmp.socket_local(socket_name)
		tmp.free()
		return p
	return paper_doll.socket_local(socket_name)

