class_name IchorEnemy
extends Actor
## Run 11 lane B (R11_CONTRACTS.md section 2): the base of every Ichor-warped enemy. One numbers file per enemy,
## data/enemies/<id>.json; drawings from assets/enemies/<id>/ (EnemyArt). Group &"enemies".
##
## States (Actor.set_state): spawn, idle, move, tell, attack, recover, hurt, stagger, die.
##   * an attack is data: attacks.<id> = {tell_f, active_f, recover_f, damage, tell: "gold"|"red", rect: [x, y, w, h] (facing
##     right, from the feet; omit for a ranged attack), knock: [x, y] px/s, tell_at: [x, y] (where the tell mark shines)}.
##     tell -> attack -> recover runs here; a subclass decides WHEN (`_think`) and adds what the attack does (`_on_attack_start`,
##     `_attack_tick`). The tell shows at least 15 ticks: gold = parryable (HitInfo.parryable, kind gold), red = dodge (kind red).
##   * normal hits never interrupt it (no stun-lock: mashing is not the answer). A flinch pose shows for a few ticks while it
##     stands or walks; a poise break, a parry, a finisher's stun or the stun status put it in `stagger`.
##   * every hit taken goes through HitFeedback.apply (lane C). Death: Events.enemy_died + an IchorDrop + the Ichor burst.
##   * the Ichor aura: a 1 px outline just outside the body in the family colour + 2-3 motes; the tell mark is drawn above both.
##     In group &"light_sources" (light_color, light_energy, light_radius_px) for lane E.
##   * statuses: burn / bleed / shocked ride on `health` (StatusEffects marks); `apply_status(&"slow" | &"stun", frames)` here.

const GRAVITY_PX_S2: float = 1100.0
const MAX_FALL_PX_S: float = 420.0
const SPAWN_F: int = 24
const FLINCH_F: int = 10
const FLASH_F: int = 2
const DIE_F: int = 48  ## ticks from the killing blow to gone (the death clip, then a dithered blink)
const MIN_TELL_F: int = 15
## Run 31 F (GG note 12, F2 FX > R31 ENEMY DEATHS, ON): the death drawing once, then still, then an ordered-dither dissolve. OFF = Run 30.
const DEATH_ROW: StringName = &"r31_enemy_deaths"
const DEATH_HOLD_F: int = 14  ## the body lies still this long after its death drawing ends
const DEATH_FADE_F: int = 18  ## the dissolve (a 4x4 Bayer step every ~1 tick; alpha stays 0 / 255)
const DITHER_SHADER: Shader = preload("res://game/enemies/death_dither.gdshader")
## family -> [outline, mote, light]. Lead (b1 critic): every family hue stays far from gold (parry), red (dodge), teal (bow) and violet
## (magic), and the three families stay distinct: human = the enemy green, animal = bone (a sickly pale), amalgam = magenta.
const AURA: Dictionary[StringName, Array] = {
	&"human": [Color("3f9a2a"), Color("86e03a"), Color("86e03a")],
	&"animal": [Color("b8a58a"), Color("f8f2e0"), Color("b8a58a")],
	&"amalgam": [Color("774a78"), Color("b0687a"), Color("b0687a")],
}
const TELL_COLORS: Dictionary[StringName, Array] = {  ## kind -> [bright, mid, core]
	&"gold": [Color("ffc934"), Color("e08a14"), Color("fff08a")],
	&"red": [Color("ff3b2f"), Color("7a3f48"), Color("f8f2e0")],  ## danger_red, skin_shade, white: never a Ferrum ramp step (crimson = the sword)
}

## Run 23 C: a blow its guard stopped or cut (ward, shield, pavise, the Duelist's guard, the Ox's front). Lane A's "blocked" spark reads it.
signal guarded_hit(info: HitInfo, at: Vector2)

## The numbers (data/enemies/<id>.json).
@export var enemy_id: StringName = &""
var data: Dictionary = {}
var family: StringName = &"human"
var weight: StringName = &"medium"
var speed_px_s: float = 40.0
var ichor_drop: int = 3

## Components (built in _ready, like the dummies).
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var hitbox: Hitbox = Hitbox.new()
var poise: Poise = Poise.new()
var art: EnemyArt = null
var visual: Node2D = Node2D.new()  ## holds the aura and the body: lane C jitters this node on a hit
var body_sprite: Sprite2D = Sprite2D.new()
var aura_sprite: Sprite2D = Sprite2D.new()
var paint_sprite: Sprite2D = Sprite2D.new()  ## the tell paint: the attacking part (a blade, a head) in the tell colour, above the body
var aura_color: Color = Color("3f9a2a")
## The tell rim: while a tell is up the 1 px aura outline turns the tell colour (bright / mid every 2 ticks) for the whole tell.
var rim_kind: StringName = &""
var tell_mark: TellMark = null
var motes: AuraMotes = null
var hero: Hero = null
var show_numbers: bool = true

## Lane E reads these (group light_sources).
var light_color: Color = Color("86e03a")
var light_energy: float = 0.35
var light_radius_px: int = 20

## The running attack and its numbers.
var atk_id: StringName = &""
var atk: Dictionary = {}
var cooldown_f: int = 0
var clip: StringName = &"idle"
var clip_t: int = 0
## Statuses and reactions.
var slow_f: int = 0
var stagger_f: int = 0
var r35_flinch_at: int = -9999  ## Run 35 C (rule C4): the physics tick of its last R35 flinch (the lockout counts from it)
var flinch_f: int = 0
var _flash_f: int = 0
var r45_on: bool = false  ## Run 45 M: this kind plays its redone attack (R45mAttacks: the F2 row ON and data r45m.on): the new clips (an extra sheet) and the numbers in data r45m.attacks
# R52 begin: lane E (Run 52): which side the last blow came from
var _r52_hit_behind: bool = false  ## the last blow came from behind it (from_front false): its hurt plays the sheet's hurt_back (a lurch forward) when the sheet has one; no shipped sheet does
# R52 end
var _shock_seen: bool = false
var _kb: float = 0.0  ## px/s of knockback still sliding it (decays)
var _contact_cd: int = 0
## Tests and the Enemy Hall read these.
var hits_taken: int = 0
## A Hollow Acolyte's ward on this body: while shield_f > 0 every blow is blocked (a "tink"); its tether shows who holds it.
var shield_f: int = 0
var shield_by: Node2D = null
var blocked_hits: int = 0
var damage_dealt: int = 0  ## to the hero
var parried_count: int = 0
var tells_shown: Dictionary = {}  ## attack id -> ticks the tell mark was up (last time)
var dead: bool = false
## Run 31 F: the death's clock (ON): the tick the dissolve starts and the tick it is gone (set in die() from the death drawing's length).
var die_fade_f: int = DIE_F - 16
var die_end_f: int = DIE_F
var _dither: ShaderMaterial = null


static func deaths_on() -> bool:
	return F2Tunables.get_b(DEATH_ROW, true)


static func load_data(id: StringName) -> Dictionary:
	var path: String = "res://data/enemies/%s.json" % id
	# R55D begin: lane N's new kinds (id "<name>_r55") keep their numbers in data/enemies/r55/ (asked by lane N)
	if String(id).ends_with("_r55"):
		path = "res://data/enemies/r55/%s.json" % id
	# R55D end
	if String(id).begins_with("forest_"):  # Run 28 F: the Forest's enemies keep their numbers beside their code (game/enemies/forest/)
		path = "res://game/enemies/forest/%s.json" % id
	# R54 begin: lane E part 3: a Run 54 kind (id "<name>_r54") keeps its numbers in data/enemies/r54/ (data/enemies/*.json stays Run 53)
	if String(id).ends_with("_r54"):
		path = "res://data/enemies/r54/%s.json" % id
	# R54 end
	if not FileAccess.file_exists(path):
		push_error("IchorEnemy: no data file %s" % path)
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v as Dictionary if v is Dictionary else {}


