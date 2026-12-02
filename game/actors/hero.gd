class_name Hero
extends Actor
## The hero's movement controller (kickoff 5.1). Hand-written, 60 Hz, frames.
## Ground: Demo 2 profile model (run-start burst "run_start", skid turn, friction) when the preset
## asks for it; Crisp and Momentum turn instantly and brake at 'brake_mult' x the ground accel.
## Air: Demo 2 jump arc (solved gravity), short-hop grace, 45% jump cut,
## apex hang, fast fall, coyote, jump buffer, corner correction, auto mantle.
## Base moves: dash (double-tap or the dash button; i-frames, through enemies), pogo (down + attack in air).
## Movement presets (data/tuning/presets): D2 Port, Crisp (default), Momentum. F3 cycles them live.
## Origin = feet centre. Positive y is down.
##
## Night 01 hero interface (progress.md): drawings live in HeroVisual (`visual`, art builder),
## attacks and parry in HeroCombat (`combat`, combat builder). This file owns movement states and
## calls combat only through: combat.try_start() / tick() / on_landed() / interrupt().
## Public helpers for combat: apply_gravity(), air_drift(), end_attack(), bounce(), take_hit(),
## refresh_air_dash(); Day 01: free_move() (one tick of run/air/jump control during a "free" attack, no state change),
## lock_facing(on) (input never flips facing while locked; any state but &"attack" frees it), face_input().

const TUNING_PATH: String = "res://data/tuning/hero.tres"  ## the ported Demo 2 values = the D2 Port preset
const PRESET_DIR: String = "res://data/tuning/presets/"
## F3 cycle order: Classic -> Crisp -> Momentum -> D2 Port -> Classic. Day 02: Crisp is the default again (GG: "crisp movement feels good").
const PRESETS: Array[String] = ["classic", "crisp", "momentum", "d2_port"]
const DEFAULT_PRESET: String = "crisp"
## A tape FILE with no "preset" key was made before Day 01, when Crisp was the default: it replays on Crisp (Bridge.load_tape).
const LEGACY_TAPE_PRESET: String = "crisp"
const POGO_PATH: String = "res://data/attacks/ferrum_pogo.tres"
const HALF_W: float = 6.0
const BODY_H: float = 46.0
const HANDS_Y: float = -40.0
## &"run_start" is the Demo 2 run-start burst (it used to be called &"dash"; &"dash" is the new evade).
const GROUND_STATES: Array[StringName] = [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"jumpsquat"]
const TURN_SKID_FRAC: float = 0.5  ## a reversal faster than this x run speed shows the turn drawing (turn_skid_speed)
const STOP_DRAWING_MIN_PX_S: float = 30.0  ## a no-input slide faster than this keeps the stop drawing up (is_braking)

## Preset a new hero starts with when neither a tape ("preset") nor --preset=<id> names one (tests set it, then put back
## DEFAULT_PRESET).
static var default_preset: String = DEFAULT_PRESET

@export var strip: Texture2D = preload("res://assets/approved/hero/hero_v2.png")
@export var strip_meta: String = "res://assets/approved/hero/hero_v2.json"
@export var matid_strip: Texture2D = preload("res://assets/approved/hero/hero_v2_matid.png")
## Awakened look (white hair, glowing gold streak). Also: run with `-- --awakened`.
@export var awakened: bool = false:
	set(v):
		awakened = v
		if visual != null:
			visual.awakened = v

var tuning: TuningData
var preset_id: String = DEFAULT_PRESET
var trail: DashTrail = DashTrail.new()
var visual: HeroVisual = _new_visual()
var combat: HeroCombat = HeroCombat.new()
var input: InputSampler = InputSampler.new()
var hp: int = 5
var max_hp: int = 5
## I-frames have three independent sources, so no system can clear another one's flag (night 01 E1):
## the dash's own first frames, the Rampart ram (the whole dash), and anyone else (`invulnerable = x` from
## combat, the unlock ceremony, a test writes this one). `invulnerable` reads true when any is on.
var dash_iframes: bool = false
var ram_iframes: bool = false
var extra_iframes: bool = false
var hurt_iframes: bool = false  ## Run 20 A: the grace after a blow (HeroFeel HURT I-FRAMES; _hurt_tick counts it down and flickers him)
var _hurt_safe_until: int = -1
var _stagger_from: int = -1  ## Run 20 A: the tick the current stagger began (presses made since are kept for its end)
var invulnerable: bool:
	get:
		return dash_iframes or ram_iframes or extra_iframes or hurt_iframes
	set(v):
		extra_iframes = v
var fast_falling: bool = false
## Day 01 (builder 3 locks it for one swing): while true, run and air input never flip `facing`. Cleared by end_attack() and by
## any tick whose state is not &"attack".
var facing_locked: bool = false
## Movement relics (game/relics/relic_set.gd): the F2 lab menu, a tape header ("relics") and the unlock ceremony
## change this one object; every relic reads it.
var relics: RelicSet = RelicSet.new()
var rampart: Rampart = Rampart.new()
var dash_modes: DashModes = DashModes.new()  # Run 06 C: Dash / Blink / Hook / Ram (Loadout.dash_mode_for)
var parry_ward: ParryWard = ParryWard.new()  ## Run 10 B5: the parry box (game/relics/parry_ward.gd)
var greaves: Greaves = Greaves.new()  ## Run 10 B2: the Ember Greaves' build-up (game/relics/greaves.gd)
var boots: Boots = Boots.new()  ## Run 15 D: Gale Boots, Anchor Greaves, Veilwalkers (game/relics/boots.gd)
var fall_frame: FallFrame = null  ## Run 13 A (contract 5): null outside a fall; gravity, drift, the flare, the dash and a hit ask it first (game/fall/fall_frame.gd)
var grapple: Grapple = Grapple.new()  ## Leviathan Line: hero.state == &"grapple" while the rope holds you, hero.grapple_phase for the art
var grapple_phase: StringName:  ## none | throw | pull | hold | retract | release (see game/relics/grapple.gd)
	get:
		return grapple.phase
var has_double_jump: bool:  ## relic Bottled Sigh (kept as a name so older code and tests still work)
	get:
		return relics.has(&"sigh")
	set(v):
		relics.set_on(&"sigh", v)
var air_jumps_left: int = 0
var double_jump_tick: int = -100  ## tick of the last air jump: HeroVisual can key a flip/tuck drawing off tick - this
var double_jumps_total: int = 0
var air_dashes_left: int = 0
var r35: R35Move = R35Move.new()  ## Run 35 M: the double-tap detector and the charge ceiling (game/hero/r35_move.gd)
# R54 begin
var r54: R54Move = R54Move.new()  ## Run 54 M: the movement bug fixes (game/hero/r54_move.gd, WORLD > R54 MOVE FIXES)
# R54 end
var dash_charges: int = 2  ## Run 34 P (F2 FEEL > R34 DASH CHARGES): dashes in hand; a dash spends one, one comes back per dash_recharge_s on the ground
var _dash_recharge_f: int = 0  ## ticks on the ground toward the next charge (waits in the air)
var dash_refused_tick: int = -1000  ## the tick a dash was refused for want of a charge (the HUD notches flash)
var dash_gain_tick: int = -1000  ## the tick a charge came back (the HUD notch lights)
var dash_dir: int = 1
var last_land_tick: int = -100  ## no landing lag: the land drawing is visual only, it reads tick - this
var last_safe_pos: Vector2 = Vector2.ZERO
var _start_pos: Vector2 = Vector2.ZERO  ## where the hero stood when its room began (restart_from_shrine falls back to it)
var kill_y: float = INF  ## pits: below this y counts as a hazard (the room sets it)

var _coyote_until: int = -1
var _hop_since: int = -1
var _hop_start_y: float = 0.0
var _short_hop: bool = false
var _hang: bool = false
var _glide_dry: bool = false  ## Run 07 B: the glide ran out of mana (it stays off until jump is let go or he lands)
var flight_left: float = 0.0  ## Run 09 B2: s of wing rise left (Seraph Wings; refilled on the ground)
var flying: bool = false  ## Run 09 B2: the wings lifted him this tick (Terraria flight: jump held in the air after the jumps ran out)
var flight_ticks: int = 0  ## Run 09 B2: ticks of wing rise since the last time he stood (tests, tape log)
var gliding: bool = false  ## Night 02 A5: the glide cap was on in the last gravity tick (jump held while falling with the wings): the visual shows the glide drawing
var _jump_cut_done: bool = true
var _rise_until: int = -1  ## sustained rise (Classic): while jump is held and tick <= this, the rise speed stays constant
var _rise_v: float = 0.0
var _drop_until: int = -1
var _dash_ready_tick: int = 0
var _ghost_until: int = -1  ## passes through enemies until this tick (dash attack)
var _dash_carry: bool = false  ## dash-jump: hold the dash speed in the air until land or reverse
var _dash_carry_v: float = 0.0
## Run 12 lane A: the sub-state lane B's visual maps to a clip (R12_CONTRACTS 1): &"" | wall_slide | wall_cling | wall_jump |
## grapple_hang_wall | grapple_hang_ledge | sprint | float | bhop. `state` stays the movement state (air, run, grapple ...), so every
## move that works from the air or the run works from these too. Events.hero_move_state(s) on every change.
var move_state: StringName = &""
var _air_dash_tick: int = -1000  ## Run 12 A2: the tick the last air dash started
var _bhop_until: int = -1  ## Run 12 A2: a jump up to this tick is a bunny hop
var _bhop_v: float = 0.0  ## Run 12 A2: the speed that hop carries
var _bhop_hop_v: float = 0.0  ## Run 12 A2: > 0 while the current hop is a bunny hop (its speed: the next hop keeps bhop_keep of it)
var bhops_total: int = 0  ## Run 12 A2: bunny hops since the room began (tests, probes)
var _skid_v0: float = 0.0
var _skid_dir: int = 1
var _turning: bool = false  ## Run 13 B: inside a reversal (through zero and back up to speed)
var _mantle_from: Vector2 = Vector2.ZERO
var _mantle_mid: Vector2 = Vector2.ZERO
var _mantle_to: Vector2 = Vector2.ZERO
var _pogo: AttackData
var _pogo_hit: bool = false
var _floor_collider: Object = null
var _hazards: Array[TileMapLayer] = []
var _query_shape: RectangleShape2D = RectangleShape2D.new()
var _peak_fall: float = 0.0
var _started: bool = false
var _was_on_floor: bool = true
var _stagger_f: int = 0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	_start_pos = global_position
	add_to_group(&"hero")
	add_to_group(&"lit_actor")  # Night 02: a light room (lane B) puts its character light material on these
	# R63A begin
	R63CharLight.attach(self)  # Run 63 A (A1, WORLD > R63 LIGHT): the place's light on him in a room with no LightRig (the yard, Cairnspire); OFF: nothing
	# R63A end
	# R63K begin
	if R63Grapple.on():
		R63Grapple.attach(self)  # Run 63 K (FEEL > R63 COMBAT): the opal rim on the ring E would take (no node with the row OFF)
	# R63K end
	load_preset(_pick_preset())
	Greaves.register_f2()
	Boots.register_f2()
	WarpLook.register_f2()
	_pogo = load(POGO_PATH) as AttackData
	if _pogo == null:
		push_error("Hero: missing %s" % POGO_PATH)
		_pogo = AttackData.new()
	_query_shape.size = Vector2(HALF_W * 2.0 - 1.0, BODY_H - 1.0)
	_wall_probe.size = Vector2(2.0, BODY_H - 16.0)
	collision_layer = L_HERO
	collision_mask = L_WORLD | L_ONEWAY | L_ENEMY
	floor_snap_length = 4.0
	_install_visual()
	ReadRim.attach(self)  # Run 21 A (P1): the 1 px rim on his lit side (always on, RETIRE_LIST R22-A1)
	TierUpFx.attach(self)  # Run 22 A: the weapon tier-up look (F2 FX > R22 TIER-UP LOOKS)
	WeaponMoment.attach(self)  # Run 24 A: a shrine's grapple / magic / bow plays its moment (F2 FX > R24 WEAPON MOMENTS)
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	trail.name = "DashTrail"
	add_child(trail)
	trail.setup(self)
	var run_trail: RunTrail = RunTrail.new()  # Day 02 step C: speed juice (afterimages, dust); visual only
	run_trail.name = "RunTrail"
	add_child(run_trail)
	run_trail.setup(self)
	rampart.name = "Rampart"
	add_child(rampart)
	rampart.setup(self)
	grapple.name = "Grapple"
	add_child(grapple)
	grapple.setup(self)
	HeroHud.auto_attach(self)  # Night 02 A2: health + mana bars and the first-room key card (live play only)
	relics.changed.connect(_on_relic_changed)
	var want: Array = _pick_relics()
	if not want.is_empty():
		relics.set_from(want)
	_wear_tape_gear()
	_base_max_hp = max_hp
	if not Inventory.gear_changed.is_connected(_apply_gear_stats):
		Inventory.gear_changed.connect(_apply_gear_stats)
	_apply_gear_stats()
	air_dashes_left = air_dash_max()
	air_jumps_left = air_jump_max()
	dash_charges = R34Feel.dash_charges_max()
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)


## While a hit-stop freezes the hero's tick the input is still polled, so a jump or dash tap made in the freeze is kept
## and handed out on the first unfrozen tick (night 01 E2).
func _physics_process(delta: float) -> void:
	if hitstop_f > 0:
		input.sample_frozen()
	super(delta)


func _tick() -> void:
	if not _started:
		_started = true
		last_safe_pos = global_position
		_hazards.clear()
		for n: Node in get_tree().get_nodes_in_group(&"hazard_tiles"):
			_hazards.append(n as TileMapLayer)
		_draw_over_props()
	input.dtap_window_f = tuning.dash_tap_f
	input.sample()
	r35.tick(self)  # Run 35 M (R35 DASH): the double-tap pair and a raised charge ceiling
	_hurt_tick()
	_dash_charge_tick()
	if fall_frame != null:
		fall_frame.on_sampled()
	state_f += 1
	if not visible and state != &"dash":
		visible = true  # Run 10 B3: the warp hides him only while it runs
	if greaves_build_on():
		greaves.tick(self, run_speed_top())
	elif greaves.build_f != 0 or greaves.at_top:
		greaves.reset()
	_wf_tick()
	_sprint_tick()
	if boots.slamming() and state != &"air":
		boots.cancel_slam(self)  # Run 15 D: a hit, a grapple or anything else that took him out of the air ends the slam
	if facing_locked and state != &"attack":
		facing_locked = false  # the lock belongs to one swing: a hit, a dash or the end of the attack frees it
	_restore_masks()
	# R54 begin
	r54.keep_grapple_press(self)  # Run 54 M (BUGS M1): an E pressed while he cannot throw (dash, climb, stagger) counts the first tick he can
	# R54 end
	grapple.tick()  # Leviathan Line: the throw key, the hook in flight; may put the hero into &"grapple"
	match state:
		&"grapple":
			_tick_grapple()
		&"jumpsquat":
			_tick_jumpsquat()
		&"air":
			_tick_air()
		&"dash":
			_tick_dash()
		&"pogo":
			_tick_pogo()
		&"mantle":
			if not _mantle_cancel():  # Run 12 A6: a climb never eats a jump, a dash or an attack
				_tick_mantle()
				_update_anim()
				trail.tick()
				return
		&"hurt":
			_tick_hurt()
			_update_anim()
			trail.tick()
			return
		&"attack":
			combat.tick()
			if state == &"air" and _grav_tick != tick:
				# Run 09 B (GG: clunky air attacks): the move ended this tick before moving him: the air carries on this same tick (gravity,
				# the wings, drift), so the end of a swing costs no tick of fall
				_apply_gravity()
				_wing_flight()
				_air_drift()
			if ram_iframes:
				rampart.pre_move()  # a Rampart dash slash rams a cracked wall like a plain dash
		&"stagger":
			_tick_stagger()
		_:
			_tick_ground()
	parry_ward.tick(self)  # Run 10 B5: a gold shot inside the parry box is parried before it reaches him
	_move()
	_post_move()
	R35Combat.hold_face(self)  # Run 35 C (rule C2): an aimed move's side is kept a few ticks after it, then he faces his movement again
	_update_anim()
	trail.tick()


## Run 12 (critic b2: the lantern over his torso, the door's sign over him on a wall): a room builds its props with add_child in its own _ready, after the
## scene's Hero node, so they drew on top of him. On his first tick every prop among his siblings goes just behind him, in every room, in the same order.
## Anything a room placed in front on purpose is not in this list (the rooms' foreground layers, Effects).
func _draw_over_props() -> void:
	var room: Node = get_parent()
	if room == null:
		return
	for n: Node in room.get_children():
		if n.get_index() > get_index() and (n is RoomDoor or n is Lantern or n is PogoLantern or n is Shrine or n is LedgePrize or n is GrappleRing or n is TurretDummy or n is RamDummy):
			room.move_child(n, get_index())


