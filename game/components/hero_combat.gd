class_name HeroCombat
extends Node
## The hero's attacks and parry: picks the AttackData for the input and situation, runs it through
## the MoveRunner, owns the hero's hitbox and hurtbox (built in code as children of the hero).
## Owned by the combat builder (night 01). The hero (movement builder) only calls the hooks below.
##
## Interface (progress.md, "Night 01 hero interface"):
##   setup(hero)        once, from Hero._ready()
##   try_start() -> bool  the hero calls it in idle/walk/run/land/skid/dash/air ticks after its own
##                        jump/dash checks; true = an attack or parry started (hero.state is now &"attack")
##   tick()             every tick while hero.state == &"attack": moves the hero through hero.velocity,
##                        hero.apply_gravity(), hero.air_drift(); ends with hero.end_attack()
##   on_landed()        the hero touched the floor during an attack
##   interrupt()        hurt, dash cancel, death: MoveRunner.exit() (every hitbox off, FX stopped)
##   is_busy() -> bool
##   set_slot(slot, type), set_tier(tier), trail_ramp() -> Array[Color]
## Night 01 D1: projectiles (MoveRunner.projectile_cb -> _fire -> Projectile.spawn_hero), the bow draw (hold moves: the
## runner waits on hold_f while the button is held, a release fires the quick or the full-draw shot), the mana pool
## (Arcanum casts cost mana, an empty pool fizzles) and the alternating hands.
## Day 01 (V3_DAY_01.md 2): attacks never move the hero (move_mode "free" -> hero.free_move()), the facing is locked for one
## swing and read again when the next starts; HOLD = REPEAT: a held button starts the next move on the move's repeat frame
## (AttackData.repeat_frame(), the next frame shows it), but only a button whose press started a move is "armed" (a button held
## through a lock, a pause or a respawn never auto-fires); a press made during a move is queued for its chain/end frame;
## parry, dash slash and attacks from the grapple need a fresh press; a held repeat never fizzles. The air stall (hang moves
## hang, the hero freezes on his own hits) only on the first AIR_STALLS air attacks per jump. set_option() is the playtest
## menu's setter (bow_hold_to_charge, infinite_mana, repeat_<type>; an accessory id toggles that accessory).
## Day 01 C2: accessories (AccessorySet, `accessories`): A1 Mirror-Tongue Brooch (a gold parry sends the shot back at its shooter,
## parry window 7 f) and A2 Open Vial (hold the vial button 20 f: pour a vial charge, 8 s Awakened, every hit a crit). Vials: a tap of
## the vial button drinks a charge (VIAL_HEAL hp) when hurt; refill_vials() fills them (the combat lab's refill key).

## Night 02 A2 (docs/reports/night02/A2.md): ONE weapon in hand (`weapon`, slot A). attack_a (left click, J) = the weapon's attack, attack_b
## (right click, K) = its special (data/skills.json: the move, its skill node, its launch). Keys 1-4, the wheel and weapon_next / prev
## pick the weapon (hidden weapons are skipped). Mana is ONE pool for every weapon (see the MANA block below); the older notes above that
## say a cast costs mana or an empty pool fizzles are history: a tap is free, a held repeat costs after the free swings, and an empty
## pool only slows the swing (MoveRunner.pace). The second slot (&"b") is kept as a dead key so older callers do not crash.

signal parried(info: HitInfo)
signal weapon_changed(type: StringName)  ## Night 02 A2: keys 1-4 / the wheel / the menu changed the weapon in hand
signal special_refused(why: StringName)  ## &"mana" or &"locked": a right click that did not start