func _ready() -> void:
	EnemyFx.register_f2()
	data = load_data(enemy_id)
	R45mAttacks.register_f2()
	r45_on = R45mAttacks.kind_on(data)
	if r45_on:  # Run 45 M: the redone kind's own numbers (data r45m.data: body, hurtbox, engage, the root-spike row ...) sit over the shipped ones; OFF = the shipped data exactly
		data.merge(((data.get("r45m", {}) as Dictionary).get("data", {}) as Dictionary), true)
	# R52 begin: the lead (Run 52): lane E's timing overlay data/enemies_r52/<id>.json ("data" deep-merged over the enemy's data AFTER r45m,
	# "attacks.<id>" deep-merged over attack_data AFTER r45m: R52 > R45 > base), only with the id's world row ON (F2 WORLD > R52 SNOW / FOREST ENEMIES)
	_r52_ov = r52_overlay(enemy_id)
	if not _r52_ov.is_empty():
		data = r52_deep_merge(data, _r52_ov.get("data", {}) as Dictionary)
	# R52 end
	family = StringName(String(data.get("family", "human")))
	weight = StringName(String(data.get("weight", "medium")))
	speed_px_s = float(data.get("speed_px_s", 40.0))
	ichor_drop = int(data.get("ichor_drop", 3))
	add_to_group(&"enemies")
	add_to_group(&"light_sources")
	var cols: Array = _aura_colors()
	light_color = cols[2] as Color
	collision_layer = Actor.L_ENEMY
	collision_mask = Actor.L_WORLD | Actor.L_ONEWAY
	var body: Array = data.get("body", [16, 40])
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(float(body[0]), float(body[1]))
	cs.shape = shape
	cs.position = Vector2(0.0, -float(body[1]) * 0.5)
	add_child(cs)
	health.max_hp = int(data.get("hp", 10))
	# R63K begin: lane K (C1, FEEL > R63 COMBAT): a route enemy's HP x R63 ENEMY HP (X) x its area's step; OFF = the JSON hp
	health.max_hp = R63Combat.enemy_hp(self, health.max_hp)
	# R63K end
	health.name = "Health"
	add_child(health)
	health.hp = health.max_hp
	var hr: Array = data.get("hurtbox", [-float(body[0]) * 0.5, -float(body[1]), float(body[0]), float(body[1])])
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(float(hr[0]), float(hr[1]), float(hr[2]), float(hr[3]))
	hurtbox.layer_bit = Actor.L_ENEMY_HURT
	hurtbox.actor = self
	hurtbox.on_hit = on_hit
	add_child(hurtbox)
	hitbox.name = "Hitbox"
	hitbox.team = &"enemy"
	add_child(hitbox)
	poise.setup(StringName(String(enemy_id)), self)
	poise.max_value = float(data.get("poise", 2))
	poise.stagger_frames = int(data.get("stagger_f", 72))
	aura_color = cols[0] as Color
	art = EnemyArt.get_for(R43Soldiers.art_id(enemy_id), Color.WHITE)  # the aura is baked white and tinted by modulate (palette colours exactly); Run 43 E: the drawn soldiers' sheet while F2 BOSSES > R43 DRAWN SOLDIERS is ON
	aura_sprite.modulate = aura_color
	paint_sprite.visible = false
	paint_sprite.name = "TellPaint"
	for s: Sprite2D in [aura_sprite, body_sprite, paint_sprite]:
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.offset = -Vector2(art.anchor) if art.ok else Vector2.ZERO
		visual.add_child(s)
	visual.name = "Visual"
	add_child(visual)
	move_child(visual, 0)
	aura_sprite.name = "Aura"
	body_sprite.name = "Body"
	motes = AuraMotes.new()
	motes.name = "Motes"
	motes.enemy = self
	motes.color = cols[1] as Color
	add_child(motes)
	tell_mark = TellMark.new()
	tell_mark.name = "TellMark"
	add_child(tell_mark)
	_setup()
	move_child(tell_mark, -1)  # drawn last: above the body, the paint and anything a subclass added (the Pilgrim's ward)
	set_state(&"spawn")
	_show(&"idle")
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)
	_draw_under_hero.call_deferred()
	# R63K begin: lane K (C2, FEEL > R63 COMBAT): the 2 px bar once hurt; OFF = no node
	R63Combat.add_bar(self)
	# R63K end
	Events.enemy_spawned.emit(self)


## The hero is never hidden behind an enemy (lead, b1): lane C's one rule for every victim.
func _draw_under_hero() -> void:
	HitFeedback.draw_under_hero(self)


func _aura_colors() -> Array:
	var a: String = String(data.get("aura", "family"))
	if a.begins_with("#"):
		var c: Color = Color(a)
		return [c, c.lightened(0.3), c]
	return AURA.get(family, AURA[&"human"])


## Override: extra nodes and numbers (called once in _ready, after the components exist).
func _setup() -> void:
	pass


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
	clip_t += 1
	if _flash_f > 0:
		_flash_f -= 1
	if dead:
		_tick_die()
		_draw_frame()
		return
	poise.tick()
	_tick_statuses()
	if cooldown_f > 0:
		cooldown_f -= 1
	if flinch_f > 0:
		flinch_f -= 1
	match state:
		&"spawn":
			if state_f >= SPAWN_F:
				set_state(&"idle")
		&"stagger":
			stagger_f -= 1
			if stagger_f <= 0 and not poise.is_broken():
				_end_stagger()
		&"tell":
			_tick_tell()
		&"attack":
			_tick_attack()
		&"recover":
			if state_f >= int(atk.get("recover_f", 20)):
				_end_attack()
		_:
			if not asleep():
				_think()
	_tick_contact()
	_move_body()
	_animate()
	_draw_frame()
	state_f += 1


## Run 32 L (GG: "things just spawn in, it's so forced"): an enemy placed in a room before he arrives can stand still (idle, no AI)
## until he comes within wake_px (x) and SLEEP_DY (y) of it: it is seen before it acts. 0 = today (the AI runs from the first tick).
var wake_px: float = 0.0
var wake_grounded_f: int = 0  ## Run 41 E: > 0 = wakes only after he has stood on the ground inside wake_px this many ticks in a row (data/snow/enemies.json overlay "grounded")
var _grounded_n: int = 0
const SLEEP_DY: float = 170.0


func asleep() -> bool:
	if wake_px <= 0.0:
		return false
	if hero != null and is_instance_valid(hero) and absf(hero.global_position.x - global_position.x) <= wake_px and absf(hero.global_position.y - global_position.y) <= SLEEP_DY:
		if wake_grounded_f > 0:  # Run 41 E (lead 02:55): it wakes only after he has stood on the ground inside its range this many ticks in a row (never a blow at a landing he could not see coming)
			_grounded_n = _grounded_n + 1 if hero.is_on_floor() else 0
			if _grounded_n < wake_grounded_f:
				velocity.x = 0.0
				return true
		wake_px = 0.0
		return false
	_grounded_n = 0
	velocity.x = 0.0
	return true


