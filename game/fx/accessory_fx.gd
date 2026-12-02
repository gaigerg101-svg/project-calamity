class_name AccessoryFx
extends Node
## Run 06 lane B (B2): what the accessories and landings LOOK like. A child of every hero (DashTrail.setup adds it). Visual only: it never touches
## movement, damage or the loadout. Lane C's AccessoryEffects does the gameplay (clap, quake, feather burst on the double jump) and looks for the
## catalog ids lightning_thunderclap, impacts_ground_slam and holy_feather_burst, which lane B's sheets now provide.
##   Ember Greaves (ember_greaves)  a small flame (acc_ember_boot, pixelfx fire/candle's flame) at the heel every EMBER_EVERY_F ticks on the run,
##                                   left behind him, behind his body
##   Seraph Wings (seraph_wings)    a wing layer BEHIND the body (acc_wings, pixelfx holy/resurrection's wings): unfolds on the double jump, holds
##                                   spread for WINGS_HOLD_F ticks, stays out while gliding, gone on the ground (GG to confirm: the brief said "folds
##                                   while gliding"; spread wings read better for a glide)
##   Veil of the Hollow (veil_hollow) dark wisps (acc_cloak, pixelfx shadow/shadow-flames) lift off his shoulders while he moves
##   Landings on the PixelLab body    land_soft / land_hard dust (pixelfx impacts/heavy-landing) at his feet; the old rig draws its own dust
## Session 3: the hard-landing rule is lane A's (36 ticks of falling or 600 px/s); the thunderclap, ground slam and feather burst (lane C spawns them by id) have OFF rows of
## their own (FxSpawner asks sheet_allowed); LocoFx (the skid, run start and double jump dust) is a child of this node.
## F2 FX: ACCESSORY FX NEW and LANDING DUST NEW (default ON). Sheets at scale 1, flip_h only, alpha 0/255; the flame, wisps and dust draw behind him.

const EMBER_EVERY_F: int = 3  ## Run 07 B: was 5. The accessory audit sheet (proofs/r7/b/accessory_audit.png) showed the heel flame as a few orange pixels: more of them, closer together
const EMBER_MIN_SPEED: float = 90.0
const EMBER_HEEL: Vector2 = Vector2(-5.0, 12.0)  ## from his feet: the flame sheet's pivot sits 12 px below the flame base
const GREAVES_FIRE_ID: StringName = &"acc_greaves_fire"  ## Run 09 B3: pick 15 (fire/fireball, umbra) re-rendered at half size (70 x 34), looping at the heels
const GREAVES_HEEL: Vector2 = Vector2(-4.0, -4.0)  ## from his feet (facing right): the fireball's head sits at the rear heel, its tail streams back
const GREAVES_MAX_ALIVE: int = 3
const CLOAK_EVERY_F: int = 12
const CLOAK_MIN_SPEED: float = 60.0
const CLOAK_SHOULDER: Vector2 = Vector2(-8.0, -34.0)
const WINGS_ID: StringName = &"acc_wings"
const WINGS_HOLD_F: int = 48
const WINGS_HOLD_FRAME: int = 7  ## the drawing the wings hold at full spread
const WINGS_GLIDE_FRAME: int = 15  ## Run 07 B: the drawing they hold while he glides (the feathers droop and close in)
const SOFT_LAND_PX_S: float = 150.0  ## unused since Run 07 B: a soft landing makes no dust
const AURA_ID: StringName = &"acc_glide_wind"  ## Run 07 B: air streaks above him while he glides (pixelfx calamity/dash-wind rotated 90 degrees), neutral wind white
const AURA_SERAPH_ID: StringName = &"acc_glide_wind_seraph"  ## ... in the Seraph Wings' colours while the wings are worn
const AURA_CHEST: Vector2 = Vector2(0.0, -28.0)  ## the sheet's pivot is the body centre the streaks were rendered from
const AURA_BEHIND: float = 14.0  ## Run 12 A (critic b3): the 34 px wide streaks start behind his shoulders: none above his face
## sheet id -> the F2 row that can switch just that sheet off (lane C spawns these by id, so the gate sits in FxSpawner.spawn_in)
const GATED: Dictionary[StringName, StringName] = {&"lightning_thunderclap": &"r6b_fx_thunder", &"impacts_ground_slam": &"r6b_fx_slam", &"holy_feather_burst": &"r6b_fx_feathers"}

