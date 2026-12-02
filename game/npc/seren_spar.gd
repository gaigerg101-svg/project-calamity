class_name SerenSpar
extends GiltDuelist
## Run 27 lane S: Seren in the spar (rooms/story/street.gd). The Gilt Duelist's brain (guard, the gold thrust, the parry stagger) with
## data/story/spar.json "seren" laid over its numbers: one gentle gold thrust at a time, a long tell, a long cooldown, no red riposte.
## She is human: no Ichor aura, no motes, no light, no damage numbers. She never kills: a blow that would take him under 1 HP is held
## back to leave him at 1, and at 1 HP she does not strike again (the room says spar_stop).
## mode: &"wait" (stands en garde, faces him, never attacks: the MOVE and ATTACK lessons), &"spar" (the brain runs: the PARRY lesson),
## &"stop" (lowers the blade: the spar is over).
## Until her drawings exist she wears the Duelist's, darkened to a charcoal coat (a stand-in; GG never sees it past Build 1).

const SPAR_PATH: String = "res://data/story/spar.json"
const STAND_IN_TINT: Color = Color(0.42, 0.42, 0.48)  ## the Duelist's bone-white jacket read as charcoal (modulate: no translucency)

var mode: StringName = &"wait"
## Run 28 lane F: the spar as the tutorial (R28 route: O's town.gd sets this BEFORE add_child). spar.json "r28" is laid over "seren": a red
## (dodge) tell, never gold or parryable, a longer tell and cooldown, and no guard: every blow of the lesson lands. OFF (street.gd) = Run 27.
var r28: bool = false
var kicks_taken: int = 0  ## the kit's third hit (or any combo finisher) landed on her (the COMBO lesson)
var air_hits_taken: int = 0  ## blows landed on her while he was in the air (the AIR ATTACK lesson)
var hits_taken_r28: int = 0
var _lesson_base: Dictionary = {}  ## lesson id -> [counter, hero x] when lesson_done first asked about it
var held_back: int = 0  ## blows she softened so he kept 1 HP (tests)
var strikes_landed: int = 0  ## blows that hurt him (tests)
var stand_in: bool = true


## The Duelist's drawings are not baked at all when hers exist (the base _ready asks EnemyArt for its enemy_id's sheet, a per-pixel bake of
## ~60 drawings: most of the street's first frame): her NpcArt stands in that cache slot only for the length of the base _ready.
func _ready() -> void:
	var own: EnemyArt = NpcArt.get_for(&"seren")
	var key: String = "%s|%s" % [enemy_id, Color.WHITE.to_html(false)]
	# R52 begin: the lead (Run 52): the same key EnemyArt.get_for builds (an R52 suffix only when an R52 sheet exists for this id)
	key = EnemyArt.key_for(enemy_id, Color.WHITE)
	# R52 end
	var had: bool = EnemyArt._cache.has(key)
	var prev: Variant = EnemyArt._cache.get(key)
	if own != null and own.has_clip(&"idle") and own.has_clip(&"thrust"):
		EnemyArt._cache[key] = own
	super._ready()
	if had:
		EnemyArt._cache[key] = prev
	else:
		EnemyArt._cache.erase(key)