## Override: the AI while it is idle / moving / flinching. Call begin_attack(id) to start an attack.
func _think() -> void:
	pass


func _move_body() -> void:
	velocity.y = minf(velocity.y + GRAVITY_PX_S2 * DT, MAX_FALL_PX_S)
	if absf(_kb) > 1.0:
		velocity.x = _kb
		_kb = move_toward(_kb, 0.0, 900.0 * DT)
	elif state == &"stagger" or state == &"spawn":
		velocity.x = 0.0
	move_and_slide()


func speed() -> float:
	return speed_px_s * (0.5 if slow_f > 0 else 1.0)


## Run 24 C (item 4: the Acolyte and the Miner stood idle 1-2 s at their range): a ranged keeper that has stood still IDLE_STEP_EVERY_F ticks takes a
## small step (IDLE_STEP_F ticks at 0.6 of its speed: its walk drawings), alternating toward and away, so it stays inside its band. Returns the x speed
## for this tick (0 when it stands). Call it where the keeper would set velocity.x = 0 in its band.
const IDLE_STEP_EVERY_F: int = 54
const IDLE_STEP_F: int = 12
var idle_steps: int = 0  ## tests: small steps taken
var _step_left: int = 0
var _step_dir: float = 1.0


func idle_step() -> float:
	if _step_left > 0:
		_step_left -= 1
		return _step_dir * speed() * 0.6
	if state == &"idle" and state_f >= IDLE_STEP_EVERY_F and hero != null:
		_step_left = IDLE_STEP_F
		idle_steps += 1
		_step_dir = signf(hero_dx()) if idle_steps % 2 == 1 else -signf(hero_dx())
		if _step_dir == 0.0:
			_step_dir = 1.0
		return _step_dir * speed() * 0.6
	return 0.0


## Walks toward x at its speed (slowed by the slow status); returns true when there.
func walk_to_x(x: float, stop_px: float = 2.0) -> bool:
	var dx: float = x - global_position.x
	if absf(dx) <= stop_px:
		velocity.x = 0.0
		return true
	velocity.x = signf(dx) * speed()
	return false


func face_hero() -> void:
	if hero != null:
		var dx: float = hero.global_position.x - global_position.x
		if absf(dx) > 2.0:
			facing = 1 if dx > 0.0 else -1


func hero_dx() -> float:
	return (hero.global_position.x - global_position.x) if hero != null else 9999.0


func hero_dist() -> float:
	return absf(hero_dx())


# ------------------------------------------------------------------ attacks
func attack_data(id: StringName) -> Dictionary:
	var all: Dictionary = data.get("attacks", {})
	var base: Dictionary = all.get(String(id), {}) as Dictionary
	if r45_on:  # Run 45 M: the redone attack's numbers sit over the shipped ones (data r45m.attacks.<id>); OFF = the shipped numbers exactly
		var ov: Dictionary = ((data.get("r45m", {}) as Dictionary).get("attacks", {}) as Dictionary).get(String(id), {}) as Dictionary
		if not ov.is_empty():
			var merged: Dictionary = base.duplicate()
			merged.merge(ov, true)
			# R52 begin
			base = merged
			# R52 end
	# R52 begin: the lead (Run 52): lane E's overlay over the result (R52 > R45 > base)
	if not _r52_ov.is_empty():
		var ov52: Dictionary = ((_r52_ov.get("attacks", {}) as Dictionary).get(String(id), {})) as Dictionary
		if not ov52.is_empty():
			return r52_deep_merge(base.duplicate(true), ov52)
	# R52 end
	return base


# R52 begin: the lead (Run 52): the timing overlay
static var r52_data_root: String = "res://data/enemies_r52"  ## a test points it at res://tests/fixtures/...
var _r52_ov: Dictionary = {}


## The overlay for this id ({} with its world row OFF or no file): {"data": {...}, "attacks": {<attack id>: {...}}}.
static func r52_overlay(eid: StringName) -> Dictionary:
	var s: String = String(eid)
	var bit: int = 1 if s.begins_with("snow_") else (2 if s.begins_with("forest_") else 0)
	if bit == 0 or (F2Tunables.r52_enemy_rows() & bit) == 0:
		return {}
	var p: String = "%s/%s.json" % [r52_data_root, s]
	if not FileAccess.file_exists(p):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	# R61D begin
	if v is Dictionary and bit == 1 and R61Scope.snow():
		return R61SnowKinds.over(s, v as Dictionary)  # Run 61 D (N20, WORLD > R61 SNOW): data/enemies_r61/<id>.json laid over the R52 overlay (R61 > R52 > R45 > base)
	# R61D end
	return v as Dictionary if v is Dictionary else {}


## `over` laid over `base`: dictionaries merge by key, everything else is replaced; keys starting with "_" are notes. Returns base (changed in place).
static func r52_deep_merge(base: Dictionary, over: Dictionary) -> Dictionary:
	for k: Variant in over.keys():
		if String(k).begins_with("_"):
			continue
		if over[k] is Dictionary and base.get(k) is Dictionary:
			base[k] = r52_deep_merge((base[k] as Dictionary).duplicate(true), over[k] as Dictionary)
		else:
			base[k] = over[k]
	return base


# R52 end
## The shortest tell this enemy may show: 15 ticks (contract), 12 for the swarm (data min_tell_f).
func min_tell() -> int:
	return int(data.get("min_tell_f", MIN_TELL_F))


func begin_attack(id: StringName) -> void:
	# R55D begin: lane D (Run 55): a pair member waits while another member of its pair holds the turn (one tell at a time; R55AttackSets.may_begin, data/enemies/r55/sets.json)
	if R55Scope.attack_sets() and not R55AttackSets.may_begin(self, id):
		velocity.x = 0.0
		return
	# R55D end
	atk_id = id
	atk = attack_data(id)
	# R54 begin: lane E (GG 28 Nov "more parriable at times"): the Nth use of a kind's heavy attack is gold (data/enemies/r54/gold.json; R54EnemyGold): the tell, the rim and the blow follow atk.tell
	if R54Scope.enemies():
		atk = R54EnemyGold.apply(self, id, atk)
	# R54 end
	# R55D begin: lane D (Run 55): the kind's learnable set (a string, every N, a pair's follow) replaces Run 54's count for that attack (R55AttackSets.apply)
	if R55Scope.attack_sets():
		atk = R55AttackSets.apply(self, id, atk)
	# R55D end
	velocity.x = 0.0
	set_state(&"tell")
	var kind: StringName = StringName(String(atk.get("tell", "red")))
	var ta: Array = atk.get("tell_at", [8, -30])
	tell_mark.show_tell(kind, Vector2(float(ta[0]), float(ta[1])), maxi(int(atk.get("tell_f", MIN_TELL_F)), min_tell()))
	play_sound(&"tell")
	_on_tell_start(id)
	EnemyFx.nature_touch(self, &"tell")


func _tick_tell() -> void:
	tell_mark.facing = facing
	_tell_tick(atk_id, state_f)
	# R55D begin: lane D (Run 55): a string's later tell closes in on him (its first ticks, only while he is beyond its reach): the string pursues, a knocked-back hero is not shoved at air
	if R55Scope.attack_sets() and int(atk.get("r55_step", 0)) > 0:
		R55AttackSets.close_in(self)
	# R55D end
	if state != &"tell":
		return
	if state_f >= maxi(int(atk.get("tell_f", MIN_TELL_F)), min_tell()):
		tells_shown[atk_id] = state_f + 1
		tell_mark.hide_tell()
		set_state(&"attack")
		play_sound(&"attack")
		var r: Array = atk.get("rect", [])
		if r.size() == 4:
			hitbox.activate(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), facing)
		_on_attack_start(atk_id)
		EnemyFx.nature_touch(self, &"attack")  # Run 22 C: the nature touch of the strike (data nature_fx)