static var spawned: Dictionary[StringName, int] = {}  ## sheet id -> how many AccessoryFx spawned (tests read it)

var hero: Hero
var wings: AnimatedSprite2D = null
var aura: AnimatedSprite2D = null  ## Run 07 B: the glide streaks (acc_glide_wind, replayed while he glides, behind his body)
var aura_ticks: int = 0  ## ticks the aura was visible (tests)
var _aura_sheet: StringName = &""
var loco: LocoFx = null
var wings_shown_ticks: int = 0  ## ticks the wings were visible (tests)
var _f: int = 0
var _flap_f: int = -1
var _wing_face: int = 0
var _wing_anim: StringName = &""
var _fall_t: int = 0  ## ticks of falling since the last rise (lane A's hard-landing rule counts the same)
var _floor_t: int = 0
var greaves_fire: AnimatedSprite2D = null  ## Run 09 B3: the heel fireball (one looping sprite: 1 flame alive, the brief allows 3)
var greaves_fire_ticks: int = 0  ## ticks it was on (tests)


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", &"r10b_storm_look", "STORM CHOKER PICK 17", "ON (Run 10): the Storm Choker's clap is a soul-ink bolt out of his hand both ways (pick 17, behind him). OFF: the Run 06 thunderclap sheet", true)
	F2Tunables.add_toggle("FX", &"r6b_acc_fx", "ACCESSORY FX NEW", "ON: Ember Greaves flames at the heel, Seraph Wings behind the body, Veil of the Hollow wisps (pixelfx, behind him). OFF: none of them", true)
	F2Tunables.add_toggle("FX", &"r6b_land_dust", "LANDING DUST NEW", "ON: the PixelLab body kicks up dust on a HARD landing (pixelfx impacts/heavy-landing; a soft landing makes none). OFF: no landing dust", true)
	F2Tunables.add_toggle("FX", &"r7b_glide_aura", "GLIDE AURA", "ON: air streaks (pixelfx calamity/dash-wind, rotated) above him while he glides, white, or ivory and gold with the Seraph Wings; behind his body. OFF: none", true)
	F2Tunables.add_number("MANA", &"r7b_glide_mana", "GLIDE MANA / S", "mana per second the glide costs (0 = free). With an empty pool the glide ends and he falls normally", 0.0, 30.0, 1.0, 6.0)
	F2Tunables.add_toggle("FX", &"r6b_fx_thunder", "THUNDERCLAP FX NEW", "ON: the Storm Choker's thunderclap sheet (pixelfx lightning/thunderclap) draws when a perfect parry releases it. OFF: no picture (the damage stays lane C's)", true)
	F2Tunables.add_toggle("FX", &"r6b_fx_slam", "GROUND SLAM FX NEW", "ON: the Grave Lantern's ground-slam sheet (pixelfx impacts/ground-slam) draws on a hard landing. OFF: no picture (the shock stays lane C's)", true)
	F2Tunables.add_toggle("FX", &"r6b_fx_feathers", "FEATHER BURST FX NEW", "ON: the Seraph Wings' feather puff (pixelfx holy/feather-burst) draws on the double jump. OFF: no picture", true)
	F2Tunables.add_toggle("FX", &"r22a_heel_spark", "R22 GREAVES HEEL SPARK", "ON (Run 22, GG: boots that show their speed): at top speed with the Ember Greaves a small pale spark flashes at the planted heel with each puff of dust (pixelfx, behind you, no fire, no sound). OFF: the dust alone (Run 21)", true)
	F2Tunables.add_toggle("FX", &"r9b_greaves", "EMBER GREAVES NEW", "ON (Run 09 B3): Ember Greaves = +20% top run speed and +40% acceleration (data/gear.json), the boots dyed ember, a half-size fireball at the heels (pick 15) and no violet run afterimages. OFF: the Run 06 greaves (+12% speed, the candle flames)", true)
	F2Tunables.add_toggle("FX", &"r9b_fly_pose", "FLIGHT POSE", "ON (Run 09, GG: flying looked awkward): while the wings lift him or he glides, his body holds the upright apex hang (legs trailing, arms relaxed), cycled gently. OFF: the jump rise / fall drawings", true)
	F2Tunables.add_toggle("FX", &"r9b_doll_wings", "WINGS ON HIS BACK", "ON (Run 09 B2): the Seraph Wings are a layer pinned to his back on every drawing (fold on the ground, beat on the double jump and in flight, spread in a glide). OFF: the Run 07 pixelfx pair behind him", true)
	F2Tunables.add_toggle("FX", &"r12d_ichor_sigil", "ICHOR SIGIL", "ON (Run 12, pick 49 B): the tier 8 Ichor extra of a path finisher is a small violet rune circle on the target. OFF: the Run 05 thin gold column to the sky (path_smite)", true)
	AltFx.register_f2()
	FxSounds.register_f2()
	LocoFx.register_f2()
	LocoFx.register_grapple_f2()
	HitVariety.register_f2()  # Run 21 C: F2 FX > R21 HIT VARIETY