# ------------------------------------------------------------------ presets
## A tape's "preset" key wins, then `--preset=<id>`, then Hero.default_preset.
func _pick_preset() -> String:
	var id: String = default_preset
	var args: Dictionary[String, String] = Bridge.cmdline()
	if args.has("preset"):
		id = args["preset"]
	if Bridge.playing and Bridge.tape.has("preset"):
		id = String(Bridge.tape["preset"])
	return id if id in PRESETS else DEFAULT_PRESET


## A tape's "relics" key wins, then `--relics=rampart,sigh` ("all" = every built relic), else none.
func _pick_relics() -> Array:
	var out: Array = []
	var args: Dictionary[String, String] = Bridge.cmdline()
	if args.has("relics"):
		out = RelicSet.parse(args["relics"])
	if Bridge.playing and Bridge.tape.has("relics"):
		out = Bridge.tape["relics"] as Array
	return out


const MAX_AIR_JUMPS: int = 3  ## Run 09 B5: air jumps in total, wings and accessories together
var last_air_jump_source: StringName = &""  ## Run 09 B5: what gave the last air jump (&"sigh" = the wings / Bottled Sigh, else an accessory id): its own puff


## Run 09 B5: the air jumps per landing: 1 from the Bottled Sigh / Seraph Wings, + the summed air_jumps of the gear (data/gear.json), at most 3.
func air_jump_max() -> int:
	if not Progression.unlocked(&"double_jump"):  # Run 11 D: Chapter 1 gate (FREE MODE ON = open)
		return 0
	# R63H begin
	if R63Hex.sealed() == &"double_jump":
		return 0  # Run 63 H (B4): the Headmaster's hex seals the double jump for 12 s (&"" outside his fight)
	# R63H end
	return mini((1 if (has_double_jump or _story_sigh()) else 0) + int(Inventory.stat(&"air_jumps", 0.0)), MAX_AIR_JUMPS)


## Run 35 M (found while placing the double-jump ledge): BEGIN's Sapheart hands over Kit "double_jump" but nothing ever switched the Bottled Sigh relic on, so a
## clean profile (a family member's) had NO air jump after "JUMP TWICE"; GG's profile had the relic saved from the F2 lab. Inside the story the key IS the air jump.
func _story_sigh() -> bool:
	# R63H begin
	return Kit.story() and Kit.has(&"double_jump")  # Run 63 H (the kit bug): past the card too (a clean profile lost the air jump at Cairnspire)
	# R63H end


## The giver of air jump `i` (0 = the first of a flight): the wings / Sigh first, then the accessories in slot order.
func _air_jump_source(i: int) -> StringName:
	var order: Array[StringName] = []
	if has_double_jump or _story_sigh():
		order.append(&"sigh")
	for slot: StringName in [&"acc1", &"acc2", &"acc3"]:
		var id: StringName = Inventory.equipped_in(slot)
		if id != &"":
			for _k: int in int(float((Inventory.item(id).get("stats", {}) as Dictionary).get("air_jumps", 0))):
				order.append(id)
	return order[clampi(i, 0, order.size() - 1)] if not order.is_empty() else &""


var _base_max_hp: int = 5  ## Run 09 B5: max HP before the armour's max_hp
var _dmg_carry: float = 0.0  ## Run 09 B5: the fraction of damage the armour has not rounded away yet


## Run 09 B5: max HP = the base + the summed max_hp of the gear (data/gear.json); a gain heals by the gain, a loss caps the HP.
func _apply_gear_stats() -> void:
	var want: int = _base_max_hp + int(Inventory.stat(&"max_hp", 0.0))
	# R63Z begin: lane Z's hunk (Z1, STORY > R63 LAST FIGHT), carried by K: in the last fight max-HP gear never raises current HP (a re-equip loop healed)
	if want > max_hp and not R63ZLast.in_finale():
	# R63Z end
		hp += want - max_hp
	max_hp = want
	hp = mini(hp, max_hp)
	if is_on_floor():
		air_jumps_left = air_jump_max()  # an air-jump accessory put on counts at once


## Run 09 B5: damage x the gear's damage_taken_mult, rounded with the remainder carried to the next hit (0.8 = 4 of 5 hits land, every 5th is
## absorbed), so the average is exact and the HP stay whole numbers.
func armour_damage(damage: int) -> int:
	var m: float = Inventory.stat(&"damage_taken_mult", 1.0)
	if is_equal_approx(m, 1.0):
		return damage
	var f: float = float(damage) * m + _dmg_carry
	var taken: int = maxi(0, floori(f + 0.5))
	_dmg_carry = f - float(taken)
	return taken


## Run 09 B2: a tape's "gear": [ids] (or -- --gear=a,b) puts that gear on for the proof captures and tape tests (bought free, equipped).
func _wear_tape_gear() -> void:
	var ids: Array = []
	var args: Dictionary[String, String] = Bridge.cmdline()
	if args.has("gear"):
		ids = Array(args["gear"].split(",", false))
	if Bridge.playing and Bridge.tape.has("gear"):
		ids = Bridge.tape["gear"] as Array
	if ids.is_empty():
		return
	Loadout.test_mode = true
	for id: Variant in ids:
		var s: StringName = StringName(String(id))
		if not Inventory.owns(s):
			Inventory.buy(s)
		Inventory.equip(s)
	air_jumps_left = air_jump_max()
	flight_left = wing_flight_time()


func _on_relic_changed(id: StringName, on: bool) -> void:
	if id == &"sigh":
		air_jumps_left = air_jump_max()
	elif id == &"line" and not on and grapple.phase != Grapple.PHASE_NONE:
		var was_latched: bool = state == &"grapple"
		grapple.cancel(&"relic_off")
		if was_latched:
			leave_grapple()


func load_preset(id: String) -> void:
	var res: TuningData = load(PRESET_DIR + id + ".tres") as TuningData
	if res == null:
		push_error("Hero: missing preset %s, using %s" % [id, TUNING_PATH])
		res = load(TUNING_PATH) as TuningData
		id = "d2_port"
	tuning = res.duplicate() as TuningData
	tuning.derive()
	preset_id = id
	Events.tuning_changed.emit()


## F3: the next preset (classic -> crisp -> momentum -> d2_port -> classic). Returns its id.
func cycle_preset() -> String:
	var next: int = (PRESETS.find(preset_id) + 1) % PRESETS.size()
	load_preset(PRESETS[next])
	return preset_id


# ------------------------------------------------------------------ ground
func _tick_ground() -> void:
	velocity.y = 0.0 if boots.air_walking(self) else 10.0  # Run 15 D, Veilwalkers: level on thin air
	_wing_refill()
	if Hero.down_drops() and input.down_held() and _on_oneway():  # Run 07 main (GG, 9 Nov): Down alone drops through a platform
		_drop_through()
		return
	if _try_jump_ground() or try_dash():
		return
	if combat.try_start():
		return
	_ground_move()


func _ground_move() -> void:
	var t: TuningData = tuning
	var dir: int = input.dir_x()
	var ax: float = absf(input.move_x)
	var thr: float = t.run_threshold
	var run: float = run_speed()  # Run 06 C / Run 09 B3 / Run 10 B2: Ember Greaves (data/gear.json, built up by Greaves)
	var acc: float = t.ground_accel_px_s2 * DT * combat.accessories.accel_mult()
	match state:
		&"run_start":
			if dir != 0 and dir != facing and ax >= thr:
				_start_run_start(dir)  # dash-dance: reverse at once during the burst
				return
			if dir == 0:
				set_state(&"idle")  # Demo 3: letting go ends the burst (Demo 2 committed it)
				_friction()
				return
			velocity.x = move_toward(velocity.x, facing * run * t.dash_speed_mult, acc)
			if state_f >= t.dash_f:
				set_state(&"run" if ax >= thr else &"walk")
		&"skid":
			var n: int = maxi(t.skid_f, 1)
			velocity.x = _skid_v0 * (1.0 - float(state_f) / float(n))
			if state_f >= n:
				velocity.x = 0.0
				facing = _skid_dir
				if dir == _skid_dir and ax >= thr:
					_start_run_start(_skid_dir)
				else:
					set_state(&"idle")
		&"run":
			if dir != 0 and dir != facing and ax >= thr:
				if t.skid_f > 0:
					_start_skid(dir)
					return
				_instant_turn(dir)
			if dir == facing and ax >= thr and _wf_live and wf_factor() <= 0.0:
				set_state(&"walk")  # Run 31 S: the hold was lost (a long release): back to the walk
			elif dir == facing and ax >= thr:
				if _wf_live:
					run = wf_cap()
				velocity.x = move_toward(velocity.x, facing * run, _ground_rate(dir, facing * run))
			elif dir == facing:
				set_state(&"walk")
			else:
				_friction()
				if absf(velocity.x) < 1.0:
					set_state(&"idle")
		&"land":
			if state_f >= t.landing_lag_f:
				set_state(&"run" if (dir != 0 and ax >= thr and absf(velocity.x) > t.walk_speed_px_s) else &"idle")
				_ground_move()
				return
			if dir == 0 or dir != int(signf(velocity.x)):
				_friction()  # holding the way you were going keeps your momentum
		_:
			# idle, walk
			if dir == 0:
				_friction()
				if state == &"walk" and absf(velocity.x) < 1.0:
					set_state(&"idle")
			elif ax >= thr and _wf_live and wf_factor() <= 0.0:
				facing = dir  # Run 31 S: walk first: a held key walks until wf_hold_s
				var wt: float = float(dir) * t.wf_walk_px_s
				velocity.x = move_toward(velocity.x, wt, _ground_rate(dir, wt))
				if state != &"walk":
					set_state(&"walk")
			elif ax >= thr:
				var fresh: bool = absf(input.prev_move_x) < thr or signf(input.prev_move_x) != float(dir)
				if fresh and t.dash_f > 0:
					_start_run_start(dir)
				else:
					if dir != facing and absf(velocity.x) > 40.0:
						_instant_turn(dir)
					facing = dir
					set_state(&"run")
					if _wf_live:
						run = wf_cap()
					velocity.x = move_toward(velocity.x, facing * run, _ground_rate(dir, facing * run))
			else:
				facing = dir
				var target: float = dir * t.walk_speed_px_s * clampf(ax / thr, 0.0, 1.0)
				velocity.x = move_toward(velocity.x, target, acc)
				if state != &"walk":
					set_state(&"walk")


## Run 10 B2: the run cap now. The preset's run speed x the gear's run_speed_mult (Ember Greaves 1.5); with F2 MOVE > GREAVES BUILD-UP
## (default) the greaves' share is built up by running (Greaves.cap), else it is there at once (Run 09).
func run_speed() -> float:
	var base: float = tuning.run_speed_px_s
	var m: float = combat.accessories.speed_mult()
	var lift: float = lerpf(1.0, tuning.sprint_mult, sprint_share())  # Run 12 A4: the sprint
	var add: float = base * (lift - 1.0)  # one whole px a tick on any top speed: 240 -> 300, the boots' 360 -> 420
	var calm: float = R35Move.calm_scale()  # Run 35 M (F2 FEEL > R35 CALM WALK): the home and the town are strolled (x0.6), everywhere else x1
	# R63K begin: lane K (C5): the hurt slow (x0.85 for 0.5 s after a hit; never in a dash: the dash reads the preset's speed, not this)
	if state != &"dash":
		calm *= R63Combat.hurt_slow_mult()
	# R63K end
	if greaves_build_on():
		return (greaves.cap(base, m) + add) * calm
	return (base * m + add) * calm


## The greaves' top speed (the cap once fully built).
func run_speed_top() -> float:
	return tuning.run_speed_px_s * combat.accessories.speed_mult()


## The air speed cap: the preset's, or the greaves' built speed (x air_to_run_ratio) when that is higher.
func air_speed() -> float:
	if (greaves_build_on() and greaves.charge() > 0.0) or sprint_share() > 0.0:  # Run 12 A4: a jump out of a sprint keeps it
		return maxf(tuning.air_speed, run_speed() * tuning.air_to_run_ratio)
	return tuning.air_speed


func greaves_build_on() -> bool:
	return Greaves.on() and Greaves.worn() and F2Tunables.get_b(&"r9b_greaves", true)


## Ground accel multiplier: reversing against your velocity brakes at 'brake_mult' x (Crisp 2x).
func _brake(dir: int) -> float:
	if absf(velocity.x) > 1.0 and signf(velocity.x) != float(dir):
		return tuning.brake_mult
	return 1.0


## px/s the ground speed may change this tick on the way to `target`: the accel, x brake_mult when reversing, and (only when
## tuning.overspeed_bleed is on: Classic) at least the friction rate when faster than the target the same way (Day 01: with
## Classic's slow accel a dash or a dash slash would otherwise slide on for 2 s). D2 Port keeps its ported accel-rate decay of
## the run-start burst (accel 1226.7 < friction 1920); Crisp and Momentum have accel >= friction, so the flag changes nothing.
func _ground_rate(dir: int, target: float) -> float:
	var acc: float = tuning.ground_accel_px_s2 * DT * combat.accessories.accel_mult()  # Run 09 B3: Ember Greaves +40%
	if grapple.keeping() and absf(velocity.x) > absf(target) and signf(velocity.x) == float(dir):
		return 0.0  # (Run 03 A3: the rope's speed is kept inside the window)
	if absf(velocity.x) > 1.0 and signf(velocity.x) != float(dir):
		_turning = Hero.snap_turn_on()  # Run 13 B (GG: a turnaround is faster than a start): through zero and back up at one rate
		return maxf(acc * tuning.brake_mult, _turn_rate()) if _turning else acc * tuning.brake_mult
	if tuning.overspeed_bleed and absf(velocity.x) > absf(target):
		return maxf(acc, tuning.ground_friction_px_s2 * DT)
	if absf(velocity.x) < absf(target):
		if _turning:
			return _turn_rate()
		return _ramp_rate(acc, target)
	_turning = false
	return acc


## Run 13 B: px/s a tick that takes a full reversal at run speed in turn_ticks ticks (F1). A start from rest keeps accel_ticks.
func _turn_rate() -> float:
	return run_speed() * 2.0 / float(maxi(1, tuning.turn_ticks))


static func snap_turn_on() -> bool:
	return true


## Run 12 A1 (GG: "it takes too little time to reach full speed ... like Terraria: barely any time, but you feel it"): speeding up on
## the ground goes from a first-tick kick (accel_kick_frac x the run speed: he moves on the press tick) to the run speed in
## accel_ticks ticks (Crisp 8; Run 11: 3). Braking, reversing and stopping keep the preset's snappy rates. A preset that is already
## slower (Classic, D2 Port) keeps its own accel. F2 MOVE > ACCEL BUILD-UP OFF = the Run 11 rate.
func _ramp_rate(acc: float, target: float) -> float:
	var n: int = tuning.accel_ticks
	if n <= 1 or not Hero.accel_build_on():
		return acc
	var full: float = tuning.run_speed_px_s
	var step: float = full * (1.0 - tuning.accel_kick_frac) / float(n - 1)
	if step >= acc:
		return acc
	var kick: float = minf(full * tuning.accel_kick_frac, absf(target))
	var v: float = absf(velocity.x)
	if v < kick:
		return maxf(kick - v, step)
	return step


static func accel_build_on() -> bool:
	if not F2Tunables.has(&"r12a_accel"):
		F2Tunables.add_toggle("MOVE", &"r12a_accel", "ACCEL BUILD-UP", "ON (Run 12, GG: a little longer to full speed, like Terraria): 8 ticks from rest to full run (F1 accel_ticks, accel_kick_frac); stopping and turning stay snappy. OFF: the Run 11 rate (full speed in 3 ticks)", true)
	return F2Tunables.get_b(&"r12a_accel", true)


## Facing follows the stick unless a swing locked it (lock_facing).
func _face(dir: int) -> void:
	if dir != 0 and not facing_locked:
		facing = dir


## Crisp / Momentum / Classic turn: facing flips on the very tick of the press; the drawing is visual only. A turn faster
## than turn_skid_speed() announces a skid (HeroVisual shows the turn drawing). Was a fixed 120 px/s (half of Crisp's 240):
## on Classic (180) turns between 90 and 120 px/s showed the run cycle facing the new way while sliding the old way.
func _instant_turn(dir: int) -> void:
	if absf(velocity.x) > turn_skid_speed():
		Events.hero_skid.emit(global_position, facing)
	facing = dir


## The speed above which a reversal shows the turn (skid) drawing: half the preset's run speed (Crisp 120, Classic 90 px/s).
func turn_skid_speed() -> float:
	return TURN_SKID_FRAC * tuning.run_speed_px_s


## True while the hero slides to a stop on the floor with no direction held, still faster than STOP_DRAWING_MIN_PX_S (Classic
## takes 15 f to stop from a run and stays in state run or idle meanwhile). HeroVisual can hold the stop drawing on this.
func is_braking() -> bool:
	return is_on_floor() and state in GROUND_STATES and state != &"skid" and input.dir_x() == 0 \
		and absf(velocity.x) > STOP_DRAWING_MIN_PX_S


func _start_run_start(dir: int) -> void:
	facing = dir
	var start: float = tuning.run_speed_px_s * tuning.dash_speed_mult * tuning.dash_start_frac
	if signf(velocity.x) != float(dir) or absf(velocity.x) < start:
		velocity.x = dir * start
	set_state(&"run_start")