const ATTACK_DIR: String = "res://data/attacks/"
## Run 05 contract (main): `<id>_pl.tres` is the PixelLab-body twin of attack <id> (lane A's frames + per-drawing holds, same hit data rules).
## It plays instead of <id> while F2 BODY > HERO BODY NEW is on; its next_id names the BASE id of the next hit (that one resolves again).
const PL_SUFFIX: String = "_pl"
var _pl_twins: Dictionary[StringName, AttackData] = {}
## The accessory set (class AccessorySet), preloaded so this script never waits on the global class cache.
const Accessories := preload("res://game/combat/accessories.gd")
const HERO_BODY: Rect2 = Rect2(-6, -46, 12, 46)
## Strips for the bow and the casts do not exist yet: until they do the shot leaves from these points (chest + offset, x mirrored).
## Once the move's own strip exists the strip's real socket is used.
const VIRTUAL_SOCKETS: Dictionary[StringName, Array] = {
	&"bow_string": [&"chest", Vector2(12.0, -1.0)],
	&"bow_grip": [&"chest", Vector2(18.0, -2.0)],
	&"cast_r": [&"chest", Vector2(14.0, 2.0)],
	&"cast_l": [&"chest", Vector2(14.0, -4.0)],
}
## Night 02 A2: ONE mana pool for every weapon (docs/kickoff/V3_NIGHT_02.md 4 A2; Demo 2 docs/MANA.md for the idea). Every number
## is an F2 row (tab MANA, register_f2()) read at the moment it is used. A tap never costs mana. Holding a button repeats the
## weapon; the first `mana_free_swings` swings of one hold (the press is swing 1) are free, every repeat after that costs
## `mana_repeat_cost`. Out of mana a held repeat still comes out, but the swing runs at `mana_empty_speed` percent (it never locks
## you out) and Events.mana_refused flashes the HUD bar. A special (right click) costs `mana_special_cost` and is refused when
## you cannot pay. The pool refills `mana_regen` per second once `mana_regen_delay` seconds went by without spending; a landed
## hit gives back `mana_hit_refund`.
const MANA_TAB: String = "MANA"
## The bow: a press made while another move runs counts if the button is still held this many frames later.
const HOLD_BUFFER_F: int = 30
## Drawing in the air slows the fall only for this many held frames, so a held draw cannot hover for ever.
const AIR_HOLD_HANG_MAX_F: int = 40
## Air attacks per jump that stall (GG likes the stall; more would let a held button hover for ever). Landing, a pogo
## bounce and a grapple latch give them back.
const AIR_STALLS: int = 2
const ATTACK_ACTIONS: Array[StringName] = [&"attack_a", &"attack_b"]
const VIAL_HEAL: int = 2  ## hp a drunk vial gives back
## Playtest options (set_option / the playtest menu / a tape's "options"). Defaults are the shipped behaviour.
## bow_hold_to_charge false: holding the bow fires quick shots every 20 f; true: hold draws, release fires (Night 01).
const OPTION_DEFAULTS: Dictionary[StringName, bool] = {
	&"bow_hold_to_charge": false,
	&"infinite_mana": false,
	&"repeat_ferrum": true, &"repeat_sagitta": true, &"repeat_arcanum": true, &"repeat_umbra": true,
}
## Day 02 showcase cut (GG, 7 Nov): sword (Ferrum) + magic (Arcanum) only. Sagitta (bow) and Umbra (daggers) stay in the code, the
## attack data and their tests (set_slot / tapes still take them), but the playtest menu and the weapon slots do not offer them
## until after Dec 2. Set showcase_only to false to bring them back (the suites that test the bow and the daggers in the menu do).
const ALL_TYPES: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum", &"umbra"]
## Night 02 A2: the key order of the weapons (keys 1-4, the wheel) and the actions that pick them.
const WEAPON_ORDER: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"umbra"]
const WEAPON_ACTIONS: Array[StringName] = [&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4"]
const HIDDEN_TYPES: Array[StringName] = [&"umbra"]  ## Run 09 A1 (GG, 9 Nov: sword + magic + bow): the bow is back in play (key 3); the daggers stay hidden
## Night 02 A4 brought the bow and the daggers back; Run 07 B0 (GG, 9 Nov: "sword + magic only"; the locked rule: hidden until after Dec 2) hides them again:
## keys 3 / 4, the wheel, the loadout, the skill pages and the cycles skip them. Set showcase_only to false to bring them back (the suites that test them do).
static var showcase_only: bool = true
const RAMPS: Dictionary[StringName, Array] = {
	&"ferrum": [Color("e0314a"), Color("9a1d3c"), Color("4e1030")],
	&"sagitta": [Color("2ed0be"), Color("14808a"), Color("0c3f4c")],
	&"arcanum": [Color("8f80f0"), Color("5b47c9"), Color("2e2273")],
	&"umbra": [Color("e8823a"), Color("bf5700"), Color("8a4410")],
	&"awakened": [Color("ffc890"), Color("e08a14"), Color("bf5700")],  # Run 13 (gold audit): Ichor amber, gold means parry only
}

var hero: Hero
var runner: MoveRunner = MoveRunner.new()
var hitbox: Hitbox = Hitbox.new()
var hurtbox: Hurtbox = Hurtbox.new()
## Night 02 A2: ONE weapon in hand = slots[&"a"] (`weapon`). Left click = its attack, right click = its special. The old second
## slot (&"b") is kept only so older callers and tapes do not crash; nothing reads it any more.
var slots: Dictionary[StringName, StringName] = {&"a": &"ferrum", &"b": default_slot_b()}
var active_slot: StringName = &"a"
var weapon: StringName:
	get:
		return slots[&"a"]
	set(v):
		slots[&"a"] = v
var tier: int = 1
var attacks: Dictionary[StringName, AttackData] = {}
## Run 26 L (the Processional -> Hall join's worst frame): every hero build loaded the ~87 attack files again from disk (48-65 ms of each
## room's first frame: the old hero freed with the old scene dropped them from the cache). Held here once loaded, so the next hero's load()
## finds them in the cache. Read-only data (nothing writes an AttackData at run time).
static var _held: Dictionary[String, AttackData] = {}
var parries: int = 0  ## every parry that stopped a blow (perfect + late)
var perfect_parries: int = 0
var late_parries: int = 0
var riposte_accents: int = 0  ## gold sparks spawned by counter hits
var whiffs: int = 0  ## parry moves that ran out without stopping anything
var damage_taken_log: Array[int] = []
var riposte_until: int = -1
var riposte_mult: float = 1.0
var riposte_hits: int = 0
var last_hit: HitInfo = null
var mana: float = 100.0
var mana_max: float = 100.0
var momentum: ManaMomentum  ## Run 13 E: the rewards for chaining moves
var hold_swings: int = 0  ## swings of the hold that is running (the press that started it is 1); 0 = no hold
var refused: int = 0  ## held repeats and specials that could not pay (the HUD bar flashes on each)
var specials: int = 0  ## right-click specials that started
var mana_refunded: float = 0.0
var empty_swings: int = 0  ## swings that ran slow because the pool was empty
var casts: int = 0  ## casts that took mana
var fizzles: int = 0
var shots: int = 0  ## projectiles fired
var shot_log: Array[Dictionary] = []  ## {id, x, y, frame}: where each shot left (tests, motion_check)
var cast_log: Array[StringName] = []  ## the AttackData id of every cast, in order (which hand)
var mana_spent: float = 0.0
var options: Dictionary[StringName, bool] = OPTION_DEFAULTS.duplicate()
var repeats: int = 0  ## moves started by a held (armed) button
var air_stalls_used: int = 0  ## air attacks this jump that stalled
var r35_face_side: int = 0  ## Run 35 C (rule C2): the side the last aimed move turned him to (0 = none); R35Combat.hold_face keeps it until r35_face_until
var r35_face_until: int = -1
var _step_left: float = 12.0  ## Run 05 M6: px of ground step this press may still spend (refilled by a fresh press)
var _step_now: float = 0.0  ## the step of the swing that runs now
var _ranged_shots: int = 0  ## B3 balance: shots fired in the current string; the third gives its finisher's damage back (like slash 3: 3 + the thorns' 1 = the old 4)
var _ranged_shot_tick: int = -9999
var _ranged_hits: int = 0  ## Run 05 B3: landed hits of the current Arcanum / Sagitta string (3 in a row, each within RANGED_WINDOW_F of the last, fire the finisher)
var _ranged_last_tick: int = -9999
var _step_tick: int = -9999  ## B4: the last footstep sound (a drawn contact frame may repeat; at least 5 ticks apart)
var _slam_until: int = -1  ## Run 05 M3: the hero tick up to which a landing counts as a slam (a melee down-air began; a bounce clears it)
var _promote: StringName = &""  ## the tier _begin gives the move it starts (set only by _start_special)
var stalling: bool = true  ## the running move may stall (hang, the hero's own hit-stop)
var accessories: Accessories = Accessories.new()
var vial_charges: int = Accessories.VIAL_MAX
var pours: int = 0  ## Open Vial pours (each spent a vial charge on Awakened)
var drinks: int = 0
var awake_until: int = -1  ## the hero tick the Open Vial's Awakened state ends on
var reflects: int = 0  ## shots the Brooch sent back

var aim_index: int = -1  ## Day 02: the latched aim of the running swing (0 = straight down .. 15 = up), -1 = not an aimed move
var _entries: Dictionary[String, AttackData] = {}  ## "type|input_kind|situation" -> the first move of that kind
var _combo_next: StringName = &""
var _combo_until: int = -1
var _parry_done: bool = false
var _keep_v: float = 0.0  ## the hero's x speed when a move_mode "keep" move began (the dash speed for a dash slash)
## Presses that arrived while the hero was frozen by hit-stop (the hero's InputSampler does not sample then):
## action -> hero.tick of the freeze. Without this a quick tap inside a 6-10 frame freeze would vanish.
var _frozen_press: Dictionary[StringName, int] = {}
var _last_tick_seen: int = -1
var _hold_types: Dictionary[StringName, bool] = {}  ## school -> has a draw move (a long press buffer)
var _draw_action: StringName = &"attack_a"  ## the button that started the current draw
var _inv_on: bool = false  ## this move switched the hero's i-frames on (AttackData.invuln_from_f / invuln_to_f)
var _blink_done: bool = false
var _blink_hidden: bool = false
var blinks: int = 0  ## dagger blink jumps made (tests)
var last_blink: Dictionary = {}  ## {from, to, asked, safe}: the last jump (tests, the proof)
var _special_charge: bool = false  ## Night 02 A4: the running move is a held special (a charge on the right button): the runner waits on it while the button is held
var _recoil_used: bool = false  ## one recoil per airtime (the down-air shot is a pogo, not a way to fly)
var _since_spend: int = 1000  ## physics frames since mana was last spent (or a spend was refused): the regen waits for the delay
var _next_pace: float = 1.0  ## the pace the next _begin() gives the runner (1.0 = full speed, less = out of mana)
var _wheel: int = 0  ## mouse wheel clicks since the last tick (+1 next weapon, -1 previous)
var _swap_seen_tick: int = -1
var _armed: Dictionary[StringName, bool] = {&"attack_a": false, &"attack_b": false}
## A button held through an input lock or a pause: the sampler reports a press when the lock ends; it is ignored until released.
var _dirty: Dictionary[StringName, bool] = {&"attack_a": false, &"attack_b": false, &"parry": false, &"skill": false}
var _queued: StringName = &""  ## an attack press made while a move ran: it starts the next move on the chain or end frame
var _last_pf: int = -1
var _dash_f0: int = -1  ## the dash slash: the dash frame it started on (-1 = not carrying a dash)
var _dash_dir: int = 1
var _vial_f: int = 0  ## frames the vial button has been held (0 = up)
var _reach_overlay: ReachOverlay = null
var _vial_poured: bool = false  ## this hold already poured (a pour never also drinks)
var _woke_hero: bool = false  ## the Open Vial turned hero.awakened on (it turns it off again, never a G-key awakened)


var mods: SkillMods = null  ## Run 10 C3: what the owned skill-node mods change (game/combat/skill_mods.gd)
var _move_start_in: int = -1  ## Run 20 A: the sampler tick the running move began on (HeroFeel KEEP PRESSES IN MOVES)
var move_start_tick: int = -1  ## hero.tick the running move began on (a per-move trigger fires once)


func setup(h: Hero) -> void:
	hero = h
	mods = SkillMods.new(self)
	momentum = ManaMomentum.new(self)  # Run 13 E: chaining pays for itself
	register_specials_f2()
	HeroHud.register_keys_tab()  # the F2 tabs of Night 02 A2, in this order: KEYS, SKILLS, MANA
	SkillTree.register_f2()
	register_f2()
	register_parry_f2()
	register_weapons_f2()
	HitFeel.register_f2()
	Impact.register_f2()
	WeaponTiers.register_f2()  # Run 03 A4: the F2 tab TIERS
	Feel.register_f2()  # Run 05 B1: the F2 tab FEEL (M1-M6) and the tab ARCS
	_load_attacks()
	hitbox.name = "Hitbox"
	hitbox.team = &"hero"
	hero.add_child(hitbox)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"hero"
	hurtbox.rect = HERO_BODY
	hurtbox.layer_bit = Actor.L_HERO_HURT
	hurtbox.actor = hero
	hurtbox.on_hit = _on_hero_hit
	hero.add_child(hurtbox)
	runner.actor = hero
	runner.hitbox = hitbox
	runner.tuning = hero.tuning
	runner.team = &"hero"
	runner.socket_cb = _socket
	runner.projectile_cb = _fire
	runner.hold_cb = _hold_wanted
	runner.linger_cb = _beam_lingers  # Run 11 A4: the release pose holds while the sweeping beam is out
	runner.drawing_cb = func(anim: StringName, i: int) -> void: hero.visual.show_drawing(anim, i)
	runner.release_cb = func() -> void: hero.visual.release_drawing()
	runner.has_anim_cb = func(anim: StringName) -> bool: return hero.visual.has_anim(anim)
	runner.tickmap_cb = _tick_map
	runner.pogo_cb = _pogo
	runner.finisher_cb = _on_finisher
	runner.hit_landed.connect(_on_hit_landed)
	Events.hero_pogo.connect(_on_pogo)
	Events.hero_jumped.connect(_on_hero_jumped)
	Events.hero_landed.connect(_on_hero_landed)
	Events.hit_landed.connect(_on_any_hit)
	Events.hero_footstep.connect(_on_footstep)
	Events.enemy_died.connect(_on_enemy_died)
	if hero.has_node(^"/root/Bridge"):
		hero.get_node(^"/root/Bridge").call("watch", self)
	CastCue.register_f2()
	_add_cast_cue.call_deferred()  # Run 12 C4: the mage's slow-down cue at the hand


func _exit_tree() -> void:
	if mods != null:
		mods.disconnect_all()


func _physics_process(_delta: float) -> void:
	if hero == null:
		return
	if mods != null:
		mods.tick()
	_dash_fx_behind()
	_reach_overlay_tick()
	_mana_tick()
	_weapon_keys()
	_vial_tick()
	if hero.is_on_floor():
		_recoil_used = false
	if hero.tick == _last_tick_seen:  # the hero skipped its tick this frame: hit-stop
		for a: StringName in [&"attack_a", &"attack_b", &"parry"]:
			if Input.is_action_just_pressed(a):
				_frozen_press[a] = hero.tick + 1  # counts as pressed on the first tick after the freeze
	_last_tick_seen = hero.tick
	if hero.is_on_floor() or hero.state == &"grapple":
		air_stalls_used = 0
	# hold = repeat: a release disarms; a lock (menu, ceremony card) or a pause (a gap in the physics frames) disarms and marks a
	# button still held as dirty, so the press the sampler reports when the lock ends is not taken as a fresh press
	var pf: int = Engine.get_physics_frames()
	var gap: bool = _last_pf >= 0 and pf - _last_pf > 1
	_last_pf = pf
	var locked: bool = hero.input.is_locked()
	for a: StringName in _dirty.keys():
		var down: bool = Input.is_action_pressed(a)
		if not down:
			_dirty[a] = false
			if _armed.has(a):
				_armed[a] = false
			if a == &"attack_a":
				hold_swings = 0  # the hold is over: the next press starts a new one (the free swings come back)
		elif gap or locked:
			_dirty[a] = true
			if _armed.has(a):
				_armed[a] = false


## F2 REACH > SHOW REACH: the overlay that outlines the hit rect lives only while the switch is on.
func _reach_overlay_tick() -> void:
	var want: bool = F2Tunables.get_b(&"show_reach", false)
	if not want and Bridge.playing and Bridge.tape.has("playtest"):  # a reel tape's "playtest": {"show_reach": true} header
		want = bool((Bridge.tape["playtest"] as Dictionary).get("show_reach", false))
	if want and not is_instance_valid(_reach_overlay) and hero.is_inside_tree():
		_reach_overlay = ReachOverlay.new()
		_reach_overlay.name = "ReachOverlay"
		_reach_overlay.hitbox = hitbox
		hero.get_parent().add_child(_reach_overlay)
	elif not want and is_instance_valid(_reach_overlay):
		_reach_overlay.queue_free()
		_reach_overlay = null


func _on_pogo(_p: Vector2) -> void:
	air_stalls_used = 0
	_slam_until = -1  # a bounce is not a slam


func _buffered(a: StringName) -> bool:
	var n: int = parry_buffer_f() if a == &"parry" else _buffer_f()  # Run 10 B5 (lane B): the parry press is kept longer
	if hero.input.buffered(a, n) or (_frozen_press.has(a) and hero.tick - int(_frozen_press[a]) <= n):
		return true
	# a bow: a press made while another move ran, still held now, starts the draw the moment control returns
	if a == &"attack_a" and _hold_types.has(weapon):
		var age: int = hero.input.press_age(a)
		return hero.input.held(a) and age >= 0 and age <= HOLD_BUFFER_F
	return false


## The press buffer is the hero's input buffer (TuningData.input_buffer_f, 6 f): one number for every action.
func _buffer_f() -> int:
	return Feel.buffer_f(hero.tuning.input_buffer_f)  # Run 05 M5: 8 frames (F2 FEEL), never fewer than the tuning's


func _consume(a: StringName) -> void:
	hero.input.consume(a)
	_frozen_press.erase(a)


func _load_attacks() -> void:
	attacks.clear()
	_pl_twins.clear()
	for f: String in DirAccess.get_files_at(ATTACK_DIR):
		var fn: String = f.trim_suffix(".remap")
		if fn.get_extension() != "tres":
			continue
		var d: AttackData = _held_load(ATTACK_DIR + fn)
		if d != null and d.id != &"":
			if String(d.id).ends_with(PL_SUFFIX):
				_pl_twins[StringName(String(d.id).trim_suffix(PL_SUFFIX))] = d  # Run 05: a NEW-body twin is never an entry or a chain link
				continue
			attacks[d.id] = d
	var chained: Dictionary[StringName, bool] = {}
	for d: AttackData in attacks.values():
		if d.next_id != &"":
			chained[d.next_id] = true
	_entries.clear()
	_hold_types.clear()
	for d: AttackData in attacks.values():
		if d.is_hold():
			_hold_types[d.type] = true
		if not chained.has(d.id) or d.chain_entry:
			_entries["%s|%s|%s" % [d.type, d.input_kind, d.situation]] = d
	_load_specials()


## Run 07 B (B2): data/attacks/special/ holds the skill-tree specials' full-body twins (`<alternate id>_pl`: HeroCombat.resolve picks them while the PixelLab body is on) and the moves a
## held special releases into (the Charged Cleave's tap and full chop). The released moves join `attacks` (hold_quick_id / hold_full_id look them up there) but are never entries.
const SPECIAL_DIR: String = "res://data/attacks/special/"


static func _held_load(path: String) -> AttackData:
	var d: AttackData = _held.get(path, null) as AttackData
	if d == null:
		d = load(path) as AttackData
		if d != null:
			_held[path] = d
	return d


func _load_specials() -> void:
	for f: String in DirAccess.get_files_at(SPECIAL_DIR):
		var fn: String = f.trim_suffix(".remap")
		if fn.get_extension() != "tres":
			continue
		var d: AttackData = _held_load(SPECIAL_DIR + fn)
		if d == null or d.id == &"":
			continue
		if String(d.id).ends_with(PL_SUFFIX):
			_pl_twins[StringName(String(d.id).trim_suffix(PL_SUFFIX))] = d
		else:
			attacks[d.id] = d


## The weapon types the playtest menu and the weapon slots offer (all four when showcase_only is off), in KEY order:
## 1 Ferrum sword, 2 Arcanum magic, 3 Sagitta bow, 4 Umbra daggers (Night 02 A2). Keys 3 and 4 and the wheel skip the hidden ones.
static func shown_types() -> Array[StringName]:
	var out: Array[StringName] = []
	for t: StringName in WEAPON_ORDER:
		if not (showcase_only and t in HIDDEN_TYPES):
			out.append(t)
	return out


## Slot B's old default (kept for older callers): nothing reads slot B since Night 02 A2.
static func default_slot_b() -> StringName:
	return &"arcanum" if showcase_only else &"sagitta"


func set_slot(slot: StringName, type: StringName) -> void:
	var changed: bool = slot == &"a" and slots[&"a"] != type
	slots[slot] = type
	if changed:
		_combo_next = &""
		weapon_changed.emit(type)


## Keys 1-4, the wheel and the menu: put `type` in hand. False (nothing changes) for a weapon that is not shown yet.
func select_weapon(type: StringName) -> bool:
	if not (type in shown_types()) or not Progression.unlocked(type):  # Run 11 D: Chapter 1 gate (FREE MODE ON = open)
		return false
	set_slot(&"a", type)
	# R63K begin: lane K (C3, SKILLS > R63 THREE WEAPONS; Z's walk: a 1 / 2 / 3 switch was lost at the door and every retry: the next hero reads Loadout)
	if R63Weapons.on() and Loadout.weapon != type:
		Loadout.set_value("weapon", type)
	# R63K end
	return true


## The wheel / next-previous keys: the next shown weapon in key order (wraps).
func cycle_weapon(dir: int) -> void:
	var list: Array[StringName] = shown_types()
	if list.is_empty() or dir == 0:
		return
	var at: int = list.find(weapon)
	var to: int = posmod((at if at >= 0 else 0) + (1 if dir > 0 else -1), list.size())
	select_weapon(list[to])


## Keys 1-4 and the next / previous actions are sampled with the hero's other inputs (so a tape or a test presses them like any
## key); the wheel arrives as an event and waits here for the next tick.
func _weapon_keys() -> void:
	if _wheel != 0 and not hero.input.is_locked():
		if F2Tunables.get_b(&"r10_wheel_specials", true):
			cycle_special(_wheel)  # Run 10 contract 2: the wheel cycles the owned right-click specials of the weapon in hand
		else:
			cycle_weapon(_wheel)
	_wheel = 0
	if hero.input.tick == _swap_seen_tick:
		return  # a hit-stop freeze polls the same tick again
	_swap_seen_tick = hero.input.tick
	for i: int in WEAPON_ACTIONS.size():
		if hero.input.pressed(WEAPON_ACTIONS[i]):
			select_weapon(WEAPON_ORDER[i])
	if hero.input.pressed(&"weapon_next"):
		cycle_weapon(1)
	if hero.input.pressed(&"weapon_prev"):
		cycle_weapon(-1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"special_next") or event.is_action_pressed(&"special_prev"):  # Run 11 D: the pad bumpers cycle the specials
		if hero != null and not hero.input.is_locked():
			cycle_special(1 if event.is_action_pressed(&"special_next") else -1)
		return
	var m: InputEventMouseButton = event as InputEventMouseButton
	if m == null or not m.pressed or hero == null or hero.input.is_locked():
		return
	if m.button_index == MOUSE_BUTTON_WHEEL_UP:
		_wheel -= 1
	elif m.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_wheel += 1


# ------------------------------------------------------------------ Run 10 contract 2: the right-click specials you own
static func register_specials_f2() -> void:
	F2Tunables.add_toggle(WEAPONS_TAB, &"r10_special_fx", "SPECIALS NEW FX", "Run 10: the six right-click specials use their own picked looks (whirl, wave, soul drain, rune pillar, starfall, eclipse), drawn behind him. OFF = the Run 06 looks", true)
	F2Tunables.add_toggle(WEAPONS_TAB, &"r10_wheel_specials", "WHEEL CYCLES SPECIALS", "Run 10: the mouse wheel cycles the right-click specials you own for the weapon in hand (the HUD icon follows). OFF = the wheel switches weapons (Run 09)", true)
	F2Tunables.add_toggle(WEAPONS_TAB, &"r11a_auto_charge", "AUTO-FIRE AT FULL CHARGE", "ON (Run 11, GG plays on a trackpad): a charged special (the bow laser, the magic beam, the Charged Cleave) charges by itself after one press and fires when full; no need to hold right click. OFF: hold to charge, release to fire (Run 10). Settings has the same switch", true)


## Run 12 contract 3: the skill (G) of `w` now: its move id (&"arcanum_vortex" ...), from the equipped data/skill_nodes.json "skill" row.
func current_skill(w: StringName) -> StringName:
	var row: Dictionary = SkillNodes.node(SkillNodes.equipped_skill(w))
	return StringName(String(row.get("skill", ""))) if not row.is_empty() else HeroSkills.skill_of(w)


## The element of the equipped skill row of `w` (&"" = plain).
func current_skill_element(w: StringName) -> StringName:
	return StringName(String(SkillNodes.node(SkillNodes.equipped_skill(w)).get("element", "")))


## The skill rows of `w` he owns (node ids, page order).
func owned_skills(w: StringName) -> Array[StringName]:
	return SkillNodes.owned_skills(w)


var skills_used: int = 0  ## tests
var last_skill_node: Node2D = null  ## the vortex / the rain of the last skill (tests)
var _skill_slam: bool = false  ## Run 12 C6: the Meteor Plunge is armed: its landing always roots the spike
var _skill_slam_el: StringName = &""


## The skill key: pays SKILL_COST and starts the class's skill, ground or air version (HeroSkills). Refused (bar flash) without mana.
func _start_skill() -> bool:
	_consume(&"skill")
	if not F2Tunables.get_b(&"r12c_skill_key", true):
		return false
	var skill: StringName = current_skill(weapon)
	if skill == &"":
		return false
	if not can_afford(HeroSkills.SKILL_COST):
		_refuse()
		special_refused.emit(&"mana")
		return false
	var air: bool = not hero.is_on_floor()
	if hero.state == &"dash" or hero.state == &"grapple":
		return false
	hold_swings = 0
	_next_pace = 1.0
	if not HeroSkills.start(self, skill, air, current_skill_element(weapon)):
		return false
	spend_mana(HeroSkills.SKILL_COST)
	skills_used += 1
	return true


## HeroSkills: runs the skill's pose move (promoted to the special tier, like a right click).
func begin_skill_move(d: AttackData) -> void:
	if runner.running:
		runner.exit()
	active_slot = &"a"
	_promote = Impact.SPECIAL
	_begin(d)
	_promote = &""


## HeroSkills: the Meteor Plunge's landing roots the earth spike whatever the height (the deliberate slam), with a shake + impact frame.
func arm_skill_slam(element: StringName) -> void:
	_skill_slam = true
	_skill_slam_el = element
	_slam_until = hero.tick + 240
	_slam_from_y = -100000.0


## The right-click special of `w` now: its Loadout alternate id (&"" = the weapon's own special).
func current_special(w: StringName) -> StringName:
	return Loadout.rmb_of(w)


func owned_specials(w: StringName) -> Array[StringName]:
	return SkillNodes.owned_specials(w)


var special_cycles: int = 0  ## wheel steps that changed the special (tests)


## The wheel (and the Grimoire): the next / previous owned special of the weapon in hand (wraps). Emits Events.special_changed through SkillNodes.equip.
func cycle_special(step: int) -> void:
	var list: Array[StringName] = owned_specials(weapon)
	if list.size() == 1 and step != 0:  # Run 32 S (arrow keys browse the magic): one owned: its name, so the key always answers
		var only: StringName = SkillNodes.special_node(weapon, list[0])
		if only != &"":
			special_cycles += 1
			Events.hud_toast.emit(HintTable.card("right_click", "RIGHT CLICK: " + String(SkillNodes.node(only).get("name", "")), String(SkillNodes.node(only).get("name", ""))), &"info")
		return
	if list.size() < 2 or step == 0:
		return
	var at: int = list.find(current_special(weapon))
	var to: StringName = list[posmod((at if at >= 0 else 0) + (1 if step > 0 else -1), list.size())]
	var id: StringName = SkillNodes.special_node(weapon, to)
	if id != &"" and SkillNodes.equip(id):
		special_cycles += 1
		Events.hud_toast.emit(HintTable.card("right_click", "RIGHT CLICK: " + String(SkillNodes.node(id).get("name", "")), String(SkillNodes.node(id).get("name", ""))), &"info")


## 0 = the special can go now; up to 1 = how much mana it still needs (the HUD's cooldown sweep).
func special_cooldown_frac() -> float:
	var cost: float = special_cost()
	if cost <= 0.0 or can_afford(cost):
		return 0.0
	return clampf(1.0 - mana / cost, 0.0, 1.0)


func set_tier(t: int) -> void:
	tier = t
	if hero != null and hero.visual != null and hero.visual.has_method(&"set_weapon_tier"):
		hero.visual.call(&"set_weapon_tier", tier)


## Three shades (light to dark) of the active slot's school colour for the dash trail; gold when awakened.
func trail_ramp() -> Array[Color]:
	var key: StringName = &"awakened" if (hero != null and hero.awakened) else slots.get(active_slot, &"ferrum")
	var out: Array[Color] = []
	for c: Color in RAMPS.get(key, RAMPS[&"ferrum"]):
		out.append(c)
	return out


func is_busy() -> bool:
	return runner.running


func riposte_open() -> bool:
	return hero != null and hero.tick <= riposte_until


# ------------------------------------------------------------------ starting a move
func try_start() -> bool:
	if _fresh(&"skill") and _start_skill():  # Run 12 C6: the skill key (G)
		return true
	if _fresh(&"parry"):  # parry: a fresh press only, never a held repeat
		var p: AttackData = _entry(weapon, &"parry", &"any")
		if p != null:
			_consume(&"parry")
			_begin(p)
			return true
	# a dash slash and an attack out of the grapple need a fresh press (a held button would turn every dash into a dash slash
	# and cut every grapple pull at once)
	var fresh_only: bool = hero.state == &"dash" or (hero.grapple != null and hero.grapple.phase != Grapple.PHASE_NONE and not Grapple.hooked_attacks())
	for a: StringName in ATTACK_ACTIONS:
		if _queued == a or _fresh(a):
			return _start_from(a, false)
	if not fresh_only and _held_repeat(&"attack_a"):
		return _start_from(&"attack_a", true)
	return false


## Starts the move for button `a` now (a press, or a held repeat). False = nothing fits (no move, a held repeat that may not
## repeat this move). Night 02 A2: attack_a = the weapon's attack, attack_b = its special (right click).
func _start_from(a: StringName, held: bool) -> bool:
	if a == &"attack_b":
		return _start_special()
	var d: AttackData = _pick(weapon)
	var t: StringName = EmptyHands.type_for(weapon, d, held, hold_swings, free_swings(), mana, repeat_cost(), _infinite())  # Run 28 F: bare hands before the awakening / with no mana
	if t != weapon:
		d = _pick(t)
	if d == null or (held and not _repeat_ok(d)):
		return false
	_launch(a, &"a", d, held)
	return true


const KIT_OF: Dictionary[StringName, StringName] = {&"parry": &"parry", &"skill": &"skills", &"attack_b": &"weapon"}  ## Run 30 S: button -> Kit key


## A press of `a` inside the input buffer (or caught inside a hit-stop freeze), not one the sampler made when a lock ended.
func _fresh(a: StringName) -> bool:
	if not _buffered(a):
		return false
	if not Kit.has(KIT_OF.get(a, &"") as StringName):
		_consume(a)  # Run 30 S: parry, the skill key and the special are earned in BEGIN's story
		return false
	if _dirty.get(a, false):
		_consume(a)
		return false
	return true


## `a` is held and armed (a press of it started a move and it was never released since) and its type repeats.
func _held_repeat(a: StringName) -> bool:
	if a != &"attack_a":
		return false  # a special never repeats
	return hero.input.held(a) and _armed.get(a, false) and options.get(StringName("repeat_%s" % weapon), true)


## A held repeat may start `d`: the move allows it (not a parry or a dash slash). Night 02 A2: an empty pool no longer stops a
## repeat, it only slows it (see _repeat_toll).
func _repeat_ok(d: AttackData) -> bool:
	return d.repeat


func _launch(a: StringName, slot: StringName, d: AttackData, held: bool) -> void:
	_next_pace = 1.0
	if held:
		repeats += 1
		hold_swings += 1
		if d.type != EmptyHands.TYPE:  # Run 28 F: a bare-handed swing costs nothing
			_repeat_toll()
	else:
		_consume(a)
		_armed[a] = true
		hold_swings = 1
		_step_left = CombatConfig.get_f("feel", "m6_string_px", 12.0)
	if _queued == a:
		_queued = &""
	active_slot = slot
	_begin(d)


func _entry(type: StringName, kind: StringName, situation: StringName) -> AttackData:
	var d: AttackData = _entries.get("%s|%s|%s" % [type, kind, situation])
	return d if d != null else _entries.get("%s|%s|any" % [type, kind])


## Run 06 A (rule 18, GG: "it doesn't always need to point toward the mouse, only when aimed"): the hero faces where he moves; the attack press is the aim.
## True while the mouse (moved or clicked within the last 2 s) or the right stick is the aim source and F2 AIM > AIM ONLY WHEN AIMED is NEW. With no
## mouse movement the keys decide (up / down held, handled by the pick as before).
const AIM_RECENT_TICKS: int = 120
const AIM_STEEP_DEG: float = 60.0  ## the mouse this far above (or below, in the air) the chest sends the press up (down)
const PLANT_EASE_F: int = 6
const AIM_DIR_NAMES: Dictionary[int, StringName] = {90: &"up", 45: &"upfwd", 0: &"fwd", -45: &"downfwd", -90: &"down"}  ## snapped aim (degrees, + up) -> the drawing direction


func _set_aim_dir(n: StringName) -> void:
	if hero != null and hero.visual != null:
		hero.visual.aim_dir = n


var _aim_snap: float = NAN  ## the ranged aim latched at the press, snapped to 45 degrees (NAN: no mouse aim): the body's direction and the beam's direction


## Run 09 A1: the bow's aim in steps of its 32 pre-rotated angles (BowLayer): 0 forward, negative up (clockwise on screen, facing right). 0 when the
## press is not aimed (keys only). On the ground the bow turns no lower than 45 degrees down.
const BOW_STEP_DEG: float = 11.25
const BOW_BAND_HYST: float = 8.0  ## degrees past a band's edge before the bow's drawing band changes (no flicker at 22.5 / 67.5)
var _bow_band: float = NAN  ## the aim band of the last bow press (90 up .. -90 down), NAN before the first


## Run 09 A s2 (ranger accessories, data/gear.json): Quick-Draw Cord = Inventory stat draw_speed_mult (product, 1.25 = 25% faster) divides the
## bow draw's ticks (the startup, the hold frame and the quick release frame); Rope-Maker's Fletching = stat pierce (sum) more enemies per arrow.
func draw_speed_mult() -> float:
	var inv: Node = get_node_or_null(^"/root/Inventory") if is_inside_tree() else null
	return maxf(0.25, float(inv.call(&"stat", &"draw_speed_mult", 1.0))) if inv != null else 1.0


func arrow_pierce() -> int:
	var inv: Node = get_node_or_null(^"/root/Inventory") if is_inside_tree() else null
	return maxi(0, roundi(float(inv.call(&"stat", &"pierce", 0.0)))) if inv != null else 0


func _quick_draw(d: AttackData) -> AttackData:
	if d == null or d.type != &"sagitta" or not d.is_hold():
		return d
	var m: float = draw_speed_mult()
	if is_equal_approx(m, 1.0):
		return d
	var a: AttackData = d.duplicate() as AttackData
	a.hold_min_f = maxi(1, roundi(float(d.hold_min_f) / m))
	a.hold_f = maxi(a.hold_min_f + 1, roundi(float(d.hold_f) / m))
	a.startup_f = maxi(a.hold_f + 1, roundi(float(d.startup_f) / m))
	return a


## Run 09 A3: the angle step the bow layer shows (signed, negative up): the arrow leaves along the drawn bow. The aim (bow_aim_k) when no bow is on screen.
func bow_shown_k() -> int:
	var bl: Variant = hero.visual.get(&"bow_layer") if hero != null and hero.visual != null else null
	if bl is BowLayer and (bl as BowLayer).shown and not (bl as BowLayer).pose.is_empty() and not bool((bl as BowLayer).pose.get("lock", false)):
		var k: int = int((bl as BowLayer).pose["angle_k"])
		return k - 32 if k > 16 else k
	return bow_aim_k()


func bow_aim_k() -> int:
	if hero == null or not _aim_pressed():
		return 0
	if Aim.exact_on() and Aim.has_pointer(hero):  # Run 11 A1: from the bow hand to the pointer, every angle (no ground clamp): the nearest of the 32 steps
		return -roundi(Aim.elev_of(Aim.dir(hero, &"sagitta")) / BOW_STEP_DEG)
	var elev: float = _aim_elev()
	if hero.is_on_floor():
		elev = maxf(elev, -45.0)
	return -roundi(elev / BOW_STEP_DEG)


func _aim_pressed() -> bool:
	if hero == null or not hero.input.enabled or not hero.wears_pl_body():
		return false
	if hero.input.aim_source == &"stick":
		return true
	if hero.input.aim_source != &"mouse":
		return false
	if Bridge.playing:
		return true  # a tape's mouse spans are the aim (a tape never listens to the real mouse)
	var mt: int = int(hero.input.get(&"_mouse_tick"))
	return hero.input.mouse_override is Vector2 or (mt >= 0 and hero.input.tick - mt <= AIM_RECENT_TICKS)


## The aim's elevation in degrees: +90 straight up, -90 straight down, either side.
func _aim_elev() -> float:
	var a: Vector2 = hero.input.aim
	return rad_to_deg(atan2(-a.y, absf(a.x)))


## sign +1: the aim points steeply up; -1: steeply down.
func _aim_steep(dir_sign: int) -> bool:
	return _aim_pressed() and _aim_elev() * float(dir_sign) >= AIM_STEEP_DEG


## Melee moves aim in 5 directions (forward, up-forward, up; in the air also down-forward and down), ranged ones in 8. The up and down ones are their own
## moves (picked above); up-forward and down-forward tilt the arc to its pre-rendered 45 degree row and move the hit boxes with it (the body shows the
## closest drawing it has: never a rotated sprite). The hero faces the mouse side for this press only.
func _aim_when_aimed(d: AttackData) -> AttackData:
	_set_aim_dir(&"fwd")  # Run 06 A (session 2): the upper-layer clip draws this direction (latched at the press)
	_aim_snap = NAN
	if d == null or _dash_f0 >= 0 or not _aim_pressed() or d.is_parry():
		return d
	hero.facing = hero.input.aim_facing()
	var elev: float = _aim_elev()
	if (d.projectile_id != &"" or (d.type == &"sagitta" and d.is_hold())) and d.input_kind != &"down_attack":  # the down shot (key) always goes straight down; Run 09 A3: the bow draw latches the aim too (its up-forward / down-forward drawings)
		var snap: float = roundf(elev / 45.0) * 45.0  # 8 directions
		if d.type == &"sagitta":  # Run 09 (GG: a drawing per aim band): the band changes only when the aim leaves it by BOW_BAND_HYST degrees
			if not is_nan(_bow_band) and absf(elev - _bow_band) <= 22.5 + BOW_BAND_HYST:
				snap = _bow_band
			if hero.is_on_floor():
				snap = maxf(snap, -45.0)
			_bow_band = snap
		if hero.is_on_floor():
			snap = maxf(snap, -45.0)
		_set_aim_dir(AIM_DIR_NAMES.get(int(snap), &"fwd"))
		_aim_snap = snap
		var a: AttackData = d.duplicate() as AttackData
		a.projectile_angle_deg = d.projectile_angle_deg - snap
		if d.type == &"sagitta":  # Run 09 A1: the arrow flies where the bow layer points (the nearest of its 32 angles)
			var bk: int = bow_shown_k()
			a.projectile_angle_deg = d.projectile_angle_deg + float(bk) * BOW_STEP_DEG
			a.fx_angle_deg = d.fx_angle_deg + float(bk) * BOW_STEP_DEG  # Run 09 A3: the charged release jet points the same way
		return a
	if d.input_kind != &"attack" or d.swing_kind != &"slash":
		return d
	var tilt: float = 0.0
	if elev >= 22.5 and elev < AIM_STEEP_DEG:
		tilt = -45.0
		_set_aim_dir(&"upfwd")  # Run 06 A s3: the body shows the move's up-forward drawings (HeroPLVisual._dir_variant)
	elif elev <= -22.5 and elev > -AIM_STEEP_DEG and not hero.is_on_floor():
		tilt = 45.0
		_set_aim_dir(&"downfwd")
	if tilt == 0.0:
		return d
	var b: AttackData = d.duplicate() as AttackData
	if d.arc_follow:  # Run 07 A (rule 4): the arc follows the blade of the aimed drawing: its own baked arc (<arc>_upfwd / _downfwd), not the tilted pixelfx row
		var vid: StringName = StringName("%s_%s" % [d.arc_fx, "upfwd" if tilt < 0.0 else "downfwd"])
		if ArcRects.has(vid) and FxSpawner.has_fx(vid) and F2Tunables.get_b(&"r6a_sword_dirs", true):
			b.arc_fx = vid
			var grow2: float = F2Tunables.get_f(&"arcs_grow_pct", CombatConfig.get_f("arcs", "hit_grow", 0.25) * 100.0) / 100.0
			var sock2: Vector2 = _socket(d.fx_socket) - hero.global_position
			var ar2: Array[Rect2] = ArcRects.hit_rects_for(vid, 0.0, d.arc_frame(), d.startup_f, d.active_f, Vector2(sock2.x * float(hero.facing), sock2.y), grow2)
			if not ar2.is_empty():
				b.hit_rects = ar2
			return b
		return d
	b.fx_angle_deg = d.fx_angle_deg + tilt
	if d.arc_fx != &"" and ArcRects.has(d.arc_fx):
		var grow: float = F2Tunables.get_f(&"arcs_grow_pct", CombatConfig.get_f("arcs", "hit_grow", 0.25) * 100.0) / 100.0
		var sock: Vector2 = _socket(d.fx_socket) - hero.global_position
		var origin: Vector2 = Vector2(sock.x * float(hero.facing), sock.y)
		var ar: Array[Rect2] = ArcRects.hit_rects_for(d.arc_fx, b.fx_angle_deg, d.arc_frame(), d.startup_f, d.active_f, origin, grow)
		if not ar.is_empty():
			b.hit_rects = ar
	return b


## Run 06 A (rule 16): a committed move the PixelLab body draws as one full drawing (hit 3, the pogo) plants the feet: his speed eases to 0 within PLANT_EASE_F
## ticks (the legs layer shows the run slowing down, see HeroPLVisual) and stays 0 until the last ticks of the move: never a standing pose gliding across the floor.
## Moves the PixelLab body does not draw keep full momentum (move_mode free). F2 BODY > BODY LAYERS OLD turns this off.
func _plant_tick(d: AttackData, f: int) -> bool:
	if not d.plant or not hero.is_on_floor() or d.move_mode == &"lunge" or d.move_mode == &"keep" or not F2Tunables.get_b(&"r6a_layers", true):
		return false
	if _keeps_momentum(d) or (R35Combat.still_on() and R35Combat.normal(d)):  # Run 07 A (GG 9 Nov: "momentum should not stop with melee while you are attacking on the ground"): hit 3 no longer plants him. Run 35 C (rule C1): no normal attack plants him
		return false
	if d.body_clip == &"" or not hero.visual.has_anim(d.body_clip) or f >= d.total_f() - 3:
		return false
	if d.is_parry() and not F2Tunables.get_b(&"r6a_parry_plant", false):  # Run 06 main: the parry keeps momentum unless F2 PARRY PLANTS HIM (GG Day 01 rule, combat_momentum_test)
		return false
	if bool(AimMove.entry(d.id).get("root", false)) and not AimMove.roots(d):  # Run 06 main: a beam plants only while F2 BEAM ROOTS HIM is ON (OFF: he runs while he fires)
		return false
	hero.velocity.y = 10.0
	hero.velocity.x = _keep_v * (1.0 - float(f + 1) / float(PLANT_EASE_F)) if f < PLANT_EASE_F else 0.0
	return true


## Run 07 A (rule 2, GG 9 Nov: "accept a little foot slide, the way Dead Cells does"): a ground swing drawn as ONE full-body drawing has no seam, so the feet cannot keep
## running under it. Running into a move with a running version (`<body_clip>_run`: the legs drawn mid-stride INTO the swing) his speed eases to `run_speed_mult` (about 0.7)
## on the active frames; a running press with only the standing drawing slows him to RUN_ONLY_STANDING_MULT of his entry speed over PLANT_EASE_F ticks (about 1.4 px per
## tick of slide) and he gets his speed back as the move ends. Air versions keep air momentum and control (nothing here). F2 BODY > ATTACK BODY OLD turns this off.
const RUN_ONLY_STANDING_MULT: float = 0.35


## Run 07 A (GG 9 Nov, top priority): F2 BODY > ATTACK KEEPS MOMENTUM (default ON). A sword (Ferrum) ground hit never slows or plants him: no 0.7 ease on the active frames, no RUN_ONLY_STANDING_MULT
## slowdown for a hit that has only a standing drawing, hit 3 does not plant. OFF gives the Run 07 A1 behaviour back (the 0.7 ease and hit 3 planting). Air hits keep air momentum either way.
func _keeps_momentum(d: AttackData) -> bool:
	return d.type == &"ferrum" and d.input_kind == &"attack" and F2Tunables.get_b(&"r7a_keep_momentum", true)


func _run_ease_tick(d: AttackData, f: int) -> bool:
	if _keeps_momentum(d) or (R35Combat.still_on() and R35Combat.normal(d)):  # Run 35 C (rule C1): no normal attack eases his run
		return false
	if not hero.is_on_floor() or d.move_mode == &"lunge" or d.move_mode == &"keep" or d.is_parry() or d.plant or d.input_kind != &"attack":
		return false
	if d.swing_kind != &"slash" and d.swing_kind != &"thrust" and d.swing_kind != &"cast":  # Run 07 B: the bolts (cast) run into their `_run` drawings too
		return false
	if hero.visual == null or not hero.visual.has_method(&"attack_body_new") or not bool(hero.visual.call(&"attack_body_new")) or d.body_clip == &"" or not hero.visual.has_anim(d.body_clip):
		return false
	if absf(_keep_v) < hero.tuning.run_speed_px_s * 0.5 or f >= d.total_f() - 3:
		return false
	var has_run: bool = bool(hero.visual.call(&"run_version_on"))
	if has_run and not (f >= d.startup_f and f < d.startup_f + d.active_f):
		return false
	var target: float = _keep_v * (d.run_speed_mult if has_run else RUN_ONLY_STANDING_MULT)
	hero.velocity.y = 10.0
	hero.velocity.x = lerpf(_keep_v, target, clampf(float(f + 1) / float(PLANT_EASE_F), 0.0, 1.0))
	return true


## Day 02 (Terraria aim): true when the hero's drawings have this move at 16 aim angles (HeroRigVisual, schema rig-1).
func _has_aim(d: AttackData) -> bool:
	var rv: HeroRigVisual = hero.visual as HeroRigVisual
	return d != null and rv != null and d.sprite_anim != &"" and not rv.attack_info(d.sprite_anim, 7).is_empty()


func _aimed_type(type: StringName) -> bool:
	return _has_aim(_entry(type, &"attack", &"ground"))


## An aimed move faces the pointer and swings at it: the aim is latched when the swing starts (a held chain re-aims at each
## swing), and a copy of the move takes that aim's hit rects (from the drawn blade) and turns its slash arc to match.
## Moves without aimed drawings (pogo, dash slash, parry, the other weapons) are returned unchanged.
func _aim_move(d: AttackData) -> AttackData:
	aim_index = -1
	var rv: HeroRigVisual = hero.visual as HeroRigVisual
	if _dash_f0 >= 0 or not _has_aim(d):
		return d
	var face: int = hero.input.aim_facing()
	var aim: int = hero.input.aim_index(hero.is_on_floor())
	var info: Dictionary = rv.attack_info(d.sprite_anim, aim)
	if info.is_empty():
		return d
	hero.facing = face
	aim_index = aim
	rv.attack_aim = aim
	var a: AttackData = d.duplicate() as AttackData
	var rects: Array[Rect2] = info["hit_rects"] as Array[Rect2]
	if not rects.is_empty():
		a.hit_rects = rects
	a.fx_angle_deg = d.fx_angle_deg + float(info["fx_angle_deg"])
	a.fx_offset = d.fx_offset + (info["fx_offset"] as Vector2)
	if d.arc_fx != &"" and ArcRects.has(d.arc_fx):
		# Run 05 B2: the arc sheet owns the look and the reach. Its pivot sits on the chest, so the old arc's fitted offset goes, and the hit rects are the
		# opaque pixels of the sheet row nearest the aim, on the frames the arc shows, grown 25%
		a.fx_offset = d.fx_offset
		var grow: float = F2Tunables.get_f(&"arcs_grow_pct", CombatConfig.get_f("arcs", "hit_grow", 0.25) * 100.0) / 100.0
		var sock: Vector2 = _socket(d.fx_socket) - hero.global_position
		var origin: Vector2 = Vector2(sock.x * float(hero.facing), sock.y)  # where the arc's pivot sits, local to the feet, facing right
		var ar: Array[Rect2] = ArcRects.hit_rects_for(d.arc_fx, a.fx_angle_deg, d.arc_frame(), d.startup_f, d.active_f, origin, grow)
		if not ar.is_empty():
			a.hit_rects = ar
	if d.projectile_id != &"":
		# the bolt flies exactly at the mouse (the drawing shows the nearest of the 16 aims): its elevation from the chest,
		# no lower than the ground clamp (-54 deg) when standing
		var v: Vector2 = hero.input.aim
		var elev: float = rad_to_deg(atan2(-v.y, absf(v.x)))
		if hero.is_on_floor():
			elev = maxf(elev, -54.0)
		a.projectile_angle_deg = d.projectile_angle_deg - elev
	return a


## Run 03 A2: the sword's and the daggers' hit rects times the F2 REACH factors (a copy of the move; the .tres stays as it was). Shots, parries
## and moves without rects pass through unchanged.
func _reach_move(d: AttackData) -> AttackData:
	if d == null or d.hit_rects.is_empty() or d.is_parry() or d.pogo or d.type == &"sagitta" or d.type == &"arcanum":
		return d
	if d.arc_fx != &"" and ArcRects.has(d.arc_fx):
		return d  # Run 05 B2: the arc's own pixels, grown by the ARCS row (25%), are the reach; REACH does not grow them a second time
	var k: Vector2 = HitFeel.reach_of(d.type)
	k.x *= WeaponTiers.reach_mult(d.type)  # Run 03 A4: the weapon tier's reach (the big blade / wider arc)
	if k.is_equal_approx(Vector2.ONE):
		return d
	var a: AttackData = d.duplicate() as AttackData
	var out: Array[Rect2] = []
	for r: Rect2 in d.hit_rects:
		out.append(HitFeel.reach_rect(r, k))
	a.hit_rects = out
	return a


## Run 05 M2: true when `d` is a melee hit in the air past the cap of hits per jump (a pogo hit, a double jump or the ground gives them back).
func air_capped(d: AttackData) -> bool:
	if d == null or not Feel.m2() or hero.is_on_floor() or hero.state == &"grapple" or d.is_parry():
		return false
	if hero.fall_frame != null:
		return false  # Run 17 A (GG: "a lot of the animations don't work while in the sky"): a fall never lands, so the cap per jump swallowed every
		# swing after the first few for the rest of the Fall and the opening. In a fall every press swings
	if d.input_kind == &"down_attack" or (d.type != &"ferrum" and d.type != &"umbra"):
		return false  # the dive is never capped; shots keep the old air stall rule
	return air_stalls_used >= Feel.air_hits()


func _pick(type: StringName) -> AttackData:
	var d: AttackData = _pick_raw(type)
	return null if air_capped(d) else d


func _pick_raw(type: StringName) -> AttackData:
	if hero.state == &"dash":
		return _entry(type, &"dash_attack", &"dash")
	var air: bool = not hero.is_on_floor() or hero.state == &"air"
	var up: bool = hero.input.move_y < -0.5 or (_aim_steep(1) and type != &"arcanum")  # Run 06 A: or the mouse above him (Arcanum shoots a bolt up there, the burst stays on the key)
	# Day 02 (Terraria aim): when this type's combo has drawings at 16 aims, the combo IS the up and air attack (it aims)
	var aimed: bool = _aimed_type(type)
	# Night 02 A4: the aimed bow just shoots where the pointer is (its old down shots, 45 degrees down and the low shot, are kept as data but not picked)
	if (hero.input.down_held() or (air and _aim_steep(-1) and type != &"arcanum")) and not (type == &"sagitta" and (aimed or _aim_pressed())):  # Run 06 A: or the mouse below him, in the air. Run 09 bands: the mouse-aimed bow shoots down with its DOWN drawings
		var dn: AttackData = _entry(type, &"down_attack", &"air" if air else &"ground")
		if dn != null:
			return dn
		if air:
			return null
	# (the up slash / up daggers are replaced by aiming up; Arcanum keeps its sigil burst on up, a special)
	if up and not (aimed and type != &"arcanum"):
		var u: AttackData = _entry(type, &"up_attack", &"air" if air else &"ground")
		if u != null:
			return u
	# a chain (slash 1 -> 2 -> 3, the other hand's bolt) continues when it fits the situation
	if _combo_next != &"" and hero.tick <= _combo_until and attacks.has(_combo_next):
		var c: AttackData = attacks[_combo_next]
		if c.type == type and c.input_kind == &"attack" and (c.situation == &"any" or c.situation == (&"air" if air else &"ground") or _has_aim(c)):
			return c
	if air:
		# an air move with its own aimed drawings (Arcanum's air casts keep their hover) or no aim system: the air move;
		# else (the sword) the aimed ground combo in the air
		var ae: AttackData = _entry(type, &"attack", &"air")
		if ae != null and (_has_aim(ae) or not aimed):
			return ae
	return _entry(type, &"attack", &"ground")


## `release`: the shot a held draw lets go (quick or full). It is the same air attack as its draw, so it keeps the draw's stall
## and does not spend another one (review fix C1 item 3: draw + release spent both stalls on one shot).
## Run 10 C2: the six specials' own looks (fx picks 23-28, pixelfx fitted to the move: tools/pixelfx/src/fx/calamity/sp-*.js), drawn behind
## him (FxSpawner BEHIND_HERO "sp_"). [new id, fx_offset from the chest socket (x mirrored; null = keep the move's own, which Rune Pillar /
## Starfall move under the pointer)]. F2 SPECIALS > SPECIALS NEW FX OFF = the Run 06 looks.
const SPECIAL_LOOKS: Dictionary = {
	&"alt_spin_slash": [&"sp_spin_ring", Vector2(0.0, 25.0)],  # lead b3: ONE low ring at his feet, a highlight racing round it, a gap where he stands
	&"alt_heavy_cleave": [&"sp_cleave_wave", Vector2(40.0, 26.0)],
	&"alt_scythe_reap": [&"sp_reap_c", Vector2(-2.0, 26.0)],  # rule 5, lead pick C (proofs/r10/c/reaper_pick.png): the blood crescent stays ahead of him (B swept over his legs)
	&"alt_rune_pillar": [&"sp_pillar_column", null],  # lead b4: one solid banded column on a rune ring, not a fan of wires
	&"alt_starfall": [&"sp_starfall", null],
	&"alt_void_orb": [&"sp_void_eclipse", Vector2(60.0, -4.0)],
}


func _special_look(d: AttackData) -> AttackData:
	if d != null and d.is_hold() and String(d.id).begins_with("ferrum_charged_cleave") and d.fx_id == &"" and F2Tunables.get_b(&"r10_special_fx", true) 			and FxSpawner.has_fx(&"sp_cleave_tell"):
		var h: AttackData = d.duplicate() as AttackData  # lead b3: a ground glow grows under the blade while he holds the chop
		h.fx_id = &"sp_cleave_tell"
		h.fx_spawn_f = 0
		h.fx_offset = Vector2(22.0, 26.0)
		return h
	if d == null or not SPECIAL_LOOKS.has(d.fx_id) or not F2Tunables.get_b(&"r10_special_fx", true):
		return d
	var row: Array = special_look_override.get(d.fx_id, SPECIAL_LOOKS[d.fx_id]) as Array
	if not FxSpawner.has_fx(row[0] as StringName):
		return d
	var a: AttackData = d.duplicate() as AttackData
	a.fx_id = row[0] as StringName
	if row[1] != null:
		a.fx_offset = row[1] as Vector2
	# the magic specials' palm sigil sat on his chest, in front of the coat (lead, b2): it goes to the casting hand's tip
	var socks: PackedStringArray = a.fx_event_sockets.duplicate()
	for i: int in socks.size():
		if socks[i] == "ward" and a.type == &"arcanum":
			socks[i] = "cast_r"
	a.fx_event_sockets = socks
	return a


static var special_look_override: Dictionary = {}  ## tools / pick stills: old fx id -> [new id, offset] in place of SPECIAL_LOOKS


func _begin(first: AttackData, release: bool = false) -> void:
	first = _special_look(resolve(first))
	var d: AttackData = _note_cast(first)
	if d.is_parry():
		d = _parry_runtime(d)
	if (d.body_clip == &"parry_ferrum" or d.fallback_anim == &"parry_ferrum") and hero.visual != null and hero.visual.has_anim(PARRY_R11_CLIP):
		d = d.duplicate() as AttackData  # Run 11 A6: the new guard drawings (braced stance, blade across his body; the catch = a drawn recoil)
		if d.body_clip == &"parry_ferrum":
			d.body_clip = PARRY_R11_CLIP
		if d.fallback_anim == &"parry_ferrum":
			d.fallback_anim = PARRY_R11_CLIP
	if d.fallback_anim == &"parry_sagitta" and hero.visual != null and hero.visual.has_anim(BOW_PARRY_CLIP):
		d = d.duplicate() as AttackData  # Run 12 (GG: "the bow needs a parry animation"): lane B's guard + catch, the sword parry's layout (7 drawings)
		d.fallback_anim = BOW_PARRY_CLIP
	if d.is_parry() and FxSpawner.has_fx(PARRY_R11_FLASH):
		d = d.duplicate() as AttackData  # lead b2: ONE short flash (<= 16 px) at the catch point, every weapon (magic and bow get the same flash)
		d.parry_fx_id = PARRY_R11_FLASH
		if F2Tunables.get_b(R23_PARRY_ROW, true) and FxSpawner.has_fx(PARRY_R23_FLASH):
			d.parry_fx_id = PARRY_R23_FLASH  # Run 23 A (leftover 5): the perfect parry's flash one step bigger (only a perfect parry plays parry_fx_id)
	var mult: float = 1.0
	if riposte_open() and not d.is_parry():
		mult = riposte_mult
	_parry_done = false
	move_start_tick = hero.tick
	_move_start_in = hero.input.tick
	_draw_action = &"attack_a"
	_special_charge = false
	_blink_done = false
	_keep_v = hero.velocity.x
	# the dash slash adds no speed: the dash it came out of runs out its own frames (_dash_carry), then normal control
	if hero.state == &"dash" and d.input_kind == &"dash_attack":
		_dash_f0 = hero.state_f
		_dash_dir = hero.dash_dir
	elif hero.state != &"attack":
		_dash_f0 = -1
	# the air stall: only the first AIR_STALLS air attacks of a jump
	if not release:
		stalling = true
		if hero.state == &"grapple":
			stalling = false  # Run 03 A3: on the rope the pull never stops for a swing
		elif not hero.is_on_floor() and not d.is_parry():
			stalling = air_stalls_used < (Feel.air_hits() if Feel.m2() else AIR_STALLS) and Hero.air_stall_on() and not hero.wings_carry()  # Run 09 lane B: F2 AIR > AIR STALL (default OFF), never while the wings fly or glide
			if not (Feel.m2() and d.input_kind == &"down_attack"):  # Run 05 M2: the dive is not one of the capped hits
				air_stalls_used += 1
			if d.input_kind == &"down_attack" and d.situation == &"air" and (d.type == &"ferrum" or d.type == &"umbra"):
				# Run 12 C5: where the dive began (the spike needs a real drop); a held repeat of the dive keeps the highest start
				_slam_from_y = minf(_slam_from_y, hero.global_position.y) if _slam_until >= hero.tick else hero.global_position.y
				_slam_until = hero.tick + CombatConfig.get_i("finisher", "slam_window_f", 45)  # Run 05 M3: a dive that reaches the floor roots
	_self_freeze(d)
	# the facing is read again as each swing starts (a held chain follows the stick), then locked for the swing
	var r35_move_face: int = hero.facing  # Run 35 C (rule C2): the side he moved toward before the aim turned him
	if _dash_f0 < 0:
		if hero.has_method(&"face_input"):
			hero.call(&"face_input")
		elif hero.input.dir_x() != 0:
			hero.facing = hero.input.dir_x()
	if d.is_parry() and _dash_f0 < 0:
		hero.facing = hero.input.aim_facing()  # the guard faces the mouse side, like every other aimed move
	var keep_face: int = hero.facing if (not F2Tunables.get_b(&"feel_m6_flip", true) and hero.state == &"attack") else 0
	d = _aim_move(d)
	d = _aim_when_aimed(d)  # Run 06 A (rule 18)
	if keep_face != 0:
		hero.facing = keep_face  # Run 05 M6 flip OFF: a combo keeps the side its first swing faced
	R35Combat.begin(self, r35_move_face)  # Run 35 C (rule C2): an aim that turned him is held a few ticks after the move
	d = _reach_move(d)
	d = _quick_draw(d)
	if d.type == &"sagitta" and d.is_hold() and hero.is_inside_tree():  # Run 09: the bow_draw sound on the first tick of every draw (all bands, run, air, the charge)
		bow_draw_sounds += 1
		SoundCues.play_id(hero.get_tree(), &"bow_draw")
	if hero.state != &"grapple":  # Run 03 A3: a move on the rope keeps the rope's state (the hook stays)
		hero.set_state(&"attack")
	if hero.has_method(&"lock_facing"):
		hero.call(&"lock_facing", true)
	runner.tuning = hero.tuning
	runner.pace = _next_pace * WeaponForms.speed(d.type)  # Run 12 D: the form's speed. Night 02 A2: below 1.0 when a held repeat could not pay (the pool is empty)
	# R63K begin
	runner.pace *= R63Combat.attack_pace(d)  # lane K (C1, FEEL > R63 COMBAT): about 8 % slower; OFF x1.0
	# R63K end
	_next_pace = 1.0
	runner.tier_mult = WeaponTiers.damage_mult(d.type)  # Run 03 A4: the weapon tier's damage (carried remainder in MoveRunner.tier_damage)
	runner.tier_override = _promote  # Run 04B B1: a right-click special gives a plain move (the dash slash) the special tier
	runner.held_swings = hold_swings  # Run 04B B1: after the third swing of a held string the hits keep the light freeze
	_step_now = 0.0
	if d.situation == &"ground" and d.input_kind == &"attack":  # Run 05 M6: this swing's step, paid from the press's budget
		_step_now = minf(Feel.step_px(), _step_left)
		_step_left -= _step_now
	runner.start(d, hero.facing, mult)
	_motion(d, runner.frame)
	_after_frame()


# ------------------------------------------------------------------ per tick
func tick() -> void:
	R35Combat.refresh_hold(self)  # Run 35 C (rule C2): the hold counts from the move's last tick
	if not runner.running:
		_end()
		return
	if _parry_done:
		runner.exit()
		_end()
		return
	if _catch_input_cancels():
		runner.exit()
		_end()
		return
	# Run 03 A2 (input gap found by tests/r3_a2_test.gd: a dash tapped in the first 5 frames of a sword swing was lost, the 6 f buffer ran out
	# before frame 12): while a move runs, the dash press is kept for HitFeel.dash_queue_f() more frames, so it goes off the frame it may
	# Run 12 C3: a dash always cancels a committed beam (its pose holds the release frame, before the move's own dash window)
	if (runner.can_dash_cancel() or cancel_open() or beam_committing() or dash_frees(runner.data)) and hero.input.dash_request(_buffer_f() + HitFeel.dash_queue_f(), hero.facing) != 0 \
			and hero.has_method(&"try_dash") and bool(hero.call(&"try_dash", _buffer_f() + HitFeel.dash_queue_f())):
		runner.exit()
		return
	if runner.data != null and runner.data.is_parry() and hero.fall_frame == null:
		hero.input.restamp(&"dash", _move_start_in)  # Run 20 A: a dash pressed inside a parry (no dash window until late) is kept until it can go. Parries only, and
		# never in the Fall (its own verbs): kept for every move there it stalled the walkthrough's fall (lane check 4dcf3fb2)
	_catch_press()
	if cancel_open() and _fresh(&"parry"):  # Run 05 M4: a parry cancels a swing that hit, or a missed one from half its recovery
		var pr: AttackData = _entry(weapon, &"parry", &"any")
		if pr != null:
			_consume(&"parry")
			runner.exit()
			_begin(pr)
			return
	var d: AttackData = runner.data
	if d.is_hold() and runner.frame >= d.hold_min_f and (not _hold_wanted() or not _charge_mode()):
		# the button came up (or the bow repeats quick shots): before the full draw the quick shot goes, at full draw the heavy one
		var rid: StringName = _laser_swap(d, d.hold_full_id if runner.frame >= d.hold_f else d.hold_quick_id)
		if attacks.has(rid):
			_begin(attacks[rid], true)
			return
	if _try_next(d):
		return
	if not runner.tick():
		if d.is_parry():
			whiffs += 1
		_combo_next = d.next_id
		_combo_until = hero.tick + d.combo_grace_f
		_end()
		if d.is_parry() and _queued != &"":
			# Run 20 A: an attack pressed during the parry starts on the tick it ends (was: one tick of the idle drawing between).
			# Run 21 A: the queued attack goes first, before a parry pressed again: a parry press every parry-length (36 ticks, the
			# walkthrough's Fall rhythm) re-chained parry into parry forever and no blow ever left (tools/r21/a_parry_rhythm.tscn).
			if not _start_from(_queued, false):
				try_start()
		return
	var was_floor: bool = hero.is_on_floor()
	_motion(d, runner.frame)
	if cancel_open() and hero.velocity.y < -1.0 and (was_floor or hero.double_jump_tick == hero.tick):
		runner.exit()  # Run 05 M4: the jump went off inside the cancel window (free_move took the buffered press): the swing ends, he is in the air
		_end()
		return
	_after_frame()


## Run 05 M4 (cancel windows): true when the running melee swing may be cancelled into a dash, jump or parry. On a hit: from the frame after the first
## blow landed. On a miss: from the MISS fraction of the recovery (F2 FEEL, half). A move with a finisher is committed until its active frames are over.
func cancel_open() -> bool:
	if not runner.running or not Feel.m4():
		return false
	var d: AttackData = runner.data
	if d.is_parry() or d.is_hold() or d.is_projectile() or (d.swing_kind != &"slash" and d.swing_kind != &"thrust"):
		return false
	var f: int = runner.frame
	if d.finisher_fx != &"" and f < d.startup_f + d.active_f:
		return false
	# Run 07 A (rule 3): `cancel_all` moves open the dash, jump and parry cancels from `cancel_from_f` (contact + 3 ticks), hit or miss
	if d.cancel_all and d.cancel_from_f >= 0:
		return f >= d.cancel_from_f
	if runner.first_hit_f >= 0:
		return f > runner.first_hit_f + CombatConfig.get_i("feel", "m4_hit_delay_f", 0)
	return f >= Feel.miss_cancel_frame(d)


## An attack press made while a move runs is kept for that move's chain or end frame (pressing once mid-swing = holding).
func _catch_press() -> void:
	for a: StringName in ATTACK_ACTIONS:
		if _fresh(a):
			_consume(a)
			_queued = a
			_armed[a] = true


## The next move on this move's chain or repeat frame: a queued press, or a held armed button (0-frame gap: the next move's
## frame 0 shows on this tick). Same type: the chain (next_id) when it fits the situation, else (on the repeat frame) the entry
## move for the input now (slash 3 -> slash 1, up + attack -> up slash). Another type starts on the repeat frame.
func _try_next(d: AttackData) -> bool:
	if d.is_hold() or d.is_parry():
		return false
	var f: int = runner.frame
	var chain_ok: bool = runner.can_chain()
	var at_end: bool = f >= d.repeat_frame()
	if not chain_ok and not at_end:
		return false
	var a: StringName = _queued
	var held: bool = false
	if a == &"" and at_end:  # a held button waits for the repeat frame; only a press may chain earlier (cancel_from_f)
		for b: StringName in ATTACK_ACTIONS:
			if _held_repeat(b):
				a = b
				held = true
				break
	if a == &"":
		return false
	if a == &"attack_b":  # a right click made during a move: the special, on this move's chain or repeat frame
		_queued = &""
		return _start_special()
	var slot: StringName = &"a"
	var type: StringName = EmptyHands.type_for(weapon, _pick(weapon), held, hold_swings, free_swings(), mana, repeat_cost(), _infinite())  # Run 28 F: the chain and the held repeat go bare-handed too
	var nxt: AttackData = null
	var air: bool = not hero.is_on_floor()
	if type == d.type and chain_ok and attacks.has(d.next_id):
		var c: AttackData = attacks[d.next_id]
		if c.situation == &"any" or c.situation == (&"air" if air else &"ground") or _has_aim(c):
			nxt = c
	if nxt == null and at_end:
		_combo_next = &""
		nxt = _pick(type)
	if nxt == null or (held and not _repeat_ok(nxt)):
		return false
	_launch(a, slot, nxt, held)
	return true


func _after_frame() -> void:
	if runner.bounced:
		runner.exit()
		_end()


func _end() -> void:
	_dash_f0 = -1
	_special_charge = false
	_clear_move_effects()
	if hero.has_method(&"lock_facing"):
		hero.call(&"lock_facing", false)
	hero.end_attack()


## What the attack does to the hero's velocity on frame f (the hero's own _move() applies it right after).
## Day 01: "free" (the default) never moves the hero by itself: the player's run, air drift and jump control stay on.
func _motion(d: AttackData, f: int) -> void:
	_motion_inner(d, f)
	_commit_slow_tick(hero.is_on_floor())  # Run 12 C3: a committed beam slows him while it fires (after every mode: plant, ease, free, hang)


func _motion_inner(d: AttackData, f: int) -> void:
	_self_freeze(d)
	_frame_effects(d, f)
	if _dash_carry(f):
		return
	if _plant_tick(d, f):  # Run 06 A (rule 16)
		return
	if _run_ease_tick(d, f):  # Run 07 A (rule 2)
		return
	var mode: StringName = d.move_mode
	if mode == &"hang" and not stalling:
		mode = &"free"  # past the first AIR_STALLS air attacks of a jump the hero falls and drifts as normal
	if hero.is_on_floor():
		hero.velocity.y = -d.hop_px_s if (d.hop_px_s > 0.0 and f == d.move_from_f) else 10.0  # the backstep hops off the floor
		match mode:
			&"lunge":
				if f >= d.move_from_f and f < d.move_to_f:
					hero.velocity.x = float(hero.facing) * d.move_speed_px_s
				else:
					hero.ground_friction()
			&"keep":
				_keep_x(d, f)
			&"stop":
				hero.velocity.x = 0.0
			&"free":
				_free(true)
				_ground_step(d, f)
			_:
				hero.ground_friction()
		return
	var in_window: bool = f >= d.move_from_f and f < d.move_to_f
	match mode:
		&"keep":
			_keep_x(d, f)
			if not in_window:
				hero.apply_gravity()
		&"hang":
			# a drawn bow or a cast in the air: only air_gravity_mult of the fall pull inside the window
			# (a held draw stops hanging after AIR_HOLD_HANG_MAX_F frames)
			if in_window and runner.held_f <= AIR_HOLD_HANG_MAX_F:
				var vy0: float = hero.velocity.y
				hero.apply_gravity()
				hero.velocity.y = lerpf(vy0, hero.velocity.y, d.air_gravity_mult)
			else:
				hero.apply_gravity()
			_locked_drift()
		&"lunge":
			if in_window:
				hero.velocity.x = float(hero.facing) * d.move_speed_px_s
			else:
				_locked_drift()  # the backstep hop: the push ends with its window, the air then slows it as usual
			hero.apply_gravity()
		&"free":
			_free(false)
		_:
			hero.apply_gravity()
			_locked_drift()


## Day 01, GG 10:50: no attack moves the hero backwards or stops his momentum. On the ground his own hits and parries
## never freeze him (only the victim freezes); in the air the first AIR_STALLS attacks of a jump keep the small stall GG
## likes. Read every tick, so a swing that leaves or reaches the ground switches with it. A dash attack never freezes the hero,
## on the ground or in the air (review fix C2 item 10: the dash-through stood still 6 f on its own hit; the victim still freezes).
## Run 04B B1 (V3_NEXT_COMBAT_FEEL.md: "both sides freeze"): the ground rule changed. On the ground he now freezes with the target for the tier's frames
## (Impact.hero_freezes; F2 IMPACT > HERO FREEZES TOO = OFF brings Day 01's rule back). His velocity is kept through the freeze, so he runs on
## afterwards; the air budget and the dash cut are unchanged (a dash attack never freezes him, past the air stalls he never hangs on a hit).
## Run 05 (the Priority 0 fix of the 04B gate): a hero who RUNS on the ground (more than RUN_THROUGH_FRAC of run speed) does not freeze on his own
## hit either, only the target does. GG's rule (memory, "no attack moves the hero back or stops him") wins over the both-sides freeze while he moves;
## standing or walking slowly, both sides still freeze for the tier's frames (the planted sword hit keeps its weight).
const RUN_THROUGH_FRAC: float = 0.6


func _self_freeze(d: AttackData) -> void:
	var running_on_floor: bool = hero.is_on_floor() and absf(hero.velocity.x) > hero.tuning.run_speed_px_s * RUN_THROUGH_FRAC
	runner.self_hitstop = stalling and (not hero.is_on_floor() or (Impact.hero_freezes() and not running_on_floor)) and d.input_kind != &"dash_attack"


## Run 05 M6: a ground swing steps the hero forward a few px over its first frames, only when he stands without a stick held (a runner is untouched:
## the step never speeds up or slows a run). Forward only. One press may spend at most `m6_string_px` of steps over its whole held string (a fast
## dagger flurry must not walk him across the room): the budget refills on each fresh press.
func _ground_step(d: AttackData, f: int) -> void:
	if d.input_kind != &"attack" or (d.swing_kind != &"slash" and d.swing_kind != &"thrust") or R35Combat.still_on():  # Run 35 C (rule C1): R35 MELEE STILL: no step
		return
	var n: int = Feel.step_frames()
	if _step_now <= 0.0 or f >= n or hero.input.dir_x() != 0:
		return
	var v: float = _step_now / float(n) * 60.0
	if hero.velocity.x * float(hero.facing) < v:
		hero.velocity.x = float(hero.facing) * v


## move_mode "free": the hero moves exactly as if he were not attacking (Hero.free_move(): run, air drift, jump control,
## no state change). Until the movement lane ships free_move() the old helpers stand in: run accel / friction on the ground,
## gravity and air drift in the air. The facing stays the one the swing started with either way.
func _free(on_floor: bool) -> void:
	var face: int = hero.facing
	if AimMove.root_tick(hero, runner.data, on_floor):  # Run 05 C1: the beam roots a grounded hero (F2 AIM > BEAM ROOTS HIM)
		return
	if hero.has_method(&"free_move"):
		hero.call(&"free_move")
	elif on_floor:
		var t: TuningData = hero.tuning
		var dir: int = hero.input.dir_x()
		if dir == 0:
			hero.ground_friction()
		else:
			var target: float = float(dir) * t.run_speed_px_s * clampf(absf(hero.input.move_x) / maxf(t.run_threshold, 0.01), 0.0, 1.0)
			var brake: float = t.brake_mult if (absf(hero.velocity.x) > 1.0 and signf(hero.velocity.x) != float(dir)) else 1.0
			hero.velocity.x = move_toward(hero.velocity.x, target, t.ground_accel_px_s2 / 60.0 * brake)
	else:
		hero.apply_gravity()
		hero.air_drift()
	hero.facing = face
	R35Combat.cap_speed(hero, runner.data, on_floor)  # Run 35 C (rule C1): his own speed while a swing runs (R35 MELEE STILL, config attack_move_scale)
	AimMove.slow_tick(hero, runner.data, on_floor)  # Run 05 C1: the bow draw caps his ground speed (F2 AIM > BOW DRAW SLOWS HIM)


## The dash slash: the dash it started from runs out its own frames with the dash's own speed curve (Hero._dash_speed_at: the
## constant speed, then a blend to run speed if the direction is held, else to a stop). The slash adds nothing. False = no dash left.
func _dash_carry(f: int) -> bool:
	if _dash_f0 < 0:
		return false
	var t: TuningData = hero.tuning
	var n: int = maxi(t.dash_len_f, 2)
	var df: int = _dash_f0 + f
	if df >= n:
		_dash_f0 = -1
		return false
	var v: float = float(t.dash_speed_px_f)
	var blend: int = clampi(t.dash_blend_f, 0, n - 1)
	if blend > 0 and df >= n - blend:
		var held: bool = hero.input.dir_x() == _dash_dir and absf(hero.input.move_x) >= t.run_threshold
		var end_v: float = t.run_speed_px_s / 60.0 if held else 0.0
		v = lerpf(v, end_v, float(df - (n - blend) + 1) / float(blend))
	hero.velocity.x = float(_dash_dir) * v * 60.0
	hero.velocity.y = 10.0 if hero.is_on_floor() else 0.0  # an air dash holds its height, as Hero._tick_dash does
	return true


## Air drift with the swing's facing kept (the old air drift turned the hero mid-swing: research_code.md 1, the bug note).
func _locked_drift() -> void:
	var face: int = hero.facing
	hero.air_drift()
	hero.facing = face


## move_mode "keep": hold the entry speed while f is inside [move_from_f, move_to_f), then blend it down to
## run speed over move_blend_f frames (never faster than the entry speed). After the blend the run speed is kept
## while the player still holds the direction (no friction cliff, no dead stop), else normal friction.
func _keep_x(d: AttackData, f: int) -> void:
	if f < d.move_to_f:
		return  # hero.velocity.x already holds the entry speed
	var run_v: float = signf(_keep_v) * minf(absf(_keep_v), hero.tuning.run_speed_px_s)
	if f < d.move_to_f + d.move_blend_f:
		var k: float = clampf(float(f - d.move_to_f + 1) / float(maxi(d.move_blend_f, 1)), 0.0, 1.0)
		hero.velocity.x = lerpf(_keep_v, run_v, k)
	elif hero.input.dir_x() == int(signf(_keep_v)):
		hero.velocity.x = run_v
	elif hero.is_on_floor():
		hero.ground_friction()
	else:
		hero.air_drift()


func on_landed() -> void:
	_slam()
	if not runner.running:
		return
	var d: AttackData = runner.data
	# Run 18 B (GG, Run 17: "an air swing snaps to idle when you land"): a sword air swing he lands in carries on: it finishes on the floor
	# (its blow still lands, its ground drawing shows: HeroPLVisual._swing_swap), he runs freely under it (move mode free) and cancels it
	# from its cancel frame as before. F2 BODY > AIR SWING CARRY OFF = Run 05 M4 (it ends the moment he lands). The pogo still slams.
	if d.situation == &"air" and d.move_mode == &"free" and F2Tunables.get_b(HeroPLVisual.CARRY_ROW, true) and HeroPLVisual.AIR_TO_GROUND.has(d.body_clip) and hero.visual is HeroPLVisual:
		return
	# Run 05 M4: an air swing ends the moment he lands (before, only after its active frames)
	if d.situation == &"air" and (Feel.m4() or runner.frame >= d.startup_f + d.active_f):
		runner.exit()
		_end()


## Run 05 M3: a dive (a melee down-air that bounced off nothing) that reaches the floor roots into it: the earth spike in the weapon colour.
## Run 12 C5 (GG shot 5: "spamming melee in the air and barely touching the ground makes a huge spike. That makes no sense"): the spike is a
## deliberate SLAM FROM HEIGHT now: only a dive that dropped at least SLAM_MIN_DROP_PX from where it began roots into the floor. A down-air
## that grazes the ground stays a fast down-air, no spike. F2 FEEL > SPIKE ONLY FROM HEIGHT OFF = any dive that lands spikes (Run 05).
const SLAM_MIN_DROP_PX: float = 72.0
const SLAM_AHEAD_PX: float = 30.0
var _slam_from_y: float = 0.0
var slams_skipped: int = 0  ## dives that landed too low for a spike (tests)


static func slam_high_only() -> bool:
	return F2Tunables.get_b(&"r12c_slam_high", true)


func _slam() -> void:
	if not Feel.m3() or _slam_until < hero.tick:
		return
	_slam_until = -1
	if _skill_slam:  # Run 12 C6: the Meteor Plunge
		_skill_slam = false
		Juice.shake(3, 12, 1.0, &"skill_slam")
		Juice.impact_frame(0, 1.0, &"skill_slam")
		if _skill_slam_el != &"":
			HeroSkills._mark_on(hero, _skill_slam_el, 26.0, 30)
			ElementMark.burst(hero.get_tree(), _skill_slam_el, hero.global_position + Vector2(float(hero.facing) * HeroSkills.BURST_AHEAD_PX, 0.0), hero.facing)
	elif slam_high_only() and hero.global_position.y - _slam_from_y < SLAM_MIN_DROP_PX:
		slams_skipped += 1
		return
	Finisher.fire(hero, Finisher.slam_id(weapon), hero.global_position + Vector2(float(hero.facing) * SLAM_AHEAD_PX, 0.0), hero.facing, weapon, &"slam")  # critic b2: from under him its centre spike rose out of his head


func _on_hero_landed(_pos: Vector2, fall: float) -> void:
	_slam()
	if fall > 120.0 and not hero.visual is HeroPLVisual:  # Run 06 B: the PixelLab body plays its own cloth (it was heard twice)
		SoundCues.play_id(hero.get_tree(), &"cloth_land")  # B4: cloth on the land (the id is silent until a stream is picked)


func _on_hero_jumped(_pos: Vector2, kind: StringName) -> void:
	if kind == &"double":
		air_stalls_used = 0  # Run 05 M2: a double jump gives the air hits back
	if not hero.visual is HeroPLVisual:  # Run 06 B: the PixelLab body plays its own cloth (it was heard twice)
		SoundCues.play_id(hero.get_tree(), &"cloth_jump")  # B4


## B4: a foot touches the ground on a drawn contact frame (lane A's Events.hero_footstep): foot_<surface of the floor under him>, kind run or land.
## The surface is the floor body's meta "surface" (stone when it has none).
func _on_footstep(_pos: Vector2, _foot: int, kind: StringName) -> void:
	if kind != &"run" and kind != &"land":
		return
	if hero.tick - _step_tick < 5:
		return
	_step_tick = hero.tick
	var foot: StringName = StringName("foot_" + _surface_under())
	# Run 10 (GG: the greaves' sound "plays too much"): their per-step sound is gone, plain steps; lane B gives them one kick-in sound
	if SoundCues.id_layers(foot).is_empty():  # Run 06 B: a surface with no stream yet (dirt, wood ...) plays the stone steps, never silence
		foot = &"foot_stone"
	SoundCues.play_id(hero.get_tree(), foot)


func _surface_under() -> String:
	for i: int in hero.get_slide_collision_count():
		var c: KinematicCollision2D = hero.get_slide_collision(i)
		if c.get_normal().y < -0.5 and c.get_collider() is Object:
			var o: Object = c.get_collider()
			if o.has_meta(&"surface"):
				return String(o.get_meta(&"surface"))
	return "stone"


## B3 balance: the third shot of a string (each within RANGED_WINDOW_F of the last) gives the finisher's damage back, so the finisher adds a beat and a burst, not
## DPS (the sword's slash 3 does the same: 3 + the thorns' 1 = the old 4). Counts shots fired; the finisher counts hits landed (the same when every shot hits).
func _trim_shot(p: Projectile) -> void:
	if not Feel.b3() or (weapon != &"arcanum" and weapon != &"sagitta"):
		return
	if hero.tick - _ranged_shot_tick > CombatConfig.get_i("finisher", "ranged_window_f", 90):
		_ranged_shots = 0
	_ranged_shot_tick = hero.tick
	_ranged_shots += 1
	if _ranged_shots >= CombatConfig.get_i("finisher", "ranged_every", 3):
		_ranged_shots = 0
		p.damage = maxi(1, p.damage - CombatConfig.get_i("finisher", "thorns_damage", 1))


## Run 05 B3: the base finishers of the two ranged schools. Every third landed hit of a string (each within RANGED_WINDOW_F of the one before) fires it, on the
## ground only (M1): Arcanum's spore burst at the point of impact, Sagitta's root snare at the target's feet (the pinned arrow). Melee finishers come from
## the third swing (finisher_fx on the move). The path (lane C) may swap the art and add extras, like the melee ones.
func _on_any_hit(attacker: Node, victim: Node, pos: Vector2, _dmg: int) -> void:
	if attacker != hero or Finisher.emitting or not Feel.b3() or (weapon != &"arcanum" and weapon != &"sagitta"):
		return
	if not CheatsPage.finishers_on():  # Run 07 B: the third-hit finishers are off unless Esc > CHEATS > FINISHERS (GG, 9 Nov)
		return
	if hero.tick - _ranged_last_tick > CombatConfig.get_i("finisher", "ranged_window_f", 90):
		_ranged_hits = 0
	_ranged_last_tick = hero.tick
	_ranged_hits += 1
	if _ranged_hits < CombatConfig.get_i("finisher", "ranged_every", 3):
		return
	_ranged_hits = 0
	if Feel.m1() and not hero.is_on_floor():
		return
	var at: Vector2 = pos
	var base_fx: StringName = &"fin_spore_burst"
	if weapon == &"sagitta":
		base_fx = &"fin_root_snare"
		if victim is Node2D:
			at = Vector2(pos.x, (victim as Node2D).global_position.y)
	var base: StringName = UpgradePaths.finisher(weapon, base_fx)
	Finisher.fire(hero, base, at, hero.facing, weapon, StringName(String(base).trim_prefix("fin_")))
	for extra: StringName in UpgradePaths.finisher_extras(weapon):
		Finisher.fire(hero, extra, at, hero.facing, weapon, StringName(String(extra).trim_prefix("fin_")))


## Run 05 M1: the contact frame of a move that has a finisher. Rooted: with M1 on it fires only when the hero stands on the ground (in the air the hit
## is a plain one). The path (lane C) may change the effect and add extras; each is a Finisher with its own boxes.
func _on_finisher(d: AttackData, face: int) -> void:
	if not CheatsPage.finishers_on():  # Run 07 B: GG, 9 Nov, "stop the final melee attack" (the thorns). Esc > CHEATS > FINISHERS turns it back on
		return
	if Feel.m1() and not hero.is_on_floor():
		return
	if d.type != &"ferrum" and not Feel.b3():
		return  # B3 OFF: only the sword's thorns
	var base: StringName = UpgradePaths.finisher(d.type, d.finisher_fx)
	var origin: Vector2 = hero.global_position + Vector2(8.0 * float(face), 0.0)
	Finisher.fire(hero, base, origin, face, d.type, StringName(String(base).trim_prefix("fin_")))
	for extra: StringName in UpgradePaths.finisher_extras(d.type):
		Finisher.fire(hero, extra, origin, face, d.type, StringName(String(extra).trim_prefix("fin_")))
	if accessories.has_accessory(&"thorn_sigil"):  # Run 06 C: Thorn Sigil, two more thorns sprout further ahead
		for k: int in 2:
			Finisher.fire(hero, base, origin + Vector2(float(face * 30 * (k + 1)), 0.0), face, d.type, StringName(String(base).trim_prefix("fin_")))


func interrupt() -> void:
	runner.exit()
	_parry_done = false
	_queued = &""
	_dash_f0 = -1
	hold_swings = 0
	_next_pace = 1.0
	_special_charge = false
	_clear_move_effects()
	for a: StringName in ATTACK_ACTIONS:
		_armed[a] = false  # a hit, a hazard or a death ends the hold: the next attack needs a fresh press


## The playtest menu's setter (also a tape's "options"): bow_hold_to_charge, infinite_mana, repeat_<type>.
func set_option(key: StringName, value: bool) -> void:
	if Accessories.BUILT.has(key):
		accessories.set_accessory(key, value)
		return
	options[key] = value
	if key == &"infinite_mana" and value:
		mana = mana_max


func get_option(key: StringName) -> bool:
	if Accessories.BUILT.has(key):
		return accessories.has_accessory(key)
	return options.get(key, OPTION_DEFAULTS.get(key, false))


func _charge_mode() -> bool:
	return _special_charge or options.get(&"bow_hold_to_charge", false)



# ------------------------------------------------------------------ the dagger blink strike and i-frames (Night 02 A4)
const BLINK_HIDE_F: int = 2  ## frames he is hidden around the jump (blink_f - 1 and blink_f)
const WEAPONS_TAB: String = "SPECIALS"  # (the playtest menu already has a built-in WEAPONS tab)


## Night 02 A4: the F2 rows of the right-click specials (tab WEAPONS), read at the moment they are used.
static func register_weapons_f2() -> void:
	F2Tunables.add_number(WEAPONS_TAB, &"blink_px", "BLINK DISTANCE (PX)", "how far the dagger blink strike jumps toward the pointer at most", 16.0, 240.0, 8.0, 96.0)
	F2Tunables.add_number(WEAPONS_TAB, &"blink_iframes", "BLINK I-FRAMES (F)", "frames of invulnerability around the blink strike", 0.0, 40.0, 1.0, 12.0)
	F2Tunables.add_number(WEAPONS_TAB, &"charge_f", "CHARGE TIME (F)", "frames to a full charge: the bow's plasma shot and the Arcanum beam (a shorter hold fires the small shot)", 12.0, 60.0, 2.0, 26.0)
	F2Tunables.add_number(WEAPONS_TAB, &"beam_len_px", "BEAM LENGTH (PX)", "the Arcanum charged beam's reach when FULL-LENGTH BEAM (tab BEAM) is off (a short charge is two thirds of it)", 64.0, 320.0, 8.0, 200.0)
	register_beam_f2()
	F2Tunables.add_toggle(WEAPONS_TAB, &"r10_bow_laser", "BOW LASER", "Run 10 (GG: a full bow charge turns into a laser): ON = a full charge fires the teal laser, a partial one the plasma arrow. OFF = the Run 09 charged shot (full = plasma, partial = small plasma)", true)


## Per frame of the running move: the move's i-frames, and the blink (jump, hide). Called from _motion, so it runs on the frame the runner just drew.
func _frame_effects(d: AttackData, f: int) -> void:
	if d.invuln_from_f >= 0:
		var to: int = d.invuln_from_f + roundi(F2Tunables.get_f(&"blink_iframes", float(d.invuln_to_f - d.invuln_from_f))) if d.blink_px > 0.0 else d.invuln_to_f
		var on: bool = f >= d.invuln_from_f and f < to
		if on != _inv_on:
			_inv_on = on
			hero.invulnerable = on
	if d.blink_px > 0.0:
		if f == d.blink_f and not _blink_done:
			_blink_done = true
			_do_blink(d)
		var hide: bool = f >= d.blink_f - 1 and f < d.blink_f - 1 + BLINK_HIDE_F
		if hide != _blink_hidden:
			_blink_hidden = hide
			if hero.visual != null and hero.visual.has_method(&"set_blink_hidden"):
				hero.visual.call(&"set_blink_hidden", hide)


func _clear_move_effects() -> void:
	if _inv_on:
		_inv_on = false
		hero.invulnerable = false
	if _blink_hidden:
		_blink_hidden = false
		if hero.visual != null and hero.visual.has_method(&"set_blink_hidden"):
			hero.visual.call(&"set_blink_hidden", false)


## The jump: toward the aim, at most `blink_px` (the pointer's distance when it is nearer), stopping short of any wall: a box cast of his body
## (HERO_BODY) along the way, and he stands where the cast stopped, never inside a solid. The light of the arrival plays there. Speed is kept at zero.
func _do_blink(d: AttackData) -> void:
	var cap: float = F2Tunables.get_f(&"blink_px", d.blink_px)
	var asked: float = cap
	if hero.input.aim_analog:
		asked = minf(cap, hero.input.aim_offset.length())
	asked = maxf(asked, minf(cap, 24.0))  # a pointer right on top of him still moves him a little
	var from: Vector2 = hero.global_position
	var motion: Vector2 = hero.input.aim * asked
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = HERO_BODY.size
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = box
	q.transform = Transform2D(0.0, from + HERO_BODY.get_center())  # pixel-ok: a physics query, nothing drawn is rotated
	q.motion = motion
	q.collision_mask = Actor.L_WORLD
	var cast: PackedFloat32Array = hero.get_world_2d().direct_space_state.cast_motion(q)
	var safe: float = cast[0] if cast.size() >= 2 else 1.0
	var to: Vector2 = (from + motion * safe).round()
	_blink_cut(d, from, to)
	_blink_ghosts(from, to)
	hero.global_position = to
	hero.velocity = Vector2.ZERO
	blinks += 1
	last_blink = {"from": from, "to": to, "asked": asked, "safe": safe}
	FxSpawner.spawn_in(hero.get_tree(), &"umbra_blink_in", to, hero.facing, 0.0)


## Run 03 A2 (GG 8 Nov: "the rogue's blink needs its own colour and look, and a clear sign when it damages something"): dithered afterimages of
## the hero along the jump in the umbra colours: dusk, night, ink (dark violet-black).
const GHOST_SHADES: Array[Color] = [Color("2e2742"), Color("1a1526"), Color("0b0912")]
const GHOST_LIFE_F: int = 12
var blink_cuts: int = 0  ## bodies cut on a blink's way (tests)
var cut_log: Array[Vector2] = []  ## where each X slash was made (tests)


func _blink_ghosts(from: Vector2, to: Vector2) -> void:
	if hero.trail == null:
		return
	var shades: Array[Color] = []
	shades.assign(GHOST_SHADES)
	for k: int in 3:
		hero.trail.spawn_ghost(from.lerp(to, float(k) / 3.0), shades, GHOST_LIFE_F)


## Every body the blink passes through takes the move's damage and an X cut (two umbra cuts crossing), a hit flash (the body's own) and a small
## freeze for it and for you. A body inside the arrival box is left to the move's own hit (it lands a few frames later), so nothing is hit twice.
func _blink_cut(d: AttackData, from: Vector2, to: Vector2) -> void:
	var body: Rect2 = Rect2(HERO_BODY.position + from, HERO_BODY.size)
	var swept: Rect2 = body.merge(Rect2(HERO_BODY.position + to, HERO_BODY.size)).grow(2.0)
	var arrival: Rect2 = Rect2()
	if not d.hit_rects.is_empty():
		var r: Rect2 = d.hit_rects[0]
		if hero.facing < 0:
			r = Rect2(-(r.position.x + r.size.x), r.position.y, r.size.x, r.size.y)
		arrival = Rect2(to + r.position, r.size)
	var tree: SceneTree = hero.get_tree()
	for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == &"hero" or not hb.is_inside_tree():
			continue
		var rect: Rect2 = hb.global_rect()
		if not rect.intersects(swept) or (arrival.has_area() and rect.intersects(arrival)):
			continue
		var info: HitInfo = HitInfo.from_attack(d, hero, hero.facing, from, 0, &"hero")
		info.damage = d.damage
		info.contact = rect.get_center().round()
		info.knockback = Vector2(float(signi(roundi(to.x - from.x))) * absf(d.knockback_px_s.x), d.knockback_px_s.y)
		Impact.prepare(info, d, hero.tuning, float(d.damage), runner.tier_override)
		if not hb.receive(info):
			continue
		blink_cuts += 1
		cut_log.append(info.contact)
		Impact.land(tree, info, hb, null, false)  # the target freezes the tier's frames; the hero keeps his own 2 f below (he is mid-blink)
		FxSpawner.spawn_in(tree, &"umbra_cut_l", info.contact, 1, -40.0)
		FxSpawner.spawn_in(tree, &"umbra_cut_r", info.contact, 1, 40.0)  # the two strokes cross: an X
		FxSpawner.spawn_in(tree, d.impact_id(), info.contact, hero.facing, 0.0)
		Impact.play_hit(tree, info, d)
		hero.add_hitstop(2)  # a small freeze for the hero too, on the blink's own frame
		Events.hit_landed.emit(hero, hb.actor, info.contact, info.damage)


# ------------------------------------------------------------------ mana, shots, the draw
## Night 02 A2: the F2 rows (tab MANA). Re-adding a row keeps its value, so every hero spawn may call this.
static func register_f2() -> void:
	F2Tunables.add_number(MANA_TAB, &"mana_max", "MANA", "the size of the pool", 20.0, 300.0, 10.0, 100.0)
	F2Tunables.add_number(MANA_TAB, &"mana_regen", "REFILL PER SECOND", "mana back per second once the wait is over", 0.0, 60.0, 1.0, 15.0)
	F2Tunables.add_number(MANA_TAB, &"mana_regen_delay", "REFILL WAIT (S)", "seconds without spending before it refills", 0.0, 3.0, 0.1, 0.8)
	F2Tunables.add_number(MANA_TAB, &"mana_free_swings", "FREE SWINGS", "swings of one hold that cost nothing (the press is swing 1)", 0.0, 8.0, 1.0, 3.0)
	F2Tunables.add_number(MANA_TAB, &"mana_repeat_cost", "REPEAT COST", "mana per held swing after the free ones (taps never cost)", 0.0, 20.0, 1.0, 4.0)
	F2Tunables.add_number(MANA_TAB, &"mana_special_cost", "SPECIAL COST", "mana for the right-click special", 0.0, 100.0, 5.0, 25.0)
	F2Tunables.add_number(MANA_TAB, &"mana_hit_refund", "REFUND PER HIT", "mana back for each hit you land", 0.0, 10.0, 1.0, 2.0)
	F2Tunables.add_number(MANA_TAB, &"mana_empty_speed", "EMPTY SPEED (%)", "how fast a held swing runs when you cannot pay", 30.0, 100.0, 5.0, 60.0)
	Aim.register_f2()  # Run 11 A1: AIM > EXACT AIM, MAGIC BOLT STRAIGHT
	SwordSfx.register_f2()  # Run 11 A5: SOUND > SWORD SOUND NEW, SWORD SOUND SET
	F2Tunables.add_number(MANA_TAB, &"mana_dash_pct", "DASH COST (% OF BAR)", "mana one dash costs, as a share of the whole bar", 0.0, 30.0, 1.0, DASH_COST_PCT)
	ManaMomentum.register_f2()  # Run 13 E
	ManaMomentum.register_scarce_f2()  # Run 31 B: SKILLS > R31 SCARCE MANA
	R34Feel.register_f2()  # Run 34 P: FEEL > R34 DASH CHARGES
	R35Combat.register_f2()  # Run 35 C: FEEL > R35 MELEE STILL


## Night 02 A3: the parry rows (tab PARRY), read at the press / the moment they are used.
const PARRY_TAB: String = "PARRY"


## Run 10 lane B (B5, GG: "Parry needs to be bigger and easier to hit"): perfect 6 -> 10 f, late 8 -> 12 f, the press kept PARRY_BUFFER_F
## ticks, a parry box bigger than his body (ParryWard), freeze 4 -> 8 f, a 1 px gold rim round him and a thin gold line on the floor
## (lead: pick 05's crystal wall buried him, rejected). F2 PARRY > PARRY V10 OFF: the Run 09 parry (6 / 8, 4 f freeze, no box, no buffer, no nova).
const PARRY_BUFFER_F: int = 12
const PARRY_V10_PERFECT_F: int = 10
const PARRY_V10_LATE_F: int = 12
const PARRY_V10_FREEZE_F: int = 8


static func register_parry_f2() -> void:
	F2Tunables.add_toggle(PARRY_TAB, &"r10b_parry", "PARRY V10", "ON (Run 10): bigger and easier: perfect 10 f, late 12 f, the press is kept 12 f, a parry box 40 px in front of him, freeze 8 f, a 1 px gold rim round him and a thin gold line on the floor. OFF: the Run 09 parry (6 f / 8 f, freeze 4 f, his body only)", true)
	F2Tunables.add_number(PARRY_TAB, &"parry_perfect_f", "PERFECT WINDOW (F)", "frames after the press that count as a perfect parry", 1.0, 20.0, 1.0, float(PARRY_V10_PERFECT_F))
	F2Tunables.add_number(PARRY_TAB, &"parry_late_f", "LATE WINDOW (F)", "frames after the perfect window that still block half the damage", 0.0, 30.0, 1.0, float(PARRY_V10_LATE_F))
	F2Tunables.add_number(PARRY_TAB, &"parry_whiff_f", "WHIFF RECOVERY (F)", "frames you are stuck after a parry that stopped nothing", 2.0, 40.0, 1.0, 14.0)
	F2Tunables.add_number(PARRY_TAB, &"parry_freeze_f", "PERFECT FREEZE (F)", "both sides freeze this long on a perfect parry", 0.0, 12.0, 1.0, float(PARRY_V10_FREEZE_F))
	F2Tunables.add_number(PARRY_TAB, &"parry_late_freeze_f", "LATE FREEZE (F)", "both sides freeze this long on a late parry", 0.0, 8.0, 1.0, 2.0)
	F2Tunables.add_number(PARRY_TAB, &"parry_counter_s", "COUNTER WINDOW (S)", "seconds after a perfect parry in which the next hit is stronger", 0.1, 1.5, 0.05, 0.4)
	F2Tunables.add_number(PARRY_TAB, &"parry_riposte_mult", "RIPOSTE DAMAGE (X)", "damage multiplier of the counter hit", 1.0, 4.0, 0.25, 2.0)
	F2Tunables.add_number(PARRY_TAB, &"parry_late_block", "LATE BLOCK (%)", "share of the damage a late parry blocks", 0.0, 100.0, 5.0, 50.0)
	F2Tunables.add_toggle(PARRY_TAB, R23_PARRY_ROW, "R23 PERFECT FLASH BIGGER", "ON (Run 23): a perfect parry's gold flash is one step bigger (the same four-point star, more sparks), so the perfect read stands out. OFF: Run 22's small flash", true)
	ParryWard.register_f2()  # Run 11 A3: PARRY AREA x1.5
	register_parry_look_f2()  # Run 11 A6: PARRY LOOK R11


static func parry_v10() -> bool:
	return F2Tunables.get_b(&"r10b_parry", true)


func parry_freeze_f() -> int:
	var v: int = roundi(F2Tunables.get_f(&"parry_freeze_f", float(PARRY_V10_FREEZE_F)))
	if not parry_v10() and v == PARRY_V10_FREEZE_F:
		v = 4  # PARRY V10 OFF: the Run 09 default (a value set on the row is still used)
	return clampi(v, 0, 12)


## Run 10 B5: ticks a parry press is kept while he cannot parry yet (a swing that may not be cancelled, a dash, a freeze).
func parry_buffer_f() -> int:
	return PARRY_BUFFER_F if parry_v10() else _buffer_f()


func late_freeze_f() -> int:
	return clampi(roundi(F2Tunables.get_f(&"parry_late_freeze_f", 2.0)), 0, 8)


func counter_frames() -> int:
	return maxi(1, roundi(F2Tunables.get_f(&"parry_counter_s", 0.4) * 60.0))


func riposte_mult_f() -> float:
	return maxf(1.0, F2Tunables.get_f(&"parry_riposte_mult", 2.0))


func free_swings() -> int:
	return maxi(0, roundi(F2Tunables.get_f(&"mana_free_swings", 3.0)))


func repeat_cost() -> float:
	return maxf(0.0, F2Tunables.get_f(&"mana_repeat_cost", 4.0) + SkillTree.mod(weapon, &"repeat_cost_add"))


func special_cost() -> float:
	return maxf(0.0, F2Tunables.get_f(&"mana_special_cost", 25.0) + SkillTree.mod(weapon, &"special_cost_add"))


func hit_refund() -> float:
	return maxf(0.0, F2Tunables.get_f(&"mana_hit_refund", 2.0) + SkillTree.mod(weapon, &"hit_refund_add"))


## The speed (0.3 .. 1.0) of a held swing that could not pay.
func empty_pace() -> float:
	return clampf(F2Tunables.get_f(&"mana_empty_speed", 60.0) / 100.0, 0.3, 1.0)


func _infinite() -> bool:
	return bool(options.get(&"infinite_mana", false))


func _mana_tick() -> void:
	mana_max = maxf(10.0, ManaMomentum.base_max() + SkillTree.mod(weapon, &"mana_max_add") + Inventory.stat(&"max_mana", 0.0))  # Run 12 D: Well Stones and cloaks
	momentum.tick()
	_since_spend += 1
	if _infinite():
		mana = mana_max
		return
	if ManaMomentum.scarce():  # Run 31 B: scarce mana's story numbers (no timed refill; a trickle standing still)
		mana = minf(mana_max, mana + momentum.story_regen_tick(_since_spend))
		return
	var wait_f: int = roundi(F2Tunables.get_f(&"mana_regen_delay", 0.8) * 60.0)
	if _since_spend >= wait_f:
		mana += (F2Tunables.get_f(&"mana_regen", 15.0) + Inventory.stat(&"mana_regen", 0.0)) / 60.0  # Run 12 D: cloaks
	mana = minf(mana_max, mana)


func can_afford(cost: float) -> bool:
	return _infinite() or mana >= cost


## Pays `cost` (the refill wait starts again). False = not enough, nothing paid.
func spend_mana(cost: float) -> bool:
	if not can_afford(cost):
		return false
	if cost > 0.0:
		_since_spend = 0
		if not _infinite():
			mana -= cost
		mana_spent += cost
	return true


func gain_mana(amount: float) -> void:
	if amount <= 0.0:
		return
	mana = minf(mana_max, mana + amount)
	mana_refunded += amount


## Run 11 A2 (contract 4, GG: "dashing should also use mana"): a dash costs DASH_COST_PCT % of the bar (F2 MANA > DASH COST). It does not restart
## the refill wait (a dash is movement: normal running and dashing never runs the bar dry; the refill keeps going at REFILL PER SECOND).
const DASH_COST_PCT: float = 8.0
var dashes_paid: int = 0  ## tests
var dashes_refused: int = 0


func dash_cost() -> float:
	return maxf(0.0, mana_max * F2Tunables.get_f(&"mana_dash_pct", DASH_COST_PCT) / 100.0)


## Hero.try_dash asks this before a dash starts. True = paid (or free: the row OFF, infinite mana); false = refused.
func pay_dash() -> bool:
	if _infinite():
		return true
	var c: float = dash_cost()
	if c <= 0.0:
		return true
	if momentum.take_free_dash():  # Run 13 E: a kill refilled the dash
		return true
	if mana >= c:
		mana -= c
		mana_spent += c
		dashes_paid += 1
		momentum.on_dash_paid(c)
		return true
	dashes_refused += 1
	refused += 1
	if hero != null and hero.is_inside_tree():
		Events.mana_refused.emit(hero.global_position)
		SoundCues.play_id(hero.get_tree(), &"mana_empty")  # soft: the magic fizzle, quiet and a little higher (data/sfx_map.json)
	return false


## A held repeat or a special that could not pay: the HUD bar flashes (Events.mana_refused) and the refill wait starts again.
func _refuse() -> void:
	refused += 1
	_since_spend = 0
	Events.mana_refused.emit(hero.global_position)


## Run 12 C4 (contract for lane D's HUD hint; GG: "can I tell my attack is slowing down?"): how close the held repeat is to running at the
## empty speed. 0 = CAST_WARN_CASTS or more paid casts left (or it costs nothing / infinite mana), rising as the pool drains, 1 = the next held
## cast cannot pay and runs slow. Counts the free swings left in the hold that is running. CastCue draws it at his hand.
const CAST_WARN_CASTS: float = 10.0  ## pass 1: 5 gave 0.75 s of warning; 10 gives the ring about 1.5 s before the slow cast


func cast_slow_frac() -> float:
	var cost: float = repeat_cost()
	if _infinite() or cost <= 0.0:
		return 0.0
	var left: float = floorf(mana / cost)
	if hold_swings > 0:
		left += float(maxi(0, free_swings() - hold_swings))
	return clampf(1.0 - left / CAST_WARN_CASTS, 0.0, 1.0)


var cast_cue: CastCue = null  ## Run 12 C4


func _add_cast_cue() -> void:
	if cast_cue != null or hero == null:
		return
	cast_cue = CastCue.new()
	cast_cue.name = "CastCue"
	cast_cue.combat = self
	hero.add_child(cast_cue)


## Called for a held swing (swing 2 and up of a hold). After the free swings it costs the repeat price; with too little mana it is
## refused, and the swing still comes out but at empty_pace() speed (the pool never locks you out).
func _repeat_toll() -> void:
	_next_pace = 1.0
	if hold_swings <= free_swings():
		return
	if spend_mana(repeat_cost()):
		return
	_refuse()
	empty_swings += 1
	_next_pace = empty_pace()


## Logs the move for the tests (which hand cast) and counts casts. Mana is not spent here any more: see _repeat_toll and _start_special.
func _note_cast(d: AttackData) -> AttackData:
	if d.mana_cost > 0 or (d.is_projectile() and not d.is_hold()):
		cast_log.append(d.id)
	if d.mana_cost > 0:
		casts += 1
	return d


# ------------------------------------------------------------------ the right-click special (Night 02 A2)
## The weapon's special (data/skills.json): needs its skill node, costs special_cost() mana and is refused (HUD flash) when the pool
## cannot pay. `launch`: dash = start a dash and cut (needs a free dash), up = the weapon's burst, direct = the move itself.
func _start_special() -> bool:
	_consume(&"attack_b")
	if _queued == &"attack_b":
		_queued = &""
	var def: Dictionary = SkillTree.special_def(weapon)
	if def.is_empty():
		return false
	# R63H begin
	if R63Hex.sealed() == &"special":
		special_refused.emit(&"locked")  # Run 63 H (B4): the Headmaster's hex seals the right click for 12 s (&"" outside his fight)
		return false
	# R63H end
	if not SkillTree.is_unlocked(def["id"]):
		special_refused.emit(&"locked")
		return false
	var air: bool = not hero.is_on_floor()
	var d: AttackData = attacks.get(def["attack"]) as AttackData
	if d == null:
		return false
	if air and attacks.has(StringName(String(def["attack"]) + "_air")):
		d = attacks[StringName(String(def["attack"]) + "_air")]
	# Run 06 C: the equipped RMB alternate (Loadout; AttackData.alt_of = this special's move) replaces the move and launches directly
	var alt: AttackData = Loadout.alt_attack(weapon) if Loadout.is_unlocked(&"rmb_alt", StringName("%s:%s" % [weapon, Loadout.rmb_of(weapon)]), hero) else null
	if alt != null and alt.alt_of != &"":
		d = AltFx.apply(alt)  # Run 06 B: the alternate's pixelfx look (F2 FX > ALT FX NEW)
		def = def.duplicate()
		def["launch"] = &"direct"
		if alt.id == &"arcanum_rune_pillar":
			d = SpecialAim.retarget(hero, resolve(d))  # Run 07 B: the Rune Pillar rises under the pointer
		elif alt.id == &"arcanum_starfall" and SkillNodes.has_mod(&"star_seek"):
			d = SpecialAim.to_pointer(hero, resolve(d))  # Run 10 C3 STAR SEEKER: the stars fall where the pointer is
	if d.is_hold():  # a charged special: the full-charge frame is the F2 row (the drawings hold their last one for 60 ticks)
		var cf: int = clampi(roundi(F2Tunables.get_f(&"charge_f", float(d.startup_f))), 12, 60)
		if cf != d.startup_f:
			d = d.duplicate() as AttackData
			d.startup_f = cf
			d.hold_f = cf - 1
			d.hold_min_f = mini(d.hold_min_f, cf - 1)
			for i: int in d.fx_event_frames.size():
				d.fx_event_frames[i] = cf - 1
	var cost: float = special_cost()
	if not can_afford(cost):
		_refuse()
		special_refused.emit(&"mana")
		return false
	var launch: StringName = def["launch"]
	var dashed: bool = false
	if launch == &"dash":
		if hero.state != &"dash":
			if hero.state == &"grapple" or not hero.begin_special_dash(hero.input.aim_facing()):
				if not _r61b_in_place():  # R61B: FEEL > R61 FEEL: no dash can start, the slash comes out where he is (OFF: false, as before)
					return false  # no dash to cut from (cooldown, no air dash left): nothing is paid
			else:
				dashed = true
	spend_mana(cost)
	specials += 1
	SoundCues.play(hero.get_tree(), StringName("special_" + String(weapon)))  # Night 02 S1: the cast sound of the school
	hold_swings = 0
	_next_pace = 1.0
	active_slot = &"a"
	_promote = Impact.SPECIAL
	_begin(d)
	_promote = &""
	if d.is_hold() or (runner.data != null and runner.data.is_hold()):  # Night 02 A4: the bow's plasma shot and the beam are charged: hold the right button, release fires. Run 07 B: the Charged Cleave's full-body twin is the held move (the alternate itself is not)
		_special_charge = true
		_draw_action = &"attack_b"
	if dashed:
		hero.after_special_dash()
	return true


## Run 10 C1: with F2 BOW LASER off, the bow's charge releases the Run 09 shots (full = plasma, partial = small plasma).
# R61B begin
var r61b_in_place: int = 0  ## tests and the N11 probe: dash slashes that came out in place
const R61B_IN_PLACE_STATES: Array[StringName] = [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"air", &"pogo", &"attack"]


## Run 61 B (N11, GG 1 Dec: "... no mana attacks when you ... jump quick"): the sword's special (the dash slash) needed a free dash (a charge,
## the cooldown, an air dash in the air) and, without one, did NOTHING: no refusal, no flash, no sound. With FEEL > R61 FEEL ON the same
## move comes out where he is (its own drawings, its arc the hitbox, move_mode free: nothing stops or slows him more than the move does)
## and the dash's charge, cooldown and air dash are left untouched. The grapple still refuses it. OFF: false (Run 60: nothing happens).
func _r61b_in_place() -> bool:
	if not R61Scope.feel() or not (hero.state in R61B_IN_PLACE_STATES):
		return false
	r61b_in_place += 1
	return true
# R61B end


func _laser_swap(d: AttackData, rid: StringName) -> StringName:
	if d.type != &"sagitta" or F2Tunables.get_b(&"r10_bow_laser", true):
		return rid
	var s: String = String(rid)
	if s.begins_with("sagitta_laser"):
		return StringName(s.replace("sagitta_laser", "sagitta_plasma"))
	if s == "sagitta_plasma" or s == "sagitta_plasma_air":
		return StringName(s.replace("sagitta_plasma", "sagitta_plasma_small"))
	return rid


## The runner waits on the full draw while this is true: only in the "hold to charge" bow mode (the default bow repeats quick shots).
## Run 11 A4 (GG plays on a trackpad and cannot hold right click while moving): with AUTO-FIRE AT FULL CHARGE a charged special charges by
## itself after the press (held or not) and fires the moment it is full.
func _hold_wanted() -> bool:
	if hero == null:
		return false
	if _special_charge and auto_charge():
		return runner.running and runner.data != null and runner.data.is_hold() and runner.frame < runner.data.hold_f
	return _charge_mode() and hero.input.held(_draw_action)


## Run 11 A4: the saved setting `auto_charge_fire` (lane D's Settings toggle; GameSettings) and the F2 SPECIALS > AUTO-FIRE AT FULL CHARGE row.
## Default ON. Either one OFF = hold to charge, release to fire (Run 10).
const AUTO_CHARGE_KEY: StringName = &"auto_charge_fire"


static func auto_charge() -> bool:
	if not F2Tunables.get_b(&"r11a_auto_charge", true):
		return false
	if GameSettings.DEFAULTS.has(AUTO_CHARGE_KEY):
		return bool(GameSettings.value(AUTO_CHARGE_KEY))
	return true


## Where a socket is: the strip's own socket, or (until the move's strip exists) a point in front of the chest.
func _socket(name: StringName) -> Vector2:
	var d: AttackData = runner.data
	if VIRTUAL_SOCKETS.has(name) and (d == null or d.sprite_anim == &"" or not hero.visual.has_anim(d.sprite_anim)):
		var v: Array = VIRTUAL_SOCKETS[name]
		var off: Vector2 = v[1] as Vector2
		return hero.visual.socket(v[0] as StringName) + Vector2(off.x * float(hero.facing), off.y)
	return hero.visual.socket(name)


## Run 03 A4: the damage multiplier handed to Projectile.spawn_hero with the weapon tier in it. spawn_hero rounds move damage x this, so at a tier
## above 1 it gets the whole-number result (with the carried remainder) turned back into a factor. Tier 1 = the move's own multiplier, untouched.
func _shot_mult(d: AttackData) -> float:
	runner.tier_mult = WeaponTiers.damage_mult(d.type)
	if d.damage <= 0 or is_equal_approx(runner.tier_mult, 1.0):
		return runner.damage_mult * R35Combat.weapon_mult(d)  # Run 35 C item 7: a tier-1 bow can win (R35 FAIR FIGHTS)
	return float(runner.tier_damage(d.damage, runner.damage_mult)) / float(d.damage) * R35Combat.weapon_mult(d)


## MoveRunner.projectile_cb: the shot leaves the release drawing's socket. Pooled, swept every tick, never parented to the hero.
func _fire(d: AttackData, origin: Vector2, face: int) -> void:
	if d.beam_len_px > 0.0:
		_fire_beam(d, origin, face)
		return
	var exact: bool = _exact_shot(d)
	if exact:
		d = d.duplicate() as AttackData
		d.projectile_angle_deg = Aim.move_angle(Aim.dir_from(hero, origin), face)  # Run 11 A1: the EXACT angle from this muzzle to the pointer
	var p: Projectile = Projectile.spawn_hero(hero.get_tree(), d, origin, face, hero, _shot_mult(d), _on_shot_hit)
	if p != null and exact:
		_straighten(p, d, face)
	if p != null and p.motion == null:
		p.set_trail_clip(true)  # Run 11 A1 (critic b1): the baked trail starts at the nock, never through his face
	if p != null and cast_cue != null:
		cast_cue.tint_shot(p, d)  # Run 12 C4: the bolts carry the warning too
	if p != null:
		var fd: Vector2 = Vector2(d.projectile_dir().x * float(face), d.projectile_dir().y)
		last_aim = {"weapon": d.type, "origin": origin, "dir": fd, "point": Aim.point(hero), "exact": exact}
		Events.aim_fired.emit(d.type, origin, fd)
	if p != null and d.type == &"sagitta":
		p.pierce_left += arrow_pierce()  # Run 09 A s2: Rope-Maker's Fletching
	if p != null:
		p.riposte = runner.damage_mult > 1.0
		_trim_shot(p)
	if p != null and vial_awake():  # the Open Vial: a shot is a crit too
		p.crit = true
		p.damage = maxi(p.damage + 1, roundi(float(p.damage) * Accessories.CRIT_MULT))
	if mods != null:
		mods.on_fire(d, p, origin, face, runner.damage_mult)
	shots += 1
	shot_log.append({"id": d.id, "x": snappedf(origin.x, 0.1), "y": snappedf(origin.y, 0.1), "frame": runner.frame})
	if d.recoil_px_s > 0.0 and not _recoil_used and not hero.is_on_floor():
		_recoil_used = true
		hero.velocity.y = -d.recoil_px_s  # the shot kicks the shooter up a little (once per airtime)
		hero.fast_falling = false


var last_aim: Dictionary = {}  ## Run 11 A1: {weapon, origin, dir, point, exact} of the last shot or beam (tests, the aim probe)


## Run 11 A1: a shot that follows the pointer exactly (F2 AIM > EXACT AIM): an aimed bow / magic shot with a mouse or stick aim. The key-only
## shots (down shot, backstep, fizzle) keep their drawn directions.
func _exact_shot(d: AttackData) -> bool:
	if d == null or not Aim.exact_on() or hero == null or not Aim.has_pointer(hero) or not _aim_pressed():
		return false
	if d.type != &"sagitta" and d.type != &"arcanum":
		return false
	return d.input_kind == &"attack" or d.input_kind == &"shot"


## Run 11 A1: the shot flies straight along its exact angle: no arrow drop, and the magic bolt's swoop only with F2 AIM > MAGIC BOLT STRAIGHT OFF
## (homing, the missiles and the chain keep their own motion: they start along the exact angle).
func _straighten(p: Projectile, d: AttackData, face: int) -> void:
	p.gravity = 0.0
	if p.motion != null and p.motion.mode == &"curve" and Aim.bolt_straight():
		p.motion = null
		p.vel = Vector2(d.projectile_dir().x * float(face), d.projectile_dir().y) * d.projectile_speed_px_f
		p._anim_key = ""
		p._refresh_sprite()


## Run 11 contract 1: the world point a weapon's shot leaves from THIS tick (Aim.origin): the bow hand while the bow is on screen, else the socket.
func aim_socket(name: StringName) -> Vector2:
	if hero == null or hero.visual == null:
		return Vector2.ZERO
	return _socket(name)


## Night 02 A4: px of one pre-rendered ray segment (assets arcanum_ray: a seamless 40 px piece of pixelfx arcane-beam at the 16 aims).
const BEAM_SEG_PX: float = 40.0
const BEAM_LEN_DEFAULT: float = 200.0  ## the old fixed beam; a short charge fires two thirds of it (AttackData.beam_len_px, the F2 row scales both)
const BEAM_TAB: String = "BEAM"
const BEAM_EDGE_PAD: float = 12.0  ## px past the screen edge the full beam is laid, so it always touches the edge of the picture
const BEAM_MIN_PX: float = 24.0
var last_beam: Dictionary = {}  ## {length, wall, edge, pieces: [{id, off}], end} of the last beam (tests, the reel)


static func register_beam_f2() -> void:
	F2Tunables.add_toggle(BEAM_TAB, &"a3_beam_full", "FULL-LENGTH BEAM", "ON: the beam goes to the first wall or the screen edge, whichever is closer. OFF: the old fixed length (WEAPONS: BEAM LENGTH)", true)
	F2Tunables.add_toggle(BEAM_TAB, &"a3_beam_exact", "EXACT TAIL PIECES", "ON: 40 px pieces, then a 20 and a 10 px piece, so the beam ends within 5 px of the wall. OFF: only 40 px pieces (the old look, up to 20 px over or short)", true)
	F2Tunables.add_number(BEAM_TAB, &"a3_beam_small", "SMALL BEAM SHARE", "a short charge fires this share of the full-length beam (1 = just as long)", 0.2, 1.0, 0.05, 0.65)
	# Run 07 B (GG, 9 Nov: "right click needs to be one long beam that covers the entire screen"): a tap fires the full-length beam too (the charge only adds damage), and the beam goes through walls to the screen edge
	F2Tunables.add_toggle(BEAM_TAB, &"r7b_beam_tap_full", "TAP FIRES FULL BEAM", "ON: a quick tap fires the same full-length beam (the charge only adds damage). OFF: a short charge is the SMALL BEAM SHARE of it", true)
	F2Tunables.add_toggle(BEAM_TAB, &"r7b_beam_walls", "BEAM STOPS AT WALLS", "OFF (default): the beam, and its damage, go through the room to the screen edge. ON: the first wall stops it (the Run 03 beam)", false)
	Juice.register_f2()  # Run 12 C3: SPAM NEVER SHAKES, IMPACT FRAMES (tab CAMERA)
	F2Tunables.add_toggle("FEEL", &"r12c_skill_key", "SKILL KEY", "ON (Run 12): G fires the class skill (Vortex, Skyfall, Arrow Storm; ground and air). OFF: G does nothing", true)
	F2Tunables.add_toggle("FEEL", &"r12c_dash_any", "DASH CANCELS ANY ATTACK", "ON (Run 12, GG: the freedom to do whatever you want): a dash cancels any normal attack at any tick. Specials, skills and the parry keep their own windows. OFF: each move's own dash window", true)
	F2Tunables.add_toggle("FEEL", &"r12c_dash_echo", "DASH SLASH ECHO", "ON (Run 12, GG: the dash slash is meh): every body the dash slash passes through is cut again 9 ticks later where it stands (+3, the arc back across it, its own freeze). OFF: one hit", true)
	F2Tunables.add_toggle("FEEL", &"r12c_slam_high", "SPIKE ONLY FROM HEIGHT", "ON (Run 12, GG: a huge spike from a down-air that barely touches the ground makes no sense): the earth spike comes only from a dive that dropped 72 px or more (a slam from height); a low down-air stays fast with no spike. OFF: any dive that lands spikes (Run 05)", true)
	F2Tunables.add_toggle(BEAM_TAB, &"r12c_beam_line", "ONE-LINE BEAM", "ON (Run 12, GG: the beam was little pieces / a flat slab): every beam is one continuous line drawn in whole pixels at its exact angle (white core, banded edges, a flicker at the hand, a burst at the end). OFF: the Run 10 pre-rendered pieces", true)
	F2Tunables.add_toggle(BEAM_TAB, &"r12c_beam_commit", "COMMITTED BEAMS", "ON (Run 12, GG: big moves commit): the beam and the charged laser keep the direction they were fired in and turn slowly toward the mouse, start a few px out from the hand, and he slows while they fire (dash cancels). OFF: the Run 11 sweep that follows the hand and the mouse", true)
	F2Tunables.add_toggle(BEAM_TAB, &"r11a_beam_sweep", "BEAMS SWEEP", "ON (Run 11, GG: a real long laser; the magic beam too short): the bow laser stays 0.75 s and the magic beam 0.6 s, both follow your hand and the mouse and hit again as they sweep. OFF: the Run 10 flashes (10 and 3 ticks)", true)


## Where the screen is in the world, from the camera when there is one (else a screen centred on the hero): the rect the beam stops at.
func _view_rect() -> Rect2:
	var size: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 640)), float(ProjectSettings.get_setting("display/window/size/viewport_height", 360)))
	var cam: Camera2D = hero.get_viewport().get_camera_2d() if hero.is_inside_tree() else null
	var centre: Vector2 = cam.get_screen_center_position() if cam != null else hero.global_position + InputSampler.CHEST
	return Rect2(centre - size * 0.5, size)