static func _loadout() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(^"Loadout") if ml is SceneTree else null


## FxSpawner.spawn_in asks first: false when this sheet has its own F2 OFF row and it is off (the three accessory shocks lane C spawns by id).
static func sheet_allowed(id: StringName) -> bool:
	if id == &"lightning_thunderclap" and storm_look_on():
		return false  # Run 10 B6: the Storm Choker's clap is pick 17 now (AccessoryFx._on_parried draws it)
	var key: StringName = GATED.get(id, &"")
	return key == &"" or F2Tunables.get_b(key, true)


static func worn(id: StringName) -> bool:
	var l: Node = _loadout()
	return l != null and l.has_method(&"has_accessory") and bool(l.call(&"has_accessory", id))


func setup(h: Hero) -> void:
	hero = h
	name = "AccessoryFx"
	register_f2()
	Events.parried.connect(_on_parried)
	Events.hero_jumped.connect(_on_jumped)
	Events.hero_landed.connect(_on_landed)
	loco = LocoFx.new()  # Run 06 B (session 3): skid, run start and double jump dust + sounds
	add_child(loco)
	loco.setup(h)
	EyeTrail.register_f2()  # Run 16 D (GG: the aura goes from the body entirely; only the eye trail): the old AURA rows are retired, nothing attaches an Aura
	WeaponForms.register_f2()
	FocusLook.attach(h)  # Run 12 D: the magic focus on the cast hand
	EyeTrail.attach.call_deferred(h)  # Run 16 D: one trail off his eye, always, whatever he wears


# ---------------------------------------------------------------- the elements he wears (Run 12 D; Run 16 D: the body aura they fed is gone)
## The elements of what he wears (data/gear.json "aura" on the accessories and the boots), in slot order, no repeats.
static func worn_elements() -> Array[StringName]:
	var out: Array[StringName] = []
	var ids: Array[StringName] = []
	for s: StringName in [&"acc1", &"acc2", &"acc3", &"boots"]:
		var id: StringName = Inventory.equipped_in(s)
		if id != &"" and not ids.has(id):
			ids.append(id)
	for v: Variant in Loadout.accessories():  # the old 2 slots (F2 / CHEATS / F10)
		var id2: StringName = StringName(str(v))
		if id2 != &"" and not ids.has(id2):
			ids.append(id2)
	for id3: StringName in ids:
		var row: Dictionary = Inventory.item(id3)
		if row.is_empty() or bool(row.get("hidden", false)):
			continue
		var el: StringName = StringName(str(row.get("aura", "")))
		if el != &"" and not out.has(el):
			out.append(el)
	return out


## Run 10 B6 (FEEL_SPECS B6): the Storm Choker's thunderclap looks like pick 17 (lightning/chain-lightning, soul ink), as the
## lead picked it: a bolt out of his hand both ways at hand height (the clap hits all round him, 88 px), behind his body.
## F2 FX > STORM CHOKER PICK 17 (default ON). OFF: the Run 06 thunderclap sheet.
const STORM_ID: StringName = &"acc_storm_clap"
var storm_claps: int = 0  ## tests


static func storm_look_on() -> bool:
	return F2Tunables.get_b(&"r10b_storm_look", true) and FxSpawner.has_fx(STORM_ID)


func _on_parried(victim: Node, _hit: HitInfo, perfect: bool) -> void:
	if not perfect or victim != hero or not storm_look_on() or not worn(&"storm_choker"):
		return
	for side: int in [hero.facing, -hero.facing]:
		var spr: AnimatedSprite2D = FxSpawner.spawn_in(hero.get_tree(), STORM_ID, hero.global_position, side, 0.0)
		if spr != null:
			spr.z_index = -1
	storm_claps += 1
	spawned[STORM_ID] = int(spawned.get(STORM_ID, 0)) + 2