func _setup() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPAR_PATH)) if FileAccess.file_exists(SPAR_PATH) else null
	var sp: Dictionary = (v as Dictionary).get("seren", {}) as Dictionary if v is Dictionary else {}
	for k: Variant in sp.keys():
		data[k] = sp[k]
	if r28 and v is Dictionary:
		var r: Dictionary = ((v as Dictionary).get("r28", {}) as Dictionary).get("seren", {}) as Dictionary
		for k2: Variant in r.keys():
			data[k2] = r[k2]
	# R59T begin: WORLD > R59 TUTORIAL PASS (the yard sets r59 before add_child): spar.json "r59" over her numbers
	if r59 and v is Dictionary:
		r59c = (v as Dictionary).get("r59", {}) as Dictionary
		var r9: Dictionary = r59c.get("seren", {}) as Dictionary
		for k3: Variant in r9.keys():
			data[k3] = r9[k3]
		r59_max = int(r59c.get("health", 66))
		r59_hp = r59_max
		# R61O begin: N1 (GG 1 Dec: "sister has a little too much down cut it down by half"): spar.json "r61" over "r59" with STORY > R61
		# YARD ON: her health halved and what holds a third (its attacks, the breath) cut, so the fight is about half as long
		if R61Scope.yard():
			var r61c: Dictionary = (v as Dictionary).get("r61", {}) as Dictionary
			for k4: Variant in r61c.keys():
				if not String(k4).begins_with("_"):
					r59c[k4] = r61c[k4]
			r59_max = int(r59c.get("health", 66))
			r59_hp = r59_max
			_bar_redraw.call_deferred()  # her bar from the first tick (the readers of Run 61, round 1)
		# R61O end
	# R59T end
	health.max_hp = int(data.get("hp", 999))
	health.hp = health.max_hp
	poise.max_value = float(data.get("poise", 999))
	speed_px_s = float(data.get("speed_px_s", 40.0))
	ichor_drop = 0
	show_numbers = false
	remove_from_group(&"light_sources")
	aura_sprite.visible = false
	if motes != null:
		motes.visible = false
		motes.process_mode = Node.PROCESS_MODE_DISABLED
	var own: EnemyArt = NpcArt.get_for(&"seren")  # her own drawings, once they exist (assets/npc/seren/)
	if own != null and own.has_clip(&"idle") and own.has_clip(&"thrust"):
		art = own
		stand_in = false
	if stand_in:
		body_sprite.modulate = STAND_IN_TINT


var _warm_i: int = 0  ## the tell's blade paint, one drawing a tick from the first ticks (the first gold tell built 9 masks in one frame)


func _tick() -> void:
	super._tick()
	if _warm_i < 9 and art != null and art.has_clip(&"thrust") and not stand_in:
		var tp: Dictionary = data.get("tell_paint", {}) as Dictionary
		if not tp.is_empty():
			art.paint_mask(&"thrust", _warm_i, tp)
		_warm_i += 1
	# R59T begin: lane Y's r59_ clips warmed one drawing a tick too (their own drawing counts), only with the row's spar
	elif r59 and art != null and not stand_in and _warm59 < _warm59_list().size():
		var tp2: Dictionary = data.get("tell_paint", {}) as Dictionary
		var w: Array = _warm59_list()[_warm59] as Array
		if not tp2.is_empty():
			art.paint_mask(StringName(String(w[0])), int(w[1]), tp2)
		_warm59 += 1
	# R59T end


const SPACE_PX: float = 28.0  ## she never stands inside his drawing: closer than this (standing or walking) she steps back


## Run 30 S: mode &"guide" walks her to guide_x at guide_speed (the town ahead of him, the training ground's stations), then she faces him.
var guide_x: float = NAN
var guide_speed: float = 72.0


func guide_to(x: float) -> void:
	mode = &"guide"
	guide_x = roundf(x)


func guide_arrived() -> bool:
	return mode == &"guide" and (is_nan(guide_x) or absf(guide_x - global_position.x) <= 2.0)


func _think() -> void:
	if hero == null:
		return
	# R59T begin
	if r59 and mode == &"spar" and not StoryLines.speaking(self):
		_think59()
		return
	# R59T end
	if mode != &"guide" and StoryLines.speaking(self):  # Run 32 S (the person-pace pass: "Enough." said while she backed off): she stands while she talks
		velocity.x = 0.0
		face_hero()
		if state != &"idle":
			set_state(&"idle")
		return
	if mode == &"guide":
		var dx: float = guide_x - global_position.x if not is_nan(guide_x) else 0.0
		if StoryLines.speaking(self):
			dx = 0.0  # Run 32 S (GG 18 Nov: "moves and talks so weird"): she stands while she talks
		if absf(dx) > 2.0:
			velocity.x = signf(dx) * guide_speed
			facing = 1 if dx > 0.0 else -1
		else:
			velocity.x = 0.0
			face_hero()
		var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
		if state != want:
			set_state(want)
		return
	if hero_dist() < SPACE_PX and absf(hero.global_position.y - global_position.y) < 40.0:
		face_hero()
		velocity.x = -float(facing) * speed()
		if state != &"move":
			set_state(&"move")
		return
	if mode == &"spar":
		if hero.hp <= 1:
			_hold()
			return
		super._think()
		return
	_hold()


