class_name AttackData
extends Resource
## The ONLY source of frame data for one attack. MoveRunner reads it; nothing
## else owns attack timing. All timings are 60 Hz physics frames, counted from 0 = first startup frame.
## The fx_* act timing block is written by tools/fx_import.gd from the pixelfx
## sheet JSON, so effect timing and hit-stop come from one place.
## tools/motion_check.py reads the same .tres files (keep the names in step with ATTACK_DEFAULTS there).
## Hitbox rects are local to the actor's origin (feet centre), facing right: x forward, y up is negative.

@export var id: StringName
@export_multiline var source: String = ""  ## where these numbers came from

@export_group("Identity")
@export var type: StringName = &"ferrum"  ## ferrum, sagitta, arcanum, umbra
## attack, up_attack, down_attack, dash_attack, parry (what the player pressed)
@export var input_kind: StringName = &"attack"
@export var situation: StringName = &"ground"  ## ground, air, dash, any
@export var next_id: StringName = &""  ## the combo continues with this id when attack is pressed in the cancel window
## true: this move is also an entry point although another move chains to it (alternating hands: bolt L -> bolt R -> bolt L).
@export var chain_entry: bool = false

@export_group("Frame data")
@export var startup_f: int = 6
@export var active_f: int = 3
@export var recovery_f: int = 14
## First frame the recovery may be cancelled by the next attack in the chain (next_id). -1 = no cancel.
@export var cancel_from_f: int = -1
## First frame the recovery may be cancelled by a dash. -1 = no cancel.
@export var dash_cancel_from_f: int = -1

@export_group("Hit")
@export var damage: int = 1
## Hit-stop tier multiplier index: 1..4 -> 0.75 / 1.0 / 1.1 / 1.25.
@export_range(1, 4) var hitstop_tier: int = 2
## Run 04B B1: the impact tier (Impact.TIERS): light, medium, finisher, special, parry. It sets the hit-stop both sides take, the stun, the shake and
## the hit sound slot (V3_NEXT_COMBAT_FEEL.md). Written for every attack by make_attacks.py; the numbers are F2 COMBAT > IMPACT.
@export var impact_tier: StringName = &"light"
@export var knockback_px_s: Vector2 = Vector2(120.0, -40.0)  ## facing right; mirrored by facing
## One rect per active frame (the last repeats). Local to the origin, facing right.
@export var hit_rects: Array[Rect2] = []
@export var pogo: bool = false  ## a hit on a "pogo" node or spike bounces the attacker (down attacks)
@export var parryable: bool = false  ## enemy attacks: a parry in its window reflects/destroys it
@export var crit: bool = false  ## uses the crit impact effect
## Knocks a lab dummy this many px away (StrawDummy.knock). 0 = none. Real enemies read knockback_px_s.
@export var push_px: int = 0
## true: the horizontal knockback points away from the attacker's position (a burst around the hero), not along its facing.
@export var radial: bool = false

@export_group("Movement")
## free (Day 01 default): the attack never moves the hero; normal run, air drift and jump control stay on (Terraria).
## none: friction/gravity as normal. lunge: velocity.x = facing * move_speed. keep: keep the entry speed
## (dash attacks). hang: less gravity in the window (air shots; the air stall). stop: zero horizontal speed (parries).
@export var move_mode: StringName = &"free"
@export var move_speed_px_s: float = 0.0
@export var move_from_f: int = 0
@export var move_to_f: int = 0
## keep only: frames after move_to_f that blend the held entry speed down to run speed (no friction cliff).
@export var move_blend_f: int = 4
## Ground moves: at move_from_f the hero hops up at this speed (the backstep shot).
@export var hop_px_s: float = 0.0
## hang only: share of normal gravity inside the window (1.0 = full gravity, 0.0 = none). Air draws use 0.2.
@export_range(0.0, 1.0) var air_gravity_mult: float = 1.0