func _exit_tree() -> void:
	pass  # Run 16 D: the aura's gear signals are gone with the body aura
	if Events.hero_jumped.is_connected(_on_jumped):
		Events.hero_jumped.disconnect(_on_jumped)
	if Events.parried.is_connected(_on_parried):
		Events.parried.disconnect(_on_parried)
	if Events.hero_landed.is_connected(_on_landed):
		Events.hero_landed.disconnect(_on_landed)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	_f += 1
	var grounded: bool = hero.is_on_floor()
	if grounded:
		_floor_t += 1
		if _floor_t > 3:
			_fall_t = 0
	else:
		_floor_t = 0
		_fall_t = _fall_t + 1 if hero.velocity.y > 0.0 else 0
	_aura_tick()  # Run 07 B: the glide aura belongs to the glide, not to an accessory: it has its own row
	if not F2Tunables.get_b(&"r6b_acc_fx", true):
		_hide_wings()
		return
	var on_floor: bool = grounded
	var vx: float = absf(hero.velocity.x)
	if Greaves.on() and hero.greaves_build_on():
		_greaves_dust_tick(on_floor)  # Run 10 B2: speed boots: dust at the back heel at top speed only, no fire
	elif greaves_trail_on(hero):
		_greaves_tick(on_floor, vx)
	elif on_floor and vx >= EMBER_MIN_SPEED and _f % EMBER_EVERY_F == 0 and worn(&"ember_greaves"):
		_ember()
	if vx >= CLOAK_MIN_SPEED and _f % CLOAK_EVERY_F == 0 and worn(&"veil_hollow") and not WarpLook.on():  # Run 16 D: the body aura is gone, the Veil keeps its own wisps
		_cloak()  # Run 10 B3: with the new warp the Veil has no look on his body (GG: the purple ghosts looked horrible)
	_wings_tick(on_floor)


func _spawn(id: StringName, at: Vector2) -> void:
	if FxSpawner.has_fx(id):
		FxSpawner.spawn_in(hero.get_tree(), id, at, hero.facing, 0.0)
		spawned[id] = int(spawned.get(id, 0)) + 1


## Run 09 B3: the greaves look is the new one (F2 FX > EMBER GREAVES NEW) and he wears them (Inventory boots or the old accessory slot).
static func greaves_trail_on(h: Hero) -> bool:
	if h == null or not F2Tunables.get_b(&"r9b_greaves", true):
		return false
	return worn(&"ember_greaves") or Inventory.wears(&"ember_greaves")


## Flames alive at his heels (the brief: at most 3).
func greaves_alive() -> int:
	return 1 if greaves_fire != null and greaves_fire.visible else 0


func _greaves_tick(on_floor: bool, vx: float) -> void:
	var want: bool = on_floor and vx >= EMBER_MIN_SPEED and FxSpawner.has_fx(GREAVES_FIRE_ID) and hero.state != &"dash"
	if not want:
		if greaves_fire != null and greaves_fire.visible:
			greaves_fire.visible = false
			greaves_fire.stop()
		return
	if greaves_fire == null:
		greaves_fire = AnimatedSprite2D.new()
		greaves_fire.name = "GreavesFire"
		greaves_fire.z_index = -2  # behind both body layers
		hero.add_child(greaves_fire)
		greaves_fire.set_meta(&"face", 0)
	if int(greaves_fire.get_meta(&"face", 0)) != hero.facing or not greaves_fire.visible:
		var anim: StringName = FxSpawner.configure(greaves_fire, GREAVES_FIRE_ID, hero.facing, 0.0)
		if anim == &"":
			return
		greaves_fire.set_meta(&"face", hero.facing)
		greaves_fire.visible = true
		greaves_fire.play(anim)
		spawned[GREAVES_FIRE_ID] = int(spawned.get(GREAVES_FIRE_ID, 0)) + 1
	greaves_fire.position = Vector2(GREAVES_HEEL.x * float(hero.facing), GREAVES_HEEL.y)
	greaves_fire_ticks += 1


