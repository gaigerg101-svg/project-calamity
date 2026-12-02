extends Node
## Run 51 lane T: the strings probe. Runs tools/r46f/r46f_fight.tscn as a child (every runner flag passes through: --jump, --bot, --fights, --seed, --f2.*,
## --boss_pct ...) and logs, per move, what a string is made of: when the tell starts, how long the move before it took to hand over (strike end -> this tell),
## its place in the chain, whether it ended the chain, and the punish window after it. Measurement only (it never changes the fight).
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r51t/string_probe.tscn -- --jump=1 --arena=49 --bot=person
##     --fights=3 --seed=1 --max_s=240 --f2.r50_telegraphs=on ... --probe_out=res://proofs/r51/t/probe_<tag>.jsonl
## One JSON line per move to --probe_out (a file: never per tick on stdout) and one "R51T PROBE" summary line per fight on stdout.
## --force_string=a,b,c (a capture, never a balance run): once he is in PLAN (5 ticks in) he begins a as the head of a chain of that length, and each time
## the chain hands over (PLAN with links left) the next id begins at once: the string's own recovery skip, cue, tells and marks, in a fixed order.

const RUNNER: String = "res://tools/r46f/r46f_fight.tscn"

var out_path: String = ""
var _boss: RimefangR46 = null
var _boss_id: int = 0
var _fight: int = 0
var _state: String = ""
var _cur: Dictionary = {}  ## the move being logged
var _moves: Array[Dictionary] = []
var _last_rec_t: int = -1  ## the tick the last move's strike ended (RECOVER began)
var _last_fin: bool = false
var _f: int = 0
var _fh: FileAccess = null
var _force: PackedStringArray = PackedStringArray()
var _force_i: int = 0
var _start_f: int = -1
var _force_phase: int = 0  ## --force_phase=n: a capture in phase n without the break (the den keeps its first segment; never a balance run)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--probe_out="):
			out_path = a.substr(12)
		elif a.begins_with("--force_string="):
			_force = a.substr(15).split(",", false)
		elif a.begins_with("--force_phase="):
			_force_phase = int(a.substr(14))
	if out_path != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path).get_base_dir())
		_fh = FileAccess.open(ProjectSettings.globalize_path(out_path), FileAccess.WRITE)
	process_physics_priority = 100  # after the boss's own tick
	add_child((load(RUNNER) as PackedScene).instantiate())


func _physics_process(_d: float) -> void:
	_f += 1
	var w: Node = get_tree().root.get_node_or_null("World")
	var bs: RimefangR46 = (w.get(&"boss") as RimefangR46) if w != null and is_instance_valid(w) else null
	var bid: int = bs.get_instance_id() if bs != null else 0
	if bid != _boss_id:
		if _boss_id != 0:
			_end_fight()
		_boss = bs
		_boss_id = bid
		if _boss != null:
			_fight += 1
			_state = ""
			_cur = {}
			_moves.clear()
			_last_rec_t = -1
			_force_i = 0
			_start_f = -1
	if _boss == null or not is_instance_valid(_boss):
		return
	if _boss.started and _start_f < 0:
		_start_f = _f
		if _force_phase > 0:
			_boss.phase = clampi(_force_phase, 1, 3)
			print("R51T FORCE phase=%d" % _boss.phase)
	_force_tick()
	var st: String = String(_boss.brain_state())
	if st == _state:
		return
	var t: int = _boss.tick
	match st:
		"position":
			_open(t)
		"tell":
			if _cur.is_empty():
				_open(t)
			_cur["tell_t"] = t
			_cur["tell_f"] = int(_boss.cur.get("tell_f", 0))
			_cur["hand_f"] = t - _last_rec_t if _last_rec_t >= 0 else -1
			_cur["after_fin"] = _last_fin
			_cur["pos_f"] = t - int(_cur.get("pos_t", t))
			_cur["close"] = bool(_boss.cur.get("r51_close", false))
		"strike":
			_cur["strike_t"] = t
		"recover":
			_cur["rec_t"] = t
			_cur["fin"] = bool(_boss.cur.get("finisher", false))
			_cur["window"] = bool(_boss.window_open)
			_last_rec_t = t
			_last_fin = bool(_cur["fin"])
		"plan":
			if _state == "recover" and not _cur.is_empty():
				_cur["rec_f"] = t - int(_cur.get("rec_t", t))
				_close()
			elif not _cur.is_empty():
				_cur["aborted"] = _state
				_close()
		_:
			if not _cur.is_empty():
				_cur["cut_by"] = st
				_close()
	_state = st