func _start_skid(new_dir: int) -> void:
	if tuning.skid_f <= 0:
		_instant_turn(new_dir)
		return
	_skid_dir = new_dir
	_skid_v0 = velocity.x
	set_state(&"skid")
	Events.hero_skid.emit(global_position, facing)


func _friction() -> void:
	_turning = false
	if grapple.keeping() and absf(velocity.x) > tuning.run_speed_px_s:
		return  # Run 03 A3: a rope let go of on the floor keeps its speed for the same 0.4 s (no sliding stop)
	velocity.x = move_toward(velocity.x, 0.0, tuning.ground_friction_px_s2 * DT)


# ------------------------------------------------------------------ jumping
func _try_jump_ground() -> bool:
	if not input.buffered(&"jump", tuning.jump_buffer_f):
		return false
	input.consume(&"jump")
	if input.down_held() and _on_oneway():
		_drop_through()
	else:
		_start_jumpsquat()
	return true


func _start_jumpsquat() -> void:
	_short_hop = false
	set_state(&"jumpsquat")
	_tick_jumpsquat()


func _tick_jumpsquat() -> void:
	velocity.y = 10.0
	if not input.held(&"jump"):
		_short_hop = true  # released during the squat -> short hop
	if input.dir_x() == 0 and not _dash_carry:
		_friction()
	if state_f >= tuning.jumpsquat_f:
		_takeoff(&"short" if _short_hop else &"full")


func _takeoff(kind: StringName) -> void:
	_launch(kind)
	set_state(&"air")
	_try_bhop()
	Events.hero_jumped.emit(global_position, kind)


## Run 12 A2 (GG: "air dash, land, then jump within a short window, and you keep most of the momentum. Not crazy"): a jump inside
## bhop_window_f ticks of landing from an air dash carries bhop_keep (0.8) of the dash-jump speed (480 -> 384 px/s) like a dash jump
## (held until he lands or reverses). A hop out of a hop keeps 0.8 of that hop's speed, so it decays (384, 307, then nothing: below
## the run speed) and never stacks; a new air dash puts it back to 384, never higher. Holding the other way = a plain jump.
## F2 MOVE > BUNNY HOP OFF = no hop.
func _try_bhop() -> void:
	if tick > _bhop_until or _bhop_v <= 0.0 or not Hero.bhop_on():
		return
	var d: int = input.dir_x()
	var way: int = int(signf(velocity.x)) if absf(velocity.x) > 1.0 else facing
	if d != 0 and d != way:
		return
	_bhop_until = -1
	dash_dir = way
	_dash_carry = true
	_dash_carry_v = maxf(_bhop_v, minf(absf(velocity.x), run_speed()))  # (on the landing tick he still has the last hop's speed: never keep that)
	velocity.x = float(way) * _dash_carry_v
	_bhop_hop_v = _bhop_v
	bhops_total += 1
	_set_move_state(&"bhop")


## Run 12 A2: called on every landing: opens the bunny-hop window when he lands from an air dash or from a bunny hop.
func _open_bhop_window() -> void:
	var ref: float = _bhop_hop_v * tuning.bhop_keep  # out of a hop: it decays
	if tick - _air_dash_tick <= tuning.bhop_after_dash_f:
		var dash_jump: float = minf(float(tuning.dash_speed_px_f), float(tuning.dash_jump_px_f)) * 60.0
		ref = maxf(ref, dash_jump * tuning.bhop_keep)
	_bhop_hop_v = 0.0
	_air_dash_tick = -1000
	if ref <= run_speed() * 1.05:  # (a hop barely faster than the run is no hop)
		_bhop_until = -1
		_bhop_v = 0.0
		return
	_bhop_v = ref
	_bhop_until = tick + maxi(tuning.bhop_window_f, 0)


static func bhop_on() -> bool:
	return true


## Run 12 lane A: the sub-state for lane B's clips (R12_CONTRACTS 1). Emits Events.hero_move_state on a change.
func _set_move_state(s: StringName) -> void:
	if s == move_state:
		return
	move_state = s
	Events.hero_move_state.emit(s)


## The jump impulse and the jump flags with no state change (free_move() jumps out of an attack with it).
func _launch(kind: StringName) -> void:
	var short: bool = kind == &"short"
	if tuning.jump_sustain_f > 0:
		_begin_rise(1 if short else tuning.jump_sustain_f)
	else:
		_rise_until = -1
		velocity.y = -(tuning.short_hop_speed if short else tuning.jump_speed) * R38Nodes.jump_mult()  # Run 38 U: the HIGH LEAP node (x1.04 once bought)
		_hop_since = -1 if short else tick
		_hang = not short
		_jump_cut_done = short
	_hop_start_y = global_position.y
	fast_falling = false
	_coyote_until = -1
	_peak_fall = 0.0


## Classic (research R1): rise at the constant rise speed for up to `frames` frames while jump is held. Releasing only ends
## the rise (no jump cut, no short-hop grace, no apex hang), so the flags for those are switched off here.
func _begin_rise(frames: int) -> void:
	velocity.y = -tuning.rise_speed
	_rise_v = tuning.rise_speed
	_rise_until = tick + maxi(frames, 1) - 1
	_hop_since = -1
	_hang = false
	_jump_cut_done = true


func _end_rise() -> void:
	_rise_until = -1


func _drop_through() -> void:
	_end_rise()
	_drop_until = tick + tuning.drop_through_f
	collision_mask &= ~L_ONEWAY
	velocity.y = 30.0
	_coyote_until = -1
	_hang = false
	_jump_cut_done = true
	set_state(&"air")


func _on_oneway() -> bool:
	var n: Node = _floor_collider as Node
	return n != null and n.is_in_group(&"oneway")


# ------------------------------------------------------------------ air
func _tick_air() -> void:
	if boots.slamming():
		boots.tick_slam(self)  # Run 15 D: the Anchor Greaves' slam owns the whole tick (no gravity, no drift, no air moves)
		return
	_apply_gravity()
	_short_hop_grace()
	_jump_cut()
	if try_dash():
		return
	if combat.try_start() or _try_pogo():
		_wing_flight()  # Run 09 B: the tick an air move starts, the wings still lift him (else that one tick dips by a tick of gravity)
		return
	if not _try_wall_jump() and not _try_air_jump():
		_try_float_start()
	_fast_fall_check()
	_wing_flight()
	_air_drift()
	_wall_tick()


## Rise gravity going up, fall gravity going down, apex hang while the jump is
## held, fast-fall gravity, fall speed capped. Mirrors TuningData.sim_hop.
func _apply_gravity() -> void:
	if _grav_tick == tick:
		return  # Run 09 B (GG: clunky air attacks): one pull of gravity per tick; an air move that starts this tick runs free_move() too
	_grav_tick = tick
	var t: TuningData = tuning
	_vy_pre = velocity.y
	if _rise_until >= 0:
		if tick <= _rise_until and input.held(&"jump") and velocity.y < 0.0:
			velocity.y = -_rise_v  # Classic: the constant rise (a ceiling zeroes velocity.y and ends it)
			return
		_rise_until = -1
	if fall_frame != null:
		fall_frame.apply_gravity()
		return
	if _hang and not input.held(&"jump"):
		_hang = false
	var v_up: float = -velocity.y
	var g: float = t.gravity if v_up > 0.0 else t.fall_gravity
	if _hang and absf(v_up) < t.apex_hang_speed_px_s:
		g *= t.apex_hang_gravity_mult
	var ffk: float = fast_fall_share()  # Run 09 B4: 0 -> 1 over fast_fall_ease_f ticks (1 at once with the F2 row OFF)
	g *= lerpf(1.0, fast_fall_gravity_mult(), ffk)
	var cap: float = t.max_fall * lerpf(1.0, fast_fall_cap_mult(), ffk)
	velocity.y = -maxf(v_up - g * DT, -cap)
	# Night 02 A2, the glide skill (relic "wings"): jump held while falling caps the fall speed. Falling only: a rising jump is
	# untouched, and fast-falling (down held) wins over the glide.
	# Run 32 P (GG 18 Nov: "you shouldn't start out with the float"): a glide relic switched on in the F2 lab (saved in user://playtest.cfg,
	# re-applied to every new hero) or worn Seraph Wings glided from BEGIN's first room; in BEGIN's story it waits for the card (Kit "float")
	var want_glide: bool = velocity.y > 0.0 and not fast_falling and relics.has(&"wings") and Kit.has(&"float") and input.held(&"jump") and _air_like()
	if not want_glide:
		_glide_dry = false
	gliding = want_glide and not _glide_dry
	# Run 07 B (GG, 9 Nov: "the float should use up some mana"): the glide costs F2 MANA > GLIDE MANA / S per second (0 = free); with an empty pool it ends and he falls normally until he lets go of jump or lands
	if gliding and combat != null:
		var drain: float = F2Tunables.get_f(&"r7b_glide_mana", 6.0) * R38Nodes.glide_mana_mult()  # Run 38 U: the DRIFT node (x0.67 once bought)
		if wings_fly():
			drain = 0.0  # Run 09 B2 (GG's default): the Seraph Wings' glide is free; the plain glide relic keeps its mana cost
		if drain > 0.0 and not combat.spend_mana(drain * DT):
			_glide_dry = true
			gliding = false
	if gliding:
		var glide_cap: float = F2Tunables.get_f(&"glide_fall_px_s", 60.0) * R38Nodes.glide_fall_mult()  # Run 38 U: the DRIFT node (x0.8 once bought)
		if Hero.wings_smooth_on() and velocity.y > glide_cap:
			velocity.y = maxf(glide_cap, velocity.y - GLIDE_EASE_PX_S_PER_TICK)  # Run 12 A5: the glide catches him over a few ticks, no snap
		else:
			velocity.y = minf(velocity.y, glide_cap)
	_float_gravity()
	_peak_fall = maxf(_peak_fall, velocity.y)


## Night 02 A5: true while the glide is carrying him (the visual shows the glide drawing). Falling only, in the air, never on the ground.
func is_gliding() -> bool:
	return gliding and _air_like() and velocity.y > 0.0 and not is_on_floor()


# ------------------------------------------------------------------ Run 09 B2: wing flight (Terraria style)
## On while the Seraph Wings are worn (Inventory, or the old Loadout accessory slots) and F2 MOVE > WINGS FLY is on.
func wings_fly() -> bool:
	if not F2Tunables.has(&"r9b_terraria_wings"):
		F2Tunables.add_toggle("AIR", &"r9b_terraria_wings", "TERRARIA WINGS", "ON (Run 09, GG after b2): the wings take over as soon as the jump's rise is spent with Jump held, climbing with an accelerating rise (F1 wing_rise_px_s, wing_rise_ease_f) for 1 s (F1 wing_flight_s), beating all the time. OFF: the session-2 flight (constant rise, only after every air jump)", true)
	if not F2Tunables.has(&"r9b_wing_flight"):
		F2Tunables.add_toggle("AIR", &"r9b_wing_flight", "WINGS FLY", "ON (Run 09): with the Seraph Wings, hold Jump in the air after your jumps to fly up for 0.6 s (F1 wing_flight_s), then glide while held; refills on landing; the wing glide costs no mana. OFF: the Run 07 wings (double jump + a glide that costs mana)", true)
	if not F2Tunables.get_b(&"r9b_wing_flight", true):
		return false
	return (Inventory.wears(&"seraph_wings") or Loadout.has_accessory(&"seraph_wings")) and Progression.unlocked(&"wings")  # Run 11 D: Chapter 1 gate


## Seconds of wing rise per landing: F1 MOVE wing_flight_s, scaled by the item's gear.json flight_time (0.6 = x1).
func wing_flight_time() -> float:
	if not wings_fly():
		return 0.0
	var st: float = Inventory.stat(&"flight_time", 1.0) if Inventory.wears(&"seraph_wings") else 1.0
	return tuning.wing_flight_s * st  # (gear.json flight_time 1.0 = x1; F1 wing_flight_s 1.0 s)


func is_flying() -> bool:
	return flying


## Run 09 B: the Seraph Wings are worn (Inventory, or the old Loadout accessory slots).
func wears_wings() -> bool:
	return (Inventory.wears(&"seraph_wings") or Loadout.has_accessory(&"seraph_wings")) and Progression.unlocked(&"wings")  # Run 11 D: Chapter 1 gate


## Run 09 B: in the air, moving or attacking (an air move runs in state &"attack": the wings and the glide carry on through it).
func _air_like() -> bool:
	return state == &"air" or (state == &"attack" and not is_on_floor())


## Run 09 B: the wings carry him this tick (rising or gliding): HeroCombat never stalls an attack then.
func wings_carry() -> bool:
	return flying or _flight_on or is_gliding()


## Run 09 B (GG: "movement still feels clunky when attacking ... while jumping or trying to fly"): the Run 03 air stall (the first 2 air
## attacks of a jump hang him in the air and freeze him on his own hits) slows his fall and stops him: GG's lock says no attack stops or
## slows him. F2 AIR > AIR STALL, default OFF (ON = the old rule, never while the wings carry him).
static func air_stall_on() -> bool:
	if not F2Tunables.has(&"r9b_air_stall"):
		F2Tunables.add_toggle("AIR", &"r9b_air_stall", "AIR STALL", "OFF (Run 09, GG: attacking in the air felt clunky): an air attack never hangs or freezes him; he keeps falling, rising or flying. ON: the Run 03 rule (the first 2 air attacks of a jump hang him and freeze him on his own hits; never while the wings carry him)", false)
	return F2Tunables.get_b(&"r9b_air_stall", false)


func _wing_refill() -> void:
	flight_left = wing_flight_time()
	flight_ticks = 0
	flying = false
	_flight_on = false


## Jump held in the air after the jumps ran out (no air jump left): the wings lift him at wing_rise_px_s for flight_left seconds; then a
## held jump is the (free) glide. A faster rise (the jump's own, the double jump's) is never slowed: the wings take over when it is spent.
## Down (fast fall) stops it; nothing here touches his sideways speed.
func _wing_flight() -> void:
	if _fly_tick == tick:
		return  # once per tick (an air move that starts this tick runs free_move() as well)
	_fly_tick = tick
	flying = false
	if fall_frame != null:
		_flight_on = false  # in a fall the wings steer and slow the sink; they never lift him
		return
	if not wings_fly() or not _air_like() or fast_falling or not input.held(&"jump") or flight_left <= 0.0:
		_flight_on = false
		return
	if not F2Tunables.get_b(&"r9b_terraria_wings", true):
		_wing_flight_r9_s2()  # F2 AIR > TERRARIA WINGS OFF: the session-2 flight (a constant rise, only after every air jump)
		return
	# Run 09 B2 (GG after playing b2): the wings take over as soon as the jump's own rise is spent (Jump still held), whether or not air
	# jumps are left (a fresh press still spends one); he climbs with an accelerating rise (0 -> wing_rise_px_s over wing_rise_ease_f).
	if double_jump_tick == tick:
		_flight_on = false  # an air jump this tick: its own rise lifts him first, the wings take over when it is spent
		return
	if not _flight_on:
		if _vy_pre < -(WING_TAKEOVER_SMOOTH_PX_S if Hero.wings_smooth_on() else WING_TAKEOVER_PX_S):
			return  # the jump (or the air jump) is still lifting him
		_flight_on = true
		flight_sound_tick = Engine.get_physics_frames()  # Run 10 (GG: the wings are loud and constantly play): no flight sound, the tick is still logged
	_end_rise()
	var rise: float = tuning.wing_rise_px_s
	var step: float = rise / float(maxi(1, tuning.wing_rise_ease_f))
	if Hero.wings_smooth_on() and flight_left < WING_FADE_S:
		rise *= clampf(flight_left / WING_FADE_S, 0.0, 1.0)  # Run 12 A5: the lift fades over the last 0.25 s: an arc into the glide, not a cut-off
	velocity.y = move_toward(_vy_pre, -rise, step)  # from the speed before this tick's gravity
	flight_left = maxf(0.0, flight_left - DT)
	flight_ticks += 1
	flying = true
	gliding = false


const WING_TAKEOVER_PX_S: float = 40.0  ## px/s: the jump's rise counts as spent below this upward speed
const WING_TAKEOVER_SMOOTH_PX_S: float = 110.0  ## Run 12 A5 pass 2: the wings catch the rise here: the old 40 px/s let it nearly stop before the climb began (the "clunk" on the stills)
var _flight_on: bool = false  ## Run 09 B2: the wings took over in this flight (until Jump is let go, the time runs out or he lands)
var flight_sound_tick: int = -1  ## Run 09: the physics frame wing_flight last played (tests)
var fast_land_sound_tick: int = -1  ## Run 09: the physics frame fast_fall_land last played (tests)
var _fly_tick: int = -1  ## Run 09 B: the tick the wings were last run (never twice in one tick)
var _grav_tick: int = -1  ## Run 09 B: the tick gravity was last applied (never twice in one tick)
var _vy_pre: float = 0.0  ## Run 09 B2: velocity.y before this tick's gravity (the wings' rise eases from it)


