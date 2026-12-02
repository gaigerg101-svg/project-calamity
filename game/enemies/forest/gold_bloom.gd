class_name GoldBloom
extends IchorEnemy
## Run 45 lane M, item 5 (GG 22 Nov: "you shouldn't start the forest with a parry ... the parry should be an enemy that shoots a slow projectile"): the PARRY teacher of the Forest, a re-used Lantern Bloom
## (data game/enemies/forest/forest_gold_bloom.json, art assets/enemies/forest/gold_bloom/). Rooted: it never moves, so it cannot be run past and nothing chases him while he learns.
##   * show it:    in range (range_px, farther than min_px) its bulb rises and goes GOLD for the whole tell (tell_f 42, gold from gold_from_f), a gold SLOW seed (GoldSeed) forms at the bulb;
##   * try it:     the seed leaves on the tell's last tick and crawls at him (>= 100 ticks over the way, never faster than 1.9 px a tick); the FIRST gold tell a hero sees grants the parry
##                 (Kit.unlock(&"parry"), once) and shows the PARRY key cap until he parries one, the Bloom dies, or he walks away; a miss costs one hit (damage 1) and the Bloom tries again after cooldown_f;
##   * use it:     a perfect parry (F as the seed reaches him) sends the seed back: it kills the Bloom (parried_dmg 5 = its hp) with a golden burst, scarce mana +10 (the BEGIN rule);
##   * under pressure: placed (lane W) alone first, then beside another threat on the next screen.
## OFF (F2 WORLD > R45 REAL ATTACKS off) the Bloom is not placed (it frees itself), as Run 44: the first Mawroot teaches the parry.

const SEED_FLIGHT_F: int = 110  ## ticks the seed takes to cross 190 px: a slow shot
const TEACH_SHOTS: int = 2  ## the cap shows for the first (held) gold shot and one more, and goes at the first parry
static var parry_taught: bool = false
static var granted_at_shot: int = 0  ## tests: which shot granted the parry (1 = the first)

var seeds: int = 0
var _keys: OpeningKeyPrompt = null
var _keys_layer: CanvasLayer = null
var _pending: GoldSeed = null
var _tells: int = 0
var parried_back: int = 0  ## tests
# R56A begin (lane T's first-meeting hook, ANSWERS 6): where the PARRY cap stands. "bloom" = today (beside the Bloom, on his side); "path" = planted on
## the floor halfway along the seed's path. Lane T sets it per placed Bloom (this var, or the data key "first_meet_cap_at"); "" = read the data (default "bloom").
var first_meet_cap_at: String = ""


func cap_at() -> String:
	return first_meet_cap_at if first_meet_cap_at != "" else String(data.get("first_meet_cap_at", "bloom"))


func _cap_x() -> float:
	if cap_at() == "path":
		if _pending != null and is_instance_valid(_pending):
			return roundf((_pending.from_pos.x + _pending.to_pos.x) * 0.5)
		return roundf((global_position.x + hero.global_position.x) * 0.5)
	return global_position.x + signf(hero.global_position.x - global_position.x) * HintTable.plant_px()
# R56A end


static func reset_for_test() -> void:
	parry_taught = false
	granted_at_shot = 0


func _setup() -> void:
	R45mAttacks.register_f2()
	if not R45mAttacks.on():
		set_physics_process(false)
		visible = false
		queue_free.call_deferred()  # F2 R45 REAL ATTACKS OFF: the Forest is Run 44's (the Mawroot teaches the parry)
		return
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	velocity.x = 0.0
	face_hero()
	if _keys != null and hero_dist() > 260.0:
		_unteach()
	var d: float = hero_dist()
	if cooldown_f <= 0 and d <= float(data.get("range_px", 260)) and d >= float(data.get("min_px", 90)) and absf(hero.global_position.y - global_position.y) < 120.0 and not _seed_alive():
		begin_attack(&"seed")
		return
	if state != &"idle":
		set_state(&"idle")