## Distance along `dir` from `o` to where the ray leaves `r` (the screen); at least BEAM_MIN_PX. Run 10: the shared Beam owns it.
static func rect_exit(o: Vector2, dir: Vector2, r: Rect2) -> float:
	return Beam.rect_exit(o, dir, r)


## The pieces that lay a magic beam of `length` px end to end (Run 10: Beam.pieces_for with the Arcanum 20 / 10 px pieces).
static func beam_pieces(base_id: StringName, length: float, exact: bool) -> Array[Dictionary]:
	return Beam.pieces_for(base_id, &"arcanum_ray_20", &"arcanum_ray_10", length, exact)


## The beam of a charged cast (AttackData.beam_len_px > 0): leaves `origin` along the LATCHED AIM (one of the 16 drawn aims, so the beam goes
## where the drawn hand points), as pre-rendered pieces laid end to end (zero-mixel: never rotated) plus an instant damage sweep that crosses
## the whole length in two ticks and hits every body on it once. Run 03 A3 (GG: "the beam cuts off, it must cover the full length of the
## screen, up to the first wall"): the length is the distance to the first wall or to the screen edge, whichever is closer (a short charge is a
## share of it); the tail is laid exactly; an end burst sits on the wall where it stops. F2 tab BEAM has the old fixed 200 px and the old whole-
## piece tail as switches. Returns the beam's end point (tests, the impact flash).
func _fire_beam(d: AttackData, origin: Vector2, face: int) -> Vector2:
	var tree: SceneTree = hero.get_tree()
	var elev: float = -90.0 + 12.0 * float(clampi(aim_index if aim_index >= 0 else 7, 0, 15))  # + up
	if not is_nan(_aim_snap):
		elev = _aim_snap  # Run 06 A: the beam goes where the drawn hand points (the aim snapped to 45 degrees at the press)
	elif aim_index < 0 and hero.wears_pl_body():
		elev = 0.0
	if d.type == &"sagitta":
		elev = -float(bow_shown_k()) * BOW_STEP_DEG  # Run 10 C1: the laser leaves along the drawn bow (its 32 angles), like the arrows
	var dir: Vector2 = Vector2(cos(deg_to_rad(elev)) * float(face), -sin(deg_to_rad(elev)))
	var exact: bool = _exact_shot(d)
	if exact:  # Run 11 A1: the beam / laser leaves the hand along the EXACT angle to the pointer (keys only: the drawn direction, as before)
		dir = Aim.dir_from(hero, origin)
	var spec: BeamSpec = _laser_spec(d) if d.type == &"sagitta" else _magic_beam_spec(d)
	if exact:
		spec.snap_rows = false
	if TierCarry.carrying(d.type):
		spec.carry_ramp = TierCarry.ramp_colors(d.type)  # Run 23 A: a beam of the 3 moves after a tier-up carries its colour
		TierCarry.beams += 1
	origin += dir.normalized() * beam_out_px(d)  # Run 12 C3 (GG: "the ball should come out further from the hand, so you can see the hand movement")
	if beam_sweep_on():
		_sweeping(spec, d, dir, exact)
	spec.view_rect = _view_rect()
	spec.attack = d
	spec.damage_mult = _shot_mult(d) * R35Combat.laser_mult(d)  # Run 35 C item 4: the bow's laser priced at the sword x1.2 (R35 FAIR FIGHTS)
	spec.hit_cb = _on_shot_hit
	var b: Beam = Beam.fire(hero, origin, dir, spec)
	last_aim = {"weapon": d.type, "origin": origin, "dir": b.dir, "point": Aim.point(hero), "exact": exact, "beam": true}
	Events.aim_fired.emit(d.type, origin, b.dir)
	last_beam = {"length": snappedf(b.length, 0.1), "wall": b.wall, "edge": snappedf(b.edge, 0.1), "pieces": b.pieces, "end": b.end_point, "aim": aim_index, "id": d.id, "look": spec.look_id}
	last_beam_node = b
	var p: Projectile = b.sweep
	if p != null:
		p.riposte = runner.damage_mult > 1.0
		_trim_shot(p)
		p.ignore_world = spec.through_walls  # Run 07 B: the magic damage goes through the room as far as the picture does
	if p != null and vial_awake():
		p.crit = true
		p.damage = maxi(p.damage + 1, roundi(float(p.damage) * Accessories.CRIT_MULT))
	shots += 1
	shot_log.append({"id": d.id, "x": snappedf(origin.x, 0.1), "y": snappedf(origin.y, 0.1), "frame": runner.frame, "beam": snappedf(b.length, 0.1)})
	return b.end_point


