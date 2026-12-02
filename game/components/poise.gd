class_name Poise
extends RefCounted
## Run 04B B1 (plan contract): the stagger meter of a boss, and of the training dummy (same code).
## Only finishers and specials fill it; normal hits never stun a boss. A full meter breaks: the owner staggers for `stagger_frames`
## (Run 11: 90 = 1.5 s, the punish window; it was 72), takes damage x1.3 while broken, and the meter starts again empty when the stagger ends.
## Run 11 lane C (FEEL_SPECS C11): the bosses use it now (they never did). A boss's meter grows by POISE GROWTH after each break (no break
## spam), a break is a big moment (HitFeedback.break_moment: freeze 12, white-gold flash 8; a 4 px shake for 16 f; the sting), and it emits
## Events.poise_broken(owner) and, for a boss, Events.boss_punish(owner, true) ... (owner, false) when the stagger ends.
## Frames are the OWNER's ticks: call tick() once per _tick(), so the owner's own hit-stop pauses the stagger too.
##
## Usage (lane C, per boss):
##   var poise: Poise = Poise.new()                    # in _ready()
##   poise.setup(&"sapheart", self)                    # F2 COMBAT > IMPACT: sapheart 4, desire 5, worm 4, dummy 4 finishers to break
##   poise.broken.connect(_on_poise_broken)            # _on_poise_broken(frames: int): kneel / reel for `frames`, play your stagger pose
##   poise.recovered.connect(_on_poise_recovered)      # the stagger is over: back to the fight
##   # in the Hurtbox on_hit(info: HitInfo):
##   poise.hit(info)                                   # fills it by the blow's tier (finisher and special 1.0, anything else 0)
##   var dealt: int = health.take(poise.scaled(info.damage))   # x1.3 while broken, whole numbers
##   # in _tick():  poise.tick()
## The stagger sting (SoundCues boss_stagger_sting), a 3 px shake and a white-gold flash cue (`flash_f`) fire on the break; the pose is yours.

signal broken(stagger_frames: int)
signal recovered()

const TAB: String = "IMPACT"
const DEFAULT_MAX: Dictionary[StringName, float] = {&"sapheart": 4.0, &"desire": 5.0, &"worm": 4.0, &"dummy": 4.0}
const BOSS_IDS: Array[StringName] = [&"sapheart", &"desire", &"worm"]
const STAGGER_F: float = 90.0  ## Run 11: 1.5 s punish window (Run 04B: 72)
const BOSS_ROW: StringName = &"r11c_boss_poise"
const GROWTH: float = 2.0  ## Run 11: finishers a boss's meter grows by after each break (the fight bot's 70 s Golem fight: breaks at 4, 10, 18, 28, 40 finishers)
const FLASH_F: int = 8  ## frames the owner should flash white-gold after a break (a hint for the owner's draw code)

var id: StringName = &""
var max_value: float = 4.0
var value: float = 0.0
var stagger_frames: int = 72
var damage_mult: float = 1.3
var stagger_left: int = 0
var breaks: int = 0
var owner_node: Node = null
var _carry: float = 0.0
var base_max: float = 4.0  ## the meter before any growth


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"poise_sapheart", "POISE: SAPHEART (FINISHERS)", "finishers and specials it takes to break the Forest boss's poise (Run 28: the Golem is gone)", 1.0, 12.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"poise_desire", "POISE: DESIRE (FINISHERS)", "finishers and specials it takes to break Desire's poise", 1.0, 12.0, 1.0, 5.0)
	F2Tunables.add_number(TAB, &"poise_worm", "POISE: WORM (FINISHERS)", "finishers and specials it takes to break the Veinwyrm's poise", 1.0, 12.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"poise_dummy", "POISE: DUMMY (FINISHERS)", "the same for the training dummy (0 = the dummy has no poise)", 0.0, 12.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"poise_stagger_f", "STAGGER LENGTH (F)", "frames a broken boss stays staggered: the punish window (90 = 1.5 s)", 12.0, 240.0, 6.0, STAGGER_F)
	F2Tunables.add_number(TAB, &"poise_dmg_mult", "DAMAGE WHILE STAGGERED (X)", "damage times this while the poise is broken", 1.0, 3.0, 0.1, 1.3)
	F2Tunables.add_number(TAB, &"poise_w_finisher", "FINISHER FILLS", "poise one finisher adds (1 = a quarter of a 4-finisher boss's)", 0.0, 4.0, 0.25, 1.0)
	F2Tunables.add_number(TAB, &"poise_w_special", "SPECIAL FILLS", "poise one special hit adds", 0.0, 4.0, 0.25, 1.0)
	F2Tunables.add_toggle(TAB, BOSS_ROW, "R11 BOSS POISE", "ON (Run 11): finishers and specials fill a boss's poise; full, it reels for the punish window and takes more damage. OFF: bosses have no poise (Run 10)", true)
	F2Tunables.add_number(TAB, &"poise_growth", "POISE GROWTH PER BREAK", "a boss's meter grows by this many finishers after each break (2: a 4-finisher boss breaks about 5 times in a 70 s fight)", 0.0, 6.0, 0.5, GROWTH)
	for id_var: StringName in [&"poise_sapheart", &"poise_desire", &"poise_worm", &"poise_dummy", &"poise_dmg_mult", &"poise_w_finisher", &"poise_w_special", &"poise_growth"]:
		F2Tunables.mark_advanced(id_var)