func _seed_alive() -> bool:
	return _pending != null and is_instance_valid(_pending)


func _on_tell_start(_id: StringName) -> void:
	_tells += 1
	var from: Vector2 = global_position + Vector2(float(facing) * 2.0, -42.0)
	var tgt: Vector2 = hero.global_position + Vector2(0.0, -16.0)
	_pending = GoldSeed.spawn(get_parent(), from.round(), tgt, int(data.get("seed_flight_f", SEED_FLIGHT_F)), int((atk as Dictionary).get("damage", 1)), self, int(data.get("parried_dmg", 5)))
	_pending.visible = false  # it forms at the bulb during the tell and leaves on the last tick (_tell_tick shows it)
	_pending.set_physics_process(false)
	seeds += 1


func _tell_tick(_id: StringName, f: int) -> void:
	velocity.x = 0.0
	var gold_f: int = int(data.get("gold_from_f", 14))
	if f == gold_f and not parry_taught and not Kit.has(&"parry"):
		if Kit.unlock(&"parry", global_position):  # the first gold shot a hero sees grants the parry (BEATS row 9, Run 45)
			granted_at_shot = _tells
			_teach()
	if _pending != null and is_instance_valid(_pending):
		_pending.global_position = (global_position + Vector2(float(facing) * 2.0, -42.0 - float(mini(f, 12)) * 0.5)).round()
		_pending.visible = f >= gold_f


func _on_attack_start(_id: StringName) -> void:
	if _pending != null and is_instance_valid(_pending):
		_pending.visible = true
		_pending.set_physics_process(true)  # the seed leaves


func _on_interrupted(_id: StringName) -> void:
	if _pending != null and is_instance_valid(_pending) and _pending.age == 0:
		_pending.queue_free()  # a Bloom cut in its tell never spits
		_pending = null


## The seed was parried: it flies back at the Bloom (GoldSeed calls this on its owner).
func on_seed_parried(_s: GoldSeed) -> void:
	parry_taught = true
	_unteach()


## The parried seed arrived home: it kills the Bloom (damage = parried_dmg, through the normal damage path so hit-stop, flash and the death run).
func on_seed_returned(_s: GoldSeed, dmg: int) -> void:
	parried_back += 1
	if dead:
		return
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.damage = dmg
	info.team = &"hero"
	info.kind = &"red"
	info.source_pos = hero.global_position if hero != null else global_position
	info.contact = global_position + Vector2(0.0, -34.0)
	on_hit(info)


## True while the tell shows its gold (the bulb): the whole tell from gold_from_f.
func gold_now() -> bool:
	return state == &"tell" and state_f >= int(data.get("gold_from_f", 14))


func tell_kind_now() -> StringName:
	if state == &"tell" and not gold_now():
		return &""
	return super.tell_kind_now()


func _teach() -> void:
	if parry_taught or hero == null or not bool(data.get("teach_parry", true)):
		return
	if _tells > TEACH_SHOTS:
		parry_taught = true
		_unteach()
		return
	if _keys == null:
		_keys_layer = CanvasLayer.new()
		_keys_layer.name = "ParryLesson"
		_keys_layer.layer = 50
		add_child(_keys_layer)
		_keys = OpeningKeyPrompt.new()
		_keys.name = "KeyPrompt"
		_keys.avoid = hero
		_keys_layer.add_child(_keys)
	# R56A begin (the cap's place: cap_at(); "bloom" is the line it replaces, exactly)
	_keys.plant_at = Vector2(_cap_x(), global_position.y)
	# R56A end
	_keys.show_lesson("parry")


func _unteach() -> void:
	if is_instance_valid(_keys_layer):
		_keys_layer.queue_free()
	_keys_layer = null
	_keys = null


func _exit_tree() -> void:
	_unteach()


func teaching() -> bool:
	return is_instance_valid(_keys) and _keys.visible