var last_beam_node: Beam = null  ## Run 10: the last Beam fired (tests)


## Run 11 A4 (GG: the bow's right click "must be a real long laser, not one that ends early"; the mage's first right click "feels too short"):
## both beams STAY and SWEEP. The bow laser lasts LASER_SWEEP_F ticks, the magic beam MAGIC_SWEEP_F; each follows the hand and the pointer
## (laid again every 3 ticks) and hits again every *_EVERY_F ticks for *_SWEEP_DMG. F2 BEAM > BEAMS SWEEP OFF = the Run 10 flashes (10 / 3 ticks).
const LASER_SWEEP_F: int = 45
const LASER_SWEEP_EVERY_F: int = 9
const LASER_SWEEP_DMG: int = 5
const LASER_SWEEP_LINGER_F: int = 80  ## SEARING LASER (skill node): it stays longer still
const MAGIC_SWEEP_F: int = 36
const MAGIC_SWEEP_EVERY_F: int = 12
const MAGIC_SWEEP_DMG: int = 6


var _beam_move_id: StringName = &""


## MoveRunner.linger_cb: the move that fired the sweeping beam holds its release drawing while the beam is out (the critic, b1: at the end of the
## laser he stood in idle and the beam came out of his chest).
func _beam_lingers() -> bool:
	var b: Beam = last_beam_node
	if b == null or not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or not b.spec.aim_cb.is_valid():
		return false
	return runner.data != null and runner.data.id == _beam_move_id and b.ticks < b.spec.life_f - 1


