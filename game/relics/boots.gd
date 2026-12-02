class_name Boots
extends RefCounted
## Run 15 lane D (GG, 11 Nov, L16: "3 other unique boot types that aren't just walking faster"; his answer 4 picks the three).
## None of them touches his run speed or a locked value; each changes HOW he moves:
##   Gale Boots (gale_boots)          one more air dash per airtime (F2 GALE EXTRA AIR DASHES). Any hit you land, melee or shot, gives every
##                                    air dash back (HeroCombat already calls Hero.refresh_air_dash on a landed hit), so a fight in the
##                                    air chains: dash, hit, dash, hit. The extra dash throws a small air puff off his heels.
##   Anchor Greaves (anchor_greaves)  in the air, hold Down and press Dash: a short hitch, then a straight slam down (pays the dash's
##                                    mana, never the air dash). The landing, or the first foe the slam meets, lets out a shockwave both
##                                    ways along the floor (AnchorShock) and bounces him back up; the bounce gives the slam back, so
##                                    slam, bounce, slam works on a crowd. Down alone is still the fast fall and the drop-through; Down +
##                                    attack is still the pogo; G in the air is still the Meteor Plunge.
##   Veilwalkers (veilwalkers)        run off a ledge and keep running on thin air for VEIL AIR TIME (0.5 s): no fall, the run drawing,
##                                    a jump at any point is a full ground jump. Down ends it. And every dash goes through every body,
##                                    bosses too (a boss body no longer stops it), untouchable for the whole dash.
## Every number is an F2 MOVE row (register_f2). BOOTS (RUN 15) OFF = all three do nothing (the items stay in the Grimoire).
## Looks: a dye on the boots region of the existing drawings (data/gear.json "look"), effects only from data/fx_picks.json: the gale
## puff (row 39, acc_gale_puff), the hard-landing rings (row 07, land_hard) for the shockwave, the small air-dust ring (loco_dj_puff,
## row 07's family) for each step on thin air. Sounds: new ids only (boots_*), silent until GG picks.

const GALE: StringName = &"gale_boots"
const ANCHOR: StringName = &"anchor_greaves"
const VEIL: StringName = &"veilwalkers"
const IDS: Array[StringName] = [GALE, ANCHOR, VEIL]
const VEIL_STEP_EVERY_F: int = 9  ## a small air ring under his boots every this many ticks on thin air
const SLAM_PROBE_PX: float = 6.0
## The slam's drawing (Run 15 b2 strip: fall_dive is head first and flips upright on the bounce; the hard landing's crouch drops feet first).
const SLAM_CLIP: StringName = &"hard_land"  ## the slam meets a foe this far below his feet

static var log: Array[Dictionary] = []  ## {what, tick, pos}: slams, shocks, bounces, air walks, gale dashes (tests, probes)

var slam_phase: StringName = &""  ## &"" | &"hold" | &"fall"
var slam_f: int = 0
var slam_ready: bool = true  ## one slam per airtime; a landing or a bounce gives it back
var veil_until: int = -1  ## on thin air up to this tick
var veil_used: bool = false  ## one walk on air per time he leaves the ground
var veil_start_y: float = 0.0


