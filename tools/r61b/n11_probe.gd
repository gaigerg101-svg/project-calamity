extends Node
## Run 61 lane B, N11 (GG 1 Dec: "sometimes game will keep with you base attack no mana attacks when you switch rooms or jump quick"): THE PROBE.
## A person at his fastest rhythm: a room change (the Snow's own leave(): the ink and the scene change a player's exit makes; elsewhere the
## scene again), a quick jump 4-14 ticks after the room is his, the special (right click) 2-14 ticks after the jump; then the attack. Or, with
## --mode=jumps, the same jump-then-special rhythm in one room (land, 0-10 ticks, again). Each trial gives the bar a full charge first
## (the probe asks "is the special there whenever mana allows", never "is the bar full").
##   python tools/r61b/n11_probe.py --class=sword --mode=rooms --n=200
## Prints one "R61B N11 MISS {...}" line per special that did not start with mana enough (the state at the press, named), and one
## "R61B N11 SUM {...}" line: trials, presses with mana, started, missed by cause, bare-hands attacks with mana. Exit 1 when a miss is found.

const SPECIAL_WAIT_F: int = 40  ## ticks after the press for the special to start (a charged one starts at once; its fire comes later)

var beat: String = "snow_s1"
var mode: String = "rooms"
var n: int = 200
var seed0: int = 1
var max_s: float = 3000.0
var fix_on: int = -1  ## --fix=1 / 0: the R61B fix row pinned (-1 = the default)
var tab_pages: bool = false  ## --tab=1: page the Tab book through every fourth room (F's lead, N16's probe on GG's save)
var tab_pagings: int = 0
var saved_profile: bool = false  ## --saved=1: a profile that had a loadout file at boot (Loadout.autoapply true, as load_saved() leaves it); 0 = a fresh profile's first session
var class_weapon: String = ""
var wrong_weapon: int = 0  ## trials that began with a weapon in hand that is not the class's
var _inplace0: int = 0
var _in_place_total: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var pads_dropped: int = 0

var hero: Hero = null
var _hero_seen: int = -1  ## instance id of the hero the current trial runs on
var _phase: StringName = &"boot"
var _t: int = 0  ## ticks in the phase
var _wait: int = 0  ## the phase's own length (drawn per trial)
var _jump_hold: int = 0
var _special_at: int = 0
var _press_tick: int = -1
var _specials0: int = 0
var _refused: Array[StringName] = []
var _snap: Dictionary = {}
var _hands0: int = 0
var _attack_snap: Dictionary = {}
var _frames: int = 0
var _room_changes: int = 0
var _jumps_back: int = 0

var trials: int = 0
var presses_with_mana: int = 0
var started: int = 0
var missed: int = 0
var miss_by: Dictionary = {}
var refused_mana: int = 0
var attacks: int = 0
var bare_with_mana: int = 0
var bare_by: Dictionary = {}


var driver: bool = false  ## the launcher (the scene) makes a driver beside the scenes: it must outlive every scene change


func _ready() -> void:
	if not driver:
		var d: Node = Node.new()
		d.set_script(load("res://tools/r61b/n11_probe.gd"))
		d.set(&"driver", true)
		d.name = "N11Probe"
		get_tree().root.add_child.call_deferred(d)
		return
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beat="):
			beat = a.substr(7)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--fix="):
			fix_on = int(a.substr(6))
		elif a == "--tab=1":
			tab_pages = true
		elif a == "--saved=1":
			saved_profile = true
	rng.seed = seed0
	_mute_pads()
	SnowRoom.spawn_on = false  # no enemies: the probe is about the keys, not a fight (a hit would make a miss out of a hurt)
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)  # a fall into a pit must not end the probe (god mode touches no mana number)
	if fix_on >= 0:
		Loadout.r61b_off = fix_on == 0  # fix 1 (no row): the spawn repair skipped on the red run
		F2Tunables.set_value(R61Scope.ROW_FEEL, fix_on == 1)  # fix 2 (FEEL > R61 FEEL): the dash slash in place
	print("R61B N11 START beat=%s class=%s mode=%s n=%d seed=%d pads_dropped=%d fix=%d" % [beat, JumpTo.class_override(), mode, n, seed0, pads_dropped, fix_on])
	JumpTo.go(get_tree(), beat)
	Loadout.autoapply = saved_profile  # the scene change is deferred: the new hero meets the live value


func _mute_pads() -> void:
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
				pads_dropped += 1


func _physics_process(_d: float) -> void:
	_frames += 1
	if float(_frames) / 60.0 > max_s:
		print("R61B N11 TIMEOUT at trial %d" % trials)
		_finish()
		return
	if _frames % 300 == 0:
		var h0: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		print("R61B N11 TICK f=%d phase=%s trial=%d scene=%s hero=%s locked=%s floor=%s" % [_frames, _phase, trials,
			get_tree().current_scene.name if get_tree().current_scene != null else "-", h0 != null,
			h0.input.is_locked() if h0 != null and h0.input != null else false, h0.is_on_floor() if h0 != null else false])
	if _phase == &"boot" or _phase == &"room":
		_find_hero()
		return
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		_phase = &"room"
		return
	_t += 1
	match _phase:
		&"settle":
			if _t >= _wait:
				_begin_trial()
		&"jump":
			_tick_jump()
		&"observe":
			_tick_observe()
		&"attack":
			_tick_attack()
		&"land":
			_tick_land()