func _open(t: int) -> void:
	if not _cur.is_empty():
		_close()
	_cur = {"fight": _fight, "id": String(_boss.cur.get("id", "")), "pos_t": t, "phase": _boss.phase, "chain": _boss.chains, "chain_left": _boss.chain_left,
		"sight": int(_boss.cur.get("sight", 0))}


func _close() -> void:
	if _boss != null and is_instance_valid(_boss):
		_cur["hits"] = _boss._hits_this_move  # (begin_move resets it: every close happens before the next move begins)
		_cur["cue"] = _boss.r51_cue
	_moves.append(_cur)
	if _fh != null:
		_fh.store_line(JSON.stringify(_cur))
		_fh.flush()
	_cur = {}


func _end_fight() -> void:
	if not _cur.is_empty():
		_close()
	var n_links: int = 0
	var hands: Array[int] = []
	var by_chain: Dictionary = {}
	for m: Dictionary in _moves:
		by_chain[int(m.get("chain", 0))] = int(by_chain.get(int(m.get("chain", 0)), 0)) + 1
		if int(m.get("hand_f", -1)) >= 0 and not bool(m.get("after_fin", true)):
			n_links += 1
			hands.append(int(m["hand_f"]))
	var lens: Dictionary = {}
	for k: Variant in by_chain.keys():
		lens[int(by_chain[k])] = int(lens.get(int(by_chain[k]), 0)) + 1
	hands.sort()
	print("R51T PROBE fight=%d moves=%d links=%d chain_lengths=%s link_hand_f=%s" % [_fight, _moves.size(), n_links, JSON.stringify(lens), str(hands)])


func _force_tick() -> void:
	if _force_i >= _force.size() or _start_f < 0 or _f - _start_f <= 5 or _boss.state != &"fight" or _boss.fsm == null or not _boss.fsm.is_in(&"plan"):
		return
	var pw: Variant = _boss.fsm.current.get(&"wait") if _boss.fsm.current != null else null
	if _force_i > 0 and pw != null and _boss.fsm.current.t + 1 < int(pw):
		return  # a link waits for PLAN's own pause (think_f), as the brain would
	if _force_i > 0 and pw != null and _boss.hazards_live() and _boss.fsm.current.t < int(pw) + 120:
		return  # and for the last move's lances and crests, as PLAN does (R51 STRINGS ON lets a P3 link through: hazards_live() is false then)
	var id: String = _force[_force_i]
	if not _boss.sel.moves.has(id):
		print("R51T FORCE unknown move %s" % id)
		_force_i = _force.size()
		return
	if _force_i == 0:
		_boss.chain_left = _force.size()
		_boss.chains += 1
	elif _boss.chain_left <= 0:
		print("R51T FORCE the string ended at %d of %d (no link passed after %s)" % [_force_i, _force.size(), _force[_force_i - 1]])
		_force_i = _force.size()
		return
	_boss.begin_move(StringName(id))
	_boss.sel.last_id = StringName(id)
	_boss.fsm.change_state(&"position")
	print("R51T FORCE t=%d %s (%d of %d) chain_left=%d" % [_boss.tick, id, _force_i + 1, _force.size(), _boss.chain_left])
	_force_i += 1
