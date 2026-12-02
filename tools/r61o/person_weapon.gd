extends "res://tools/r58t/skilled_bot.gd"
## Run 61 O (N4, GG 1 Dec: "one of the rooms is buggy and wont let you through after you special attack and parry and stuff ... #12 the
## course room"): a PERSON in the yard's last room, THE WEAPON (JUMP TO > T58 12 THE COURSE clamps to it on the 11-room table). One
## command (`python tools/r61o/repro.py n4 [--order=wait|first|mash] [--class=sword|magic|bow]`). A person does NOT know the room's hidden
## rule (the 3rd lamp needs >= 20 mana EARNED by hits or parries since the last special): each order is how a person plays it:
##   wait  : the target, the special on the iron; then he stands at the iron until the bar can pay and casts again; he parries every gold
##           shot that comes at him on the way (a person's press: 6 ticks before it reaches him)
##   first : the special at the iron FIRST (before the target), then the target, then as `wait`
##   mash  : the target, then right click every 20 ticks at the iron, a blow on the iron every 15 ticks between, every gold shot parried
##   still : as `wait`, but he never parries (a new player who lets the gold shot hit him while he waits for the bar)
## Every special prints `R61O WEAPON try <n> t <s> mana <before>/<cost> cast <0|1> iron <0|1> lamp <0|1> earned <e> reps <r>`.
## The room's gate open within --max seconds = GREEN (check_b), else RED.

const HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")
var order: String = "wait"
var stand_side: float = 1.0
var tab_mode: String = "normal"  ## N18: --tab=early (Tab opened and closed in the room's first second) | late (5 s after the 3rd lamp) | twice
var _tab_seen_t: int = -1
var _tab_presses: int = 0
var _tries: int = 0
var _try_f: int = -1
var _try_mana: float = 0.0
var _try_specials: int = 0
var _try_iron: int = 0
var _try_reps: int = 0
var _try_lit: String = ""
var _first_done: bool = false
var _last_b: int = -1000
var _last_a: int = -1000


func attach(s: Node2D) -> void:
	super(s)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--order="):
			order = a.trim_prefix("--order=")
		elif a.begins_with("--tab="):
			tab_mode = a.trim_prefix("--tab=")
			if tab_mode == "twice":
				tab_read_s = 0.15  # Tab, Tab: the book open for a blink (a double tap)
		elif a.begins_with("--side="):
			stand_side = -1.0 if a.trim_prefix("--side=") == "-1" else 1.0
	print("R61O WEAPON person order %s class %s" % [order, Story.picked])


func tick() -> void:
	t += 1
	if scene == null or lessons == null or hero == null:
		return
	for a: StringName in [&"attack_a", &"attack_b", &"parry", &"dash", &"interact"]:
		_hold(a, false)
	if _jump_f > 0:
		_jump_f -= 1
	_hold(&"jump", _jump_f > 0)
	var i: int = int(scene.get(&"cur_room"))
	if lessons.room_id(i) != "weapon":
		super()
		return
	var g: R58Gate = (scene.get(&"gates") as Array)[i] as R58Gate
	if g.is_open():
		release()
		return
	_judge_try(i)
	if t % 60 == 0:
		var hw: Variant = HINT.watcher
		if hw is Node and is_instance_valid(hw as Node):
			print("R61O HINT log %s pending %s text '%s' visible %s busy %s refused %d" % [HINT.log, (hw as Node).get(&"pending"), (hw as Node).get(&"text"), (hw as CanvasLayer).visible, StoryLines.busy(), hero.combat.refused])
		var mm: ManaMomentum = hero.combat.momentum
		print("R61O WEAPON sec %d mana %.1f/%.0f scarce %s hits %d parries %d trickled %.1f earned %d reps %d step %s refused %d" % [t / 60, hero.combat.mana, hero.combat.mana_max, ManaMomentum.scarce(), mm.scarce_hits, mm.parries_paid, mm.scarce_trickled, lessons.earned_since(i), lessons.reps[i], lessons.cur_step(i), hero.combat.refused])
	var th: R58Trainers.Thrower = lessons.piece(i, "thrower") as R58Trainers.Thrower
	if order != "still" and _parry_watch(th):
		return
	var cs: Array = lessons.cur_step(i)
	if cs.is_empty():
		return
	var ip: R58Trainers.IronPost = lessons.piece(i, "iron") as R58Trainers.IronPost
	if order == "first" and not _first_done:
		if _special_at(ip):
			_first_done = true
		return
	if tab_mode == "early" and _tab_presses == 0 and t >= 40:
		_tab_presses += 1
		tab_step()
		print("R61O WEAPON tab pressed early t %.1f" % (float(t) / 60.0))
		return
	match lessons.judge_of(i):
		"tab":
			if _tab_seen_t < 0:
				_tab_seen_t = t
			var wait_f: int = 300 if tab_mode == "late" else 30
			if t - _tab_seen_t >= wait_f:
				if t - _tab_press_t >= 240:
					_tab_presses += 1
					print("R61O WEAPON tab press %d t %.1f" % [_tab_presses, float(t) / 60.0])
				tab_step()
		"strike":
			var tg: R58Trainers.Piece = lessons.piece(i, String(cs[0]))
			hero.input.mouse_override = tg.global_position + Vector2(0.0, -24.0 - float(t % 2))
			var side: float = -1.0 if hero.global_position.x < tg.global_position.x else 1.0
			if _go_to(tg.global_position.x + side * 24.0, 5.0) and _face(-int(side)) and t - _last_a >= 30:
				_last_a = t
				_hold(&"attack_a", true)
		"special":
			if order == "mash":
				hero.input.mouse_override = ip.global_position + Vector2(0.0, -30.0 - float(t % 2))
				var side2: float = 1.0
				var ranged: bool = Story.picked in [&"magic", &"bow"]
				if _go_to(ip.global_position.x + side2 * (160.0 if ranged else 70.0), 6.0) and _face(-int(side2)):
					if t - _last_b >= 20:
						_cast_now(ip)
					elif t - _last_a >= 15 and not ranged:
						_last_a = t
						_hold(&"attack_a", true)
				return
			_special_at(ip)