func _tick_attack() -> void:
	_attack_tick(atk_id, state_f)
	# R55D begin: lane D (Run 55): a string's blow that slides it forward stops at its ground's edge (three blows must never carry it off a ledge)
	if state == &"attack" and bool(atk.get("r55_string", false)) and absf(velocity.x) > 0.01 and is_on_floor() and not SnowEnemies.ground_ahead(self, signf(velocity.x)):
		velocity.x = 0.0
	# R55D end
	if state != &"attack":
		return
	_scan_hitbox()
	if state_f + 1 >= int(atk.get("active_f", 6)):
		hitbox.deactivate()
		set_state(&"recover")
		_on_attack_end(atk_id)


func _end_attack() -> void:
	# R55D begin: lane D (Run 55): a string's next step starts as this blow's link recovery ends (R55AttackSets.chain)
	if R55Scope.attack_sets() and R55AttackSets.chain(self):
		return
	# R55D end
	cooldown_f = int(atk.get("cooldown_f", data.get("cooldown_f", 40)))
	atk_id = &""
	atk = {}
	set_state(&"idle")


## Stops the running attack (a parry, a stun, a stagger, death): every hitbox off, the tell gone.
func interrupt() -> void:
	hitbox.deactivate()
	tell_mark.hide_tell()
	# R55D begin: lane D (Run 55): a parry, a stagger or a death ends a string
	R55AttackSets.reset(self)
	# R55D end
	if atk_id != &"":
		_on_interrupted(atk_id)
	atk_id = &""
	atk = {}


func _scan_hitbox() -> void:
	if not hitbox.active:
		return
	for hb: Hurtbox in hitbox.scan():
		hitbox.mark_hit(hb)
		strike(hb, int(atk.get("damage", 1)), StringName(String(atk.get("tell", "red"))), hitbox.contact_point(hb))