static func beam_sweep_on() -> bool:
	return F2Tunables.get_b(&"r11a_beam_sweep", true)


## Run 12 C3 (GG: "big moves should commit, the finger-gun pose"; lock changed: big committed moves may slow him while they fire, dash cancels):
## the beam and the charged laser hold the direction they were fired in and turn toward the pointer at most *_TURN_DEG_F degrees per tick, and
## he moves at COMMIT_SLOW of his speed while one is out. F2 BEAM > COMMITTED BEAMS OFF = the Run 11 sweep (follows the hand and the mouse at once).
const LASER_TURN_DEG_F: float = 0.9
const MAGIC_TURN_DEG_F: float = 1.4
const MAGIC_BEAM_POWER_FULL: float = 0.9
const MAGIC_BEAM_POWER_TAP: float = 0.45
const COMMIT_SLOW_GROUND: float = 0.35
const COMMIT_SLOW_AIR: float = 0.6
const COMMIT_EASE_F: int = 6
const BEAM_OUT_PX_MAGIC: float = 7.0  ## the beam starts this far out from the hand along its aim (the hand-sign shows)
const BEAM_OUT_PX_LASER: float = 5.0


## Run 12 (lane A's chaining probe: attack -> dash was the one dead window, 10 ticks; GG: "the freedom to really do whatever you want"): a dash
## cancels any NORMAL attack at any tick (runner.exit: hitbox off, FX stopped). Specials, skills and the parry keep their own windows; the sword's
## attack-to-attack pace is untouched. F2 FEEL > DASH CANCELS ANY ATTACK OFF = the move's own dash_cancel_from_f.
static func dash_frees(d: AttackData) -> bool:
	if d == null or not F2Tunables.get_b(&"r12c_dash_any", true):
		return false
	if d.is_parry() or d.alt_of != &"" or d.beam_len_px > 0.0 or HeroSkills.POSES.has(d.id):
		return false
	return d.input_kind == &"attack" or d.input_kind == &"up_attack" or d.input_kind == &"down_attack"