## Run 10 B2 (FEEL_SPECS B2): while the greaves run at top speed on the floor, a small dust kick at the back heel every
## GREAVES_DUST_EVERY_F ticks (the sheet is the item's look.fx.top_speed in data/gear.json, lead pick), behind him, at most
## GREAVES_DUST_MAX alive. No after-images (lead: copies of his silhouette read as the "purple ghosts").
const GREAVES_DUST_EVERY_F: int = 7
const GREAVES_DUST_MAX: int = 3
const GREAVES_DUST_HEEL: Vector2 = Vector2(-7.0, 0.0)
var greaves_dust: Array[AnimatedSprite2D] = []
var greaves_dust_total: int = 0
var heel_sparks: int = 0  ## Run 22 A: sparks at the heel (tests)


func greaves_dust_id() -> StringName:
	var force: Dictionary[String, String] = Bridge.cmdline()
	if force.has("greaves_dust"):  # the pick sheet's captures: `-- --greaves_dust=<catalog id>`
		return StringName(force["greaves_dust"])
	var fx: Dictionary = (Inventory.item(Greaves.ITEM).get("look", {}) as Dictionary).get("fx", {}) as Dictionary
	return StringName(str(fx.get("top_speed", "acc_gale_puff")))


func _greaves_dust_tick(on_floor: bool) -> void:
	if greaves_fire != null and greaves_fire.visible:
		greaves_fire.visible = false
		greaves_fire.stop()
	var i: int = greaves_dust.size() - 1
	while i >= 0:
		if not is_instance_valid(greaves_dust[i]) or not greaves_dust[i].is_playing():
			greaves_dust.remove_at(i)
		i -= 1
	if not (on_floor and hero.greaves.at_top) or _f % GREAVES_DUST_EVERY_F != 0 or greaves_dust.size() >= GREAVES_DUST_MAX:
		return
	var id: StringName = greaves_dust_id()
	if not FxSpawner.has_fx(id):
		return
	var at: Vector2 = hero.global_position + Vector2(GREAVES_DUST_HEEL.x * float(hero.facing), GREAVES_DUST_HEEL.y)
	var spr: AnimatedSprite2D = FxSpawner.spawn_in(hero.get_tree(), id, at, -hero.facing, 0.0)  # mirrored: the puff opens backwards
	spawned[id] = int(spawned.get(id, 0)) + 1
	greaves_dust_total += 1
	if spr != null:
		spr.z_index = -1  # behind him
		greaves_dust.append(spr)
	_heel_spark()


## Run 22 A (F2 FX > R22 GREAVES HEEL SPARK): the sole cue at top speed: a small pale spark at the planted heel (the item's look.fx.heel), behind him, no loop and no sound.
func _heel_spark() -> void:
	if not F2Tunables.get_b(&"r22a_heel_spark", true):
		return
	var fx: Dictionary = (Inventory.item(Greaves.ITEM).get("look", {}) as Dictionary).get("fx", {}) as Dictionary
	var id: StringName = StringName(str(fx.get("heel", "")))
	if id == &"" or not FxSpawner.has_fx(id):
		return
	var at: Vector2 = hero.global_position + Vector2(GREAVES_DUST_HEEL.x * float(hero.facing) + 2.0 * float(hero.facing), -1.0)
	var spr: AnimatedSprite2D = FxSpawner.spawn_in(hero.get_tree(), id, at, hero.facing, 0.0)
	spawned[id] = int(spawned.get(id, 0)) + 1
	heel_sparks += 1
	if spr != null:
		spr.z_index = -1


func _ember() -> void:
	var side: float = 1.0 if (_f / EMBER_EVERY_F) % 2 == 0 else -0.4  ## the two boots in turn
	_spawn(&"acc_ember_boot", hero.global_position + Vector2(EMBER_HEEL.x * float(hero.facing) * side, EMBER_HEEL.y))


func _cloak() -> void:
	_spawn(&"acc_cloak", hero.global_position + Vector2(CLOAK_SHOULDER.x * float(hero.facing), CLOAK_SHOULDER.y))


func _on_jumped(pos: Vector2, kind: StringName) -> void:
	_jump_puff(pos, kind)
	_on_jumped_wings(pos, kind)