## One blow on a hero hurtbox. Gold = parryable, red = dodge. Returns true when it landed (or was parried).
func strike(hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	var info: HitInfo = HitInfo.new()
	info.attacker = self
	info.damage = dmg
	info.team = &"enemy"
	info.kind = kind
	info.parryable = kind == &"gold"
	info.source_pos = global_position
	info.contact = at
	var k: Array = atk.get("knock", [180, -120])
	info.knockback = Vector2(float(k[0]) * float(facing), float(k[1]))
	if String(enemy_id).begins_with("snow_") and hero != null:
		info.knockback.x = SnowEnemies.edge_knock(hero, info.knockback.x, signf(hero.global_position.x - global_position.x))  # Run 41 E (rule P12): a knock stops at an edge
	# R55D begin: lane D (Run 55, RULES R5): every other kind's blow (the Wasteland's, the Trials', a new kind's) stops at an edge too, not the Snow's alone
	elif R55Scope.attack_sets() and hero != null:
		info.knockback.x = SnowEnemies.edge_knock(hero, info.knockback.x, signf(hero.global_position.x - global_position.x))
	# R55D end
	var hp_before: int = hero.hp if hero != null else 0
	var landed: bool = hb.receive(info)
	if landed and hero != null and hero.hp < hp_before:
		damage_dealt += hp_before - hero.hp
	return landed


## The hero parried a gold blow of ours (HeroCombat calls attacker.on_parried on a perfect parry).
func on_parried(_by: Node) -> void:
	# R54 begin: lane E: a parried gold beat (read before the interrupt clears atk) gets the one reward (R54EnemyGold.reward: stagger 100, open x3)
	var r54_gold: bool = R54Scope.enemies() and R54EnemyGold.gold_now(self)
	# R54 end
	# R55D begin: lane D (Run 55): a set's gold beat gets the same one reward with R54 ENEMY ATTACKS OFF
	if not r54_gold and R55Scope.attack_sets() and R54EnemyGold.gold_now(self):
		r54_gold = true
	# R55D end
	parried_count += 1
	interrupt()
	_on_parried()
	# R54 begin
	if r54_gold:
		R54EnemyGold.reward(self)
	# R54 end


## Override for a special reaction; the default staggers it for data parry_stagger_f (60).
func _on_parried() -> void:
	stagger(int(data.get("parry_stagger_f", 60)))


## Override hooks of an attack.
func _on_tell_start(_id: StringName) -> void:
	pass


func _tell_tick(_id: StringName, _f: int) -> void:
	pass


func _on_attack_start(_id: StringName) -> void:
	pass


func _attack_tick(_id: StringName, _f: int) -> void:
	pass


func _on_attack_end(_id: StringName) -> void:
	pass


func _on_interrupted(_id: StringName) -> void:
	pass


## Touching it hurts (data contact_dmg > 0), a red blow, at most once a second.
func _tick_contact() -> void:
	# R64 begin: lane E: with BOSSES > R64 CONTACT ON every body touch goes through R64Contact (_r64_contact_tick): one rule, never two
	if R64Contact.on():
		return
	# R64 end
	if _contact_cd > 0:
		_contact_cd -= 1
		return
	var cd: int = int(data.get("contact_dmg", 0))
	if cd <= 0 or hero == null or state in [&"stagger", &"spawn"]:
		return
	var mine: Rect2 = hurtbox.global_rect()
	var hhb: Hurtbox = hero.combat.hurtbox if hero.combat != null else null
	if hhb != null and hhb.enabled and mine.intersects(hhb.global_rect()):
		var keep: Dictionary = atk
		atk = {"knock": [160, -120]}
		strike(hhb, cd, &"red", mine.intersection(hhb.global_rect()).get_center().round())
		atk = keep
		_contact_cd = 60


# R64 begin: lane E (P5, GG live 2 Dec 09:10: "in general all enemies need contact damage"; BOSSES > R64 CONTACT, read by R64Contact.on()).
# Every non-boss kind (every IchorEnemy: the Forest, the Deep, the Snow, the Wasteland, the yard's Root Thrall, the Trials) touches through lane B's
# ONE rule (game/bosses/r64_contact.gd, id "enemy" in data/bosses/r64_contact.json): his body in its hurtboxes (the boxes his blows land on, 2 px
# inset) costs 1, pushes him out sideways, then his own hurt grace (60 ticks) refuses every blow, shot and touch: never a chain, never a lock.
# Live in every living state, its hit-stop included (run from _physics_process, not _tick). Exempt, by name: dying / dead (die() disables its
# hurtbox), its 24-tick spawn (it is still appearing), a Rime Wisp while dim (its hurtbox is off: it is intangible), Seren in the spar (a lesson,
# not a foe). The yard never kills him: there a touch at 1 HP costs nothing. OFF = Run 63 exactly (_tick_contact's data contact_dmg).
const R64_NEAR_PX: float = 160.0  ## no rect work unless he is this close (x and y) to its feet
const R64_YARD: String = "res://rooms/story/tutorial58/tutorial58.tscn"
var r64_contact: R64Contact = null  ## made on its first near tick; tests read touches / refused / log
var r64_touch: bool = true  ## false = this one never touches


func _physics_process(delta: float) -> void:
	super(delta)
	if R64Contact.on():
		_r64_contact_tick()


## Its body this tick for the touch rule: every enabled hurtbox under it (global rects). Empty = no touch this tick (the exempt states).
func r64_contact_parts() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if dead or not r64_touch or state == &"spawn" or not is_inside_tree():
		return out
	var sc: Script = get_script() as Script
	if sc != null and sc.get_global_name() == &"SerenSpar":
		return out  # the spar's sister: a lesson, not a foe (by name: no class reference back down the tree)
	return R64Contact.hurtbox_rects(self)


func _r64_contact_tick() -> void:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree() or dead:
		return
	var d: Vector2 = hero.global_position - global_position
	if absf(d.x) > R64_NEAR_PX or absf(d.y) > R64_NEAR_PX:
		return
	if hero.hp <= 1 and _r64_in_yard():
		return  # the yard never kills him
	if r64_contact == null:
		r64_contact = R64Contact.new(&"enemy")
	if r64_contact.tick(hero, r64_contact_parts()):
		damage_dealt += 1


func _r64_in_yard() -> bool:
	var cs: Node = get_tree().current_scene
	return cs != null and cs.scene_file_path == R64_YARD
# R64 end (lane E)


# ------------------------------------------------------------------ taking hits
## Override: the damage this blow does after armour / a ward / a guard. -1 = blocked outright (a "tink", no damage).
func _modify_damage(info: HitInfo) -> int:
	return info.damage


## The blow came from in front of it (the side it faces).
func from_front(info: HitInfo) -> bool:
	var src: Vector2 = info.source_pos
	if info.attacker is Node2D and info.projectile == null:
		src = (info.attacker as Node2D).global_position
	return signf(src.x - global_position.x) == float(facing) or absf(src.x - global_position.x) < 1.0


func on_hit(info: HitInfo) -> bool:
	if dead or state == &"spawn":
		return false
	var frozen: bool = wake_px == SnowExam.ASLEEP_PX  # Run 41 E: an exam member waiting for its wave is frozen in its crust: a blow glances off (a tink), it does not wake it
	if not frozen:
		wake_px = 0.0  # Run 32 L: a blow wakes a standing enemy
	var want: int = -1 if (shield_f > 0 or frozen) else _modify_damage(info)
	# R54 begin: lane E: OPEN after a parried gold beat: the guard (shell, slab, armour) is down, every blow x3 (R54EnemyGold)
	if not frozen and R54Scope.enemies() and R54EnemyGold.is_open(self):
		want = R54EnemyGold.open_damage(info)
	# R54 end
	# R55D begin: lane D (Run 55): open after a set's parried gold beat with R54 ENEMY ATTACKS OFF
	if not frozen and not R54Scope.enemies() and R55Scope.attack_sets() and R54EnemyGold.is_open(self):
		want = R54EnemyGold.open_damage(info)
	# R55D end
	want = R35Combat.tell_armour(self, info, want)  # Run 35 C (rule C8): a braced enemy shrugs most of a blow off inside its tell
	if want < info.damage:  # Run 23 C (seam with lane A): the guard stopped or cut this blow; the hero side reads info's meta "guarded"
		info.set_meta(&"guarded", true)
		guarded_hit.emit(info, info.contact if info.contact != Vector2.ZERO else global_position + Vector2(float(facing) * 10.0, -30.0))
	if want < 0:
		blocked_hits += 1
		_on_blocked(info)
		return true
	var dealt: int = health.take(poise.scaled(want)) if want > 0 else 0
	hits_taken += 1
	# lane C (lead, 10 Nov): one call right after the damage; it does the hit-stop, the flash on feedback_flash_target(), the jitter,
	# the damage number (placed off the hero) and the hurt sound. No numbers or flash of our own.
	HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"weight": weight})
	if health.is_dead():
		die()
		return true
	var braced: bool = R35Combat.braced(self, info)  # Run 35 C (rule C8): inside its tell a blow neither fills its poise nor stuns it: the tell runs out
	var broke: bool = poise.add(_poise_of(info)) if not braced else false
	if broke:
		Events.poise_broken.emit(self)
		stagger(poise.stagger_frames)
	elif info.stun_f > 0 and not braced:
		stagger(info.stun_f)
	elif state in [&"idle", &"move", &"hurt"]:
		flinch_f = FLINCH_F
	if not broke and info.stun_f <= 0:
		R35Combat.flinch(self, info)  # Run 35 C (rule C4): a light enemy recoils from a blow in idle / walk / an early tell, once per lockout
	# knockback by weight (the hero's own momentum is never touched)
	var kb_mult: float = {&"light": 1.0, &"medium": 0.45, &"heavy": 0.0}.get(weight, 0.45) as float
	if kb_mult > 0.0 and state != &"attack" and not (Crunch.on() and info.team == &"hero"):  # Run 28 F: the crunch pushes it after its freeze (CrunchPop)
		var away: float = signf(global_position.x - info.source_pos.x)
		_kb = away * minf(absf(info.knockback.x), 220.0) * kb_mult
	# R52 begin: lane E (Run 52): which side the blow came from, for the hurt pose (hurt_back)
	_r52_hit_behind = not from_front(info)
	# R52 end
	_on_damaged(info, dealt)
	return true


## A finisher / special fills 1, a normal blow 0.34 (about three blows per point of poise).
func _poise_of(info: HitInfo) -> float:
	var amt: float = Poise.amount_of(info)
	return amt if amt > 0.0 else 0.34


func _on_damaged(_info: HitInfo, _dealt: int) -> void:
	pass


## A blocked blow: a steel spark at the contact and the block sound. Override to add more.
func _on_blocked(info: HitInfo) -> void:
	var at: Vector2 = info.contact if info.contact != Vector2.ZERO else global_position + Vector2(float(facing) * 10.0, -30.0)
	if not HitVariety.blocked_on():  # Run 23 A (seam): the hero side draws the steel spark; the crit star read as a damage look
		FxSpawner.spawn_in(get_tree(), &"hit_spark", at.round(), -facing, 0.0)
	play_sound(&"block")


func stagger(frames: int) -> void:
	if dead or frames <= 0:
		return
	interrupt()
	stagger_f = maxi(stagger_f, frames)
	if state != &"stagger":
		set_state(&"stagger")
		play_sound(&"stagger")


func _end_stagger() -> void:
	stagger_f = 0
	set_state(&"idle")
	cooldown_f = maxi(cooldown_f, 20)


# ------------------------------------------------------------------ statuses
## The two statuses this file handles: slow (half speed) and stun (cancels a tell: a stagger). Burn, bleed and shocked come from
## StatusEffects marks on `health`; a shocked mark counts as a short stun the first tick it is seen.
func apply_status(kind: StringName, frames: int) -> void:
	var mults: Dictionary = data.get("statuses", {})
	var f: int = roundi(float(frames) * float(mults.get(String(kind), 1.0)))
	if f <= 0:
		return
	match kind:
		&"slow":
			slow_f = maxi(slow_f, f)
		&"stun":
			if bool(data.get("stun_breaks_tell", true)) or state != &"tell":
				stagger(f)
				if FxSpawner.has_fx(&"status_shocked"):  # pick 22 (sparks crawling on the body), the same loop the shocked status shows
					FxSpawner.spawn_in(get_tree(), &"status_shocked", global_position + Vector2(0.0, -hurtbox.rect.size.y * 0.5), facing, 0.0)