static func committed_on() -> bool:
	return F2Tunables.get_b(&"r12c_beam_commit", true)


static func beam_out_px(d: AttackData) -> float:
	if not committed_on():
		return 0.0
	return BEAM_OUT_PX_LASER if d.type == &"sagitta" else BEAM_OUT_PX_MAGIC


## `from` turned toward `to` by at most `max_rad` (both unit vectors).
static func turn_toward(from: Vector2, to: Vector2, max_rad: float) -> Vector2:
	var f: Vector2 = from.normalized()
	var t: Vector2 = to.normalized()
	var ang: float = f.angle_to(t)
	if absf(ang) <= max_rad:
		return t
	return f.rotated(signf(ang) * max_rad)


## True while a committed beam of his is out (the slow applies; tests).
func beam_committing() -> bool:
	return committed_on() and _beam_lingers()


## After the free move: while a committed beam is out he moves at COMMIT_SLOW of his speed (eased, never a wall). Dash ends the beam (the pose ends).
func _commit_slow_tick(on_floor: bool) -> void:
	if not beam_committing():
		return
	var run: float = hero.tuning.run_speed_px_s
	var k: float = clampf(float(last_beam_node.ticks) / float(COMMIT_EASE_F), 0.0, 1.0)  # the cap comes down over COMMIT_EASE_F ticks (no wall)
	var cap: float = lerpf(maxf(run, absf(hero.velocity.x)), run * (COMMIT_SLOW_GROUND if on_floor else COMMIT_SLOW_AIR), k)
	hero.velocity.x = clampf(hero.velocity.x, -cap, cap)  # a hard cap: an ease alone loses to his run acceleration every tick