## En garde (or blade down when stopped): faces him, keeps a fencer's distance, never strikes.
func _hold() -> void:
	face_hero()
	var keep: float = float(data.get("engage_px", 58)) + 20.0
	if mode == &"wait" and hero_dist() > keep + 60.0:
		walk_to_x(hero.global_position.x, keep)
	else:
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


## Never under 1 HP: a blow that would take him there is softened to leave him at 1; at 1 HP it does nothing at all.
func strike(hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	if hero == null:
		return false
	var room: int = hero.hp - 1
	if room <= 0:
		held_back += 1
		return false
	if dmg > room:
		held_back += 1
		dmg = room
	var hp0: int = hero.hp
	var landed: bool = super.strike(hb, dmg, kind, at)
	if hero.hp < hp0:
		strikes_landed += 1
	# R60S begin
	if landed:
		R60Sfx.play(&"seren_blow")  # lane S: her blade meets his body or his guard
	# R60S end
	return landed


## A spar partner: blows never take her down (hp is a large number; a killing blow is held at 1). R28: no guard (the lesson's blows land),
## and the COMBO / AIR ATTACK counters.
func _modify_damage(info: HitInfo) -> int:
	# R59T begin
	if r59 and mode == &"spar" and info.team == &"hero":
		return _damage59(info)
	# R59T end
	var d: int = info.damage if r28 else super._modify_damage(info)
	if r28 and info.team == &"hero":
		hits_taken_r28 += 1
		var md: AttackData = info.data
		if md != null and (md.id == &"unarmed_kick" or md.impact_tier == &"finisher"):
			kicks_taken += 1
		if hero != null and (not hero.is_on_floor() or (md != null and md.situation == &"air")):
			air_hits_taken += 1
	if d > 0 and health.hp - d < 1:
		return maxi(health.hp - 1, 0) if health.hp > 1 else -1
	return d


## Human: no Ichor outline and no body rim. On her own drawings the gold tell paints the blade only (data tell_paint); the stand-in keeps
## the Duelist's rim during the tell (its blade colours differ).
func _draw_frame() -> void:
	super._draw_frame()
	aura_sprite.visible = stand_in and not dead and tell_kind_now() != &""


var pose_clip: StringName = &""  ## a story pose over the brain's drawing (offer_hand at spar_stop), played by its holds
var _pose_t: int = 0


## Plays one of her story clips over the fight drawings (her own drawings only; the stand-in has none).
func pose(c: StringName) -> void:
	if stand_in or art == null or not art.has_clip(c):
		return
	pose_clip = c
	_pose_t = 0


func _pose_override() -> Array:
	if pose_clip != &"" and not dead:
		_pose_t += 1
		return [pose_clip, NpcArt.index_at(art, pose_clip, _pose_t)]
	return super._pose_override()


## The blade goes down: the spar is over.
func stop_spar() -> void:
	mode = &"stop"
	interrupt()
	if state in [&"tell", &"attack", &"recover"]:
		set_state(&"idle")
	velocity.x = 0.0


# ------------------------------------------------------------------ Run 28 lane F: the tutorial's lessons
const R28_LESSONS: Array[String] = ["move", "jump", "combo", "air_attack"]


## The lessons in order (spar.json "r28".lessons, else MOVE, JUMP, COMBO, AIR ATTACK).
static func lessons() -> Array[String]:
	var out: Array[String] = []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPAR_PATH)) if FileAccess.file_exists(SPAR_PATH) else null
	if v is Dictionary:
		for l: Variant in (((v as Dictionary).get("r28", {}) as Dictionary).get("lessons", []) as Array):
			out.append(String(l))
	return out if not out.is_empty() else R28_LESSONS.duplicate()