## Run 09 B2 session 2 flight (F2 AIR > TERRARIA WINGS OFF): a constant rise at wing_rise_px_s, only after every air jump is spent.
func _wing_flight_r9_s2() -> void:
	if air_jumps_left > 0:
		return
	var rise: float = tuning.wing_rise_px_s
	if velocity.y < -rise:
		return
	_end_rise()
	velocity.y = -rise
	flight_left = maxf(0.0, flight_left - DT)
	flight_ticks += 1
	flying = true
	gliding = false


## Releasing jump within short_hop_grace_f of a full-hop takeoff still gives the
## short hop (Demo 2 keyboard forgiveness).
func _short_hop_grace() -> void:
	if _hop_since < 0:
		return
	if velocity.y >= 0.0 or tick - _hop_since > tuning.short_hop_grace_f:
		_hop_since = -1
		return
	if input.held(&"jump"):
		return
	_hop_since = -1
	_jump_cut_done = true
	_hang = false
	var g: float = tuning.gravity
	var sh_h: float = pow(tuning.short_hop_speed + 0.5 * g * DT, 2.0) / (2.0 * g)
	var risen: float = _hop_start_y - global_position.y
	velocity.y = -tuning.speed_for_height(sh_h - risen)


## Variable jump: letting go while rising cuts the upward speed (kickoff 5.1).
func _jump_cut() -> void:
	if _jump_cut_done or _hop_since >= 0 or velocity.y >= 0.0:
		return
	if not input.held(&"jump"):
		velocity.y *= tuning.jump_cut_frac
		_jump_cut_done = true


## keep_state: free_move() during an attack (a coyote jump must not leave &"attack").
func _try_air_jump(keep_state: bool = false) -> bool:
	if not input.buffered(&"jump", tuning.jump_buffer_f):
		return false
	if tick <= _coyote_until:
		input.consume(&"jump")
		if keep_state:
			_launch(&"full")
			Events.hero_jumped.emit(global_position, &"full")
		else:
			_takeoff(&"full")
		_hop_since = -1  # coyote jumps have no short-hop grace (Demo 2)
		return true
	if fall_frame != null:
		return fall_frame.try_flare()
	if air_jumps_left > 0:
		input.consume(&"jump")
		last_air_jump_source = _air_jump_source(air_jump_max() - air_jumps_left)
		air_jumps_left -= 1
		double_jump_tick = tick
		double_jumps_total += 1
		if tuning.jump_sustain_f > 0:
			_begin_rise(tuning.dj_sustain_f)
		else:
			velocity.y = -tuning.double_jump_speed * air_jump_speed_mult(last_air_jump_source)
			_hang = true
			_jump_cut_done = false
		_air_jump_keep_run(last_air_jump_source)
		_hop_since = -1
		fast_falling = false
		_peak_fall = 0.0
		BottledSigh.burst(self)
		Events.hero_jumped.emit(global_position, &"double")
		return true
	return false


## Run 10 B6 (FEEL_SPECS B6, Terraria's bottles differ by height, not count): an accessory's air jump has its own height (data/gear.json
## air_jump.height, a share of the FIRST jump's height: Gale Quill 0.65 = a quick low hop, Skystep Anklet 1.0 = a tall one). The wings /
## Bottled Sigh keep the preset's double jump (0.8). Height goes with the speed squared. F2 MOVE > AIR JUMP KINDS OFF: every air jump 0.8.
func air_jump_speed_mult(source: StringName) -> float:
	if source == &"" or source == &"sigh":
		return 1.0
	var aj: Dictionary = Inventory.item(source).get("air_jump", {}) as Dictionary
	if aj.is_empty():
		return 1.0
	return sqrt(clampf(float(aj.get("height", tuning.double_jump_frac)), 0.2, 1.5) / maxf(tuning.double_jump_frac, 0.1))


## Gale Quill (air_jump.keep_run): the hop keeps at least the run speed in the held direction.
func _air_jump_keep_run(source: StringName) -> void:
	if source == &"" or source == &"sigh":
		return
	var aj: Dictionary = Inventory.item(source).get("air_jump", {}) as Dictionary
	var d: int = input.dir_x()
	if bool(aj.get("keep_run", false)) and d != 0 and absf(velocity.x) < run_speed():
		velocity.x = float(d) * run_speed()


## Hold Down while falling (for fast_fall_grace_f ticks, with no attack press
## that would make it a pogo) to fall faster.
func _fast_fall_check() -> void:
	if fast_falling or velocity.y < 0.0 or not input.down_held():
		return
	if input.press_age(&"move_down") < tuning.fast_fall_grace_f:
		return
	var atk: int = input.press_age(&"attack_a")
	if atk != InputSampler.NONE and atk <= tuning.fast_fall_grace_f:
		return
	fast_falling = true
	_ff_since = tick


var _ff_since: int = -1  ## Run 09 B4: the tick the fast fall began (its gravity and cap ease in from there)


## Run 09 B4 (GG: "NOT SUPER FAST please, just a little bit"): F2 AIR > GENTLE FAST FALL ON (default) = the preset's
## fast_fall_gravity_mult / fast_fall_mult (Crisp 1.2 / 1.15) easing in over fast_fall_ease_f ticks (Crisp 6). OFF = the
## Run 08 fast fall (x1.5 gravity, x1.45 top fall speed, at once).
static func gentle_fast_fall() -> bool:
	if not F2Tunables.has(&"r9b_gentle_ff"):
		F2Tunables.add_toggle("AIR", &"r9b_gentle_ff", "GENTLE FAST FALL", "ON (Run 09, GG: just a little faster): holding Down after the top of a jump = gravity x1.2 and top fall speed x1.15 (F1), easing in over 6 ticks. OFF: the Run 08 fast fall (x1.5 / x1.45 at once)", true)
	return F2Tunables.get_b(&"r9b_gentle_ff", true)


const OLD_FF_GRAVITY: float = 1.5
const OLD_FF_CAP: float = 1.45


func fast_fall_gravity_mult() -> float:
	if gentle_fast_fall() or tuning.fast_fall_gravity_mult <= 1.0:
		return tuning.fast_fall_gravity_mult  # (Classic has no fast fall either way)
	return OLD_FF_GRAVITY


func fast_fall_cap_mult() -> float:
	if gentle_fast_fall() or tuning.fast_fall_mult <= 1.0:
		return tuning.fast_fall_mult
	return OLD_FF_CAP


## 0 = no fast fall, 1 = the full fast fall; ramps up over fast_fall_ease_f ticks.
func fast_fall_share() -> float:
	if not fast_falling:
		return 0.0
	if not gentle_fast_fall() or tuning.fast_fall_ease_f <= 0 or _ff_since < 0:
		return 1.0
	return clampf(float(tick - _ff_since + 1) / float(tuning.fast_fall_ease_f), 0.0, 1.0)


func _air_drift() -> void:
	var t: TuningData = tuning
	var dir: int = input.dir_x()
	if tick <= _wall_lock_until and dir != -_wall_lock_side:
		return  # Run 12 A3: right after a wall jump only pushing away steers: the stick never fights the kick (no friction either)
	_face(dir)
	if fall_frame != null:
		fall_frame.drift(dir)
		return
	if _dash_carry:
		if dir != 0 and dir != dash_dir:
			_dash_carry = false  # reversing ends the dash-jump speed
		elif absf(velocity.x) < 1.0:
			_dash_carry = false  # a wall took it
		else:
			velocity.x = dash_dir * _dash_carry_v
			return
	if grapple.keeping() and absf(velocity.x) > t.air_speed and not is_on_wall():
		return  # Run 03 A3: letting go of the rope keeps ALL its speed for a3_keep_f ticks (0.4 s): no friction, no braking, nothing
	if grapple.carry and (is_on_wall() or absf(velocity.x) <= t.air_speed):
		grapple.end_carry()  # the slingshot speed is spent (or a wall took it)
	var air_fric: float = grapple.carry_friction() if grapple.carry else t.air_friction  # a released rope keeps its speed longer
	var air_cap: float = air_speed()  # Run 10 B2: the greaves' built speed carries through a jump
	# Run 31 S (the lead, Build 1: the Forest's climb stuck): walk first is a ground feel only; the air keeps Run 30's drift, so every gap
	# tuned for it (the Forest's climb and pits, the dash gap) still reaches from a standing jump.
	if is_floating():
		air_cap *= t.float_air_mult  # Run 12 A5 pass 2: a calm drift: at full speed a free float crossed any gap in the game
	if dir == 0:
		velocity.x = move_toward(velocity.x, 0.0, air_fric * DT)
	elif absf(velocity.x) > air_cap and signf(velocity.x) == float(dir):
		velocity.x = move_toward(velocity.x, dir * air_cap, air_fric * DT)  # keep run momentum, bleed slowly
	else:
		# Day 01 (research R2): reversing against your speed in the air changes it at air_brake_mult x the air accel
		var brake: float = t.air_brake_mult if (absf(velocity.x) > 1.0 and signf(velocity.x) != float(dir)) else 1.0
		# R61B begin
		velocity.x = move_toward(velocity.x, dir * air_cap * absf(input.move_x), t.air_accel * DT * brake * R61BFeel.air_step_mult(velocity.x, dir))  # N24 (x1.0 with R61 FEEL OFF; a press's first tick full)
		# R61B end


# ------------------------------------------------------------------ Run 12 A4: sprint
## GG (10 Nov): "after holding a direction long enough, a new, exaggerated sprint drawing". Running one way on the ground at full run speed
## for sprint_after_f ticks (0.8 s) starts the sprint: move_state = sprint and the run speed lifts to sprint_mult (1.25: 5 whole px a tick) over sprint_ease_f
## ticks. Attacks, jumps and dashes keep it (the count waits in the air and in a swing; a jump carries the lifted speed); a turn, letting go
## for more than SPRINT_GRACE_F ticks, a wall or a hit end it. F2 MOVE > SPRINT OFF = no sprint.
const SPRINT_GRACE_F: int = 4
var _sprint_f: int = 0
var _wf_live: bool = false  ## Run 31 S: walk first is on for this tick (WalkFirst.scope())
var _wf_held_f: int = 0  ## ticks a direction has been held (walk first)
var _wf_gap_f: int = 0  ## ticks since the direction was let go (a short gap or a turn keeps the run)
var _sprint_dir: int = 0
var _sprint_idle_f: int = 0


static func sprint_on() -> bool:
	if not F2Tunables.has(&"r12a_sprint"):
		F2Tunables.add_toggle("MOVE", &"r12a_sprint", "SPRINT", "ON (Run 12, GG): after 0.8 s of running one way he sprints: the sprint drawing and +1 px a tick on any top speed (F1 sprint_after_f, sprint_mult); attacks, jumps and dashes keep it, a turn ends it. OFF: no sprint", true)
	return F2Tunables.get_b(&"r12a_sprint", true)


## 0..1: how far the sprint's speed lift has come in.
func sprint_share() -> float:
	if tuning == null or _sprint_f <= tuning.sprint_after_f:
		return 0.0
	return clampf(float(_sprint_f - tuning.sprint_after_f) / float(maxi(tuning.sprint_ease_f, 1)), 0.0, 1.0)


func _sprint_reset() -> void:
	_sprint_f = 0
	_sprint_idle_f = 0
	if move_state == &"sprint":
		_set_move_state(&"")


func _sprint_tick() -> void:
	if not Hero.sprint_on() or _wf_live or state == &"hurt" or state == &"stagger" or state == &"grapple" or state == &"mantle":
		_sprint_reset()
		return
	var d: int = input.dir_x()
	if d == 0:
		_sprint_idle_f += 1
		if _sprint_idle_f > SPRINT_GRACE_F:
			_sprint_reset()
		return
	_sprint_idle_f = 0
	if d != _sprint_dir:
		_sprint_dir = d
		_sprint_reset()
	var grounded: bool = is_on_floor()
	if is_on_wall() and signf(get_wall_normal().x) == -float(d) and grounded:
		_sprint_reset()  # ran into a wall
		return
	if grounded and absf(velocity.x) >= tuning.run_speed_px_s * 0.95 and signf(velocity.x) == float(d):
		_sprint_f = mini(_sprint_f + 1, tuning.sprint_after_f + maxi(tuning.sprint_ease_f, 1) + 1)
	if grounded and state in GROUND_STATES:
		if sprint_share() > 0.0:
			_set_move_state(&"sprint")
		elif move_state == &"sprint":
			_set_move_state(&"")


# ------------------------------------------------------------------ Run 31 S: walk first (GG decision 1; game/story/walk_first.gd)
func _wf_tick() -> void:
	_wf_live = tuning != null and WalkFirst.scope()
	if not _wf_live:
		_wf_held_f = 0
		_wf_gap_f = 0
		return
	var held: bool = input.dir_x() != 0 and absf(input.move_x) >= tuning.run_threshold
	if held:
		_wf_gap_f = 0
		_wf_held_f = mini(_wf_held_f + 1, 600)
		return
	_wf_gap_f += 1
	if float(_wf_gap_f) > tuning.wf_keep_s * 60.0:
		_wf_held_f = 0  # let go: back to the walk


## 0 = walking, 1 = the full walk-first run (ramps over wf_ramp_s after wf_hold_s held).
func wf_factor() -> float:
	return WalkFirst.factor(float(_wf_held_f) / 60.0, tuning.wf_hold_s, tuning.wf_ramp_s)


## The ground speed cap under walk first: the walk, ramping to the walk-first run (x the gear's multiplier, like run_speed()).
func wf_cap() -> float:
	var gear: float = run_speed() / maxf(tuning.run_speed_px_s, 1.0)
	return lerpf(tuning.wf_walk_px_s, tuning.wf_run_px_s * gear, wf_factor())


func wf_live() -> bool:
	return _wf_live


# ------------------------------------------------------------------ Run 12 A5: float and smoother wings
## Float (an unlockable ability: Progression.unlocked(&"float"), open in FREE MODE): press Jump in the air when no air jump is left (and the
## Seraph Wings are not worn: they own a held Jump) and hold it: the fall eases down to float_fall_px_s over float_ease_f ticks, a calm,
## controlled descent with full air steering. Let go = a normal fall; press again = float again. Free (the old glide relic costs mana).
## F2 MOVE > FLOAT OFF = no float.
const GLIDE_EASE_PX_S_PER_TICK: float = 30.0  ## Run 12 A5: the wings' glide catches a fast fall at this rate (was: at once)
const WING_FADE_S: float = 0.25  ## Run 12 A5: the wings' lift fades over the last this many seconds of flight
var _floating: bool = false
var floats_total: int = 0


static func float_on() -> bool:
	if not F2Tunables.has(&"r12a_float"):
		F2Tunables.add_toggle("MOVE", &"r12a_float", "FLOAT", "ON (Run 12, GG): an unlockable ability (progression key float; open in FREE MODE): press and hold Jump in the air with no air jump left for a slow, steady descent (F1 float_fall_px_s). OFF: no float", true)
	return F2Tunables.get_b(&"r12a_float", true)


static func wings_smooth_on() -> bool:
	if not F2Tunables.has(&"r12a_wings"):
		F2Tunables.add_toggle("AIR", &"r12a_wings", "SMOOTH WINGS", "ON (Run 12, GG: wings still a little clunky): the lift fades out over the last 0.25 s of flight and the glide catches a fast fall over a few ticks instead of at once. OFF: the Run 09 wings (hard cut-off, instant glide cap)", true)
	return F2Tunables.get_b(&"r12a_wings", true)


func can_float() -> bool:
	return Hero.float_on() and Progression.unlocked(&"float") and not wings_fly()


func is_floating() -> bool:
	return _floating and velocity.y > 0.0 and not is_on_floor()


func _try_float_start() -> bool:
	if fall_frame != null:
		return false
	if _floating or not can_float() or air_jumps_left > 0 or not input.buffered(&"jump", tuning.jump_buffer_f) or not input.held(&"jump"):
		return false
	_floating = true  # the press is NOT consumed: pressed just before a landing it is still the buffered jump
	floats_total += 1
	return true


## Inside _apply_gravity (so it carries through air moves too): the float's capped, eased fall while Jump is held.
func _float_gravity() -> void:
	if not _floating:
		return
	if not input.held(&"jump") or fast_falling or is_on_floor() or not _air_like() or not can_float():
		_floating = false
		if move_state == &"float":
			_set_move_state(&"")
		return
	if velocity.y <= 0.0 or input.press_age(&"jump") <= tuning.jump_buffer_f:
		return  # a tap just before landing stays the buffered jump: the float comes in once Jump has been held past the jump buffer
	var cap: float = tuning.float_fall_px_s
	if velocity.y > cap:
		var step: float = (tuning.max_fall - cap) / float(maxi(tuning.float_ease_f, 1)) + tuning.fall_gravity * DT  # (+ this tick's gravity, so the ease really takes float_ease_f ticks)
		velocity.y = maxf(cap, velocity.y - step)
	if move_state == &"" or move_state == &"bhop" or move_state == &"wall_jump":
		_set_move_state(&"float")