func _sweeping(spec: BeamSpec, d: AttackData, first_dir: Vector2, follow_pointer: bool) -> void:
	var laser: bool = d.type == &"sagitta"
	spec.life_f = (LASER_SWEEP_LINGER_F if SkillNodes.has_mod(&"laser_linger") else LASER_SWEEP_F) if laser else MAGIC_SWEEP_F
	spec.hit_every_f = LASER_SWEEP_EVERY_F if laser else MAGIC_SWEEP_EVERY_F
	spec.sweep_damage = LASER_SWEEP_DMG if laser else MAGIC_SWEEP_DMG  # x the tier (the sweep's damage_mult), like the first hit
	spec.relay_every_f = 3
	var sock: StringName = d.projectile_socket if d.projectile_socket != &"" else Aim.socket_of(d.type)
	var keep: Array[Vector2] = [first_dir.normalized()]  # boxed: the lambda turns it tick by tick
	_beam_move_id = d.id
	var commit: bool = committed_on()
	spec.turn_deg_f = (LASER_TURN_DEG_F if laser else MAGIC_TURN_DEG_F) if commit else 0.0
	var out_px: float = beam_out_px(d)
	spec.aim_cb = func() -> Array:
		if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
			return []
		if not runner.running or runner.data == null or runner.data.id != d.id:
			return []  # the pose ended (a dash, a new move, a hit): the beam ends with it, never out of his chest
		var o: Vector2 = aim_socket(sock)
		var want: Vector2 = Aim.dir_from(hero, o) if follow_pointer and Aim.has_pointer(hero) else keep[0]
		if commit:  # Run 12 C3: the beam is committed: it turns toward the pointer slowly, never snaps with the hand
			keep[0] = turn_toward(keep[0], want, deg_to_rad(spec.turn_deg_f))  # Beam asks every tick (it lays again every relay_every_f)
			want = keep[0]
		return [o + want.normalized() * out_px, want]


## The magic beam's rules, unchanged since Run 07 (F2 tab BEAM): to the screen edge (a short charge a share of it, unless a tap fires the full
## beam) or the old fixed length; through walls unless BEAM STOPS AT WALLS; the end burst on a wall, or at the end of the old fixed beam.
func _magic_beam_spec(d: AttackData) -> BeamSpec:
	var s: BeamSpec = BeamSpec.new()
	var full: bool = F2Tunables.get_b(&"a3_beam_full", true)
	s.look_id = d.projectile_id
	s.piece20_id = &"arcanum_ray_20"
	s.piece10_id = &"arcanum_ray_10"
	s.head_id = &"arcanum_ray_source"
	s.tail_id = &"arcanum_ray_end"
	s.tail_at_edge = not full
	s.exact_tail = F2Tunables.get_b(&"a3_beam_exact", true)
	s.edge_pad = BEAM_EDGE_PAD
	if full:
		s.len_share = 1.0 if d.beam_len_px >= BEAM_LEN_DEFAULT - 1.0 or F2Tunables.get_b(&"r7b_beam_tap_full", true) else F2Tunables.get_f(&"a3_beam_small", 0.65)  # Run 07 B: a tap is the full beam
	else:
		s.max_len_px = d.beam_len_px * F2Tunables.get_f(&"beam_len_px", BEAM_LEN_DEFAULT) / BEAM_LEN_DEFAULT
	s.through_walls = full and not F2Tunables.get_b(&"r7b_beam_walls", false)  # Run 07 B: one long beam to the screen edge, walls do not stop it
	s.width_px = roundi(d.projectile_half * 2.0)
	s.life_f = 3
	s.light_color = _ramp_light("arcanum")
	s.line_ramp = "arcanum"  # Run 12 C1: one drawn line in the magic's ramp
	s.line_halves = BeamLine.HALVES_MAGIC
	s.power = MAGIC_BEAM_POWER_FULL if d.beam_len_px >= BEAM_LEN_DEFAULT - 1.0 else MAGIC_BEAM_POWER_TAP  # Run 12 C3: a charged beam shakes + impact frame; a tap does not
	s.shake_px = 2
	s.shake_f = 7
	s.light_energy = 1.0
	s.light_radius_px = 40
	return s


## Run 10 C1 (GG: "if you fully charge it the shot needs to turn into a laser beam"): the bow laser. To the first wall or the screen edge, pierces
## every enemy once, the biggest hit-stop, a small shake, a teal light. Its look is data/beams.json "bow_laser" (rule 5 pick).
func _laser_spec(d: AttackData) -> BeamSpec:
	var s: BeamSpec = BeamSpec.new()
	var look: Dictionary = beam_look(&"bow_laser")
	s.look_id = StringName(look.get("look", d.projectile_id))
	s.piece20_id = StringName(look.get("piece20", ""))
	s.piece10_id = StringName(look.get("piece10", ""))
	s.head_id = StringName(look.get("head", ""))
	s.tail_id = StringName(look.get("tail", ""))
	s.head_offset_px = float(look.get("head_offset_px", 8.0))
	s.exact_tail = true
	s.snap_rows = true
	s.edge_pad = BEAM_EDGE_PAD
	s.max_len_px = d.beam_len_px * laser_len_mult() if d.beam_len_px > 1.0 and d.beam_len_px < 900.0 else 0.0
	s.through_walls = false
	s.width_px = roundi(d.projectile_half * 2.0)
	s.life_f = LASER_LIFE_F
	if SkillNodes.has_mod(&"laser_linger"):  # Run 10 C3 SEARING LASER: it stays and burns again
		s.life_f = LASER_LINGER_F
		s.hit_every_f = LASER_LINGER_EVERY_F
	s.shake_px = 2
	s.shake_f = 6
	s.light_color = _ramp_light("sagitta")
	s.line_ramp = "sagitta"  # Run 12 C1: the lance (fx pick 41 in spirit): white core, teal bands, one drawn line
	s.line_halves = BeamLine.HALVES_LANCE
	s.power = 1.0  # Run 12 C3: the full-charge laser is the bow's biggest release: shake + a 3-tick impact frame
	s.light_energy = 1.2
	s.light_radius_px = 48
	s.sfx_layer = &"bow_laser"  # lane D's layer event (silent until it has files); the locked release sound plays from the move's own events
	return s


## A glow colour from the owner's ramp (art/palette.json, its 3rd step): no school colour is written into code.
static func _ramp_light(ramp_name: String) -> Color:
	var rp: Array[Color] = PaperDoll.ramp(ramp_name)
	return rp[mini(2, rp.size() - 1)] if not rp.is_empty() else Color.WHITE


const LASER_LIFE_F: int = 10
const LASER_LINGER_F: int = 40
const LASER_LINGER_EVERY_F: int = 13
const BEAMS_PATH: String = "res://data/beams.json"
static var _beams: Dictionary = {}


## data/beams.json: the look of each beam (the lead swaps the pick there).
static func beam_look(id: StringName) -> Dictionary:
	if _beams.is_empty() and FileAccess.file_exists(BEAMS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BEAMS_PATH))
		if parsed is Dictionary:
			_beams = parsed
	return (_beams.get(String(id), {}) as Dictionary) if _beams.get(String(id), null) is Dictionary else {}


## The laser's length factor (skill node LONG LASER: to the screen edge instead of 200 px; 1 = as the data says).
func laser_len_mult() -> float:
	return 1.0


## Run 09 (lane C's sound map, lead): hit_crit plays where a crit lands (the heavy hit 3, the Open Vial's crits, a crit arrow or bolt).
var crit_sounds: int = 0  ## crit sounds played (tests)
var bow_draw_sounds: int = 0  ## bow_draw sounds played (tests)


func _crit_sound(info: HitInfo) -> void:
	if info != null and info.crit and hero != null and hero.is_inside_tree():
		crit_sounds += 1
		if not (weapon == &"ferrum" and SwordSfx.play(hero.get_tree(), &"hit_crit")):  # Run 11 A5: the sword's crit has its own new sound
			SoundCues.play_id(hero.get_tree(), &"hit_crit")


func _on_shot_hit(info: HitInfo, _victim: Hurtbox, _point: Vector2) -> void:
	last_hit = info
	if mods != null:
		mods.on_hit(info, _victim)
	_crit_sound(info)
	_pay_hit(_victim)
	hero.refresh_on_hit()
	if info.riposte:
		_riposte_accent(info.contact)  # an arrow or a bolt loosed inside the riposte window spends it, like a melee hit does
		riposte_hits += 1
		riposte_until = -1
		riposte_mult = 1.0


# ------------------------------------------------------------------ pogo, hits, parry
## The counter hit lands: a gold spark at the contact (gold means parry; the school's own impact still plays under it).
func _riposte_accent(at: Vector2) -> void:
	riposte_accents += 1
	FxSpawner.spawn_in(hero.get_tree(), &"riposte_spark", at, hero.facing, 0.0)



func _pogo(r: Rect2) -> bool:
	if hero.pogo_probe(r):
		hero.bounce(hero.tuning.pogo_speed)
		momentum.on_bounce()
		return true
	return false


## Run 13 E: what a landed hit pays. MOMENTUM REWARDS OFF = the flat refund on anything (Run 12).
func _pay_hit(victim: Hurtbox) -> void:
	if ManaMomentum.on():
		momentum.on_hit(victim, hit_refund())
	else:
		gain_mana(hit_refund())


## Run 13 E: a sword down-air that lands on a real foe bounces him, as it does off a dummy (GG: "a down-air can bounce"). Dummies bounce through
## the pogo probe already; the worm has its own lit pads and keeps them.
func _bounce_off_foe(info: HitInfo, victim: Hurtbox) -> void:
	if not ManaMomentum.bounce_on_foes() or info.data == null or not info.data.pogo or runner.bounced or hero.is_on_floor() or victim == null:
		return
	var actor: Node = victim.actor
	if ManaMomentum.is_dummy(actor) or actor.has_method(&"on_pad_pogo") or not (actor.is_in_group(&"enemies") or actor.is_in_group(&"bosses")):
		return
	runner.bounced = true
	hero.bounce(hero.tuning.pogo_speed)
	runner.pogo_bounced.emit()
	momentum.on_bounce()


func _on_enemy_died(enemy: Node2D, _pos: Vector2, _ichor: int) -> void:
	if hero != null and momentum != null:
		momentum.on_enemy_died(enemy)


func _tick_map(anim: StringName) -> PackedInt32Array:
	var a: Variant = (hero.visual.meta.get("animations", {}) as Dictionary).get(String(anim))
	if a is Dictionary and (a as Dictionary).has("tick_to_frame"):
		return PackedInt32Array((a as Dictionary)["tick_to_frame"] as Array)
	return PackedInt32Array()


func _on_hit_landed(info: HitInfo, _victim: Hurtbox, _point: Vector2) -> void:
	last_hit = info
	if mods != null:
		mods.on_hit(info, _victim)
	_crit_sound(info)
	_pay_hit(_victim)
	_bounce_off_foe(info, _victim)
	hero.refresh_on_hit()
	if info.riposte:
		_riposte_accent(info.contact)
		riposte_hits += 1
		riposte_until = -1
		riposte_mult = 1.0
	if info.data != null and String(info.data.id).begins_with("ferrum_dash_slash") and _victim != null and dash_echo_on():
		_dash_echo(_victim, info)


## Run 12 C7 (GG: the dash slash is still "meh"): Hollow Knight's dash slash lands twice, the pass and the cut catching up. Here every body the
## dash slash passes through is cut AGAIN DASH_ECHO_F ticks later where it stands: DASH_ECHO_DMG more, the arc flipped across it, its own
## freeze, and (as a right-click special) a shake. He is already past: the echo never holds him. F2 FEEL > DASH SLASH ECHO OFF = one hit.
const DASH_ECHO_F: int = 9
const DASH_ECHO_DMG: int = 3
var dash_echoes: int = 0  ## tests


var _dash_fx_left: int = 0


## An effect that belongs to a body moves with it.
func _ride(s: AnimatedSprite2D, victim: Hurtbox) -> void:
	if s != null and victim != null and victim.actor is Node2D and is_instance_valid(victim.actor):
		s.reparent(victim.actor)


## Critic b2: the rings, radial lines and dither of the dash slash's hit sat on him as he passed through them: for the swing and a moment after, effects near
## him draw behind him.
func _dash_fx_behind() -> void:
	if runner.running and runner.data != null and String(runner.data.id).begins_with("ferrum_dash_slash"):
		_dash_fx_left = 26
	if _dash_fx_left <= 0 or not hero.is_inside_tree():
		return
	_dash_fx_left -= 1
	for c: Node in FxSpawner.fx_root(hero.get_tree()).get_children():
		if c is AnimatedSprite2D and (c as Node2D).global_position.distance_to(hero.global_position) < 96.0:
			(c as AnimatedSprite2D).z_index = -1


static func dash_echo_on() -> bool:
	return F2Tunables.get_b(&"r12c_dash_echo", true)


func _dash_echo(victim: Hurtbox, first: HitInfo) -> void:
	var tree: SceneTree = hero.get_tree()
	var special: bool = first.tier == Impact.SPECIAL
	var d: AttackData = first.data
	var face: int = hero.facing
	await tree.create_timer(float(DASH_ECHO_F) / 60.0, true, true).timeout
	if not is_instance_valid(victim) or not victim.is_inside_tree() or not victim.enabled or hero == null or not is_instance_valid(hero):
		return
	var at: Vector2 = victim.global_rect().get_center()
	var info: HitInfo = HitInfo.from_attack(d, hero, face, at, 0, &"hero")
	info.damage = DASH_ECHO_DMG
	info.contact = at.round()
	info.knockback = Vector2(float(face) * 120.0, -80.0)
	Impact.prepare(info, d, hero.tuning, float(DASH_ECHO_DMG), Impact.SPECIAL if special else &"")
	if not victim.receive(info):
		return
	dash_echoes += 1
	Impact.land(tree, info, victim, null, false)
	_ride(FxSpawner.spawn_in(tree, d.fx_id if d.fx_id != &"" else &"hit_spark", at, -face, 0.0), victim)  # the cut, back across it
	if special and FxSpawner.has_fx(Impact.BURST_FX):
		_ride(FxSpawner.spawn_in(tree, Impact.BURST_FX, at, -face, 0.0), victim)  # the burst: on the target, by now he is past it
	Impact.play_hit(tree, info, d)
	Events.hit_landed.emit(hero, victim.actor, at, DASH_ECHO_DMG)