## Run 09 B5: an air jump given by an accessory (Gale Quill, Skystep Anklet) leaves that accessory's own puff at his feet (its gear.json
## look.fx.jump: lead picks 39 and 40 in data/fx_picks.json), behind him.
func _jump_puff(pos: Vector2, kind: StringName) -> void:
	if kind != &"double" or hero == null or hero.global_position.distance_to(pos) > 64.0:
		return
	var src: StringName = hero.last_air_jump_source
	if src == &"" or src == &"sigh":
		return
	var id: StringName = StringName(str(((Inventory.item(src).get("look", {}) as Dictionary).get("fx", {}) as Dictionary).get("jump", "")))
	if id != &"" and FxSpawner.has_fx(id):
		_spawn(id, pos)


func _on_jumped_wings(pos: Vector2, kind: StringName) -> void:
	if kind == &"double" and hero != null and hero.global_position.distance_to(pos) < 64.0 and F2Tunables.get_b(&"r6b_acc_fx", true) and worn(&"seraph_wings"):
		_flap()


func _on_landed(pos: Vector2, fall_speed: float) -> void:
	if hero == null or not F2Tunables.get_b(&"r6b_land_dust", true) or not hero.visual is HeroPLVisual:
		return
	if hero.global_position.distance_to(pos) > 64.0:
		return
	if hero.fall_frame != null:
		return  # Run 15 D (critic b2): land_hard's 1 px dotted ring hangs below a thin piece of debris in a fall (the opening, the finale's fall); no dust there
	# lane A's rule for the hard landing drawing (a fast fall or a long one), so the dust and the drawing agree; with BODY > HARD LAND OLD the drawing is the soft one
	var hard: bool = (fall_speed >= HeroPLVisual.HARD_LAND_FALL or _fall_t >= HeroPLVisual.HARD_LAND_FALL_TICKS) and F2Tunables.get_b(&"r6a_landhard", true)
	_fall_t = 0
	if not hard:
		return  # Run 07 B (GG, 9 Nov: "a soft landing should have no huge debris or puffs"): only the hard landing kicks up dust
	# Run 17 A (the lead's walkthrough, Cloister: "a DOTTED white ellipse ring on the deck under the hero"): that ring is land_hard's (pixelfx
	# impacts/heavy-landing). In the finale his hard landing kicks up the ringless pixelfx puffs (dust_land) instead; elsewhere it is unchanged.
	# Run 38 P0 (the Snow walk, S1: the same white dotted ellipse on the snow, and dotted lines are banned): the ringless puffs everywhere now.
	_spawn(&"dust_land" if FxSpawner.has_fx(&"dust_land") else &"land_hard", pos)


## True when he is inside the finale (its Hall, Cloister and Fall).
func in_finale() -> bool:
	var n: Node = hero
	while n != null:
		if n is FinaleRoom:
			return true
		n = n.get_parent()
	return false


# ---------------------------------------------------------------- the glide look (Run 07 B)
## GG, 9 Nov: the float needs a look that says "gliding" at a glance, chosen from the pixelfx catalog on purpose (not a bubble round him). Chosen: the dash's wind (calamity/dash-wind), rotated 90
## degrees offline, so thin 1 px air streaks run above him while he sinks slowly; white and steel, or ivory and gold while the Seraph Wings are worn. It is a child of him behind both body layers
## (z -2), at scale 1, replayed while he glides and gone the tick the glide ends (landing, jump let go, empty mana). F2 FX > GLIDE AURA turns it off.
## Candidates rendered next to his falling drawing: proofs/r7/b/glide_options.png (feather-burst = a white puff over his body and already the double jump's look; leaf-storm = a tornado round him).
func _aura_id() -> StringName:
	return AURA_SERAPH_ID if worn(&"seraph_wings") and FxSpawner.has_fx(AURA_SERAPH_ID) else AURA_ID