## Walk to the iron's stand spot, face it, and when the bar can pay, ONE right click (a person waits for the bar, then casts).
func _special_at(ip: R58Trainers.IronPost) -> bool:
	hero.input.mouse_override = ip.global_position + Vector2(0.0, -30.0 - float(t % 2))
	var side: float = stand_side  # a person stands right of the iron (the room's open side; its left wall is 100 px away); --side=-1: left
	var ranged: bool = Story.picked in [&"magic", &"bow"]
	if not _go_to(ip.global_position.x + side * (160.0 if ranged else 70.0), 6.0) or not _face(-int(side)):
		return false
	if _try_f >= 0:
		return false  # the last cast is still being judged
	if hero.combat.mana + 0.01 < hero.combat.special_cost():
		return false  # he waits, standing still (the bar's trickle)
	_cast_now(ip)
	return true


func _cast_now(ip: R58Trainers.IronPost) -> void:
	_last_b = t
	_try_f = t
	_try_mana = hero.combat.mana
	_try_specials = hero.combat.specials
	_try_iron = ip.hits_total
	var i: int = int(scene.get(&"cur_room"))
	_try_reps = lessons.reps[i]
	var cs: Array = lessons.cur_step(i)
	_try_lit = String(cs[0]) if not cs.is_empty() else "-"
	_hold(&"attack_b", true)
	var dr: int = int(hero.get(&"_dash_ready_tick"))
	var ch: bool = bool(hero.call(&"_dash_charge_ok")) if hero.has_method(&"_dash_charge_ok") else true
	print("R61O WEAPON press t %d hero_tick %d state %s busy %s dash_ready_in %d charge_ok %s mana %.1f floor %s" % [t, hero.tick, hero.state, hero.combat.is_busy(), dr - hero.tick, ch, hero.combat.mana, hero.is_on_floor()])


## 100 ticks after a right click: what came of it.
func _judge_try(i: int) -> void:
	if _try_f < 0 or t - _try_f < 100:
		return
	var ip: R58Trainers.IronPost = lessons.piece(i, "iron") as R58Trainers.IronPost
	_tries += 1
	var cast: int = 1 if hero.combat.specials > _try_specials else 0
	var iron: int = 1 if ip.hits_total > _try_iron else 0
	var lamp: int = 1 if lessons.reps[i] > _try_reps else 0
	print("R61O WEAPON try %d t %.1f lit %s mana %.1f/%.0f cast %d iron %d lamp %d earned %d reps %d" % [_tries, float(t) / 60.0, _try_lit, _try_mana, hero.combat.special_cost(), cast, iron, lamp, lessons.earned_since(i), lessons.reps[i]])
	_try_f = -1


## A gold shot coming at him: stand, face it, press F 6 ticks before it reaches him (a person's press inside the guard). True while it flies.
func _parry_watch(th: R58Trainers.Thrower) -> bool:
	if th == null:
		return false
	var sh: R58Trainers.Shot = th.shot
	if sh == null or not is_instance_valid(sh) or sh.gone or sh.returned:
		return false
	var hb: Hurtbox = hero.get_node_or_null(^"Hurtbox") as Hurtbox
	if hb == null:
		return false
	var gap: float = sh.rect().position.x - hb.global_rect().end.x
	if gap > 140.0 or gap < -8.0:
		return false
	hero.input.mouse_override = sh.global_position
	if not _face(1 if sh.global_position.x > hero.global_position.x else -1):
		return true
	_hold(&"move_right", false)
	_hold(&"move_left", false)
	var spd: float = maxf(absf(sh.vel.x), 0.5)
	if int(ceil(gap / spd)) == 6:
		_hold(&"parry", true)
	return true