# ------------------------------------------------------------------ Run 12 A3: walls
## GG (10 Nov): "slide down a wall and wall-jump. Gear that makes you stick to a wall. Or grapple on and hold."
## Wall slide: in the air, falling, pressing into a wall: the fall eases down to wall_slide_px_s; touching a wall gives back the air dash
## and the air jumps (Hollow Knight's rule). He faces AWAY from the wall (his back to it), so an attack goes into the room. It holds while
## he touches the wall and does not press away (Down lets go). Wall jump: jump while sliding, within wall_coyote_f ticks of leaving the
## wall, or pressing into a wall in the air: away from the wall at wall_jump_out_px_s and wall_jump_up_frac of a full jump (variable
## height like a jump); for wall_jump_lock_f ticks only pushing away steers. A jump buffered before he touches the wall fires on contact.
## Wall-cling gear (Inventory.wears(&"grip_gauntlets"); its data row is lane D's): pressing into the wall holds him still for
## wall_cling_hold_f ticks, then he slips at wall_cling_slip_px_s. F2 MOVE > WALL SLIDE + JUMP OFF = none of it.
const WALL_CLING_ITEM: StringName = &"grip_gauntlets"
const WALL_DUST_FX: StringName = &"loco_wall_dust"  ## data/fx_picks.json row 51 (lead pick C, GG to confirm): small, behind him, no sound
const WALL_DUST_EVERY_F: int = 14  ## pass 3: every 10 left a column of three puffs up the wall; one or two read as "a little dust"
const WALL_DUST_Y: float = -24.0  ## pass 3: where the slide drawing touches the wall (at the old -34 the puffs rose past his head as he slid down)
const WALL_JUMP_STATE_F: int = 12  ## ticks move_state reads wall_jump after the kick
const WALL_COMMIT_F: int = 4  ## with an air jump left, Jump is the wall jump only after this many ticks of sliding
const WALL_CHAIN_F: int = 40  ## this long after a kick, Jump pressed into a wall kicks again even while rising
var _wall_side: int = 0  ## the wall he slides / clings on (-1 left, 1 right, 0 none)
var _wall_last_side: int = 0
var _wall_left_tick: int = -100
var _wall_lock_until: int = -1
var _wall_lock_side: int = 0
var _wall_jump_tick: int = -100
var _wall_f: int = 0  ## ticks on this wall
var _wall_probe: RectangleShape2D = RectangleShape2D.new()
var wall_jumps_total: int = 0  ## tests, probes
var wall_dust_total: int = 0


static func walls_on() -> bool:
	if not F2Tunables.has(&"r12a_walls"):
		F2Tunables.add_toggle("MOVE", &"r12a_walls", "WALL SLIDE + JUMP", "ON (Run 12, GG): press into a wall while falling to slide down it (slower fall, air dash and air jumps back), jump off it away from the wall; the Grip Gauntlets hold you on it. OFF: walls are just walls (Run 11)", true)
	return F2Tunables.get_b(&"r12a_walls", true)


static func wall_cling_worn() -> bool:
	return Inventory.wears(WALL_CLING_ITEM) or Loadout.has_accessory(WALL_CLING_ITEM)


## A solid wall (world layer only: never an enemy, never a one-way plank) right beside him on `side`.
func _wall_at(side: int) -> bool:
	if side == 0:
		return false
	# a thin strip beside the middle of his body: a ceiling or a floor edge at his head or feet is not a wall (a jump off a ledge hang stuck to the slab above)
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _wall_probe
	q.transform = Transform2D(0.0, global_position + Vector2(float(side) * (HALF_W + 1.0), -BODY_H * 0.5))
	q.collision_mask = L_WORLD
	q.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _wall_reset() -> void:
	if _wall_side != 0:
		_wall_last_side = _wall_side
		_wall_left_tick = tick
	_wall_side = 0
	_wall_f = 0


## Once per air tick after the drift: starts, keeps or ends the slide / cling, caps the fall, sets move_state.
func _wall_tick() -> void:
	if move_state == &"wall_jump" and tick - _wall_jump_tick > WALL_JUMP_STATE_F:
		_set_move_state(&"")
	if not Hero.walls_on() or is_on_floor():
		if _wall_side != 0:
			_wall_reset()
			_set_move_state(&"")
		return
	var dir: int = input.dir_x()
	var cling: bool = Hero.wall_cling_worn()
	var side: int = 0
	if _wall_side != 0 and _wall_at(_wall_side) and dir != -_wall_side and not input.down_held():
		side = _wall_side  # stays on while touching and not pressing away
	elif dir != 0 and _wall_at(dir) and tick > _wall_lock_until and (velocity.y > 0.0 or (cling and velocity.y > -60.0)):
		side = dir  # presses into a wall on the way down (the cling gear grabs on near the top of a jump too)
	if side == 0:
		if _wall_side != 0:
			_wall_reset()
			if move_state == &"wall_slide" or move_state == &"wall_cling":
				_set_move_state(&"")
		return
	if _wall_side != side:
		_wall_side = side
		_wall_f = 0
		if not R34Feel.dash_charges_on():  # Run 34 P: with R34 DASH CHARGES the air dash comes back on landing only
			air_dashes_left = air_dash_max()  # touching a wall gives the air dash and the air jumps back
		air_jumps_left = air_jump_max()
		_dash_carry = false
		_end_rise()
		_hang = false
		_jump_cut_done = true
		fast_falling = false
	_wall_f += 1
	if not facing_locked:
		facing = -side  # his back to the wall
	if cling and dir == side and _wall_f <= tuning.wall_cling_hold_f:
		velocity.y = 0.0
		_set_move_state(&"wall_cling")
	elif cling and dir == side:
		var ice_mult: float = SnowIce.mult(self, side)  # Run 37 W: 1.0 on any ordinary wall, ice_slide_mult (1.5) on ice
		velocity.y = minf(maxf(velocity.y, 0.0), tuning.wall_cling_slip_px_s * (ice_mult * 2.0 if ice_mult > 1.0 else 1.0))  # ice slips 3x (1.5 x 2); an ordinary wall keeps the plain slip (Run 38 P0: the bare "* 2.0" doubled it on every wall)
		_set_move_state(&"wall_cling")
	else:
		var cap: float = tuning.wall_slide_px_s * SnowIce.mult(self, side)  # Run 37 W: an ice wall is slicker (snow_ice group; 1.0 elsewhere)
		if velocity.y > cap:
			var step: float = (tuning.max_fall - cap) / float(maxi(tuning.wall_slide_ease_f, 1)) + tuning.fall_gravity * DT  # (+ this tick's gravity, so the ease really takes wall_slide_ease_f ticks)
			velocity.y = maxf(cap, velocity.y - step)
		_set_move_state(&"wall_slide" if velocity.y > 0.0 else &"wall_cling")
	velocity.x = float(side) * 30.0  # keep him pressed to the wall (move_and_slide stops him at its face)
	if _wall_f % WALL_DUST_EVERY_F == 1 and velocity.y > 20.0 and FxSpawner.has_fx(WALL_DUST_FX):
		wall_dust_total += 1
		FxSpawner.spawn_in(get_tree(), WALL_DUST_FX, global_position + Vector2(float(side) * HALF_W, WALL_DUST_Y), -side)


## Jump on a wall (sliding, clinging, just left it, or falling while pressing into one): the wall jump. False = not on a wall.
func _try_wall_jump() -> bool:
	if not Hero.walls_on() or is_on_floor() or tick <= _coyote_until or not input.buffered(&"jump", tuning.jump_buffer_f):
		return false
	var side: int = _wall_side
	if side != 0 and air_jumps_left > 0 and _wall_f < WALL_COMMIT_F:
		return false  # only just touched the wall with an air jump left: the air jump wins (a double jump up beside a ledge still works)
	if side == 0 and tick - _wall_left_tick <= tuning.wall_coyote_f:
		side = _wall_last_side
	if side == 0 and (air_jumps_left <= 0 or tick - _wall_jump_tick <= WALL_CHAIN_F):
		var d: int = input.dir_x()
		if d != 0 and _wall_at(d):
			side = d  # pressing into a wall with no air jump to spend, or right after a kick (a zigzag up a shaft never waits for the fall): rising or falling
	# R54 begin
	if side == 0 and air_jumps_left <= 0:
		side = r54.neutral_wall_side(self)  # Run 54 M (R54 MOVE ASSISTS, OFF): Jump with no direction held within 2 px of a wall kicks off it
	# R54 end
	if side == 0:
		return false
	input.consume(&"jump")
	wall_jump(-side)
	return true


## The kick off a wall toward `away` (public: the grapple's wall hang jumps with it too).
func wall_jump(away: int) -> void:
	_end_rise()
	_dash_carry = false
	velocity.x = float(away) * tuning.wall_jump_out_px_s
	if tuning.jump_sustain_f > 0:
		_begin_rise(tuning.jump_sustain_f)
		_rise_v = tuning.rise_speed * tuning.wall_jump_up_frac
		velocity.y = -_rise_v
	else:
		velocity.y = -tuning.jump_speed * tuning.wall_jump_up_frac
		_hang = true
		_jump_cut_done = false
		_hop_since = -1
	_hop_start_y = global_position.y
	fast_falling = false
	_peak_fall = 0.0
	_coyote_until = -1
	facing = away
	_wall_lock_until = tick + tuning.wall_jump_lock_f
	_wall_lock_side = -away
	_wall_side = 0
	_wall_last_side = 0
	_wall_left_tick = -100
	_wall_f = 0
	_wall_jump_tick = tick
	wall_jumps_total += 1
	if state != &"attack":
		set_state(&"air")
	_set_move_state(&"wall_jump")
	Events.hero_jumped.emit(global_position, &"wall")


# ------------------------------------------------------------------ dash
## Dash button (L, Shift, pad B) or a double-tap of left/right. Buffered `input_buffer_f` ticks; one air
## dash per airtime (landing, a pogo bounce, refresh_air_dash() give it back); a cooldown after each dash.
func try_dash(window: int = -1) -> bool:
	if not Kit.has(&"dash"):
		input.consume_dash()  # Run 30 S: not earned yet (late in the Forest)
		return false
	if tick < _dash_ready_tick:
		return false
	if fall_frame != null and not fall_frame.allows(&"dash"):
		return false
	var d: int = input.dash_request(window if window >= 0 else tuning.input_buffer_f, facing)
	if R35Move.dash_on():
		d = r35.dash_dir(self, window if window >= 0 else tuning.input_buffer_f)  # Run 35 M: the button, or the guarded double-tap (never the sampler's own)
	elif Kit.no_dtap_dash() and not input.buffered(&"dash", window if window >= 0 else tuning.input_buffer_f):
		d = 0  # Run 32 P (F2 FEEL > R32 NO DOUBLE-TAP DASH): in BEGIN's story only the dash button dashes, never a quick re-tap
	if d == 0:
		return false
	var in_air: bool = not is_on_floor()
	if in_air and state == &"air" and boots.wants_slam(self, window if window >= 0 else tuning.input_buffer_f):
		# Run 15 D, Anchor Greaves: Down + Dash in the air = the slam (pays the dash's mana, not the air dash)
		if combat != null and combat.has_method(&"pay_dash") and not bool(combat.call(&"pay_dash")):
			input.consume_dash()
			return false
		input.consume_dash()
		_end_rise()
		fast_falling = false
		_hang = false
		_jump_cut_done = true
		_dash_carry = false
		grapple.end_carry()
		boots.begin_slam(self)
		return true
	if in_air and air_dashes_left <= 0 and not R36Kit.air_dash_free():  # Run 36 K (F2 FEEL > R36 AIR DASH RECHARGE): the timer gates it, not the jump
		return false
	if not _dash_charge_ok():
		return false
	if combat != null and combat.has_method(&"pay_dash") and not bool(combat.call(&"pay_dash")):
		input.consume_dash()  # Run 11 A2: the dash (and the warp, the double dash) costs mana; refused = no dash, the bar flashes, a soft sound
		return false
	input.consume_dash()
	_spend_dash_charge()
	if in_air:
		air_dashes_left = maxi(0, air_dashes_left - 1)
		_air_dash_tick = tick  # Run 12 A2: the bunny hop counts from here
	_begin_dash(d, in_air)
	if in_air:
		boots.on_air_dash(self, air_dashes_left, d)  # Run 15 D: a Gale Boots dash throws a puff off his heels
	return true


## Night 02 A2: the right-click special of a dash weapon starts its own dash (no dash key needed) toward `dir`. The same gates as
## try_dash(): the cooldown and one air dash per airtime. False = no dash was started (nothing is spent).
func begin_special_dash(dir: int) -> bool:
	if not Kit.has(&"dash"):
		return false  # Run 30 S
	if tick < _dash_ready_tick or not (state in [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"air", &"pogo", &"attack"]):
		return false
	var in_air: bool = not is_on_floor()
	if in_air and air_dashes_left <= 0 and not R36Kit.air_dash_free():
		return false
	if not _dash_charge_ok():
		return false
	input.consume_dash()
	_spend_dash_charge()
	if in_air:
		air_dashes_left = maxi(0, air_dashes_left - 1)
		_air_dash_tick = tick  # Run 12 A2: a dash special in the air counts for the bunny hop too
	_begin_dash(-1 if dir < 0 else 1, in_air)
	return true


## The tick after begin_special_dash() and the dash move started: the same hand-over the dash's own "attack pressed" branch does.
func after_special_dash() -> void:
	_ghost_until = tick + tuning.dash_ghost_f
	_leave_dash()
	ram_iframes = rampart.enabled()
	rampart.pre_move()


## The old private name: HeroCombat used to call it with call(&"_try_dash"). Kept as an alias; use try_dash().
func _try_dash() -> bool:
	return try_dash()


func _begin_dash(d: int, in_air: bool) -> void:
	r35.eat()  # Run 35 M: the double-tap that asked for this dash is used
	dash_dir = d
	facing = d
	collision_mask &= ~L_ENEMY  # through enemies (restored by _restore_masks once the dash and its attack are over)
	_rammed.clear()
	fast_falling = false
	_hang = false
	_jump_cut_done = true
	_hop_since = -1
	_peak_fall = 0.0
	_dash_carry = false
	_end_rise()
	grapple.end_carry()
	velocity.y = 0.0 if in_air else 10.0
	if fall_frame != null:
		fall_frame.begin_dash(d, in_air)
	set_state(&"dash")
	if greaves_build_on():
		greaves.fill(d)  # Run 10 B2: a dash jump-starts the boots to their top speed
	dash_modes.begin(self, d)  # Run 06 C: Blink jumps here, Hook picks its target
	trail.begin()
	rampart.on_dash_start(d)
	Events.hero_rolled.emit(global_position, facing)  # the signal keeps its Demo 2 name; it means "dash"
	_tick_dash()
	_dash_rim()


## Run 20 A (HeroFeel HURT FLASH): the blow that lands reads on him at once: his 1 px outline lights for 3 ticks (the hit-flash rim only;
## never a white body: GG's rule), then the grace flicker takes over.
func _hurt_flash() -> void:
	if not HeroFeel.on(&"r20a_hurt_flash"):
		return
	var spr: CanvasItem = get_node_or_null(^"Sprite") as CanvasItem
	if spr == null:
		return
	var hr: HitReaction = HitReaction.of(self)
	hr.fill_f = 0  # rim only, never a fill
	hr.flash(spr, 3, false)
	hurt_flashes += 1


var hurt_flashes: int = 0  ## tests


## Run 20 A (HeroFeel DASH I-FRAME RIM): while the dash's i-frames last, his drawing's 1 px outline lights (the hit-flash shader's rim
## only, no fill, no glow), so the untouchable ticks read. Nothing else changes.
func _dash_rim() -> void:
	if not dash_iframes or not HeroFeel.on(&"r20a_dash_rim"):
		return
	var spr: CanvasItem = get_node_or_null(^"Sprite") as CanvasItem
	if spr == null:
		return
	var hr: HitReaction = HitReaction.of(self)
	hr.fill_f = 0
	hr.flash(spr, maxi(tuning.dash_invuln_f, 1), false)
	dash_rims += 1


var dash_rims: int = 0  ## tests