func _tick_statuses() -> void:
	if slow_f > 0:
		slow_f -= 1
	if shield_f > 0:
		shield_f -= 1
		if shield_by == null or not is_instance_valid(shield_by) or (shield_by is IchorEnemy and (shield_by as IchorEnemy).dead):
			shield_f = 0  # its acolyte is gone: the ward drops at once
		if shield_f == 0:
			shield_by = null
	var shocked: bool = get_node_or_null(^"Status_shocked") != null
	if shocked and not _shock_seen:
		apply_status(&"stun", 24)
	_shock_seen = shocked


func statuses_now() -> Array[StringName]:
	var out: Array[StringName] = StatusEffects.active_on(self)
	if slow_f > 0:
		out.append(&"slow")
	if state == &"stagger":
		out.append(&"stun")
	return out


# ------------------------------------------------------------------ death
func die() -> void:
	if dead:
		return
	dead = true
	interrupt()
	set_state(&"die")
	hurtbox.enabled = false
	collision_layer = 0
	velocity.x = 0.0
	tell_mark.hide_tell()
	_show(&"death" if art != null and art.has_clip(&"death") else &"hurt")
	if deaths_on():
		var still_at: int = death_clip_f()
		die_fade_f = still_at + DEATH_HOLD_F
		die_end_f = die_fade_f + DEATH_FADE_F
	var at: Vector2 = global_position + Vector2(0.0, -float(hurtbox.rect.size.y) * 0.5)
	_death_burst(at)
	if IchorIcon.on() and bool(data.get("ichor_burst", false)):  # Run 45 M (GG 22 Nov: "some enemies need to drop it and have an animation when you pick it up"): a named enemy bursts into a spray of crystals that fly to the counter (the same amount)
		IchorPickup.burst(at.round(), ichor_drop)
	else:
		EnemyIchor.spawn(get_tree(), at, ichor_drop)  # lead (b1): the Ichor shards stay small and quick (the big pick-10 crystal is for dummies)
	play_sound(&"die")
	Events.enemy_died.emit(self, global_position, ichor_drop)
	_on_died()


func _on_died() -> void:
	pass


## The small Ichor burst of a death (pick 47). The Bloat Hound replaces it with its red blast.
func _death_burst(at: Vector2) -> void:
	IchorBurst.spawn(get_tree(), at.round(), _aura_colors()[1] as Color)
	if R29Fx.on() and String(get_script().resource_path).contains("/enemies/forest/"):
		# Run 29 F (leftover): the Forest's four throw bark flakes as they die. Run 31 F (GG note 12, the death bug's source): the sheet is a
		# LOOPING leaf storm and FxSpawner never frees a looping sheet (the caller owns it): every Forest kill left one spinning forever on
		# the spot. It plays once and goes. A fix, not a look: no switch.
		var s: AnimatedSprite2D = R29Fx.spawn(get_tree(), &"r29f_bark_death", global_position, facing)
		play_once(s)


## Run 31 F: a looping fx sheet spawned for one moment plays its loop once, then frees itself (never left running).
static func play_once(s: AnimatedSprite2D) -> void:
	if s != null and not s.animation_looped.is_connected(s.queue_free):
		s.animation_looped.connect(s.queue_free)
	if s != null and not s.animation_finished.is_connected(s.queue_free):
		s.animation_finished.connect(s.queue_free)


## Run 31 F: the tick the death drawing comes to rest (the clip's last drawing reached), counted from the blow. 0 when nothing plays.
func death_clip_f() -> int:
	if art == null or not art.ok or not art.has_clip(clip):
		return 0
	var cd: Dictionary = art.clips[clip]
	if bool(cd.get("loop", true)):
		return 0
	var n: int = art.frame_count(clip)
	var fps: int = maxi(1, int(cd["fps"]))
	return ((n - 1) * 60 + fps - 1) / fps + 60 / fps  # the last drawing shown for one drawing's time, then the hold counts


func _tick_die() -> void:
	velocity.y = minf(velocity.y + GRAVITY_PX_S2 * DT, MAX_FALL_PX_S)
	velocity.x = 0.0
	move_and_slide()
	state_f += 1
	if deaths_on():
		_tick_dissolve()
		return
	if state_f > DIE_F - 16:
		visible = (state_f / 2) % 2 == 0  # a whole-sprite blink: alpha stays 0 / 255
	if state_f >= DIE_F:
		queue_free()


## Run 31 F (ON): still until die_fade_f, then the body dissolves in an ordered dither (the shader discards whole art pixels by a 4x4 Bayer
## threshold: alpha stays 0 / 255), gone at die_end_f.
func _tick_dissolve() -> void:
	if state_f >= die_end_f:
		queue_free()
		return
	if state_f < die_fade_f:
		return
	if _dither == null:
		_dither = ShaderMaterial.new()
		_dither.shader = DITHER_SHADER
		body_sprite.material = _dither
	var k: float = float(state_f - die_fade_f + 1) / float(maxi(1, die_end_f - die_fade_f))
	_dither.set_shader_parameter(&"cut", clampf(k, 0.0, 1.0))


## Run 31 F: 0 = whole, 1 = gone (the dissolve's progress; companions that share the body's look read it). Always 0 while alive.
func death_cut() -> float:
	if not dead or not deaths_on() or state_f < die_fade_f:
		return 0.0
	return clampf(float(state_f - die_fade_f) / float(maxi(1, die_end_f - die_fade_f)), 0.0, 1.0)


# ------------------------------------------------------------------ drawing
## Override to pick the clip per state; the default: walk while moving, tell/attack clips, hurt while flinching.
func _animate() -> void:
	var want: StringName = &"idle"
	match state:
		&"tell":
			want = StringName(String(atk.get("clip_tell", "tell")))
		&"attack":
			want = StringName(String(atk.get("clip_attack", "attack")))
		&"recover":
			want = StringName(String(atk.get("clip_recover", "idle")))
		&"stagger":
			want = &"hurt"
		_:
			if flinch_f > 0 and art.has_clip(&"hurt"):
				want = &"hurt"
			elif absf(velocity.x) > 1.0:
				want = &"walk"
	_show(want)


func _show(c: StringName) -> void:
	if art == null or not art.ok:
		return
	# R52 begin: lane E (Run 52): a blow from behind shows the sheet's hurt_back (it lurches forward); a sheet without one plays its hurt as always
	if c == &"hurt" and _r52_hit_behind and art.has_clip(&"hurt_back"):
		c = &"hurt_back"
	# R52 end
	if r45_on and art.has_clip(StringName(String(c) + "_r45")):  # Run 45 M: a redone enemy's twin of a shipped clip (idle_r45, hurt_r45, death_r45 ...) replaces it while its row is ON
		c = StringName(String(c) + "_r45")
	# R54 begin: lane E: a redone attack clip's twin (pounce_strike_r54 ...): the art holds one only with F2 WORLD > R54 ENEMY ATTACKS ON (EnemyArt key |r54)
	if art.has_clip(StringName(String(c) + "_r54")) and R54Scope.enemies():
		c = StringName(String(c) + "_r54")
	# R54 end
	# R55A begin: lane A (Run 55): a redone clip's twin (EnemyArt.r55_twin: <attack id>_<tell|attack|recover>_r55 by state, else <clip>_r55); the art holds one only with F2 WORLD > R55 ENEMY ANIM ON (key |r55)
	c = EnemyArt.r55_twin(art, c, state, atk_id)
	# R55A end
	if not art.has_clip(c):
		c = &"idle"
	if c != clip:
		clip = c
		clip_t = 0