@export_group("Art")
@export var sprite_anim: StringName = &""
## Used while the strip for sprite_anim does not exist yet: the closest existing animation and, per tick,
## which of its drawings to show (empty = the first drawing).
@export var fallback_anim: StringName = &""
@export var drawing_map: PackedInt32Array = PackedInt32Array()
@export var swing_kind: StringName = &"none"  ## slash, thrust, shoot, cast, none (tools/motion_check.py)
@export var swing_dir: int = 1  ## +1 the tip sweeps clockwise on screen (facing right), -1 counter-clockwise
@export var tip_socket: StringName = &"weapon_tip"
@export var grip_mode: StringName = &""  ## one_hand, daggers, bow, none ("" = by type)

@export_group("FX")
## Key into data/fx_catalog.json.
@export var fx_id: StringName = &""
@export var fx_socket: StringName = &"weapon_tip"
@export var fx_angle_deg: float = 0.0  ## direction of the blow relative to facing (clockwise on screen)
@export var fx_offset: Vector2 = Vector2.ZERO  ## nudge from the socket (x mirrored by facing): puts the sheet pivot where the effect was designed to sit
## Why the offset is needed. tools/motion_check.py fails any |fx_offset| over 2 px unless this says why (then up to 16 px).
@export var fx_offset_note: String = ""
## Frame the FX spawns on. -1 = first_active_f - fx_hit_f[0] (so the effect's own contact lands on the first active frame).
@export var fx_spawn_f: int = -1
## Moving moves only (keep, lunge): the effect spawns where the hero will be this many frames after the spawn frame,
## because effects stay in the world while the hit rect travels with the hero (night 01 review round 2, item 2).
@export_range(0, 8) var fx_lead_f: int = 0
## Act timing from the pixelfx sheet JSON (in sheet frames at its own fps,
## converted to 60 Hz frames by the importer). -1 = not imported yet.
@export var fx_windup_f: int = -1
@export var fx_hit_f: PackedInt32Array = PackedInt32Array()
@export var fx_freeze_f: int = -1
@export var fx_recovery_f: int = -1
## Extra effects (parallel arrays): dust, trails, flashes. Frame is counted like fx_spawn_f.
@export var fx_event_ids: PackedStringArray = PackedStringArray()
@export var fx_event_sockets: PackedStringArray = PackedStringArray()
@export var fx_event_frames: PackedInt32Array = PackedInt32Array()
@export var fx_event_angles: PackedFloat32Array = PackedFloat32Array()
## Spawned at the contact point on a hit. "" = the school's own impact (impact_for(type)): Ferrum crimson,
## Sagitta teal, Arcanum violet, Umbra amber. Enemy and projectile blows use the neutral steel one
## (night doc 4.2: a colour means one thing).
@export var impact_fx_id: StringName = &""
@export var spark_fx_id: StringName = &""

@export_group("Projectile")
@export var release_f: int = -1  ## frame the projectile leaves (shoot / cast)
@export var projectile_id: StringName = &""  ## fx catalog id of the shot's looping sprite (angle rows: a000, a045 ...)
@export var projectile_socket: StringName = &""  ## strip socket it leaves from (bow_string, cast_r, cast_l ...)
@export var projectile_speed_px_f: float = 0.0  ## px per physics frame
@export var projectile_gravity: float = 0.0  ## px per frame per frame (a slight arc)
@export var projectile_angle_deg: float = 0.0  ## relative to facing, clockwise on screen (90 = straight down, 45 = down-forward)
@export var projectile_pierce: int = 0  ## bodies it passes through after the first
@export var projectile_half: float = 3.0  ## half size of its hit box (px)
@export var projectile_life_f: int = 90
## Night 02 A4: > 0 makes the shot a BEAM: no flying sprite, an instant sweep this many px long along the aim (HeroCombat._fire_beam lays the
## pre-rendered ray segments end to end and the damage projectile crosses the whole length in two ticks, hitting every body once).
@export var beam_len_px: float = 0.0
## The weakness of long-range types: inside close_range_px of where it left, damage is multiplied by close_mult (point blank is weak).
@export var close_range_px: float = 0.0
@export_range(0.0, 1.0) var close_mult: float = 1.0
## At release the shooter is pushed up at this speed, once per airtime (down-air shots: the bow's and the bolt's pogo).
@export var recoil_px_s: float = 0.0
## The casting cost in mana (Arcanum). An empty pool turns the cast into the school's fizzle (fizzle_id).
@export var mana_cost: int = 0
@export var fizzle_id: StringName = &""