## Everything that hurts the hero arrives here (melee, projectiles). Night 02 A3 (parry v2): a guard (the parry move) stops a GOLD blow
## (info.parryable) on the frame it lands: inside the PERFECT window (the first parry_perfect_f frames) it is a perfect parry (full freeze,
## reflect, the catch + a counter window), inside the LATE window (the frames after it) it only blocks half the damage and gives no counter.
## A RED blow (info.kind == &"red") is never stopped, whatever the window: dodge it. Anything else goes to hero.take_hit (i-frames).
func _on_hero_hit(info: HitInfo) -> bool:
	if info.parryable and info.kind != &"red" and not _parry_done:
		var g: StringName = guard_window()
		if g == &"perfect":
			_parry_perfect(info)
			return true
		if g == &"late":
			_parry_late(info)
			return true
		if hero.parry_ward.hold(hero, info):
			return true  # Run 10 B5 (lane B): the late grace: the shot hangs GRACE_F ticks for a parry pressed just too late
	var took: bool = hero.take_hit(info.damage, info.source_pos, info.knockback)
	if took:
		damage_taken_log.append(info.damage)
	return took


## &"perfect", &"late" or &"" (no guard up, or its active frames are over): where the running parry move is right now.
func guard_window() -> StringName:
	if not (runner.running and runner.data != null and runner.data.is_parry()) or not runner.in_active():
		return &""
	return &"perfect" if runner.frame < runner.data.parry_perfect_f + R38Nodes.parry_bonus() else &"late"  # Run 38 U: the PARRY node (+2 ticks once bought)


## The perfect parry: per-entity freeze on both sides (F2 PERFECT FREEZE), the gold flash and sound from the move, a gold shot goes back,
## Events.parried(hero, hit, true), then the catch move (contact drawing, riposte-ready follow-through) and the counter window opens.
func _parry_perfect(info: HitInfo) -> void:
	_parry_done = true
	parries += 1
	perfect_parries += 1
	var p: AttackData = runner.data
	var freeze: int = parry_freeze_f()
	info.contact = parry_flash_point(info.contact)  # Run 11 A6: the flash sits on the blade in front of him, never over his body
	# _tip_spark(): critic b2 asked a 2-3 tick spark at the blade tip; the sprite outlived its 3 ticks in captures (it stayed ~20 ticks), so it is off until fixed
	runner.parry_success(info, hero.global_position)  # flash at the contact point, the gold stem, the attacker's freeze (p.parry_hitstop_f)
	SoundCues.play(hero.get_tree(), &"parry_gold")  # Night 02 S1: the bright crack and glass sting on top of the clink
	hero.add_hitstop(freeze)  # the hero freezes too, on the ground as well (the one move that does, GG note 6)
	var shake: Vector2i = Impact.shake(Impact.PARRY, freeze) if Impact.enabled() else Vector2i(1, freeze + 2)  # Run 04B B1: the parry tier shakes 2 px
	if shake.x > 0:
		Events.camera_shake.emit(shake.x, shake.y)
	riposte_until = hero.tick + counter_frames()
	riposte_mult = riposte_mult_f()
	if parry_v10():
		_parry_success_look()
	if info.projectile != null and info.projectile.has_method(&"on_parried"):
		_parried_shot(info, true)
	elif info.attacker != null and info.attacker.has_method(&"on_parried"):
		info.attacker.call(&"on_parried", hero)
	if parry_v10():
		_cut_parry_tail()
	momentum.on_parry(info, true)  # Run 13 E
	parried.emit(info)
	Events.parried.emit(hero, info, true)
	var catch: AttackData = attacks.get(p.parry_catch_id) as AttackData
	if catch != null:
		_begin(catch)  # the catch drawing is up this very tick and holds through the freeze; the move is the follow-through
	else:
		_parry_done = true  # no catch move (old data): the guard just ends next tick


## Run 10 B5: the perfect parry's moment, on top of the gold four-point flash the move already plays AT THE CATCH POINT (pick 04; with the parry
## box that point is up to 40 px in front of him). Lead, 10 Nov: no wall of flame, nothing over him. Candidates (`-- --parry_look=a|b|c`):
##   a  a 1 px gold rim just OUTSIDE his silhouette for 3 ticks (never a fill)
##   b  a + a 1 px gold line on the floor running out both ways from his feet, 10 ticks
##   c  b + short spark ticks (<= 8 px) rising at the line's two running ends, 12 ticks
const PARRY_LOOK_DEFAULT: StringName = &"b"
var nova_spawned: int = 0  ## success looks played (tests; the name stays from the first draft)


static func parry_look() -> StringName:
	var a: Dictionary[String, String] = Bridge.cmdline()
	return StringName(a["parry_look"]) if a.has("parry_look") else PARRY_LOOK_DEFAULT


func _parry_success_look() -> void:
	nova_spawned += 1
	var k: StringName = parry_look()
	var r11: bool = true  # lead b2: no gold rim round him; the flash on the blade + the floor line
	if hero.trail != null and not r11:
		var before: int = hero.trail.images.size()
		hero.trail.spawn_body_ghosts(Vector2.ZERO, [Color("ffc890"), Color("e08a14"), Color("bf5700")], 3)  # Run 13 (gold audit): amber
		for i: int in range(before, hero.trail.images.size()):
			var m: ShaderMaterial = hero.trail.images[i].material as ShaderMaterial
			if m != null:
				m.set_shader_parameter(&"rim", true)
	if k == &"a":
		return
	var layer: Node = hero.trail.effects_layer() if hero.trail != null else null
	if layer != null:
		var line: ParryLine = ParryLine.new()
		layer.add_child(line)
		line.setup(hero.global_position, 12 if k == &"c" else 10, k == &"c")


## Run 11 A6 (GG: the sword parry "execution is very poor", a tall gold column): the catch flash goes where the blades meet, in front of
## him: the contact point when it is at least PARRY_FLASH_MIN_X px in front of his centre, else the guard blade's middle (or a point
## PARRY_FLASH_X px in front at chest height). The flash (84 x 66 px) then covers at most a sliver of his body.
const PARRY_R11_CLIP: StringName = &"parry_ferrum_r11"
const BOW_PARRY_CLIP: StringName = &"bow_parry"
const PARRY_R11_FLASH: StringName = &"parry_flash_r11"
## Run 23 A (leftover 5): the same calamity/parry-flash recipe one step bigger (scale 0.28 -> 0.44, 8 -> 12 sparks, cell 22x24 -> 28x24),
## picked by eye from 3 (proofs/r23/a/fx_pick/parry_ichor.png). Gold only on the parry, as before. F2 PARRY > R23 PERFECT FLASH BIGGER.
const PARRY_R23_FLASH: StringName = &"parry_flash_r23"
const R23_PARRY_ROW: StringName = &"r23a_parry_bigger"
const PARRY_R11_FLASH_F: int = 8  ## ticks the small catch flash lives (its sparks fade after it)
const PARRY_FLASH_MIN_X: float = 32.0
const PARRY_FLASH_X: float = 36.0


func parry_flash_point(contact: Vector2) -> Vector2:
	var hx: float = hero.global_position.x
	var f: float = float(hero.facing)
	if contact != Vector2.ZERO and (contact.x - hx) * f >= PARRY_FLASH_MIN_X:
		return contact
	if aimed_reflect_on():  # Run 12 C2 (critic b1: a star hung 25 px off in the air): on the blade itself, on the bow or the casting hand
		return _socket(&"weapon_tip" if weapon == &"ferrum" else Aim.socket_of(weapon)).round()
	var y: float = hero.global_position.y - 30.0
	if contact != Vector2.ZERO:
		y = clampf(contact.y, hero.global_position.y - 44.0, hero.global_position.y - 14.0)
	return Vector2(hx + f * PARRY_FLASH_X, y).round()


const PARRY_REFLECT_SPEED: float = 7.0  ## px/tick a parried shot flies back at (critic b2)
const TIP_SPARK_F: int = 3
var tip_sparks: int = 0  ## tests


## Critic b2: a 2-3 tick spark at the blade tip on a sword catch (the small catch flash, cut after TIP_SPARK_F ticks).
func _tip_spark() -> void:
	if weapon != &"ferrum" or hero == null or not hero.is_inside_tree() or not FxSpawner.has_fx(PARRY_R11_FLASH):
		return
	var tree: SceneTree = hero.get_tree()
	var s: AnimatedSprite2D = FxSpawner.spawn_in(tree, PARRY_R11_FLASH, _socket(&"weapon_tip"), hero.facing, 0.0)
	if s == null:
		return
	tip_sparks += 1
	s.set_meta(&"tail_cut", true)
	tree.create_timer(float(TIP_SPARK_F) / 60.0, false, true).timeout.connect(s.queue_free)


## Lead b2 (momentum rule): after a catch he holds the riposte-ready guard; any input (move, jump, attack, special, dash) ends that hold at
## once and the press goes through (the attack is buffered: the riposte comes out the next tick). Not during the catch's freeze (frame < 2).
func _catch_input_cancels() -> bool:
	var d: AttackData = runner.data
	if d == null or not String(d.id).ends_with("_parry_catch") or runner.frame < 2:
		return false
	var inp: InputSampler = hero.input
	# R54 begin
	if R54Move.parry_ends_catch(inp, parry_buffer_f()):
		return true  # Run 54 M (BUGS M6): F ends the riposte-ready hold too, so the next gold blow can be guarded (F was the one input that could not)
	# R54 end
	return absf(inp.move_x) > 0.3 or inp.buffered(&"jump", 2) or inp.buffered(&"attack_a", 2) or inp.buffered(&"attack_b", 2) \
			or inp.dash_request(2, hero.facing) != 0


static func register_parry_look_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


## Run 10 B5 (critic b2): the parry flash and the brooch sheets run on for about 40 ticks (a crosshair ring, crescents, ~30 specks over
## 80 px): louder than a parry. Every one of them spawned by this parry is ended PARRY_TAIL_F ticks after it began.
const PARRY_TAIL_F: int = 12
const PARRY_TAIL_IDS: Array[String] = ["parry_flash", "brooch_glint", "brooch_ricochet"]


func _cut_parry_tail() -> void:
	var tree: SceneTree = hero.get_tree()
	for c: Node in FxSpawner.fx_root(tree).get_children():
		if not (c is AnimatedSprite2D) or c.has_meta(&"tail_cut"):
			continue
		var n: String = String(c.name)
		if n.begins_with(String(PARRY_R11_FLASH)):  # Run 11 A6: the small catch flash lives PARRY_R11_FLASH_F ticks
			c.set_meta(&"tail_cut", true)
			(c as CanvasItem).material = LightRoom.emissive_material()  # Run 12 C2: gold, never greyed by the room
			tree.create_timer(float(PARRY_R11_FLASH_F) / 60.0, false, true).timeout.connect(c.queue_free)
			continue
		for prefix: String in PARRY_TAIL_IDS:
			if n.begins_with(prefix):
				c.set_meta(&"tail_cut", true)
				tree.create_timer(float(PARRY_TAIL_F) / 60.0, false, true).timeout.connect(c.queue_free)
				break


## The late parry: half the damage (the fraction is kept: two one-point blows cost one point), a short freeze, a steel spark, no counter,
## no reflect (the shot is destroyed). The guard ends.
func _parry_late(info: HitInfo) -> void:
	_parry_done = true
	parries += 1
	late_parries += 1
	var tree: SceneTree = hero.get_tree()
	var at: Vector2 = info.contact if info.contact != Vector2.ZERO else hero.global_position + Vector2(float(hero.facing) * 10.0, -26.0)
	FxSpawner.spawn_in(tree, &"hit_impact_steel", at, hero.facing, 0.0)
	SoundCues.play(tree, &"parry_late")  # the block chip (F2 SOUND > LATE PARRY)
	var f: int = late_freeze_f()
	hero.add_hitstop(f)
	if info.attacker is Actor:
		(info.attacker as Actor).add_hitstop(f)
	var share: float = clampf(F2Tunables.get_f(&"parry_late_block", 50.0) / 100.0, 0.0, 1.0)
	var lost: int = hero.guard_chip(float(info.damage) * (1.0 - share), info.source_pos)
	if lost > 0:
		damage_taken_log.append(lost)
	if info.projectile != null and info.projectile.has_method(&"block"):
		info.projectile.call(&"block", hero)
	momentum.on_parry(info, false)  # Run 13 E
	parried.emit(info)
	Events.parried.emit(hero, info, false)


## Run 12 C2 (GG: "the shot you send back flies in the direction you're aiming, and much faster"): a parried shot leaves toward the aim
## (the mouse / stick point, else the keys or the facing) at REFLECT_MULT x the speed it came in at (at least REFLECT_MIN_PX_F), with a trail
## (Projectile draws it for kind "reflected"). F2 PARRY > AIMED REFLECT OFF = the Run 11 turn-around (straight back, at least 7 px/tick).
const REFLECT_MULT: float = 2.5
const REFLECT_MIN_PX_F: float = 9.0
var last_reflect: Dictionary = {}  ## {before, after}: px/tick of the last parried shot (tests, the report)


static func aimed_reflect_on() -> bool:
	return true


func _aim_reflect(shot: Node2D, v0: float) -> void:
	var to: Vector2 = Aim.dir_from(hero, shot.global_position)
	if to.length() < 0.5:
		to = Vector2(float(hero.facing), 0.0)
	var spd: float = maxf(v0 * REFLECT_MULT, REFLECT_MIN_PX_F)
	shot.set(&"vel", to.normalized() * spd)
	if shot is Projectile:
		(shot as Projectile).queue_redraw()


## A perfectly parried gold shot is reflected: it flies straight back (Night 02 A3; before, only the Brooch sent it back). With the
## Brooch it flies back AT whoever fired it (the brooch flashes at the collar, a ricochet where it turns).
func _parried_shot(info: HitInfo, _perfect: bool = true) -> void:
	var shot: Node2D = info.projectile as Node2D
	var v0: float = (shot.get(&"vel") as Vector2).length() if shot.get(&"vel") is Vector2 else 0.0
	if not accessories.has_accessory(Accessories.BROOCH):
		if shot.has_method(&"on_parried"):
			shot.call(&"on_parried", hero)
			reflects += 1
			if aimed_reflect_on() and shot.get(&"vel") is Vector2:
				_aim_reflect(shot, v0)
			elif shot.get(&"vel") is Vector2:
				var v: Vector2 = shot.get(&"vel") as Vector2  # critic b2: the sent-back shot crawled away for ~14 ticks ("a shot that missed"): it flies back fast
				if v.length() > 0.01:
					shot.set(&"vel", v.normalized() * maxf(v.length(), PARRY_REFLECT_SPEED))
			last_reflect = {"before": snappedf(v0, 0.01), "after": snappedf((shot.get(&"vel") as Vector2).length(), 0.01) if shot.get(&"vel") is Vector2 else 0.0}
		elif shot.has_method(&"block"):
			shot.call(&"block", hero)
		return
	var at: Vector2 = shot.global_position
	var dir: Vector2 = shot.call(&"reflect_at", hero) as Vector2 if shot.has_method(&"reflect_at") else Vector2.ZERO
	if not shot.has_method(&"reflect_at"):
		shot.call(&"on_parried", hero)
	if aimed_reflect_on() and shot.get(&"vel") is Vector2 and (shot.get(&"vel") as Vector2).length() > 0.01:  # Run 12 C2: the Brooch still aims at the shooter, at the new speed
		shot.set(&"vel", (shot.get(&"vel") as Vector2).normalized() * maxf(v0 * REFLECT_MULT, REFLECT_MIN_PX_F))
	reflects += 1
	var tree: SceneTree = hero.get_tree()
	var glint: AnimatedSprite2D = FxSpawner.spawn_in(tree, &"brooch_glint", hero.visual.socket(&"chest"), hero.facing, 0.0)
	if glint != null and parry_v10():
		glint.z_index = -1  # Run 10 B5 (lane B): drawn in front it covered 28% of his body on every perfect parry; behind him only its rays show
	var ang: float = rad_to_deg(atan2(dir.y, absf(dir.x))) if dir != Vector2.ZERO else 0.0
	FxSpawner.spawn_in(tree, &"brooch_ricochet", at, 1 if dir.x >= 0.0 else -1, ang)


## The parry move for this press, rebuilt from the F2 rows (tab PARRY): perfect + late frames of guard, then the whiff recovery. The Brooch
## costs one frame of the perfect window. The drawings (guard-up, hold, lowering) are laid over the new lengths; `parry_hitstop_f` is the
## attacker's freeze and `parry_sfx` the gold stem (the first of PARRY_SFX that exists in audio/sfx; the ElevenLabs parry stems land there).
func _parry_runtime(base: AttackData) -> AttackData:
	var perfect: int = clampi(roundi(F2Tunables.get_f(&"parry_perfect_f", float(PARRY_V10_PERFECT_F))), 1, 30)
	var late: int = clampi(roundi(F2Tunables.get_f(&"parry_late_f", float(PARRY_V10_LATE_F))), 0, 40)
	if not parry_v10():  # PARRY V10 OFF: the Run 09 defaults (the data's 6 + 8) unless the row was set to something else
		if perfect == PARRY_V10_PERFECT_F:
			perfect = base.parry_perfect_f
		if late == PARRY_V10_LATE_F:
			late = base.active_f - base.parry_perfect_f
	var whiff: int = clampi(roundi(F2Tunables.get_f(&"parry_whiff_f", float(base.recovery_f))), 2, 60)
	if accessories.has_accessory(Accessories.BROOCH):
		perfect = maxi(1, perfect - Accessories.BROOCH_PARRY_COST_F)  # the Brooch: the perfect window is one frame shorter
	var d: AttackData = base.duplicate() as AttackData
	d.parry_perfect_f = perfect
	d.active_f = perfect + late
	d.recovery_f = whiff
	d.dash_cancel_from_f = d.active_f + mini(4, whiff - 1)
	d.parry_hitstop_f = parry_freeze_f()
	d.parry_sfx = _perfect_sfx(base.parry_sfx)
	var map: PackedInt32Array = PackedInt32Array()
	var art: bool = base.fallback_anim != &"land" and hero.visual.has_anim(base.fallback_anim)
	if art:
		for i: int in d.active_f:
			map.append(0 if i < maxi(1, d.guard_up_f - 1) else (1 if i < d.guard_up_f else 2))
		for i: int in whiff:
			map.append(5 if i < whiff / 2 else 6)  # the lowering: blade down through the vertical, then the low guard
		d.drawing_map = map
	return d


## The gold parry sound: the first stem that exists. The ElevenLabs set names it parry_gold_sting / parry_clang (audio/_source/elevenlabs
## MANIFEST.md); until a stem is in audio/sfx the old clink plays.
const PARRY_SFX: Array[StringName] = [&"parry_gold_sting", &"parry_clang", &"sfx_parry_gold"]


func _perfect_sfx(fallback: StringName) -> StringName:
	for id: StringName in PARRY_SFX:
		if MoveRunner.sfx_path(id) != "":
			return id
	return fallback


# ------------------------------------------------------------------ vials (A2 Open Vial)
## The Open Vial's Awakened state is on: every hit is a crit.
func vial_awake() -> bool:
	return hero != null and hero.tick <= awake_until


func refill_vials() -> void:
	vial_charges = Accessories.VIAL_MAX


## The vial button, read through the hero's InputSampler once per hero tick (a hit-stop freeze counts no frames; review fix C2
## item 14). Without the Open Vial a press drinks a charge when hurt, on the press tick, however long it is held. With it worn a
## release before VIAL_POUR_F frames drinks and holding VIAL_POUR_F frames pours a charge instead.
func _vial_tick() -> void:
	if hero.tick != _last_tick_seen:
		var down: bool = hero.input.held(&"vial") and not hero.input.is_locked()
		var open: bool = accessories.has_accessory(Accessories.OPEN_VIAL)
		if down:
			_vial_f += 1
			if not open:
				if _vial_f == 1:
					_drink()
			elif _vial_f == Accessories.VIAL_POUR_F and vial_charges > 0:
				pour_vial()
				_vial_poured = true
		else:
			if open and _vial_f > 0 and _vial_f < Accessories.VIAL_POUR_F and not _vial_poured and not hero.input.is_locked():
				_drink()
			_vial_f = 0
			_vial_poured = false
	var awake: bool = vial_awake()
	runner.crit_all = awake
	runner.crit_mult = Accessories.CRIT_MULT
	if _woke_hero and not awake:
		_woke_hero = false
		hero.awakened = false


## A2: one charge poured on the ground (gone, no heal): AWAKE_F frames Awakened (the awakened look, every hit a crit).
func pour_vial() -> void:
	vial_charges -= 1
	pours += 1
	awake_until = hero.tick + Accessories.AWAKE_F
	if not hero.awakened:
		hero.awakened = true
		_woke_hero = true
	FxSpawner.spawn_in(hero.get_tree(), &"vial_pour", hero.global_position, hero.facing, 0.0)


func _drink() -> void:
	if vial_charges <= 0 or hero.hp >= hero.max_hp:
		return
	vial_charges -= 1
	drinks += 1
	hero.hp = mini(hero.max_hp, hero.hp + VIAL_HEAL)


func log_state() -> Dictionary:
	return {
		"atk": String(runner.data.id) if runner.data != null and runner.running else "",
		"cf": runner.frame if runner.running else -1,
		"hb": hitbox.active,
		"dr": runner.drawn_label(),
		"hits": runner.hits,
		"parries": parries, "perfect": perfect_parries, "late": late_parries,
		"riposte": riposte_open(),
		"taken": damage_taken_log.size(),
		"mana": snappedf(mana, 0.1),
		"debt": snappedf(momentum.debt, 0.1),
		"free_dash": momentum.free_dash,
		"dashes": dashes_paid,
		"shots": shots,
		"held": runner.held_f if runner.running else 0,
		"rep": repeats,
		"armed": int(_armed[&"attack_a"]) + 2 * int(_armed[&"attack_b"]),
		"stall": stalling,
		"face": hero.facing if hero != null else 0,
		"acc": ",".join(accessories.worn()),
		"vials": vial_charges,
		"awake": vial_awake(),
		"refl": reflects,
	}


## Run 05 contract (main): the attack that really plays for `d`: its `_pl` twin while the PixelLab body is on (F2 BODY > HERO BODY NEW), else d.
func resolve(d: AttackData) -> AttackData:
	if d == null or not Hero.body_new():
		return d
	var twin: AttackData = _pl_twins.get(d.id) as AttackData
	if twin != null and twin.type == &"arcanum" and not F2Tunables.get_b(&"r7a_attack_body", true):
		return d  # Run 07 B: the magic twins are the full-body casts; with F2 BODY > ATTACK BODY = OLD the Run 06 upper-cut moves play
	return twin if twin != null else d