## The frame index of the current clip (a subclass may pin one, e.g. hold the wind-up drawing).
func _frame_index() -> int:
	# R55A begin: lane A (Run 55): an _r55 clip plays its own tick holds whatever the kind's R45 row (EnemyArt loads one only with R55 ENEMY ANIM ON)
	if art != null and art.ok and String(clip).ends_with("_r55"):
		var r55_i: int = _r45_index()
		if r55_i >= 0:
			return r55_i
	# R55A end
	if r45_on and art != null and art.ok:  # Run 45 M: a redone clip is stretched over the state's data ticks by its holds
		var hi: int = _r45_index()
		if hi >= 0:
			return hi
	# R52 begin: lane E (Run 52): the same reel as the hurt clip, on hurt_back's last drawings
	if clip == &"hurt_back" and state == &"stagger":
		return _reel_index_of(&"hurt_back")
	# R52 end
	if clip == &"hurt" and state == &"stagger":
		return _reel_index()
	if state == &"recover":
		return _settle_index()
	return art.frame_at(clip, clip_t)


## Run 45 M: the drawing of a redone clip: its holds stretched over the tell / active / recover ticks of the running attack (data); another state loops it at its own holds. -1 = not a held clip.
func _r45_index() -> int:
	var cd: Dictionary = art.clips.get(clip, {}) as Dictionary
	var holds: Array = cd.get("holds", []) as Array
	if holds.is_empty():
		return -1
	var total: int = 0
	for h: Variant in holds:
		total += maxi(1, int(h))
	var f: int = clip_t
	match state:
		&"tell":
			f = state_f
			total = maxi(int(atk.get("tell_f", MIN_TELL_F)), min_tell())
		&"attack":
			f = state_f
			total = maxi(int(atk.get("active_f", 6)), 1)
		&"recover":
			f = state_f
			total = maxi(int(atk.get("recover_f", 20)), 1)
		_:
			f = clip_t % maxi(total, 1) if bool(cd.get("loop", false)) else clip_t  # a loop clip repeats; a one-shot (hurt, death) holds its last drawing
	return art.hold_index(clip, f, total)


## i23c (a capture-free probe of drawings held > 12 ticks): for a type with no recovery drawing of its own (the base path),
## once a one-shot clip has played out during the recovery, it settles on its last two drawings, trading every SETTLE_F ticks (whole
## drawings, nothing held over 12 ticks).
const SETTLE_F: int = 8


func _settle_index() -> int:
	var cd: Dictionary = art.clips.get(clip, {})
	var n: int = art.frame_count(clip)
	if cd.is_empty() or bool(cd.get("loop", true)) or n < 2:
		return art.frame_at(clip, clip_t)
	var fps: int = maxi(1, int(cd["fps"]))
	var end_t: int = ((n - 1) * 60 + fps - 1) / fps
	if clip_t < end_t + SETTLE_F:
		return art.frame_at(clip, clip_t)
	return n - 2 if ((clip_t - end_t - SETTLE_F) / SETTLE_F) % 2 == 0 else n - 1


## Run 21 B (P3: the Thrall and the Lancer held their last hurt drawing 33 ticks through a 60-tick stagger): once the one-shot hurt clip
## has played, the stagger reels on its last three drawings, back and forth, each held REEL_F ticks (whole drawings, no new art).
## (Run 22 C1: the F2 switch is retired, GG 13 Nov; this is how it always plays.)
const REEL_F: int = 6


func _reel_index() -> int:
	var n: int = art.frame_count(&"hurt")
	var fps: int = maxi(1, int((art.clips[&"hurt"] as Dictionary)["fps"]))
	var end_t: int = ((n - 1) * 60 + fps - 1) / fps  # the tick the clip reaches its last drawing
	if n < 3 or clip_t < end_t + REEL_F:
		return art.frame_at(clip, clip_t)
	var k: int = ((clip_t - end_t - REEL_F) / REEL_F) % 4
	return [n - 2, n - 3, n - 2, n - 1][k]
# R52 begin: lane E (Run 52): the reel of another one-shot hurt clip (hurt_back): the same rhythm as _reel_index


func _reel_index_of(c: StringName) -> int:
	var n: int = art.frame_count(c)
	var fps: int = maxi(1, int((art.clips[c] as Dictionary)["fps"]))
	var end_t: int = ((n - 1) * 60 + fps - 1) / fps
	if n < 3 or clip_t < end_t + REEL_F:
		return art.frame_at(clip, clip_t)
	return [n - 2, n - 3, n - 2, n - 1][((clip_t - end_t - REEL_F) / REEL_F) % 4]
# R52 end


func _draw_frame() -> void:
	if art == null or not art.ok:
		return
	var i: int = _frame_index()
	var pc: StringName = clip  # Run 22 C: a subclass may borrow a drawing of another clip (the Ox's one-drawing hurt clip)
	var ov: Array = _pose_override()
	if not ov.is_empty():
		pc = ov[0] as StringName
		i = int(ov[1])
	var flash: bool = _flash_f > 0  # only our own flashes (a blocked blow); hits flash through lane C
	body_sprite.texture = art.tex(pc, i, "flash" if flash else "frames")
	# R54 begin: lane E: a gold beat's drawing: its baked crimson tell pixels in the parry gold (EnemyArt.r54_gold_tex)
	if not flash and R54EnemyGold.cue_gold(self):
		body_sprite.texture = art.r54_gold_tex(pc, i)
	# R54 end
	aura_sprite.texture = art.tex(pc, i, "aura")
	body_sprite.flip_h = facing < 0
	aura_sprite.flip_h = facing < 0
	paint_sprite.flip_h = facing < 0
	aura_sprite.visible = not dead
	# the tell: the rim in the tell colour for the whole tell, and the attacking part painted (data tell_paint) on the bright ticks
	var rk: StringName = tell_kind_now()
	var bright: bool = (tell_mark.t / 2) % 2 == 0
	if rk != &"" and not dead:
		var tc: Array = TELL_COLORS.get(rk, TELL_COLORS[&"red"])
		aura_sprite.modulate = (tc[0] if bright else tc[1]) as Color
		var tp: Dictionary = data.get("tell_paint", {})
		# pulse: the whole painted part shows on the bright ticks only (a filled flash in pulses, b2 critic: the Ox, the Miner)
		paint_sprite.visible = not tp.is_empty() and (bright or not bool(tp.get("pulse", false)))
		if paint_sprite.visible:
			paint_sprite.texture = art.paint_mask(pc, i, tp)
			paint_sprite.modulate = (tc[0] if bright else tc[1]) as Color  # never the white core: white reads as a hit flash
	else:
		aura_sprite.modulate = aura_color
		paint_sprite.visible = false
	# keep the feet on the anchor when mirrored: the cell is drawn from -anchor, so a flip mirrors around the cell centre
	var off: Vector2 = -Vector2(art.anchor_of(pc))  # Run 45 M: a redone clip's own anchor and cell
	if facing < 0:
		off.x = -float(art.cell_of(pc).x - 1 - art.anchor_of(pc).x)
	body_sprite.offset = off
	aura_sprite.offset = off
	paint_sprite.offset = off


## Run 22 C: [clip, drawing index] to draw instead of the current clip's drawing, or [] (nothing borrowed).
func _pose_override() -> Array:
	return []