func _tick_dash() -> void:
	var t: TuningData = tuning
	var n: int = dash_modes.length(self, maxi(t.dash_len_f, 2))  # Run 06 C: Blink and Hook last their own time
	var f: int = state_f
	if f >= n:
		_end_dash()
		if state == &"air":
			_tick_air()
		else:
			_tick_ground()
		return
	dash_iframes = f < t.dash_invuln_f + R38Nodes.dash_iframe_bonus() or Boots.veil_dash()  # Run 38 U: the WARD node (+3 ticks once bought). Run 15 D: a Veilwalkers dash is untouchable the whole way
	ram_iframes = rampart.enabled()  # Rampart Sigil: invulnerable for the whole dash
	if f >= 1 and input.buffered(&"jump", t.jump_buffer_f):
		if is_on_floor():
			_dash_jump_speed()
			_leave_dash()
			if _try_jump_ground():
				return
		elif (tick <= _coyote_until or (air_jumps_left > 0) or fall_frame != null) and _try_air_jump():
			_dash_jump_speed()
			_leave_dash()
			set_state(&"air")
			return
	if f >= 1 and combat.try_start():
		# combat picked the dash attack (it read hero.state == &"dash"); it keeps hero.velocity as it is
		_ghost_until = tick + t.dash_ghost_f
		_leave_dash()
		ram_iframes = rampart.enabled()  # the Rampart ram carries through the dash attack's ghost window
		rampart.pre_move()  # the tick the slash starts still breaks a wall in reach
		return
	if dash_modes.drive(self, f):  # Run 06 C: Blink holds still, Hook yanks
		return
	if fall_frame != null and fall_frame.drive_dash(f, n):
		return
	var dv: float = dash_dir * _dash_speed_at(f, n) * 60.0
	var solid: Node = null if Boots.veil_dash() else _dash_solid_ahead(dv * DT + float(dash_dir))  # Run 15 D: Veilwalkers pass through bosses too
	if solid != null:
		if rampart.enabled():
			if solid.has_method(&"on_rammed") and not _rammed.has(solid.get_instance_id()):
				_rammed[solid.get_instance_id()] = true
				solid.call(&"on_rammed", dash_dir)  # the ram goes through and shoves it (lane B: the Golem staggers)
		else:
			velocity.x = 0.0  # a boss body stops the dash for real (Run 03 plan contract); the dash ends as if its frames ran out
			_end_dash()
			if state == &"air":
				_tick_air()
			else:
				_tick_ground()
			return
	velocity.x = dv
	velocity.y = 0.0 if not is_on_floor() else 10.0
	rampart.pre_move()  # a Rampart dash breaks a cracked wall in its path before the body hits it


## Run 03 A2: the first body in group `dash_solid` the hero would overlap `step_px` ahead (null = none). Any physics layer counts: the dash
## already ignores L_ENEMY, so this is the one thing a boss body can stop it with.
var _rammed: Dictionary = {}  ## instance ids of dash_solid bodies the Rampart ram already shoved in this dash


func _dash_solid_ahead(step_px: float) -> Node:
	if not is_inside_tree() or get_tree().get_nodes_in_group(&"dash_solid").is_empty():
		return null
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _query_shape
	q.transform = Transform2D(0.0, global_position + Vector2(step_px, -BODY_H * 0.5 - 0.5))
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [get_rid()]
	for r: Dictionary in get_world_2d().direct_space_state.intersect_shape(q, 8):
		var c: Object = r.get("collider") as Object
		if c is Node and (c as Node).is_in_group(&"dash_solid"):
			return c as Node
	return null


## px/frame of dash tick f: the constant whole-px/f speed, then (last dash_blend_f ticks) a blend into
## run speed if the dash direction is still held, else into a stop. The last tick lands on the end speed.
func _dash_speed_at(f: int, n: int) -> float:
	var t: TuningData = tuning
	var v: float = float(t.dash_speed_px_f)
	var blend: int = clampi(t.dash_blend_f, 0, n - 1)
	if blend == 0 or f < n - blend:
		return v
	var held: bool = input.dir_x() == dash_dir and absf(input.move_x) >= t.run_threshold
	var end_v: float = t.run_speed_px_s * DT if held else 0.0
	return lerpf(v, end_v, float(f - (n - blend) + 1) / float(blend))


## Jumping out of a dash carries the dash speed (capped at dash_jump_px_f) until you land or reverse.
func _dash_jump_speed() -> void:
	_dash_carry = true
	_dash_carry_v = minf(absf(velocity.x), float(tuning.dash_jump_px_f) * 60.0)
	velocity.x = dash_dir * _dash_carry_v


## Common exit: clears our i-frames; the enemy mask comes back in _restore_masks once the ghost time is over.
func _leave_dash() -> void:
	dash_iframes = false
	ram_iframes = false
	dash_modes.on_leave(self)  # Run 10 B3: a warp ends here (he is seen again, the streak is drawn)
	var cd: int = tuning.dash_cd_f
	if Boots.gale_extra() > 0 and air_dashes_left > 0 and not is_on_floor():
		cd = mini(cd, Boots.gale_cd_f())  # Run 15 D: the Gale Boots' next air dash comes quickly (an airtime is too short for the full cooldown)
	_dash_ready_tick = tick + cd


func _end_dash() -> void:
	_leave_dash()
	if Boots.veil_dash():
		_ghost_until = maxi(_ghost_until, tick + int(F2Tunables.get_f(&"r15d_veil_ghost_f", 8.0)))  # Run 15 D: never ends inside a body
	var held: bool = input.dir_x() == dash_dir and absf(input.move_x) >= tuning.run_threshold
	if is_on_floor():
		velocity.y = 10.0
		if held:
			facing = dash_dir
			set_state(&"run")
		else:
			set_state(&"idle")
			trail.skid()
	else:
		_hang = false
		_jump_cut_done = true
		set_state(&"air")


## A hit or a hazard during the dash: just stop being a dash (flags are cleaned up here and in _restore_masks).
func _cancel_dash() -> void:
	_leave_dash()
	_dash_carry = false


## Gives the air dash back: landing, a pogo bounce (bounce()) and combat's "a hit landed" call this.
func refresh_air_dash() -> void:
	air_dashes_left = air_dash_max()
	air_jumps_left = air_jump_max()  # Bottled Sigh refreshes with the air dash: landing, pogo, a hit, respawn


## Run 15 D: air dashes per airtime: the preset's, + the Gale Boots' extra ones.
func air_dash_max() -> int:
	if R34Feel.dash_charges_on():
		return R34Feel.air_dashes_per_jump() + Boots.gale_extra()  # Run 34 P: one per jump (config r34p air_dashes_per_jump)
	return tuning.dash_air_n + Boots.gale_extra()


## Run 15 D: the Anchor Greaves' bounce after the shockwave: up at `mult` x a full jump's takeoff, straight, as a fresh airtime (the air jumps and
## dashes come back, as on a landing). `from_floor` false = the slam met a foe in the air.
func slam_bounce(mult: float, from_floor: bool) -> void:
	_end_rise()
	velocity = Vector2(0.0, -tuning.jump_speed * mult)
	fast_falling = false
	_hang = false
	_jump_cut_done = true
	_hop_since = -1
	_coyote_until = -1
	_peak_fall = 0.0
	_dash_carry = false
	air_jumps_left = air_jump_max()
	refresh_air_dash()
	if from_floor:
		last_land_tick = tick
	set_state(&"air")


## Run 13 E: a kill refills the dash: the air dash comes back and the cooldown is over.
func refill_dash() -> void:
	if R34Feel.dash_charges_on():
		# Run 34 P: a kill gives back one dash charge and ends the cooldown, never the air dash (one per jump, back on landing)
		_gain_dash_charge()
		_dash_ready_tick = mini(_dash_ready_tick, tick)
		return
	refresh_air_dash()
	_dash_ready_tick = mini(_dash_ready_tick, tick)


## Run 34 P: what a landed blow gives back. Before, everything refresh_air_dash gives (the air dash and the Bottled Sigh air jump); with
## R34 DASH CHARGES the air dash stays spent until he lands (one per jump), the air jump still comes back.
func refresh_on_hit() -> void:
	if R34Feel.dash_charges_on():
		air_jumps_left = air_jump_max()
		return
	refresh_air_dash()


## True when a dash may start for want of nothing but a charge. Refused: the press is eaten (a held key must not re-fire the tick a charge
## returns) and the HUD notches flash. R34 DASH CHARGES OFF: always true.
func _dash_charge_ok() -> bool:
	if not R34Feel.dash_charges_on() or dash_charges > 0:
		return true
	input.consume_dash()
	r35.eat()  # Run 35 M: a refused double-tap is eaten too, as the button is
	dash_refused_tick = tick
	return false


func _spend_dash_charge() -> void:
	if R34Feel.dash_charges_on():
		dash_charges = maxi(0, dash_charges - 1)


func _gain_dash_charge() -> void:
	var mx: int = R34Feel.dash_charges_max()
	if dash_charges < mx:
		dash_charges += 1
		dash_gain_tick = tick


## One charge comes back every dash_recharge_s while he stands on the ground; the count waits in the air and in a dash's last ticks.
func _dash_charge_tick() -> void:
	if not R34Feel.dash_charges_on():
		return
	var mx: int = R34Feel.dash_charges_max()
	dash_charges = mini(dash_charges, mx)
	if dash_charges >= mx:
		_dash_recharge_f = 0
		return
	if not is_on_floor() and not R36Kit.air_dash_free():  # Run 36 K: the breath runs in the air too
		return
	_dash_recharge_f += 1
	if _dash_recharge_f >= R34Feel.dash_recharge_ticks():
		_dash_recharge_f = 0
		_gain_dash_charge()


## 0..1: how far the next charge has come (the HUD notch fills as it recharges).
func dash_recharge_frac() -> float:
	return clampf(float(_dash_recharge_f) / float(R34Feel.dash_recharge_ticks()), 0.0, 1.0)


# ------------------------------------------------------------------ grapple (Leviathan Line, game/relics/grapple.gd)
## State &"grapple": the rope holds the hero. PULL = no gravity, a constant speed toward the anchor. HOLD = waiting at the anchor.
## Jump releases (the slingshot, or a full jump from a hold; neither uses up the Bottled Sigh air jump), down drops, grapple again
## re-hooks, dash and attack cancel and keep going.
func _tick_grapple() -> void:
	_sync_hang_state()
	if input.buffered(&"jump", tuning.jump_buffer_f):
		input.consume(&"jump")
		# Day 01: leave first, release second. A jump from a HOLD sets the jump flags (Classic: the sustained rise; the others: the
		# jump cut and short-hop grace) in hop_from_grapple(), and leave_grapple() used to clear them again right after.
		var wall_side: int = grapple.hang_side if grapple.hang_kind == &"wall" else 0
		leave_grapple()
		grapple.release(&"jump")
		if wall_side != 0 and input.dir_x() != wall_side:
			wall_jump(-wall_side)  # Run 12 A3: off a wall hang, Jump kicks away like a wall jump (holding into the wall = straight up)
		if state != &"attack":  # (a move in progress goes on as an air move from the next tick)
			_tick_air()
		return
	if input.pressed(&"move_down"):
		grapple.release(&"drop")
		leave_grapple()
		if state != &"attack":
			_tick_air()
		return
	# dash and attack cancel the pull and take over with the momentum the rope had (combat and the dash read an airborne hero)
	var v0: Vector2 = velocity
	var f0: int = state_f
	if Grapple.hooked_attacks():
		# Run 03 A3 (GG: "attack, aim and cast while hooked"): a move runs on top of the rope and the hook STAYS. The rope owns the
		# movement (drive() below sets the velocity after the move did), the upper body layer draws the move over the grapple legs.
		if combat.is_busy():
			combat.tick()
			if state != &"grapple":  # the move's own dash cancel took over
				grapple.release_external(&"dash", v0)
				grapple.end_carry()
				return
		else:
			set_state(&"air")
			if try_dash():
				grapple.release_external(&"dash", v0)
				grapple.end_carry()
				return
			state = &"grapple"
			state_f = f0
			combat.try_start()  # starts the move (HeroCombat._begin keeps the state): a fresh press or a held repeat
		velocity = v0
		_peak_fall = 0.0
		state_f = f0
		grapple.drive()
		if state == &"grapple" and grapple.phase == Grapple.PHASE_HOLD and not grapple.swinging:
			velocity = Vector2.ZERO
		_sync_hang_state()
		return
	set_state(&"air")
	if try_dash():
		grapple.release_external(&"dash", v0)
		grapple.end_carry()
		return
	if combat.try_start():
		velocity = v0
		grapple.release_external(&"attack", v0)
		return
	state = &"grapple"
	state_f = f0
	grapple.drive()
	if state == &"grapple" and grapple.phase == Grapple.PHASE_HOLD and not grapple.swinging:
		velocity = Vector2.ZERO
	_sync_hang_state()


## Run 12 A3: move_state follows the rope: grapple_hang_wall / grapple_hang_ledge in a still hold, nothing while pulled or swinging.
func _sync_hang_state() -> void:
	if state != &"grapple" or grapple.phase != Grapple.PHASE_HOLD or grapple.swinging:
		if move_state == &"grapple_hang_wall" or move_state == &"grapple_hang_ledge":
			_set_move_state(&"")
		return
	if grapple.hang_kind == &"wall":
		_set_move_state(&"grapple_hang_wall")
	elif grapple.hang_kind == &"ledge":
		_set_move_state(&"grapple_hang_ledge")


## The hook latched: from now on the rope owns the hero's movement.
func begin_grapple() -> void:
	_end_rise()
	_dash_carry = false
	fast_falling = false
	_hang = false
	_jump_cut_done = true
	_hop_since = -1
	_coyote_until = -1
	_peak_fall = 0.0
	var dx: float = grapple.anchor.x - global_position.x
	var moving_on: bool = Grapple.hooked_attacks() and state == &"attack" and combat.is_busy()  # a move in progress keeps its facing
	if absf(dx) > 4.0 and not moving_on:
		facing = 1 if dx > 0.0 else -1
	set_state(&"grapple")


## The rope let go (Grapple.release already set the velocity): back to the air, or the floor when standing on it.
func leave_grapple() -> void:
	_end_rise()  # (a jump from a hold starts its rise after this, in hop_from_grapple)
	if move_state == &"grapple_hang_wall" or move_state == &"grapple_hang_ledge":
		_set_move_state(&"")
	_hang = false
	_jump_cut_done = true
	fast_falling = false
	_peak_fall = 0.0
	_hop_since = -1
	if combat != null and combat.is_busy() and Grapple.hooked_attacks():
		set_state(&"attack")  # Run 03 A3: the move that ran on the rope goes on (its own free movement takes over next tick)
	elif is_on_floor() and velocity.y >= 0.0:
		velocity.y = 10.0
		set_state(&"idle")
	else:
		set_state(&"air")


## A jump out of a HOLD is a plain full jump (variable height while the key is held); the slingshot out of a PULL is not.
func hop_from_grapple() -> void:
	_hang = true
	_jump_cut_done = false
	_hop_since = tick
	_hop_start_y = global_position.y
	_coyote_until = -1
	_peak_fall = 0.0
	if tuning.jump_sustain_f > 0:
		_begin_rise(tuning.jump_sustain_f)  # Classic: the same constant rise as a jump from the floor


## Public: end a dash cleanly (the hook latched in the middle of one).
func cancel_dash() -> void:
	_cancel_dash()


# ------------------------------------------------------------------ pogo
func _try_pogo() -> bool:
	if not input.down_held() or not input.buffered(&"attack_a", tuning.input_buffer_f):
		return false
	input.consume(&"attack_a")
	_pogo_hit = false
	set_state(&"pogo")
	_air_drift()
	return true


func _tick_pogo() -> void:
	_apply_gravity()
	_jump_cut()
	if state_f >= 1:  # Run 12 A6: a pogo never eats a dash or a jump
		if try_dash():
			return
		if _try_wall_jump() or _try_air_jump():
			if state == &"pogo":
				set_state(&"air")
			_air_drift()
			return
	_air_drift()
	if not _pogo_hit and _pogo.is_active_frame(state_f) and _pogo_probe():
		_bounce()
		return
	if state_f >= _pogo.total_f() - 1:
		set_state(&"air")


func _pogo_rect() -> Rect2:
	return Rect2(global_position.x - 10.0, global_position.y - 4.0, 20.0, 22.0)


func _pogo_probe() -> bool:
	return pogo_probe(_pogo_rect())


## True if rect r (global) touches something you can pogo off: spike tiles or a node in group
## "pogo" (lanterns; combat adds dummies). Calls on_pogo() on the node. Public for HeroCombat.
func pogo_probe(r: Rect2) -> bool:
	if _hazard_overlap(r):
		return true
	for n: Node in get_tree().get_nodes_in_group(&"pogo"):
		if n.has_method("pogo_rect") and r.intersects(n.call("pogo_rect") as Rect2):
			if n.has_method("on_pogo"):
				n.call("on_pogo")
			return true
	return false


func _bounce() -> void:
	_end_rise()
	_pogo_hit = true
	velocity.y = -tuning.pogo_speed
	fast_falling = false
	_hang = false
	_jump_cut_done = true
	_hop_since = -1
	air_jumps_left = air_jump_max()
	refresh_air_dash()
	add_hitstop(tuning.hitstop_frames(float(_pogo.damage), _pogo.hitstop_tier))
	set_state(&"air")
	Events.hero_pogo.emit(global_position)


