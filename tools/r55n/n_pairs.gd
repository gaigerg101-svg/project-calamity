extends "res://tools/r37/e_pairs.gd"
## Run 55 lane N: the first-timer person bot (tools/r37/e_pairs.gd, by path: its reaction times, misreads and fighting are untouched) + the ONE
## learned answer of each of lane N's kinds, the way every other kind has its own branch in _dodge (the stump's parry, the warden's jump ...):
##   * the Rime Fencer: step back out of a read red thrust; F in the gold finisher's window (tf-7 .. tf-2, the stump's rule); jump the read sweep;
##   * the Rime Cantor: F as its gold mote reaches him (a first meeting misreads 35 % like any tell); step back out of the read crook hook;
##   * the Wire Sapper: jump the read sweep; step back out of the read lunge.
## tools/r55n/e_room_n55.gd swaps the room bot's helper to this script (set_script) before the first fight.

var _mote_misread: Dictionary[int, bool] = {}
var _last_atk: Dictionary[int, StringName] = {}


## A tell that turns into another attack (the Cantor's gold mote swapped for the red hook when he steps in) is read afresh: a person sees the
## colour change. e_pairs counts one read per attack window (60 ticks), so without this the mote's read (or misread) carried into the hook.
func _read(e: IchorEnemy) -> bool:
	var id: int = e.get_instance_id()
	if e.state == &"tell" and _last_atk.get(id, &"") != e.atk_id:
		_last_atk[id] = e.atk_id
		att_start.erase(id)
		react_at.erase(id)
		wrong.erase(id)
	return super._read(e)


func _dodge(e: IchorEnemy) -> bool:
	var base: String = String(e.enemy_id)
	if base == "fencer_r54":
		return _fencer(e)
	if base == "cantor_r55":
		return _cantor(e)
	if base == "sapper_r55":
		return _sapper(e)
	return super._dodge(e)


func _away(e: IchorEnemy) -> StringName:
	return &"move_left" if hero.global_position.x < e.global_position.x else &"move_right"


func _fencer(e: IchorEnemy) -> bool:
	var dist: float = absf(e.global_position.x - hero.global_position.x)
	var tf: int = int(e.atk.get("tell_f", 30))
	if e.atk_id == &"finisher" and e.state == &"tell" and dist < 120.0:
		var r: bool = _read(e)
		if r and e.state_f >= tf - 7 and e.state_f <= tf - 2:
			_press(&"parry", 2)
		return r  # a read gold tell: he stands and waits for it
	if e.atk_id == &"sweep" and (e.state == &"tell" or e.state == &"attack") and dist < 120.0:
		var r2: bool = _read(e)
		if r2 and hero.is_on_floor() and jump_cd == 0 and (e.state == &"attack" or e.state_f >= tf - 12):
			_press(&"jump", 20)
			jump_cd = 40
		return r2 or not hero.is_on_floor()
	if (e.atk_id == &"thrust1" or e.atk_id == &"thrust2") and (e.state == &"tell" or e.state == &"attack") and dist < 100.0 and _read(e):
		_press(_away(e), 6)
		return true
	return false


func _cantor(e: IchorEnemy) -> bool:
	for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
		var s: GoldSeed = n as GoldSeed
		if s == null or s.parried:
			continue
		var id: int = s.get_instance_id()
		if not _mote_misread.has(id):
			var k: String = String(e.enemy_id) + "_mote"
			var met: int = int(seen.get(k, 0))
			seen[k] = met + 1
			_mote_misread[id] = rng.randf() < (0.35 if met == 0 else 0.12)
		var md: float = s.global_position.distance_to(hero.global_position + Vector2(0.0, -16.0))
		if not _mote_misread[id] and md < 16.0:
			_press(&"parry", 2)
			return true
		if not _mote_misread[id] and md < 70.0:
			return true  # a read gold mote close by: he stops swinging and waits for it (a parry needs free hands)
	var dist: float = absf(e.global_position.x - hero.global_position.x)
	if e.atk_id == &"mote" and e.state == &"tell" and _read(e) and dist < 120.0:
		return true  # a read gold tell: he does not rush into the lantern, he waits for the mote
	if e.atk_id == &"hook" and (e.state == &"tell" or e.state == &"attack") and dist < 80.0:
		if OS.get_cmdline_user_args().has("--debug_hook=1"):
			print("R55N HOOKDBG t=%d state=%s f=%d dist=%d read=%s floor=%s" % [e.tick, e.state, e.state_f, int(dist), str(_read(e)), str(hero.is_on_floor())])
		if _read(e):
			_press(_away(e), 6)
			return true
	return false


func _sapper(e: IchorEnemy) -> bool:
	var dist: float = absf(e.global_position.x - hero.global_position.x)
	var tf: int = int(e.atk.get("tell_f", 30))
	if e.atk_id == &"sweep" and (e.state == &"tell" or e.state == &"attack") and dist < 120.0:
		var r: bool = _read(e)
		if r and hero.is_on_floor() and jump_cd == 0 and (e.state == &"attack" or e.state_f >= tf - 12):
			_press(&"jump", 20)
			jump_cd = 40
		return r or not hero.is_on_floor()
	if e.atk_id == &"lunge" and (e.state == &"tell" or e.state == &"attack") and dist < 80.0 and _read(e):
		_press(_away(e), 6)
		return true
	return false