@export_group("Blink")
## Night 02 A4 (the dagger blink strike): on frame blink_f the hero jumps toward the aim, at most blink_px px (to the pointer when it is nearer), and
## stops short of any wall (a box cast of his body). blink_px 0 = no blink. He is invulnerable from invuln_from_f up to invuln_to_f (-1 = never) and
## his drawing is hidden for the frames around the jump (HeroCombat.BLINK_HIDE_F).
@export var blink_px: float = 0.0
@export var blink_f: int = -1
@export var invuln_from_f: int = -1
@export var invuln_to_f: int = -1

@export_group("Hold")
## Draw moves (the bow): the runner waits on this frame while the attack button is held. -1 = not a hold move.
@export var hold_f: int = -1
## Earliest frame a release may fire (a tap still pays this much draw).
@export var hold_min_f: int = 0
## On release: before the full draw (frame < hold_f) this move fires, at or after it hold_full_id fires.
@export var hold_quick_id: StringName = &""
@export var hold_full_id: StringName = &""

@export_group("Audio")
@export var sfx: StringName = &""  ## file name under audio/sfx/ without extension, played on sfx_f
@export var sfx_f: int = -1  ## -1 = the frame before the first active frame (the smear frame)
@export var sfx_hit: StringName = &""
## Run 04B B1: the sound recipe played on the contact frame (a SoundCues event: ferrum_hit_1, dagger_hit_3 ...). "" = sfx_hit alone, as before.
@export var hit_recipe: StringName = &""

@export_group("Run 05 layers")
## Run 05 contract (main, 8 Nov): every attack is three layers (V3_RUN_05.md rule 11): the BODY (drawn frames), the ARC (a pixelfx melee sheet in the
## owner's colour, baked at 8 angles; it IS the visible reach and the hitbox source) and, on the last ground hit only, the FINISHER (pixelfx nature).
## Upgrades never change the body or its timing: they change the arc palette, the weapon sprite and the effects.
##
## The sound event table (lane B plays it in MoveRunner): one Dictionary per sound, {"frame": int (60 Hz frame, 0 = first startup frame),
## "sound": StringName (a SoundCues id), "db": float (optional, added to the cue's own volume)}. Rule: the whoosh on the smear frame (the frame
## before the first active frame), the layered hit on the contact frame (first active frame, played only when the blow connects), swing about 8 dB
## under the hit. Non-empty `events` replaces the old sfx / sfx_f / sfx_hit / hit_recipe playback for this attack.
@export var events: Array[Dictionary] = []
## The arc layer: an fx id (data/fx_catalog_arcs.json, lane B) and the frame it starts on (-1 = the smear frame, startup_f - 1). The hitbox
## comes from the arc sheet's own pixels on its active frames, grown about 25% (lane B writes the result into hit_rects; F2 debug shows it).
@export var arc_fx: StringName = &""
@export var arc_f: int = -1
## The pre-arc hit rects (the blade sweep): used while F2 ARCS > ARCS ON is off, together with the old slash sheet. Written by make_attacks.py next to the arc-derived hit_rects.
@export var legacy_hit_rects: Array[Rect2] = []
## The finisher (M1 rooted finisher): an fx id fired at the contact frame only when the hero stands on the ground. "" = none.
@export var finisher_fx: StringName = &""
## Lane A (the PixelLab body, F2 BODY > HERO BODY NEW): the body clip id under data/anim/hero_pl/ and its per-drawing holds in 60 Hz frames
## (sum = startup_f + active_f + recovery_f). Only the `<id>_pl` twins of an attack fill these (HeroCombat.resolve_id picks the twin when the
## NEW body is on). Empty = the attack has no PixelLab body yet.
@export var body_clip: StringName = &""
@export var body_holds: PackedInt32Array = PackedInt32Array()