## True on a lesson's first success. `spar` = the room (it has `seren`); the first call for a lesson records where things stood.
## move = walked move_px (spar.json "r28".move_px) from where the lesson began; jump = left the floor; combo = the kit's third hit (or a
## combo finisher) landed on her; air_attack = a blow landed on her while he was in the air.
static func lesson_done(id: String, hero: Node, spar: Node) -> bool:
	var s: SerenSpar = spar.get(&"seren") as SerenSpar if spar != null and spar.get(&"seren") is SerenSpar else null
	if hero == null or not (hero is Hero):
		return false
	var h: Hero = hero as Hero
	if s == null:
		return id == "jump" and not h.is_on_floor()
	if not s._lesson_base.has(id):
		s._lesson_base[id] = [s.kicks_taken, s.air_hits_taken, h.global_position.x]
	var b: Array = s._lesson_base[id] as Array
	match id:
		"move":
			return absf(h.global_position.x - float(b[2])) >= float(s.r28_move_px())
		"jump":
			return not h.is_on_floor() and h.velocity.y < 0.0
		"combo":
			return s.kicks_taken > int(b[0])
		"air_attack":
			return s.air_hits_taken > int(b[1])
	return false


func r28_move_px() -> int:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPAR_PATH)) if FileAccess.file_exists(SPAR_PATH) else null
	if v is Dictionary:
		return int(((v as Dictionary).get("r28", {}) as Dictionary).get("move_px", 40))
	return 40
# R59T begin


# Run 59 T (N14, GG 30 Nov 18:20: "fight with sister needs to be like a min long not just one hit"; the lead's rulings 20:20 /
# 20:37): with WORLD > R59 TUTORIAL PASS ON the spar is a short real fight read from data/story/spar.json "r59". She FOLLOWS him (keeps
# engage_px), ATTACKS on her cooldown (red tells, the order per third), STEPS BACK after open_max opening blows and between thirds, and GIVES
# OPENINGS (her recovery, and a moment after a step back). Every blow moves her bar: an opening blow open_blow units, a blow on her guard
# guard_chip (she gives ground; two in a row and she answers with her next attack). A third's line holds until she has started
# min_attacks_third attacks in it (never while he is at 1 HP). Her blows never take him under 1 HP; at 1 HP they pass through him.
signal r59_third(n: int)  ## a third of her bar is gone (1, 2): the yard lights the ring's lamp and heals him
var r59: bool = false  ## set by the yard before add_child (R58Lessons.pass59())
var r59c: Dictionary = {}
var r59_max: int = 66
var r59_hp: int = 66
var r59_third_n: int = 0  ## thirds gone (0, 1, 2); the fight ends at 0 HP in the last
var r59_blows: int = 0  ## every blow that landed on her (opening or guard): the yard's ATTACK cap reads it
var r59_open_blows: int = 0
var r59_guard_blows: int = 0
var r59_attacks: int = 0  ## attacks she started (all thirds)
var r59_held: int = 0  ## blows the third's line held (the clamp: at most one breath)
var _attacks_third: int = 0
var _atk_i: int = 0
var _open_hits: int = 0
var _open_f: int = 0
var _back_f: int = 0
var _back_opens: bool = false
var _breath_f: int = 0
var _guard_row: int = 0
var _answer: bool = false
var _bar: Node2D = null
var _warm59: int = 0
var _warm59_cache: Array = []


func _warm59_list() -> Array:
	if _warm59_cache.is_empty() and art != null:
		for c: String in ["r59_thrust", "r59_cut"]:
			if art.has_clip(StringName(c)):
				var cd: Dictionary = art.clips.get(StringName(c), art.clips.get(c, {})) as Dictionary
				var fr: Variant = cd.get("frames", [])
				for k: int in ((fr as Array).size() if fr is Array else int(fr)):
					_warm59_cache.append([c, k])
		if _warm59_cache.is_empty():
			_warm59_cache.append(["", -1])
	return _warm59_cache if not (_warm59_cache.size() == 1 and int((_warm59_cache[0] as Array)[1]) < 0) else []