## The tell colour showing right now (&"" when no tell is up): the tell mark's kind (a subclass may show a gold window inside an attack).
func tell_kind_now() -> StringName:
	return tell_mark.kind if tell_mark != null else &""


# ------------------------------------------------------------------ sound
## data sounds: {tell, attack, hurt, die, block, stagger} -> an enemy_* event id in data/sfx_map.json.
func play_sound(what: StringName) -> void:
	var snds: Dictionary = data.get("sounds", {})
	var id: String = String(snds.get(String(what), ""))
	# R61S begin
	if is_inside_tree() and R61Sfx.enemy_sound(self, what):
		return  # Run 61 S (N10, SOUND > R61 SFX): the kind's OWN tell / attack / death for a cell its data leaves empty or generic (data/audio/r61_sfx.json)
	# R61S end
	# R53 begin
	if id == "" and is_inside_tree() and R53Scope.audio():
		R53Sound.enemy_sound(get_tree(), self, enemy_id, what)  # Run 53 lane A (F2 MUSIC > R53 AUDIO, Snow + Wasteland): a kind whose data names no tell gets a NEW one (bank enemy_sounds)
		return
	# R53 end
	if id != "" and is_inside_tree():
		SoundCues.play_id(get_tree(), StringName(id))


# ------------------------------------------------------------------ lane C hooks (HitFeedback reads these)
func feedback_weight() -> StringName:
	return weight


func feedback_flash_target() -> CanvasItem:
	return body_sprite


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	var snds: Dictionary = data.get("sounds", {})
	return StringName(String(snds.get("hurt", "")))


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["id"] = String(enemy_id)
	d["hp"] = health.hp
	d["atk"] = String(atk_id)
	d["hits"] = hits_taken
	d["blocked"] = blocked_hits
	return d


# ------------------------------------------------------------------ the tell mark and the motes
## The tell: a 4-point star on the attacking part, gold (parry) or red (dodge), blinking bright / mid every 2 ticks and
## growing 3 -> 6 px over the tell, with a 1 px ring of the mid colour on the bright ticks. Whole pixels, palette colours, drawn above the body and the aura.
class TellMark extends Node2D:
	var kind: StringName = &""
	var at: Vector2 = Vector2.ZERO
	var facing: int = 1
	var total_f: int = 15
	var t: int = 0

	func show_tell(k: StringName, local_at: Vector2, frames: int) -> void:
		kind = k
		at = local_at
		total_f = frames
		t = 0
		visible = true
		queue_redraw()

	func hide_tell() -> void:
		kind = &""
		visible = false
		queue_redraw()

	func is_up() -> bool:
		return kind != &""

	func _physics_process(_delta: float) -> void:
		if kind == &"":
			return
		var parent: Actor = get_parent() as Actor
		if parent != null and parent.hitstop_f > 0:
			return
		t += 1
		if parent != null:
			facing = parent.facing
		queue_redraw()

	func _draw() -> void:
		if kind == &"":
			return
		var cols: Array = IchorEnemy.TELL_COLORS.get(kind, IchorEnemy.TELL_COLORS[&"red"])
		var c: Vector2 = Vector2(at.x * float(facing), at.y).round()
		var r: int = 3 + mini(3, (t * 4) / maxi(total_f, 1))
		var bright: bool = (t / 2) % 2 == 0
		var arm: Color = cols[0] if bright else cols[1]
		draw_rect(Rect2(c + Vector2(-1, -1), Vector2(3, 3)), cols[2])
		for i: int in range(2, r + 1):
			var col: Color = arm if i < r else cols[1]
			draw_rect(Rect2(c + Vector2(i, 0), Vector2.ONE), col)
			draw_rect(Rect2(c + Vector2(-i, 0), Vector2.ONE), col)
			draw_rect(Rect2(c + Vector2(0, i), Vector2.ONE), col)
			draw_rect(Rect2(c + Vector2(0, -i), Vector2.ONE), col)
		for d: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
			draw_rect(Rect2(c + d, Vector2.ONE), cols[0] if bright else cols[1])
		if bright:
			for d2: Vector2 in [Vector2(-3, -1), Vector2(-3, 1), Vector2(3, -1), Vector2(3, 1), Vector2(-1, -3), Vector2(1, -3), Vector2(-1, 3), Vector2(1, 3)]:
				draw_rect(Rect2(c + d2, Vector2.ONE), cols[1])


## 2-3 single-pixel motes in the family colour rising slowly around the body and wrapping (deterministic, no randomness).
class AuraMotes extends Node2D:
	var enemy: IchorEnemy = null
	var color: Color = Color("86e03a")
	var t: int = 0

	func _physics_process(_delta: float) -> void:
		if enemy == null or enemy.hitstop_f > 0:
			return
		t += 1
		if t % 3 == 0:
			queue_redraw()

	func _draw() -> void:
		if enemy == null or enemy.dead:
			return
		var r: Rect2 = enemy.hurtbox.rect
		var n: int = 3 if r.size.y >= 30.0 else 2
		if enemy.shield_f > 0:  # Run 21 B: an unbroken 1 px ring of the acolyte's outline green, a bright arc turning on it
			var cx2: float = r.get_center().x
			var cy2: float = r.get_center().y
			var rx2: float = r.size.x * 0.5 + 5.0
			var ry2: float = r.size.y * 0.5 + 4.0
			var pts: int = int(TAU * maxf(rx2, ry2)) + 8  # enough points that no pixel of the ring is skipped
			var arc: int = (t * 2) % pts
			for k: int in pts:
				var a2: float = TAU * float(k) / float(pts)
				var lit: bool = posmod(k - arc, pts) < 8
				draw_rect(Rect2(Vector2(cx2 + cos(a2) * rx2, cy2 + sin(a2) * ry2).round(), Vector2.ONE), Color("86e03a") if lit else Color("1f4420"))  # the ring a step darker than the pulse (the lead: the rings were the brightest thing in the wave)
		elif enemy.shield_f > 0:  # warded by an acolyte: a 1 px ring of the acolyte's green around the body, every other pixel turning
			var cx: float = r.get_center().x
			var cy: float = r.get_center().y
			var rx: float = r.size.x * 0.5 + 5.0
			var ry: float = r.size.y * 0.5 + 4.0
			for k: int in 40:
				if (k + t / 3) % 2 == 0:
					var a: float = TAU * float(k) / 40.0
					draw_rect(Rect2(Vector2(cx + cos(a) * rx, cy + sin(a) * ry).round(), Vector2.ONE), Color("86e03a"))
		if enemy.slow_f > 0:  # slowed: frost at the feet (soul-ink blue chips along the floor line, blinking)
			var w: int = int(r.size.x)
			for k: int in range(0, w + 4, 3):
				if (k + t / 6) % 2 == 0:
					draw_rect(Rect2(Vector2(r.position.x - 2.0 + float(k), -1.0), Vector2(2, 1)), Color("4666e0"))
					draw_rect(Rect2(Vector2(r.position.x - 2.0 + float(k), -2.0), Vector2.ONE), Color("b5b4d0"))
		for i: int in n:
			var period: int = 90 + i * 23
			var k: int = (t + i * 37) % period
			var y: float = r.end.y - 4.0 - (r.size.y + 6.0) * float(k) / float(period)
			var side: float = -1.0 if i % 2 == 0 else 1.0
			var x: float = side * (r.size.x * 0.5 + 2.0 + float((k / 20) % 2))
			draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE), color)