## The new room is his once a hero stands in it with its input on: a person's reaction (4-14 ticks) later he jumps.
func _find_hero() -> void:
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null or not h.is_inside_tree() or h.combat == null or h.input.is_locked() or h.get_instance_id() == _hero_seen:
		return
	if not h.is_on_floor():
		return
	hero = h
	_hero_seen = h.get_instance_id()
	if not hero.combat.special_refused.is_connected(_on_refused):
		hero.combat.special_refused.connect(_on_refused)
	_release_all()
	_phase = &"settle"
	_t = 0
	_wait = rng.randi_range(4, 14)


func _on_refused(why: StringName) -> void:
	_refused.append(why)


func _begin_trial() -> void:
	if trials >= n:
		_finish()
		return
	trials += 1
	if trials <= 8 or trials % 25 == 0:
		print("R61B N11 TRIAL %d f=%d scene=%s hero=%d weapon=%s x=%.0f" % [trials, _frames, get_tree().current_scene.name if get_tree().current_scene != null else "-",
			hero.get_instance_id(), String(hero.combat.weapon), hero.global_position.x])
	class_weapon = String(Story.weapon_of(Story.picked))
	if String(hero.combat.weapon) != class_weapon:
		wrong_weapon += 1
		if wrong_weapon <= 6:
			print("R61B N11 WRONG_WEAPON %s" % JSON.stringify({"trial": trials, "class_weapon": class_weapon, "in_hand": String(hero.combat.weapon),
				"loadout": String(Loadout.weapon), "room_changes": _room_changes, "tab_pagings": tab_pagings}))
	hero.combat.mana = hero.combat.mana_max  # the probe's question: is the special there whenever mana allows
	_jump_hold = rng.randi_range(3, 12)
	_special_at = rng.randi_range(2, 14)
	_specials0 = hero.combat.specials
	_inplace0 = _in_place_of(hero)
	_refused.clear()
	_press_tick = -1
	Input.action_press(&"jump")
	_phase = &"jump"
	_t = 0


## The in-place slash count when the build has it (fix 2), else 0 (the probe runs on a branch with fix 1 only too).
static func _in_place_of(h: Hero) -> int:
	var v: Variant = h.combat.get(&"r61b_in_place")
	return int(v) if v != null else 0


func _tick_jump() -> void:
	if _t == _jump_hold:
		Input.action_release(&"jump")
	if _t == _special_at:
		_snap = _state()
		if hero.combat.can_afford(hero.combat.special_cost()):
			presses_with_mana += 1
		_press_tick = _t
		Input.action_press(&"attack_b")
	if _t == _special_at + rng.randi_range(4, 8):
		Input.action_release(&"attack_b")
	if _press_tick >= 0 and _t >= _press_tick + 8 and _t >= _jump_hold:
		Input.action_release(&"attack_b")
		Input.action_release(&"jump")
		_phase = &"observe"
		_t = 8


func _tick_observe() -> void:
	var did: bool = hero.combat.specials > _specials0
	if did or _t >= SPECIAL_WAIT_F:
		if did:
			started += 1
			_in_place_total += _in_place_of(hero) - _inplace0
		elif _refused.has(&"mana") and not bool(_snap.get("afford", false)):
			refused_mana += 1
		elif bool(_snap.get("afford", false)):
			missed += 1
			var why: String = _cause(_snap)
			miss_by[why] = int(miss_by.get(why, 0)) + 1
			print("R61B N11 MISS %s" % JSON.stringify({"trial": trials, "why": why, "refused": _refused, "at": _snap}))
		_attack_begin()


## Then the plain attack, with a full bar: bare hands with mana enough is the other half of his note ("base attack").
func _attack_begin() -> void:
	_release_all()
	hero.combat.mana = hero.combat.mana_max
	_hands0 = EmptyHands.log.size()
	_attack_snap = _state()
	_phase = &"attack"
	_t = 0
	_wait = rng.randi_range(2, 10)


func _tick_attack() -> void:
	if _t == _wait:
		Input.action_press(&"attack_a")
	if _t == _wait + 5:
		Input.action_release(&"attack_a")
	if _t >= _wait + 30:
		attacks += 1
		if EmptyHands.log.size() > _hands0:
			var e: Dictionary = EmptyHands.log[EmptyHands.log.size() - 1]
			bare_with_mana += 1
			var why: String = String(e.get("why", "?"))
			bare_by[why] = int(bare_by.get(why, 0)) + 1
			print("R61B N11 BARE %s" % JSON.stringify({"trial": trials, "why": why, "at": _attack_snap}))
		_phase = &"land"
		_t = 0
		_wait = rng.randi_range(0, 10)