func r59_done() -> bool:
	return r59 and r59_hp <= 0


func _cfg(k: String, d: float) -> float:
	return float(r59c.get(k, d))


func _think59() -> void:
	if _bar == null:
		_bar_redraw()
	face_hero()
	if _back_f > 0:  # stepping back (after his blows, giving ground, between thirds)
		_back_f -= 1
		velocity.x = -float(facing) * _cfg("back_px_s", 90.0) if _back_opens or _breath_f > 0 else -float(facing) * _cfg("give_px_s", 60.0)
		if _back_f == 0:
			velocity.x = 0.0
			if _back_opens:
				_open_f = int(_cfg("open_after_back_f", 30.0))
		_want(&"move" if absf(velocity.x) > 0.0 else &"idle")
		return
	if _breath_f > 0:
		_breath_f -= 1
		velocity.x = 0.0
		_want(&"idle")
		return
	if _open_f > 0:
		_open_f -= 1
		velocity.x = 0.0
		_want(&"idle")
		return
	var engage: float = float(data.get("engage_px", 58))
	var near: bool = absf(hero.global_position.y - global_position.y) < 40.0
	if cooldown_f <= 0 and near and (hero_dist() <= engage or _answer):
		_answer = false
		begin_attack(_next59())
		return
	if hero_dist() < SPACE_PX and near:
		velocity.x = -float(facing) * speed()
	elif hero_dist() > engage - 8.0:
		walk_to_x(hero.global_position.x, engage - 8.0)
	else:
		velocity.x = 0.0
	_want(&"move" if absf(velocity.x) > 0.0 else &"idle")


func _want(st: StringName) -> void:
	if state != st:
		set_state(st)


func _next59() -> StringName:
	var order: Array = r59c.get("thirds_attacks", [["thrust59"]]) as Array
	var row: Array = order[mini(r59_third_n, order.size() - 1)] as Array
	var id: StringName = StringName(String(row[_atk_i % row.size()]))
	_atk_i += 1
	return id


func begin_attack(id: StringName) -> void:
	super.begin_attack(id)
	if not r59 or atk.is_empty():
		return
	r59_attacks += 1
	_attacks_third += 1
	_open_hits = 0
	for k: String in ["clip_tell", "clip_attack", "clip_recover"]:  # lane Y's r59_ clip, else her thrust (until it is drawn)
		var c: StringName = StringName(String(atk.get(k, "thrust")))
		if art == null or not art.has_clip(c):
			atk[k] = "thrust"
	# R60S begin
	R60Sfx.play(&"seren_tell_overhead" if String(atk.get("clip_tell", "")).contains("cut") else &"seren_tell_thrust")  # lane S: her wind-up's first tick
	# R60S end


## The drawing of an r59_ clip: its wind-up drawings spread over the tell, its strike over the blow, its recovery over the recovery.
func _frame_index() -> int:
	if r59 and art != null and String(clip).begins_with("r59_") and state in [&"tell", &"attack", &"recover"]:
		var parts: Array = (r59c.get("clip_parts", {}) as Dictionary).get(String(clip), [5, 2, 4]) as Array
		var nw: int = int(parts[0])
		var ns: int = int(parts[1])
		var nr: int = int(parts[2])
		match state:
			&"tell":
				return mini(nw - 1, state_f * nw / maxi(1, maxi(int(atk.get("tell_f", 30)), min_tell())))
			&"attack":
				return nw + mini(ns - 1, state_f * ns / maxi(1, int(atk.get("active_f", 6))))
			_:
				return nw + ns + mini(nr - 1, state_f * nr / maxi(1, int(atk.get("recover_f", 30))))
	return super._frame_index()