@export_group("Run 06 body")
## Run 06 contract (main, Step 0; V3_RUN_06.md rules 16-20). Lane A's visual reads these; lanes B and C hand their clips in this format.
## layer: &"upper" = plays on the upper-body layer (torso + arms + weapon, cut at the belt) while the legs layer keeps the locomotion clip at
## full speed (light hits, casts, shots, air hits: no slide, no stop); &"full" = a committed full-body clip (hit 3, finishers, RMB specials,
## slams, parry). The default &"full" is the old behaviour (one body drawing per tick).
@export var layer: StringName = &"full"
## The aim directions this move has drawings for: 1 = forward only; 5 = melee (fwd, upfwd, up; in the air also downfwd, down); 8 = ranged
## (every 45 degrees). The attack goes toward the mouse snapped to these, only when the attack is pressed (rule 18).
@export var dirs: int = 1
## plant: a committed move plants the feet: horizontal speed eases to 0 within 6 ticks, with drawn skid frames (never a pose gliding).
@export var plant: bool = false
## alt_of: this move is an alternate that replaces attack `alt_of` while equipped (Loadout RMB alternate, lane C). "" = not an alternate.
@export var alt_of: StringName = &""

@export_group("Run 07 body")
## Run 07 contract (main, Step 0; V3_RUN_07.md rules 1-4). Every attack and cast is ONE full-body drawing per tick (no belt cut; the Run 06
## upper/lower split stays only behind F2 BODY > BODY LAYERS = OLD). Each attack has up to three full-body versions, picked by the visual
## from the hero's situation when the move starts: `body_clip` (standing), `<body_clip>_run` (legs drawn mid-stride into the swing; run speed
## eased to `run_speed_mult` on the active frames, foot slide up to 1.5 px per tick allowed) and `<body_clip>_air` (keeps air momentum and
## control). A missing version falls back to the standing clip. Frame data stays here and only here: tick 1 = frame 0 = the first startup frame;
## the blow lands on tick startup_f + 1 (hit 1: tick 4-5, hit 2: tick 4, hit 3: tick 7-8; active 2-3 ticks); cancel_from_f = startup_f + 3
## (contact + 3 ticks) opens the next hit, dash, jump and parry; the press buffer is 8 ticks (Feel.buffer_f).
## cancel_all: the jump and the parry also cancel from cancel_from_f (not only the next hit and the dash).
@export var cancel_all: bool = false
## run_speed_mult: share of the run speed kept on the active frames while the running version plays (GG, 9 Nov: about 0.7). 1 = unchanged.
@export_range(0.0, 1.0) var run_speed_mult: float = 1.0
## arc_follow: the arc layer (arc_fx) is driven by the sword socket, not by a fixed sheet origin: it starts on the smear drawing, its radius is
## the blade tip's distance from the hand and it sweeps the blade's own angles (HeroVisual.sword_pose()). Never ahead of the blade. The golden
## Ichor arc keeps its own sheet (arc_follow false on its rows).
@export var arc_follow: bool = false

@export_group("Parry")
@export var parry_riposte_f: int = 0  ## > 0: a successful parry opens a riposte window this long
@export var riposte_mult: float = 1.5
@export var parry_fx_id: StringName = &"parry_flash"  ## effect at the contact point on a successful parry
@export var parry_sfx: StringName = &"sfx_block_chip_01"
@export var parry_hitstop_f: int = 6  ## hit-stop for the parrier and the parried attacker
## Night 02 A3 (parry v2): a parry move's `active_f` is the whole guard. Its first `parry_perfect_f` frames are the PERFECT window (full
## freeze, reflect, counter window); the rest is the LATE window (half damage, no counter). HeroCombat rebuilds the move from the F2
## rows (tab PARRY) at each press, so these are the baseline the F2 rows start from.
@export var parry_perfect_f: int = 6
@export var parry_catch_id: StringName = &""  ## the follow-through move a perfect parry runs (the catch frame, then riposte-ready)
@export var guard_up_f: int = 3  ## frames of the guard-up drawings before the hold drawing