# ------------------------------------------------------------------ mantle
func _try_mantle() -> bool:
	if fall_frame != null:
		return false  # a climb is a fixed path; debris moves
	var dir: int = input.dir_x()
	if dir == 0 or (not is_on_wall() and not test_move(global_transform, Vector2(dir * 2.0, 0.0))):
		return false
	var front_x: float = global_position.x + dir * (HALF_W + 1.5)
	var hands: float = floorf(global_position.y + HANDS_Y)
	var reach: int = tuning.mantle_reach_px
	var surface: float = INF
	for dy: int in range(-reach, reach + 1):
		var y: float = hands + dy
		if _solid_at(Vector2(front_x, y + 0.5)) and not _solid_at(Vector2(front_x, y - 0.5)):
			surface = y
			break
	if surface == INF:
		return false
	var mid: Vector2 = Vector2(roundf(global_position.x), surface)
	var to: Vector2 = Vector2(roundf(global_position.x + dir * (HALF_W * 2.0 + 2.0)), surface)
	if not _fits(mid) or not _fits(to):
		return false
	_mantle_from = global_position
	_mantle_mid = mid
	_mantle_to = to
	facing = dir
	_end_rise()
	velocity = Vector2.ZERO
	fast_falling = false
	_dash_carry = false
	grapple.end_carry()
	set_state(&"mantle")
	Events.hero_mantled.emit(to)
	return true


const MANTLE_SPLIT: float = 0.6  ## the share of the climb at which his feet are up at the ledge's top (_tick_mantle)


static func mantle_cancel_on() -> bool:
	return true


## Run 12 A6 (the dead-tick probe: the climb onto a ledge took 14 ticks with no input at all): from its second tick the climb can be left. A jump goes
## from where he is (still at the wall, rising past the lip). A dash waits for the lip only if it would go into the ledge. An attack below
## the lip pops him up just far enough to clear it. True = left: the normal tick carries on.
func _mantle_cancel() -> bool:
	if state_f < 1 or not Hero.mantle_cancel_on():
		return false
	var over: bool = float(state_f) / float(maxi(tuning.mantle_f, 2)) >= MANTLE_SPLIT
	if input.buffered(&"jump", tuning.jump_buffer_f):
		input.consume(&"jump")
		velocity = Vector2(float(facing) * minf(tuning.air_speed, 120.0), 0.0)
		_takeoff(&"full" if input.held(&"jump") else &"short")
		return true
	var f0: int = state_f
	var d: int = input.dash_request(tuning.input_buffer_f, facing)
	if d != 0 and (over or d != facing):
		set_state(&"air")
		if try_dash():
			return true
		state = &"mantle"
		state_f = f0
	set_state(&"air")
	var v0: Vector2 = velocity
	if not over:
		velocity = Vector2(float(facing) * 120.0, -tuning.speed_for_height(maxf(global_position.y - _mantle_mid.y, 0.0) + 4.0))
	if combat.try_start():
		return true
	velocity = v0
	state = &"mantle"
	state_f = f0
	return false


func _tick_mantle() -> void:
	var n: int = maxi(tuning.mantle_f, 2)
	var k: float = float(state_f) / float(n)
	var split: float = 0.6
	var p: Vector2
	if k <= split:
		p = _mantle_from.lerp(_mantle_mid, k / split)
	else:
		p = _mantle_mid.lerp(_mantle_to, (k - split) / (1.0 - split))
	global_position = p.round()
	if state_f >= n:
		global_position = _mantle_to
		velocity = Vector2(0.0, 10.0)
		set_state(&"idle")


func _solid_at(p: Vector2, mask: int = L_WORLD) -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = mask
	return not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


## True if the hero's body fits with its feet at `feet` (world only).
func _fits(feet: Vector2, mask: int = L_WORLD) -> bool:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _query_shape
	q.transform = Transform2D(0.0, feet + Vector2(0.0, -BODY_H * 0.5 - 0.5))
	q.collision_mask = mask
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# ------------------------------------------------------------------ moving
func _move() -> void:
	if velocity.y < 0.0 and (state == &"air" or state == &"pogo"):
		_head_correct()
	if velocity.x != 0.0 and is_on_floor() and (state == &"dash" or state in GROUND_STATES):
		_lip_correct()
	# R54 begin
	r54.air_dash_corner(self)  # Run 54 M (BUGS M2): an air dash over a 1-3 px lip / under a 1-3 px ledge corner carries on
	# R54 end
	var before: Vector2 = global_position
	# R54 begin
	var r54_mask: int = r54.enemy_free_move(self)  # Run 54 M (BUGS S2): an enemy body already on him: this move ignores enemy bodies (no push into a wall)
	# R54 end
	move_and_slide()
	# R54 begin
	r54.restore_mask(self, r54_mask)
	# R54 end
	_floor_collider = null
	var by_enemy: bool = false
	for i: int in get_slide_collision_count():
		var c: KinematicCollision2D = get_slide_collision(i)
		if c.get_normal().y < -0.7:
			_floor_collider = c.get_collider()
		if c.get_collider() is IchorEnemy:
			by_enemy = true
	if by_enemy:
		_ease_body_push(before)


## Run 24 A (the playthrough's 2nd pass, fix 4: an enemy body that ends up on him, a spawn or a shove in a crowd, popped him 8-12 px in one
## tick when the physics pushed him out). The push out of an enemy body is spread: at most BODY_PUSH_MAX_PX a tick beyond what his own
## velocity moved him; the rest comes on the next ticks. Never his own motion, never a wall or the floor (only a contact with an enemy).
const BODY_PUSH_MAX_PX: float = 3.0
static var body_pushes_eased: int = 0  ## tests


func _ease_body_push(before: Vector2) -> void:
	var moved: Vector2 = global_position - before
	var own: float = velocity.length() * DT
	if moved.length() <= own + BODY_PUSH_MAX_PX:
		return
	global_position = before + moved.normalized() * (own + BODY_PUSH_MAX_PX)
	body_pushes_eased += 1


## Head bump: nudge up to corner_head_px sideways around a ceiling corner.
func _head_correct() -> void:
	var motion: Vector2 = Vector2(0.0, velocity.y * DT)
	var col: KinematicCollision2D = KinematicCollision2D.new()
	if not test_move(global_transform, motion, col) or col.get_normal().y < 0.7:
		return
	var pref: int = int(signf(velocity.x)) if absf(velocity.x) > 1.0 else input.dir_x()
	var sides: Array[int] = [1, -1]
	if pref != 0:
		sides = [pref, -pref]
	# R54 begin
	for d: int in range(1, r54.head_px(self) + 1):  # Run 54 M (R54 MOVE ASSISTS, OFF): 6 px (the research's 4 at Celeste's 8 px body, our 12); OFF corner_head_px
	# R54 end
		for s: int in sides:
			# R54 begin
			var shift: Vector2 = Vector2(float(s) * r54.head_shift(d), 0.0)  # Run 54 M (BUGS M3): the 4th px of corner_head_px clears the safe margin
			# R54 end
			if test_move(global_transform, shift):
				continue
			if not test_move(global_transform.translated(shift), motion):
				global_position += shift
				return


## Dash (or run) into a ledge lip: nudge up to corner_lip_px up.
func _lip_correct() -> void:
	var motion: Vector2 = Vector2(velocity.x * DT, 0.0)
	var col: KinematicCollision2D = KinematicCollision2D.new()
	if not test_move(global_transform, motion, col) or absf(col.get_normal().x) < 0.7:
		return
	# R54 begin
	for d: int in range(1, r54.lip_px(self) + 1):  # Run 54 M (R54 MOVE ASSISTS, OFF): 4 px (the research's dash corner correction); OFF corner_lip_px
	# R54 end
		var up: Vector2 = Vector2(0.0, -d - 0.25)  # +0.25 clears the physics safe margin
		if test_move(global_transform, up):
			return
		if not test_move(global_transform.translated(up), motion):
			global_position += up
			return


func _post_move() -> void:
	var on_floor: bool = is_on_floor()
	if ram_iframes:
		rampart.post_move()  # blocks shots, bumps dummies, shockwave at contact
	if state == &"dash":
		if is_on_wall() and signf(get_wall_normal().x) == -float(dash_dir) and state_f >= 1:
			velocity.x = 0.0
			_end_dash()  # a wall ends the dash (no sliding along it for the remaining frames)
			_dash_carry = false
		if _was_on_floor and not on_floor:
			_coyote_until = tick + tuning.coyote_f + r35.coyote_extra() - 1  # dashed off a ledge: coyote starts here, like a run-off
	elif state == &"jumpsquat" and not on_floor:
		_takeoff(&"short" if _short_hop else &"full")  # ran off the edge mid-squat: still jump
	elif state in GROUND_STATES and not on_floor and boots.air_walk(self):
		pass  # Run 15 D, Veilwalkers: still running, on thin air (the ground state stays; _tick_ground keeps him level)
	elif state in GROUND_STATES and not on_floor:
		_hang = false
		_jump_cut_done = true
		_coyote_until = tick + tuning.coyote_f + r35.coyote_extra() - 1
		set_state(&"air")
	elif (state == &"air" or state == &"pogo") and on_floor and velocity.y >= 0.0:
		_land()
	elif (state == &"air" or state == &"pogo") and not on_floor:
		_try_mantle()
	elif state == &"attack" and on_floor and not _was_on_floor:
		_open_bhop_window()  # Run 12 A2: an air move that lands keeps the bunny-hop window
		_set_move_state(&"")
		if R29Fx.on() and combat.runner != null and combat.runner.data != null and String(combat.runner.data.id).begins_with("unarmed_air_kick"):
			R29Fx.spawn(get_tree(), &"r29f_kick_land", global_position, facing)  # Run 29 F: the air kick lands (impacts/heavy-landing, the ground's darks)
		combat.on_landed()
		if state != &"attack" and state != &"grapple" and velocity.y >= 0.0:
			velocity.y = 10.0  # Run 09 (r9_b6): the landing ended the air move: the floor speed _land() gives a plain landing, so an air shot that lands changes no tick of vy
	elif state == &"attack" and _was_on_floor and not on_floor and velocity.y >= 0.0:
		_coyote_until = tick + tuning.coyote_f + r35.coyote_extra() - 1  # ran off a ledge mid-swing (free move): coyote, like a run-off
	if on_floor and state != &"dash" and state != &"air":
		refresh_air_dash()
	if on_floor:
		boots.on_floor()
	_was_on_floor = on_floor
	if state != &"hurt" and state != &"mantle":
		var body: Rect2 = Rect2(global_position.x - HALF_W + 2.0, global_position.y - BODY_H + 2.0, HALF_W * 2.0 - 4.0, BODY_H - 4.0)
		if _hazard_overlap(body) or global_position.y > kill_y:
			_hazard_hit()
			return
	if on_floor and state in GROUND_STATES and not (_floor_collider is MovingPlatform) and _safe_ground():
		last_safe_pos = global_position


## Safe respawn ground: solid under both feet corners and no hazard close by.
func _safe_ground() -> bool:
	var y: float = global_position.y + 2.0
	for dx: float in [-HALF_W + 1.0, HALF_W - 1.0]:
		if not _solid_at(Vector2(global_position.x + dx, y), L_WORLD | L_ONEWAY):
			return false
	var around: Rect2 = Rect2(global_position.x - HALF_W - 14.0, global_position.y - 8.0, HALF_W * 2.0 + 28.0, 18.0)
	return not _hazard_overlap(around)


func _land() -> void:
	if boots.slamming():
		boots.slam_landed(self)  # Run 15 D: the Anchor Greaves' slam hits the floor: shockwave and bounce, he stays in the air
		return
	if fast_falling:
		SoundCues.play_id(get_tree(), &"fast_fall_land")  # Run 09 (lane C's map): a landing that followed a fast fall
		fast_land_sound_tick = Engine.get_physics_frames()
	_end_rise()
	Events.hero_landed.emit(global_position, _peak_fall)
	last_land_tick = tick
	fast_falling = false
	_peak_fall = 0.0
	air_jumps_left = air_jump_max()
	refresh_air_dash()
	_dash_carry = false
	grapple.end_carry()
	_hop_since = -1
	velocity.y = 10.0
	_open_bhop_window()  # Run 12 A2: before the buffered jump below, so a jump pressed just before landing is a bunny hop too
	_wall_reset()
	_floating = false
	_set_move_state(&"sprint" if sprint_share() > 0.0 else &"")
	set_state(&"land" if tuning.landing_lag_f > 0 else &"idle")
	# a jump or dash pressed just before landing (or on the landing tick) fires at once
	if input.buffered(&"jump", tuning.jump_buffer_f):
		input.consume(&"jump")
		_start_jumpsquat()
	else:
		try_dash()


func _restore_masks() -> void:
	if _drop_until >= 0 and tick > _drop_until:
		if _fits(global_position, L_ONEWAY):
			collision_mask |= L_ONEWAY
			_drop_until = -1
	if state != &"dash":
		dash_iframes = false
		ram_iframes = rampart.enabled() and state == &"attack" and tick <= _ghost_until
		if tick > _ghost_until:
			collision_mask |= L_ENEMY


# ------------------------------------------------------------------ hazards
func _hazard_overlap(r: Rect2) -> bool:
	for layer: TileMapLayer in _hazards:
		if not is_instance_valid(layer):
			continue
		var a: Vector2i = layer.local_to_map(layer.to_local(r.position))
		var b: Vector2i = layer.local_to_map(layer.to_local(r.end))
		for cy: int in range(a.y, b.y + 1):
			for cx: int in range(a.x, b.x + 1):
				if layer.get_cell_source_id(Vector2i(cx, cy)) == -1:
					continue
				var top_left: Vector2 = layer.to_global(layer.map_to_local(Vector2i(cx, cy))) - Vector2(8.0, 8.0)
				var spike: Rect2 = Rect2(top_left + Vector2(1.0, 7.0), Vector2(14.0, 9.0))
				if r.intersects(spike):
					return true
	return false


func _hazard_hit() -> void:
	_end_rise()
	combat.interrupt()
	grapple.cancel(&"hazard")
	_cancel_dash()
	hp = maxi(hp - tuning.hazard_damage, 1)  # hazards never kill (kickoff 5.1)
	velocity = Vector2.ZERO
	fast_falling = false
	set_state(&"hurt")
	DeathFall.begin_blink(get_tree(), self, tuning.hazard_freeze_f)  # Run 24 A3: the jump back to safe ground happens under ink, never in plain sight
	Events.hero_hazard.emit(global_position, tuning.hazard_damage)


# R63K begin: lane K, asked by the boss critic for B (B2: Rimefang's phase-3 spiked pit, "a fall costs 2 and can kill")
## A hazard blow of `dmg` from a caller (a boss arena's pit). lethal false: as every hazard (never below 1 HP, the blink back to safe ground). lethal true:
## when it empties his HP he dies as from a blow (the death look, Events.hero_died: the death card / the arena's own retry), else the same blink.
## God mode (invulnerable) never dies here. Returns true when it killed him. No caller on the route but the one asking: nothing else changes.
func take_hazard(dmg: int, lethal: bool) -> bool:
	var amount: int = maxi(0, dmg)
	if not lethal or invulnerable or hp - amount > 0:
		_end_rise()
		combat.interrupt()
		grapple.cancel(&"hazard")
		_cancel_dash()
		hp = maxi(hp - amount, 1)
		velocity = Vector2.ZERO
		fast_falling = false
		set_state(&"hurt")
		DeathFall.begin_blink(get_tree(), self, tuning.hazard_freeze_f)
		Events.hero_hazard.emit(global_position, amount)
		return false
	_end_rise()
	combat.interrupt()
	grapple.cancel(&"hazard")
	_cancel_dash()
	visual.release_drawing()
	hp = 0
	Events.hero_hurt.emit(global_position, amount)
	hp = max_hp  # as take_hit: the death look, then the death card / the arena's retry restores him
	velocity = Vector2.ZERO
	fast_falling = false
	set_state(&"hurt")
	_death_look()
	Events.hero_died.emit(global_position)
	return true
# R63K end


## Run 03 A2 (asked by the Esc menu's Restart): back to the last shrine that was used, else the room start, full HP, nothing in the air or
## in hand. The room itself is not reloaded.
func restart_from_shrine() -> void:
	var at: Vector2 = _start_pos
	var root: Node = get_tree().current_scene if is_inside_tree() else null
	if root != null:
		var found: Array[Node] = root.find_children("*", "Shrine", true, false)
		for n: Node in found:
			if n is Shrine and (n as Shrine).spent:
				at = (n as Shrine).global_position + Vector2(0.0, -2.0)
	combat.interrupt()
	grapple.cancel(&"restart")
	_cancel_dash()
	hp = max_hp
	chip_hp = 0.0
	global_position = at
	last_safe_pos = at
	velocity = Vector2(0.0, 10.0)
	fast_falling = false
	refresh_air_dash()
	set_state(&"idle")
	Events.hero_respawned.emit(global_position)


## Run 24 A (item 2): a death in a chain room (the room restarts, lane B): he stays down where he fell, no respawn, while DeathFall fades.
var death_hold: bool = false
const DEATH_HOLD_MAX_F: int = 240  ## DeathFall.MAX_F: at most 4 s down, then the old respawn (the playthrough probe found him down for 8001 ticks)


func _death_look() -> void:
	if DeathFall.holds():
		death_hold = true
		DeathFall.begin(get_tree(), self)
	elif is_inside_tree():
		DeathFall.begin_blink(get_tree(), self, tuning.hazard_freeze_f)  # a death outside the chain: the old respawn, under the blink