func _damage59(info: HitInfo) -> int:
	var opening: bool = state == &"recover" or _open_f > 0 or (state == &"stagger" and _parried_open)  # her recovery (or the moment after a third's step back): a stagger from his own blows is no opening
	r59_blows += 1
	if opening:
		r59_open_blows += 1
		_open_hits += 1
		_guard_row = 0
		_take59(int(_cfg("open_blow", 3.0)))
		if _open_hits >= int(_cfg("open_max", 3.0)) and _breath_f <= 0:
			_open_f = 0
			_back_f = int(_cfg("back_f", 24.0))
			_back_opens = false
			_answer = true  # stung: she steps back and comes again (her next attack, full tell): the fight never loops on openings
			cooldown_f = mini(cooldown_f, 10)
			if state == &"recover":
				_end_attack()
				cooldown_f = mini(cooldown_f, 10)
		return 0  # the hit lands: her flash (no health of her own is spent: the bar is the spar's)
	r59_guard_blows += 1
	_guard_row += 1
	# R60S begin
	R60Sfx.play(&"seren_chip")  # lane S: his blow on her guard
	# R60S end
	_take59(int(_cfg("guard_chip", 1.0)))
	if state in [&"idle", &"move"] and _back_f <= 0:
		_back_f = int(_cfg("give_f", 8.0))  # she gives ground
		_back_opens = false
	if _guard_row >= int(_cfg("guard_answer_after", 2.0)):
		_guard_row = 0
		_answer = true  # her next attack, full tell, once her cooldown allows
	return -1  # her guard: the block's spark and clang


func _take59(units: int) -> void:
	if r59_hp <= 0:
		return
	var n: int = r59_hp - units
	var thirds: int = 3
	var line: int = r59_max * (thirds - 1 - r59_third_n) / thirds
	if r59_third_n < thirds - 1 and n <= line:
		var ready: bool = _attacks_third >= int(_cfg("min_attacks_third", 3.0)) or (hero != null and hero.hp <= 1)
		if not ready:
			n = line + 1  # the third's line holds until her 3rd attack of this third has started (at most one breath)
			r59_held += 1
			_answer = true  # and she brings that attack now
			cooldown_f = mini(cooldown_f, 20)
		else:
			n = line
			r59_third_n += 1
			_attacks_third = 0
			_atk_i = 0
			_open_f = 0
			_back_f = int(_cfg("back_f", 24.0))
			_back_opens = false
			_breath_f = int(_cfg("breath_f", 50.0))
			if state in [&"tell", &"attack", &"recover"]:
				interrupt()
				set_state(&"idle")
			r59_hp = n
			r59_third.emit(r59_third_n)
			_bar_redraw()
			return
	r59_hp = maxi(0, n)
	_bar_redraw()


func _on_attack_end(id: StringName) -> void:
	super._on_attack_end(id)
	if r59:
		_open_hits = 0


func _bar_redraw() -> void:
	if r59 and _bar == null:
		_bar = Bar59.new()
		_bar.name = "R59Bar"
		_bar.set_meta(&"r59t", true)
		add_child(_bar)
	if _bar != null:
		_bar.queue_redraw()


## Her bar over her head (66 px: one px a unit, so every blow moves it; notches at the thirds). Her own lavender, never gold or crimson.
class Bar59 extends Node2D:
	func _ready() -> void:
		z_index = 5
		position = Vector2(0.0, -74.0)

	func _draw() -> void:
		var s: SerenSpar = get_parent() as SerenSpar
		# R61O begin: the readers of Run 61 (round 1): her bar stands over her from the first tick in the ring (the goal reads as "bring it down")
		if s == null or (s.mode != &"spar" and not R61Scope.yard()) or s.r59_hp <= 0:
			return
		# R61O end
		var w: float = float(s.r59_max)
		var x0: float = -roundf(w * 0.5)
		draw_rect(Rect2(x0 - 1.0, -1.0, w + 2.0, 5.0), Color("12081a"))
		draw_rect(Rect2(x0, 0.0, float(s.r59_hp), 3.0), Color("b5b4d0"))
		for k: int in [1, 2]:
			draw_rect(Rect2(x0 + roundf(w * float(k) / 3.0), 0.0, 1.0, 3.0), Color("12081a"))
# R59T end