@export_group("Chain")
## A chain press this many frames after this move ended still continues the combo (next_id).
@export var combo_grace_f: int = 10
## Day 01 hold = repeat: true = a HELD (armed) button may start this move; false = only a fresh press can (parry, dash
## slash, the fizzle). A held button starts the next move on repeat_frame() (the next frame shows it: a 0-frame gap).
@export var repeat: bool = true
## The frame a held button starts the next move on. -1 = cancel_from_f for a chain move, else the last frame.
@export var repeat_from_f: int = -1


const IMPACT_BY_TYPE: Dictionary[StringName, StringName] = {
	&"ferrum": &"hit_impact", &"sagitta": &"hit_impact_sagitta",
	&"arcanum": &"hit_impact_arcanum", &"umbra": &"hit_impact_umbra",
}


## The school's own hit impact id (hit_impact is the Ferrum crimson one).
static func impact_for(school: StringName) -> StringName:
	return IMPACT_BY_TYPE.get(school, &"hit_impact_steel")


## The impact this move spawns on a hit.
func impact_id() -> StringName:
	return impact_fx_id if impact_fx_id != &"" else impact_for(type)


func total_f() -> int:
	return startup_f + active_f + recovery_f


## The frame a held (repeating) button starts the next move on: repeat_from_f, else the chain frame, else the last frame.
func repeat_frame() -> int:
	if repeat_from_f >= 0:
		return repeat_from_f
	if next_id != &"" and cancel_from_f >= 0:
		return cancel_from_f
	return total_f() - 1


func first_active_f() -> int:
	return startup_f


func is_active_frame(f: int) -> bool:
	return f >= startup_f and f < startup_f + active_f


func is_parry() -> bool:
	return input_kind == &"parry"


func is_parry_catch() -> bool:
	return input_kind == &"parry_catch"


func is_hold() -> bool:
	return hold_f >= 0


func is_projectile() -> bool:
	return release_f >= 0 and projectile_id != &""


## Unit direction of the shot facing right (the caller mirrors x by facing).
func projectile_dir() -> Vector2:
	var r: float = deg_to_rad(projectile_angle_deg)
	return Vector2(cos(r), sin(r))


## The frame the primary FX spawns on.
func fx_spawn_frame() -> int:
	if fx_spawn_f >= 0:
		return fx_spawn_f
	var lead: int = fx_hit_f[0] if fx_hit_f.size() > 0 else 0
	return maxi(0, startup_f - lead)


## Px the hero is predicted to move (facing positive) over fx_lead_f frames from `from_f`, so a moving move can put its
## effect where the rect will be. keep: the entry speed (held up to move_to_f); lunge: move_speed inside its window.
func fx_lead_px(entry_speed_px_s: float, from_f: int) -> float:
	var px: float = 0.0
	for f: int in range(from_f, from_f + fx_lead_f):
		if move_mode == &"keep" and f >= move_from_f and f < move_to_f:
			px += absf(entry_speed_px_s) / 60.0
		elif move_mode == &"lunge" and f >= move_from_f and f < move_to_f:
			px += move_speed_px_s / 60.0
	return px


## The frame the swing sound plays on. Run 04B B1 contract: the frame BEFORE the first active frame (lane A draws the smear there), so the
## whoosh and the smear land together and the hit sound (contact frame, with hit-stop) comes after. An explicit sfx_f wins.
func sfx_frame() -> int:
	return sfx_f if sfx_f >= 0 else maxi(0, startup_f - 1)


## Local hit rect (facing right) for active frame f, or an empty Rect2 when not active.
func hit_rect_at(f: int) -> Rect2:
	if not is_active_frame(f) or hit_rects.is_empty():
		return Rect2()
	return hit_rects[mini(f - startup_f, hit_rects.size() - 1)]


## Speed the attack imposes on the actor at frame f: lunge speed or 0.0 (mode "none"/"keep" give no override).
func lunge_speed_at(f: int) -> float:
	if move_mode == &"lunge" and f >= move_from_f and f < move_to_f:
		return move_speed_px_s
	return 0.0


## Run 05: the arc's first frame (the smear frame unless arc_f is set).
func arc_frame() -> int:
	return arc_f if arc_f >= 0 else maxi(0, startup_f - 1)
