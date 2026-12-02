class_name R63Hex
extends RefCounted
## Run 63 H (B4, docs/goal63/MOMENTS_headmaster.md s. 3a; GG 1 Dec: "headmaster should inflict debuffs randomly like no double jump no grapple no
## right click ... and it should indicate that on the screen itself"): the Headmaster's HEX. At 66 % and 33 % of his health (behind BOSSES > R63 WAR
## + HALL BOSS) he casts it: a 40-tick tell (TELLING: what it will seal), then ONE of double jump / grapple / special is sealed for 12 s.
## The hero's code asks sealed() (Hero.air_jump_max, Grapple.enabled, HeroCombat._start_special: one # R63H line each); K's HUD draws the
## crossed icon and the countdown from sealed() / telling() / left_f(); the boss also draws them over the hero's head.
## The seal belongs to the boss that cast it: when that node is gone (a retry, a scene change, the death) nothing is sealed.

const KINDS: Array[StringName] = [&"double_jump", &"grapple", &"special"]
const SEAL_F: int = 720  ## 12 s
const TELL_F: int = 40

static var _sealed: StringName = &""
static var _left: int = 0
static var _telling: StringName = &""
static var _owner_id: int = 0
static var log: Array[String] = []  ## tests: "tell:<kind>", "seal:<kind>", "clear"


static func _owner_alive() -> bool:
	if _owner_id == 0:
		return false
	var o: Object = instance_from_id(_owner_id)
	return o != null and is_instance_valid(o) and o is Node and (o as Node).is_inside_tree()


## The thing sealed now (&"" = nothing): &"double_jump", &"grapple" or &"special".
static func sealed() -> StringName:
	if _left <= 0 or not _owner_alive():
		return &""
	return _sealed


## The thing his tell is about to seal (&"" = no tell running): the HUD blinks its icon.
static func telling() -> StringName:
	if not _owner_alive():
		return &""
	return _telling


## Ticks left on the seal (0 = none).
static func left_f() -> int:
	return _left if sealed() != &"" else 0


## Whole seconds left, for the countdown (12 .. 1; 0 = none).
static func left_s() -> int:
	return int(ceil(float(left_f()) / 60.0))


static func tell(owner: Node, what: StringName) -> void:
	_owner_id = owner.get_instance_id()
	_telling = what
	log.append("tell:" + String(what))


static func seal(owner: Node, what: StringName, frames: int = SEAL_F) -> void:
	_owner_id = owner.get_instance_id()
	_telling = &""
	_sealed = what
	_left = frames
	log.append("seal:" + String(what))


## One tick of the seal; called by its owner's own tick (a frozen or gone owner stops it).
static func tick(owner: Node) -> void:
	if owner.get_instance_id() != _owner_id:
		return
	if _left > 0:
		_left -= 1
		if _left == 0:
			_sealed = &""


## The owner's fight ended / it left the tree / a retry: nothing is sealed.
static func clear(owner: Node = null) -> void:
	if owner != null and owner.get_instance_id() != _owner_id:
		return
	_sealed = &""
	_left = 0
	_telling = &""
	_owner_id = 0
	log.append("clear")


## Which kind the hex seals: by the fight's rng among the ones he owns (`owned`), never one already sealed this fight (`used`).
static func pick(rng: RandomNumberGenerator, owned: Array[StringName], used: Array[StringName]) -> StringName:
	var pool: Array[StringName] = []
	for k: StringName in KINDS:
		if owned.has(k) and not used.has(k):
			pool.append(k)
	if pool.is_empty():
		for k: StringName in KINDS:
			if owned.has(k):
				pool.append(k)
	if pool.is_empty():
		return &""
	return pool[rng.randi_range(0, pool.size() - 1)]


static func reset_for_test() -> void:
	_sealed = &""
	_left = 0
	_telling = &""
	_owner_id = 0
	log.clear()