func _aura_tick() -> void:
	var glide: bool = hero.has_method(&"is_gliding") and bool(hero.call(&"is_gliding")) and F2Tunables.get_b(&"r7b_glide_aura", true) and FxSpawner.has_fx(AURA_ID)
	if glide and WingFlightFx.on() and hero.has_method(&"wears_wings") and bool(hero.call(&"wears_wings")):
		glide = false  # Run 35 M (AIR > R35 WINGS; lead: no dotted lines): a winged glide is shown by the dimmed open wing, not by the thin vertical wind streaks
	if not glide:
		if aura != null and aura.visible:
			aura.visible = false
			aura.stop()
		return
	if aura == null:
		aura = AnimatedSprite2D.new()
		aura.name = "GlideWind"
		aura.z_index = -2
		aura.visible = false
		aura.position = AURA_CHEST
		hero.add_child(aura)
		aura.animation_finished.connect(_on_aura_finished)  # Run 07 main: replay at once, so the streaks never pause between two ticks
	aura.position = AURA_CHEST + Vector2(-float(hero.facing) * AURA_BEHIND, 0.0)
	var id: StringName = _aura_id()
	if not aura.visible or id != _aura_sheet:
		var anim: StringName = FxSpawner.configure(aura, id, hero.facing, 0.0)
		if anim == &"":
			return
		_aura_sheet = id
		aura.visible = true
		aura.frame = 0
		aura.play(anim)
		spawned[id] = int(spawned.get(id, 0)) + 1
	elif not aura.is_playing():
		aura.frame = 0
		aura.play(aura.animation)  # the streaks are replayed for as long as he glides
	aura_ticks += 1


func _on_aura_finished() -> void:
	if aura != null and aura.visible:
		aura.frame = 0
		aura.play(aura.animation)


# ---------------------------------------------------------------- wings
func _wings_tick(on_floor: bool) -> void:
	if _doll_wings():
		_flap_f = -1
		_hide_wings()  # Run 09 B2: the paper doll draws the wings on his back socket; the old pixelfx pair stays hidden
		return
	var has: bool = FxSpawner.has_fx(WINGS_ID) and worn(&"seraph_wings")
	if not has or on_floor:
		_flap_f = -1
		_hide_wings()
		return
	var glide: bool = hero.has_method(&"is_gliding") and bool(hero.call(&"is_gliding"))
	if glide and (wings == null or not wings.visible):
		_flap()
	if _flap_f < 0:
		_hide_wings()
		return
	_flap_f += 1
	if glide:
		_flap_f = mini(_flap_f, WINGS_HOLD_F - 1)  # out while he glides
	if _flap_f >= WINGS_HOLD_F:
		_flap_f = -1
		_hide_wings()
		return
	_face_wings()
	wings_shown_ticks += 1
	# Run 07 B (brief: "fold while gliding"): the spread drawing is held in the air after the double jump; a glide plays on to the drooping drawing and holds that (the aura says "floating")
	var hold_at: int = WINGS_GLIDE_FRAME if glide else WINGS_HOLD_FRAME
	if wings.frame >= hold_at and wings.is_playing():
		wings.pause()
	elif glide and wings.frame < hold_at and not wings.is_playing():
		wings.play(wings.animation)


func _doll_wings() -> bool:
	if hero == null or not hero.visual is HeroPLVisual:
		return false
	var pd: PaperDoll = (hero.visual as HeroPLVisual).paper_doll
	return pd != null and is_instance_valid(pd) and pd.has_layer("seraph_wings")


func _flap() -> void:
	if _doll_wings():
		pass  # Run 10 (GG: "no sound effect for the wings: it's loud and constantly plays"): silent; the picture is the doll's
		return
	if not FxSpawner.has_fx(WINGS_ID):
		return
	if wings == null:
		wings = AnimatedSprite2D.new()
		wings.name = "SeraphWings"
		wings.z_index = -2  # behind both body layers
		wings.visible = false
		hero.add_child(wings)
	_wing_face = 0
	_face_wings()
	wings.visible = true
	wings.frame = 0
	wings.play(_wing_anim)
	_flap_f = 0
	spawned[WINGS_ID] = int(spawned.get(WINGS_ID, 0)) + 1  # Run 10: no flap sound (GG)


## Points the wing sprite at the hero's facing (flip_h and the mirrored pivot offset, scale 1, no rotation) through FxSpawner.configure.
func _face_wings() -> void:
	if wings == null or hero.facing == _wing_face:
		return
	var frame: int = wings.frame
	var playing: bool = wings.is_playing()
	_wing_face = hero.facing
	_wing_anim = FxSpawner.configure(wings, WINGS_ID, hero.facing, 0.0)
	if _wing_anim == &"":
		return
	wings.animation = _wing_anim
	wings.frame = frame
	if playing:
		wings.play(_wing_anim)


func _hide_wings() -> void:
	if wings != null and wings.visible:
		wings.visible = false
		wings.stop()