## The F2 meter size for an owner id (sapheart, desire, worm, dummy).
static func max_for(owner_id: StringName) -> float:
	var row: StringName = StringName("poise_%s" % owner_id)
	return maxf(0.0, F2Tunables.get_f(row, float(DEFAULT_MAX.get(owner_id, 4.0))))


## What a blow adds to the meter: finishers and specials by their F2 weight, everything else (and enemy blows) nothing.
static func amount_of(info: HitInfo) -> float:
	if info == null or not Impact.enabled():
		return 0.0
	match info.tier:
		Impact.FINISHER:
			return F2Tunables.get_f(&"poise_w_finisher", 1.0)
		Impact.SPECIAL:
			return F2Tunables.get_f(&"poise_w_special", 1.0)
	return 0.0


## Sets the meter size and the stagger from F2 for `owner_id`. `owner` is only used to reach the SceneTree for the sting and the shake.
func setup(owner_id: StringName, owner: Node = null) -> Poise:
	id = owner_id
	owner_node = owner
	max_value = max_for(owner_id)
	base_max = max_value
	stagger_frames = roundi(F2Tunables.get_f(&"poise_stagger_f", STAGGER_F))
	damage_mult = F2Tunables.get_f(&"poise_dmg_mult", 1.3)
	value = minf(value, max_value)
	return self


func is_broken() -> bool:
	return stagger_left > 0


## 0..1: how full the meter is (1 while broken).
func fill() -> float:
	if stagger_left > 0:
		return 1.0
	return clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0


## Adds poise. Returns true when this add broke it. Nothing is added while already broken, or when the meter size is 0 (no poise).
func add(amount: float) -> bool:
	if amount <= 0.0 or max_value <= 0.0 or stagger_left > 0:
		return false
	value += amount
	if value + 0.0001 < max_value:
		return false
	value = 0.0
	stagger_left = stagger_frames
	breaks += 1
	if is_boss():
		max_value += maxf(0.0, F2Tunables.get_f(&"poise_growth", GROWTH))
	_on_break()
	broken.emit(stagger_frames)
	return true


## The blow as the Hurtbox on_hit sees it: adds amount_of(info). Returns true when it broke the poise.
func hit(info: HitInfo) -> bool:
	return add(amount_of(info))


## Damage with the broken bonus, whole numbers; the fraction is carried to the next blow, so x1.3 is really +30% over a stagger
## (a one-point blow becomes 1, 1, 2, 1, 1, 2 ... instead of never growing).
func scaled(damage: int) -> int:
	if stagger_left <= 0 or damage <= 0:
		return damage
	var want: float = float(damage) * damage_mult + _carry
	var n: int = maxi(damage, floori(want + 0.0001))
	_carry = clampf(want - float(n), 0.0, 1.0)
	return n


## One tick of the OWNER (not of the physics server): counts the stagger down; emits `recovered` on the last one.
func tick() -> void:
	if stagger_left <= 0:
		return
	stagger_left -= 1
	if stagger_left == 0:
		if is_boss() and owner_node != null and owner_node.is_inside_tree():
			Events.boss_punish.emit(owner_node, false)
		recovered.emit()


func reset() -> void:
	max_value = base_max
	value = 0.0
	stagger_left = 0
	_carry = 0.0


## A boss meter (sapheart, desire, worm), not the dummy's.
func is_boss() -> bool:
	return id in BOSS_IDS


## True when a boss's poise is on (F2 R11 BOSS POISE).
static func boss_on() -> bool:
	if not F2Tunables.has(BOSS_ROW):
		register_f2()
	return F2Tunables.get_b(BOSS_ROW, true)


func _on_break() -> void:
	var tree: SceneTree = owner_node.get_tree() if owner_node != null and owner_node.is_inside_tree() else null
	if tree == null:
		return
	SoundCues.play(tree, &"boss_stagger_sting")
	Events.poise_broken.emit(owner_node)
	if is_boss():
		Events.camera_shake.emit(4, 16)
		HitFeedback.break_moment(owner_node)
		Events.boss_punish.emit(owner_node, true)
	else:
		Events.camera_shake.emit(3, 10)