static func register_f2() -> void:
	F2Tunables.add_number("MOVE", &"r15d_gale_dashes", "GALE: EXTRA AIR DASHES", "Air dashes the Gale Boots add per airtime (any landed hit gives them all back)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number("MOVE", &"r15d_gale_cd_f", "GALE: AIR DASH GAP", "Ticks between two air dashes with the Gale Boots (the plain dash cooldown is 16, longer than most jumps)", 0.0, 16.0, 1.0, 4.0)
	F2Tunables.add_number("MOVE", &"r15d_slam_hold_f", "ANCHOR: HITCH TICKS", "Ticks he hangs still before the slam drops (the wind-up you can read)", 0.0, 12.0, 1.0, 4.0)
	F2Tunables.add_number("MOVE", &"r15d_slam_px_s", "ANCHOR: SLAM SPEED", "px/s of the straight drop", 300.0, 900.0, 20.0, 600.0)
	F2Tunables.add_number("MOVE", &"r15d_slam_bounce", "ANCHOR: BOUNCE", "The bounce after the shockwave, x a full jump's takeoff speed", 0.3, 1.4, 0.05, 0.85)
	F2Tunables.add_number("MOVE", &"r15d_slam_reach", "ANCHOR: SHOCK REACH", "px the shockwave reaches each side along the floor", 16.0, 96.0, 4.0, 44.0)
	F2Tunables.add_number("MOVE", &"r15d_slam_dmg", "ANCHOR: SHOCK DAMAGE", "Damage of the shockwave", 0.0, 8.0, 1.0, 2.0)
	F2Tunables.add_number("MOVE", &"r15d_veil_air_f", "VEIL: AIR TIME", "Ticks he keeps running on thin air off a ledge (30 = 0.5 s)", 0.0, 60.0, 2.0, 30.0)
	F2Tunables.add_number("MOVE", &"r15d_veil_ghost_f", "VEIL: GHOST AFTER DASH", "Ticks a Veilwalkers dash keeps passing through bodies after it ends (so he never ends inside one)", 0.0, 20.0, 1.0, 8.0)


static func on() -> bool:
	return true


static func worn(id: StringName) -> bool:
	return on() and Inventory.wears(id)


## Air dashes the boots add per airtime (0 without the Gale Boots).
static func gale_extra() -> int:
	return int(F2Tunables.get_f(&"r15d_gale_dashes", 1.0)) if worn(GALE) else 0


static func gale_cd_f() -> int:
	return int(F2Tunables.get_f(&"r15d_gale_cd_f", 4.0))


static func veil_dash() -> bool:
	return worn(VEIL)


static func _note(what: StringName, hero: Node2D) -> void:
	log.append({"what": what, "tick": Engine.get_physics_frames(), "pos": hero.global_position})
	if log.size() > 80:
		log.pop_front()
	if Bridge.playing:
		Bridge.event(StringName("boots_" + String(what)), {"x": hero.global_position.x, "y": hero.global_position.y})


# ------------------------------------------------------------------ Gale Boots
## Hero.try_dash, after an air dash was spent: the dashes past the preset's own come from the boots: a puff off his heels.
func on_air_dash(hero: Hero, dashes_left: int, dir: int) -> void:
	if not worn(GALE) or dashes_left >= gale_extra():
		return
	FxSpawner.spawn_in(hero.get_tree(), &"acc_gale_puff", hero.global_position + Vector2(-float(dir) * 6.0, -2.0), -dir, 0.0)
	FxSpawner.spawn_in(hero.get_tree(), &"dash_wind", hero.global_position + Vector2(-float(dir) * 22.0, -20.0), dir, 0.0)  # Run 15 D (critic b1: the second dash looked like the first): a gust behind him (calamity/dash-wind, fx pick rows 09 / 69)
	SoundCues.play_id(hero.get_tree(), &"boots_gale_dash")  # new id: silent until GG picks
	_note(&"gale_dash", hero)


# ------------------------------------------------------------------ Anchor Greaves
## Hero.try_dash in the air: Down held + the dash button (not a double-tap) = the slam, when the greaves are on and it is ready.
func wants_slam(hero: Hero, window: int) -> bool:
	return slam_ready and slam_phase == &"" and worn(ANCHOR) and hero.fall_frame == null and hero.input.down_held() and hero.input.buffered(&"dash", window)


func begin_slam(hero: Hero) -> void:
	slam_phase = &"hold"
	slam_f = 0
	slam_ready = false
	hero.velocity = Vector2.ZERO
	_note(&"slam", hero)
	SoundCues.play_id(hero.get_tree(), &"boots_anchor_wind")  # new id: silent until GG picks


func slamming() -> bool:
	return slam_phase != &""


func cancel_slam(hero: Hero = null) -> void:
	slam_phase = &""
	if hero != null and hero.move_state == SLAM_CLIP and hero.fall_frame == null:
		hero._set_move_state(&"")


## One tick of the slam (Hero._tick_air hands the whole tick over while it runs: no gravity, no drift, no air moves).
func tick_slam(hero: Hero) -> void:
	slam_f += 1
	if slam_phase == &"hold":
		hero.velocity = Vector2.ZERO
		if slam_f >= int(F2Tunables.get_f(&"r15d_slam_hold_f", 4.0)):
			slam_phase = &"fall"
			slam_f = 0
			hero._set_move_state(SLAM_CLIP)  # an existing drawing from the chain (no new body drawing): the crouched hard landing, feet first
		return
	hero.velocity = Vector2(0.0, F2Tunables.get_f(&"r15d_slam_px_s", 600.0))
	var feet: Rect2 = Rect2(hero.global_position.x - Hero.HALF_W, hero.global_position.y - Hero.BODY_H * 0.5, Hero.HALF_W * 2.0, Hero.BODY_H * 0.5 + SLAM_PROBE_PX + hero.velocity.y * Actor.DT)
	for n: Node in hero.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.enabled and hb.team != &"hero" and hb.is_inside_tree() and feet.intersects(hb.global_rect()):
			_shock_and_bounce(hero, false)  # the slam met a foe on the way down
			return


## Hero._land while the slam runs: it touched the floor.
func slam_landed(hero: Hero) -> void:
	_shock_and_bounce(hero, true)


func _shock_and_bounce(hero: Hero, on_floor: bool) -> void:
	cancel_slam(hero)
	slam_ready = true
	AnchorShock.fire(hero, hero.global_position, F2Tunables.get_f(&"r15d_slam_reach", 44.0), int(F2Tunables.get_f(&"r15d_slam_dmg", 2.0)), on_floor and hero.fall_frame == null)
	_note(&"shock", hero)
	hero.slam_bounce(F2Tunables.get_f(&"r15d_slam_bounce", 0.85), on_floor)
	_note(&"bounce", hero)


# ------------------------------------------------------------------ Veilwalkers
## Hero._post_move: a ground state with no floor under him. True = he keeps running on thin air this tick (the ground state stays).
func air_walk(hero: Hero) -> bool:
	if not worn(VEIL) or hero.fall_frame != null:
		veil_until = -1
		return false
	var t: int = hero.tick
	if veil_until < 0 and not veil_used:
		var n: int = int(F2Tunables.get_f(&"r15d_veil_air_f", 30.0))
		if n <= 0:
			return false
		veil_used = true
		veil_until = t + n - 1
		veil_start_y = hero.global_position.y
		_note(&"air_walk", hero)
		SoundCues.play_id(hero.get_tree(), &"boots_veil_step")  # new id: silent until GG picks
	if veil_until >= 0 and t <= veil_until and not hero.input.down_held():
		if hero.is_on_wall():
			hero.global_position.y -= 2.0  # Run 15 b2 strip: level with the far floor, its corner caught him as a wall; step up onto it (the floor snap lands him)
		if (veil_until - t) % VEIL_STEP_EVERY_F == 0:
			FxSpawner.spawn_in(hero.get_tree(), &"loco_dj_puff", hero.global_position, hero.facing, 0.0)
		return true
	veil_until = -1
	return false


func air_walking(hero: Hero) -> bool:
	return veil_until >= 0 and hero.tick <= veil_until and not hero.is_on_floor()


## Hero._post_move, every tick he stands on a floor: the walk on air and the slam are his again.
func on_floor() -> void:
	veil_used = false
	veil_until = -1
	slam_ready = true