func _tick_hurt() -> void:
	if death_hold and state_f >= DEATH_HOLD_MAX_F:
		death_hold = false  # the room never came back (a restart that did not happen): never stuck down, he gets up as before
	if death_hold:  # he falls where he died (his death drawing) and lies there until the room is back; no control, no respawn
		_apply_gravity()
		velocity.x = 0.0 if is_on_floor() else velocity.x * 0.9
		_move()
		return
	if state_f >= tuning.hazard_freeze_f:
		global_position = last_safe_pos
		velocity = Vector2(0.0, 10.0)
		refresh_air_dash()
		set_state(&"idle")
		Events.hero_respawned.emit(global_position)


# ------------------------------------------------------------------ visuals
## Which drawings the hero wears: Morcant on pixelfx's fighter (Day 02, two layers) unless `-- --old_hero`, a test sets
## `Hero.visual_kind = &"bake"` (tests of the baked v2 hero's own drawings), or the rig sheets are missing.
static var visual_kind: StringName = &""


func _new_visual() -> HeroVisual:
	var bake: bool = visual_kind == &"bake" or Bridge.cmdline().has("old_hero") \
		or not FileAccess.file_exists(HeroRigVisual.RIG_DIR + "upper.json")
	if not bake and body_new():
		var pl: Script = load(PL_VISUAL_PATH) as Script
		if pl != null:
			return pl.new() as HeroVisual
	return HeroVisual.new() if bake else HeroRigVisual.new()


## Run 05 contract (main): F2 BODY > HERO BODY NEW. ON = the PixelLab body (lane A: game/actors/hero_pl_visual.gd, a HeroVisual, plus the
## `<id>_pl` attack twins); OFF = the pixelfx rig. GG, 8 Nov ("reopen hero and aim", data/gg_locks.json hero.body): ON by default, and
## flipping the row swaps the body on every live hero at once (swap_visual), no room change.
const PL_VISUAL_PATH: String = "res://game/actors/hero_pl_visual.gd"


const BODY_NEW_DEFAULT: bool = true  ## GG, 8 Nov: the PixelLab body is the default


## Run 07 main (GG, 9 Nov: "down on platform should allow you to go down"): F2 AIR > DOWN DROPS THROUGH. ON: holding Down on a one-way platform
## drops through it (as in Terraria); Down + Jump still does too. OFF: only Down + Jump (before Run 07).
static func down_drops() -> bool:
	if not F2Tunables.has(&"r7_down_drop"):
		F2Tunables.add_toggle("AIR", &"r7_down_drop", "DOWN DROPS THROUGH", "ON: holding Down on a one-way platform drops you through it (GG, 9 Nov). OFF: only Down + Jump drops (before Run 07)", true)
	return F2Tunables.get_b(&"r7_down_drop", true)


static func body_new() -> bool:
	# the gdUnit suites run headless and keep testing on the rig unless they turn the body on (the PixelLab-body suites do)
	var dflt: bool = BODY_NEW_DEFAULT and DisplayServer.get_name() != "headless"
	if not F2Tunables.has(&"hero_body_new"):
		F2Tunables.add_toggle("BODY", &"hero_body_new", "HERO BODY NEW", "ON: the PixelLab hero body (GG, 8 Nov: the default). OFF: the old pixelfx rig. Switches at once", dflt,
			func(_v: Variant) -> void: Hero.swap_all_visuals())
	return F2Tunables.get_b(&"hero_body_new", dflt) and ResourceLoader.exists(PL_VISUAL_PATH)


## Run 05: every hero in the tree rebuilds its body (F2 HERO BODY NEW flipped).
static func swap_all_visuals() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(&"hero"):
		var h: Hero = n as Hero
		if h != null and h.is_node_ready() and h.wears_pl_body() != (body_new() and visual_kind != &"bake"):
			h.swap_visual()


## True while this hero wears the PixelLab body.
func wears_pl_body() -> bool:
	var sc: Script = visual.get_script() as Script if visual != null else null
	return sc != null and sc.resource_path == PL_VISUAL_PATH


var _visual_nodes: Array[Node] = []  ## the nodes the current body's setup() added next to the sprite (legs, glow, weapon layers ...)
var _sprite_rest: Dictionary = {}  ## the sprite as the scene made it, put back before another body is built on it


## Builds `visual` on this hero and remembers what its setup() added, so swap_visual() can take it away again.
func _install_visual() -> void:
	if _sprite_rest.is_empty():
		for prop: String in ["position", "offset", "centered", "sprite_frames", "material", "use_parent_material", "visible", "z_index",
				"flip_h", "modulate", "self_modulate", "texture_filter"]:
			_sprite_rest[prop] = _sprite.get(prop)
	var before: Array[Node] = get_children()
	visual.name = "Visual"
	add_child(visual)
	visual.setup(self, _sprite, strip, strip_meta, matid_strip)
	visual.set_gear(Inventory.looks())  # Run 09 B1: he wears what Inventory says (the paper doll follows Inventory.gear_changed from here on)
	if awakened:
		visual.awakened = true
	_visual_nodes.clear()
	for c: Node in get_children():
		if c != visual and not before.has(c):
			_visual_nodes.append(c)


## Takes the current body off (its nodes, its signal hooks die with it), puts the sprite back as the scene had it and builds the body
## that HERO BODY NEW now names. The fight, the position and the state carry on.
func swap_visual() -> void:
	for n: Node in _visual_nodes:
		if is_instance_valid(n):
			remove_child(n)
			n.queue_free()
	_visual_nodes.clear()
	if visual != null:
		remove_child(visual)
		visual.queue_free()
	_sprite.stop()
	for prop: String in _sprite_rest:
		_sprite.set(prop, _sprite_rest[prop])
	visual = _new_visual()
	_install_visual()
	if material != null:
		visual.set_light_material(material)
	if state != &"attack":
		visual.update_locomotion()


func _update_anim() -> void:
	if state != &"attack":
		visual.update_locomotion()


## Night 02 light hook (lane B): the body layers (legs + upper body) draw with `mat`, the character light material of a lit
## room; the hair glow and rim overlays keep their own. null puts the default drawing back. The material sits on the hero node and
## the body sprites use their parent's material, so a room that sets `actor.material` on a `lit_actor` gets the same result.
func set_light_material(mat: Material) -> void:
	material = mat
	visual.set_light_material(mat)


# ------------------------------------------------------------------ combat hooks
## Public helpers HeroCombat uses during attacks (night 01 interface). Movement owns their rules.
func apply_gravity() -> void:
	_apply_gravity()
	if state == &"attack":
		_wing_flight()  # Run 09 B (GG: attack while flying): the wings keep lifting him through a move that only applies gravity


func air_drift() -> void:
	_air_drift()


func ground_friction() -> void:
	_friction()


## An attack finished: hand its speed to the right movement state (no dead stops).
func end_attack() -> void:
	facing_locked = false
	visual.release_drawing()
	if state == &"grapple":
		return  # Run 03 A3: a move that ran on the rope ends, the hook stays
	if not is_on_floor():
		if not (wings_fly() and input.held(&"jump")):  # Run 12: a swing ending under the wings changes nothing about the flight (it cleared the apex hang: a different fall, r9_b6)
			_hang = false
			_jump_cut_done = true
		set_state(&"air")
	elif input.dir_x() != 0 and absf(input.move_x) >= tuning.run_threshold:
		facing = input.dir_x()
		set_state(&"run")
	else:
		set_state(&"idle")


## Pogo or any upward bounce off a target: refreshes air jumps and the air dash.
func bounce(speed: float) -> void:
	_end_rise()
	velocity.y = -speed
	fast_falling = false
	_hang = false
	_jump_cut_done = true
	_hop_since = -1
	air_jumps_left = air_jump_max()
	refresh_air_dash()
	Events.hero_pogo.emit(global_position)


## Damage from an enemy, boss or projectile. Returns false if it did not land (i-frames).
func take_hit(damage: int, source_pos: Vector2, knockback: Vector2 = Vector2(160.0, -120.0)) -> bool:
	if invulnerable or state == &"hurt":
		return false
	combat.interrupt()
	grapple.cancel(&"hit")
	_cancel_dash()
	_end_rise()
	visual.release_drawing()
	damage = armour_damage(damage)  # Run 09 B5: the armour's damage_taken_mult (data/gear.json)
	hp -= damage
	var away: float = signf(global_position.x - source_pos.x)
	if away == 0.0:
		away = -float(facing)
	if rampart.grace_active():
		# Rampart: for ~10 f after a ram the damage lands but nothing pushes you and the stagger is short
		velocity = Vector2(velocity.x, minf(velocity.y, 0.0))
		_stagger_f = 8
		rampart.unflinched += 1
	else:
		velocity = Vector2(away * absf(knockback.x), knockback.y)
		_stagger_f = HeroFeel.stagger_f(20)  # Run 20 A: HURT CONTROL (Run 19: 20)
	if fall_frame != null:
		_stagger_f = fall_frame.on_hurt(_stagger_f)
	# R63K begin: lane K (C5, FEEL > R63 COMBAT): his run speed x0.85 for 0.5 s once control comes back (the stagger first); OFF = nothing
	R63Combat.on_hero_hurt(_stagger_f)
	# R63K end
	fast_falling = false
	set_state(&"stagger")
	_stagger_from = input.tick
	var grace: int = HeroFeel.hurt_iframes_f()  # Run 20 A: HURT I-FRAMES
	if grace > 0:
		_hurt_safe_until = tick + grace
		hurt_iframes = true
	_hurt_flash()
	R35Combat.hurt_feel(self)  # Run 35 C (rule C3): a 3-tick freeze of the scene and a 1 px x 4 tick shake when he is hit
	Events.hero_hurt.emit(global_position, damage)
	if hp <= 0:
		hp = max_hp  # the lab never ends: freeze, then respawn at the last safe ground with full HP
		velocity = Vector2.ZERO
		set_state(&"hurt")
		_death_look()
		Events.hero_died.emit(global_position)
	return true


## Night 02 A3: the share of a blow a LATE parry lets through. `amount` is hp and may be a fraction: the fraction is kept in `chip_hp`
## and a whole point comes off when it adds up to 1 (two one-point blows cost one point). No stagger, no push: the guard holds.
## Returns the whole hp lost now.
var chip_hp: float = 0.0


func guard_chip(amount: float, _source_pos: Vector2) -> int:
	chip_hp += maxf(0.0, amount)
	var whole: int = int(floorf(chip_hp + 0.0001))
	if whole <= 0:
		return 0
	chip_hp -= float(whole)
	hp -= whole
	Events.hero_hurt.emit(global_position, whole)
	if hp <= 0:
		hp = max_hp  # the lab never ends (same as take_hit)
		velocity = Vector2.ZERO
		set_state(&"hurt")
		_death_look()
		Events.hero_died.emit(global_position)
	return whole


func _tick_stagger() -> void:
	_apply_gravity()
	if is_on_floor():
		_friction()
	if state_f >= _stagger_f:
		var kept: bool = false
		if HeroFeel.keep_presses() and _stagger_from >= 0:
			for a: StringName in STAGGER_KEEP:
				kept = input.restamp(a, _stagger_from) or kept  # Run 20 A: a press made while he reeled fires now
		_stagger_from = -1
		if is_on_floor():
			set_state(&"idle")
			if kept:
				_tick_ground()  # this same tick: control is back on the tick the reel ends
		else:
			_hang = false
			_jump_cut_done = true
			set_state(&"air")
			if kept:
				_tick_air()


const STAGGER_KEEP: Array[StringName] = [&"jump", &"dash", &"attack_a", &"attack_b", &"parry"]
const FLICKER_CYCLE: int = 6  ## Run 20 A: the hurt grace flicker: drawn 4 ticks, hidden 2 (alpha stays 0 / 255)
const FLICKER_OFF: int = 2


## Run 20 A (HURT I-FRAMES): counts the grace down and flickers him while it lasts (the whole hero node: body, weapon layers, eye).
func _hurt_tick() -> void:
	if not hurt_iframes:
		return
	var left: int = _hurt_safe_until - tick
	if left <= 0 or HeroFeel.hurt_iframes_f() <= 0:
		hurt_iframes = false
		_hurt_safe_until = -1
		_set_flicker(1.0)
		return
	_set_flicker(0.0 if (left % FLICKER_CYCLE) < FLICKER_OFF and not input.is_locked() else 1.0)


## A beat that stops his tick (set_physics_process(false)) or takes his input mid-grace must never leave him hidden: drawn again at once.
func _process(_delta: float) -> void:
	if modulate.a < 1.0 and (not is_physics_processing() or input.is_locked() or not hurt_iframes):
		_set_flicker(1.0)


## The hero and his top_level parts (the eye trail and its light draw in world space and do not take his modulate): all on or all off.
func _set_flicker(a: float) -> void:
	modulate.a = a  # pixel-ok: alpha only 0 or 1 (a flicker, never a fade)
	for n: Node in find_children("*", "CanvasItem", true, false):
		var c: CanvasItem = n as CanvasItem
		if c.top_level:
			c.modulate.a = a  # pixel-ok: the same 0 / 1 flicker


# ------------------------------------------------------------------ free movement during attacks (Day 01, builder 3)
## ONE tick of normal movement for an attack whose move_mode is "free" (Terraria: the movement ignores attacks). It never changes
## `state` (the hero stays in &"attack") and only sets `velocity`; the hero's own _move() applies it right after combat.tick().
## On the floor: run/walk at the preset's accel, friction and brake (above run speed it bleeds at the friction rate, so a dash
## slash never slides); a buffered jump takes off with the preset's jump (Classic: the constant-speed rise while held).
## In the air: gravity (with the sustained rise or the jump cut), a coyote jump or the Bottled Sigh air jump, air drift.
## Facing follows the stick unless lock_facing(true). Not here, because combat owns these presses mid-attack: dash, pogo,
## fast fall, drop-through, grapple.
func free_move() -> void:
	if is_on_floor() and velocity.y >= 0.0:
		_dash_carry = false
		_end_rise()
		if input.buffered(&"jump", Feel.buffer_f(tuning.jump_buffer_f)):  # Run 05 M5: a jump tapped inside a swing is kept 8 frames
			input.consume(&"jump")
			var kind: StringName = &"full" if input.held(&"jump") else &"short"
			_launch(kind)
			_try_bhop()  # Run 12 A2: a jump out of a swing on the landing is a bunny hop too
			Events.hero_jumped.emit(global_position, kind)
			return
		velocity.y = 10.0
		_run_x()
		return
	_apply_gravity()
	_short_hop_grace()
	_jump_cut()
	if not _try_wall_jump():
		_try_air_jump(true)
	_wing_flight()  # Run 09 B (GG: attack while flying): a swing in the air keeps the wings' rise and glide
	_air_drift()
	_wall_tick()  # Run 12 A6: a swing on a wall keeps the slide (an attack never stops or changes his movement)


## Ground run/walk control with no state change (free_move): the stick sets the target speed, the preset's rates get there.
func _run_x() -> void:
	var t: TuningData = tuning
	var dir: int = input.dir_x()
	if dir == 0:
		_friction()
		return
	_face(dir)
	var ax: float = absf(input.move_x)
	var target: float = float(dir) * run_speed()  # Run 06 C / Run 10 B2: Ember Greaves (built up, kept through the swing)
	if _wf_live and ax >= t.run_threshold:
		target = float(dir) * wf_cap()  # Run 31 S: walk first inside a swing too
	if ax < t.run_threshold:
		target = float(dir) * t.walk_speed_px_s * clampf(ax / t.run_threshold, 0.0, 1.0)
	velocity.x = move_toward(velocity.x, target, _ground_rate(dir, target))


## Locks (true) or frees (false) the facing for one swing: while locked, run and air input never flip `facing`.
## Any tick in a state other than &"attack", and end_attack(), free it again.
func lock_facing(on: bool) -> void:
	facing_locked = on


## Faces the held direction now, even while locked (the next swing of a held chain reads the stick again).
func face_input() -> void:
	var d: int = input.dir_x()
	if d != 0:
		facing = d


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["hp"] = hp
	d["ff"] = fast_falling
	d["inv"] = invulnerable
	d["ram"] = ram_iframes
	d["adl"] = air_dashes_left
	d["adj"] = air_jumps_left
	d["fly"] = flying  # Run 09 B2: the wings lift him this tick
	d["flt"] = flight_ticks
	d["dj"] = double_jumps_total
	d["rel"] = ",".join(relics.ids_on())
	d["carry"] = _dash_carry
	d["gp"] = String(grapple.phase)
	d["gc"] = grapple.carry
	if grapple.phase != Grapple.PHASE_NONE:
		d["hx"] = snappedf(grapple.hook_pos.x, 0.1)
		d["hy"] = snappedf(grapple.hook_pos.y, 0.1)
	d["preset"] = preset_id
	d["vis"] = visible  # Run 10 B3: the warp hides him while it runs
	d["gb"] = greaves.build_f  # Run 10 B2: the greaves' build-up ticks
	d["busy"] = combat != null and combat.is_busy()  # Run 12 A6: a move is running (a move on the rope keeps state grapple)
	d["ms"] = String(move_state)  # Run 12 A: the sub-state lane B draws
	d["gt"] = greaves.at_top
	if _rise_until >= 0:
		d["rise"] = true
	return d