## After the trial: the next room (mode rooms) or the ground again (mode jumps).
func _tick_land() -> void:
	if not hero.is_on_floor() and _t < 600:
		return
	if _t < _wait:
		return
	if mode == "jumps":
		_phase = &"settle"
		_t = 0
		_wait = 0
		return
	_change_room()


func _change_room() -> void:
	_release_all()
	_phase = &"room"
	_room_changes += 1
	if tab_pages and _room_changes % 4 == 1:
		_page_the_book()
	Loadout.autoapply = saved_profile
	var scene: Node = get_tree().current_scene
	Input.action_press(&"move_right")  # he runs out of the room, as a player crossing a join does
	var sr: SnowRoom = scene as SnowRoom
	if sr != null:
		var nxt: String = String(sr.rd.get("next", ""))
		if nxt != "" and nxt != "pass_end" and nxt != SnowPass.BOSS and ResourceLoader.exists(nxt):
			sr.left = true
			SnowRoom.entry = Vector2.INF
			SnowRoom.leave(get_tree(), nxt)
			return
		_jumps_back += 1
		JumpTo.go(get_tree(), beat)  # the Snow's last piece: back to the first (counted apart)
		Loadout.autoapply = saved_profile
		return
	get_tree().change_scene_to_file.call_deferred(scene.scene_file_path)


## --tab=1: a person opens Tab and pages the book once through with E (what R38TreeFace.set_page does for each weapon page: the hand first,
## then the loadout), then closes it. Every fourth room.
func _page_the_book() -> void:
	tab_pagings += 1
	for pg: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		hero.combat.select_weapon(pg)
		Loadout.set_value("weapon", pg)


func _release_all() -> void:
	for a: StringName in [&"jump", &"attack_a", &"attack_b", &"move_right", &"move_left", &"dash"]:
		Input.action_release(a)


func _state() -> Dictionary:
	var c: HeroCombat = hero.combat
	return {
		"afford": c.can_afford(c.special_cost()), "mana": snappedf(c.mana, 0.1), "max": c.mana_max, "cost": c.special_cost(),
		"weapon": String(c.weapon), "state": String(hero.state), "floor": hero.is_on_floor(), "running": c.runner.running,
		"kit_dash": Kit.has(&"dash"), "kit_weapon": Kit.has(&"weapon"), "charges": hero.dash_charges, "air_dashes": hero.air_dashes_left,
		"dash_cd": maxi(0, hero._dash_ready_tick - hero.tick), "locked": hero.input.is_locked(), "dirty": bool(c._dirty.get(&"attack_b", false)),
		"unarmed": EmptyHands.story_unarmed(), "story_step": String(Story.step), "special_unlocked": SkillTree.is_unlocked(StringName(String(SkillTree.special_def(c.weapon).get("id", "")))),
		"room": get_tree().current_scene.name if get_tree().current_scene != null else "", "hero_tick": hero.tick,
		"scarce": ManaMomentum.scarce(), "kit_active": Kit.active(), "chain": Chain.active,
	}


## The first named reason the press could not start the special, read from the state at the press.
static func _cause(s: Dictionary) -> String:
	if bool(s.get("locked", false)):
		return "input_locked"
	if bool(s.get("dirty", false)):
		return "dirty_press"
	if not bool(s.get("kit_weapon", true)):
		return "kit_no_weapon"
	if bool(s.get("unarmed", false)):
		return "story_unarmed"
	if not bool(s.get("special_unlocked", true)):
		return "special_locked"
	if String(s.get("weapon", "")) == "ferrum":
		if not bool(s.get("kit_dash", true)):
			return "sword_no_dash_key"
		if int(s.get("charges", 1)) <= 0:
			return "sword_no_dash_charge"
		if int(s.get("dash_cd", 0)) > 0:
			return "sword_dash_cooldown"
		if not bool(s.get("floor", true)) and int(s.get("air_dashes", 1)) <= 0:
			return "sword_no_air_dash"
	if bool(s.get("running", false)):
		return "move_running"
	return "unknown(state=%s)" % String(s.get("state", ""))


func _finish() -> void:
	_release_all()
	var s: Dictionary = {"beat": beat, "class": JumpTo.class_override(), "mode": mode, "trials": trials, "room_changes": _room_changes,
		"jumps_back": _jumps_back, "presses_with_mana": presses_with_mana, "started": started, "missed": missed, "miss_by": miss_by,
		"refused_mana": refused_mana, "attacks": attacks, "bare_with_mana": bare_with_mana, "bare_by": bare_by, "game_s": snappedf(float(_frames) / 60.0, 0.1), "fix": fix_on,
		"tab": tab_pages, "tab_pagings": tab_pagings, "class_weapon": class_weapon, "wrong_weapon": wrong_weapon, "loadout_end": String(Loadout.weapon),
		"saved": saved_profile, "hand_repairs": Loadout.r61b_repairs, "slash_in_place": _in_place_total, "feel_row": R61Scope.feel(),
		"scarce": ManaMomentum.scarce(), "kit_active": Kit.active()}
	print("R61B N11 SUM %s" % JSON.stringify(s))
	get_tree().quit(1 if (missed > 0 or bare_with_mana > 0 or wrong_weapon > 0) else 0)
