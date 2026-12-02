extends GdUnitTestSuite
## Run 21 lane B (P3): the landing room's enemies' hit / hurt / death reactions by per-tick numbers. In the real room (waves off), each
## enemy takes a three-blow combo, a poise break (its stagger) and the killing blow; every tick logs its drawing (the body texture),
## its visibility and where the drawing stands. Reports, per enemy: the longest hold of one drawing inside a reaction, the biggest jump
## of the drawing between two ticks (a pop), and whether every blow showed (HitFeedback's flash row, or the guard's spark).
## Acceptance (the brief): no reaction holds one drawing > 12 ticks (the hit-stop's freeze is authored and not counted); every blow shows.

const ROOM: String = "res://rooms/showcase/landing.tscn"
const IDS: Array[StringName] = [&"ichor_thrall", &"thrall_lancer", &"bloat_hound", &"hollow_acolyte", &"gilt_duelist"]
const MAX_HOLD: int = 12

var _room: Node2D


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	HitFeedback.log.clear()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as Node2D
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.set(&"wave", 99)  # no waves: the test spawns its own
	_room.set(&"lancer_met", true)
	await _wait(2)


func _blow(e: IchorEnemy, from_x: float, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.knockback = Vector2(signf(e.global_position.x - from_x) * 120.0, 0.0)
	info.source_pos = Vector2(from_x, e.global_position.y - 20.0)
	info.contact = e.global_position + Vector2(0.0, -20.0)
	info.hitstop_f = 4
	info.team = &"hero"
	e.on_hit(info)


## One enemy through its reactions. Returns {hold, hold_at, pop, shown, blows}.
func _probe(id: StringName) -> Dictionary:
	var hero: Hero = _room.get(&"hero") as Hero
	hero.global_position = Vector2(80.0, 320.0)
	var e: IchorEnemy = _room.call(&"spawn", id, 420.0) as IchorEnemy
	assert_object(e).override_failure_message("%s did not spawn" % id).is_not_null()
	await _wait(30)
	e.cooldown_f = 100000  # it never attacks: the reactions alone
	var log: Array[Dictionary] = []
	var react: bool = false
	var blows: int = 0
	var blocked: int = 0
	var flashes0: int = HitFeedback.log.size()
	var script: Dictionary = {0: 1, 6: 1, 12: 1, 70: -1, 170: 9999}  # tick -> damage (-1 = a poise break)
	for t: int in 260:
		if script.has(t) and is_instance_valid(e) and not e.dead:
			var d: int = int(script[t])
			if d < 0:
				e.stagger(int(e.data.get("stagger_f", 60)))
			else:
				_blow(e, hero.global_position.x, d)
				blows += 1
			react = true
		await _wait(1)
		if not is_instance_valid(e):
			log.append({"t": t, "gone": true})
			break
		blocked = e.blocked_hits
		var tex: Texture2D = e.body_sprite.texture
		var at: Vector2 = e.body_sprite.global_position + e.body_sprite.offset * Vector2(-1.0 if e.body_sprite.flip_h else 1.0, 1.0)
		var reacting: bool = react and (e.state in [&"hurt", &"stagger", &"die"] or e.flinch_f > 0 or e.dead)
		log.append({"t": t, "tex": tex.get_rid().get_id() if tex != null else 0, "vis": e.visible, "at": at, "state": String(e.state),
			"clip": String(e.clip), "react": reacting, "frozen": e.hitstop_f > 0,
			"still": e.dead and IchorEnemy.deaths_on() and e.state_f >= e.die_fade_f - IchorEnemy.DEATH_HOLD_F})  # Run 31 F: the corpse lies still (authored)
	# metrics
	var hold: int = 0
	var hold_at: String = ""
	var run: int = 0
	var pop: float = 0.0
	for i: int in range(1, log.size()):
		var a: Dictionary = log[i - 1]
		var b: Dictionary = log[i]
		if b.has("gone") or a.has("gone"):
			break
		if bool(b["frozen"]) or bool(b.get("still", false)):
			continue  # the hit-stop: an authored freeze, not a hold
		if bool(b["react"]) and bool(b["vis"]) and int(b["tex"]) == int(a["tex"]) and bool(a["vis"]):
			run += 1
			if run + 1 > hold:
				hold = run + 1
				hold_at = "t%d %s/%s" % [int(b["t"]), b["state"], b["clip"]]
		else:
			run = 0
		if int(b["tex"]) != int(a["tex"]):
			pop = maxf(pop, ((b["at"] as Vector2) - (a["at"] as Vector2)).length())
	var shown: int = blocked  # a guarded blow shows as a steel spark and the clang (the Duelist)
	for r: Dictionary in HitFeedback.log.slice(flashes0):
		if int(r.get("flash", 0)) > 0:
			shown += 1
	if is_instance_valid(e):
		e.queue_free()
	await _wait(2)
	return {"hold": hold, "hold_at": hold_at, "pop": pop, "shown": shown, "blows": blows}


func test_every_landing_enemy_reacts_without_holds() -> void:
	await _load()
	var bad: Array[String] = []
	for id: StringName in IDS:
		var r: Dictionary = await _probe(id)
		print("R21B REACT %-15s hold %2d (%s)  pop %4.1f px  blows shown %d/%d" % [id, int(r["hold"]), r["hold_at"], float(r["pop"]),
			int(r["shown"]), int(r["blows"])])
		if int(r["hold"]) > MAX_HOLD:
			bad.append("%s holds %d ticks at %s" % [id, int(r["hold"]), r["hold_at"]])
		if int(r["shown"]) < int(r["blows"]):
			bad.append("%s: %d of %d blows showed" % [id, int(r["shown"]), int(r["blows"])])
	assert_array(bad).is_empty()


## The waves name only enemies that exist (the missing tether_shade spawned nothing).
func test_the_waves_name_only_real_enemies() -> void:
	var src: GDScript = load("res://rooms/showcase/landing.gd") as GDScript
	var waves: Array = src.get_script_constant_map()["WAVES"] as Array
	var scenes: Dictionary = src.get_script_constant_map()["ENEMY_SCENES"] as Dictionary
	var n: int = 0
	for w: Variant in waves:
		for row: Variant in ((w as Array)[1] as Array):
			var id: StringName = (row as Array)[0] as StringName
			assert_bool(scenes.has(id) and ResourceLoader.exists(String(scenes[id]))).override_failure_message("%s does not exist" % id).is_true()
			n += 1
	assert_int(n).is_greater_equal(4)


## Their attacks too (printed, the lead reads it): each enemy fights an invulnerable hero for 6 s; the longest hold of one drawing in
## each state (hit-stop not counted). Asserts only the tell and the strike: a recovery or an idle may breathe longer (authored).
func test_attack_cycles_have_no_long_holds() -> void:
	await _load()
	var hero: Hero = _room.get(&"hero") as Hero
	hero.invulnerable = true
	var bad: Array[String] = []
	for id: StringName in IDS:
		hero.global_position = Vector2(300.0, 320.0)
		var e: IchorEnemy = _room.call(&"spawn", id, 380.0) as IchorEnemy
		var last: int = -1
		var run: int = 0
		var worst: Dictionary = {}
		for t: int in 360:
			await _wait(1)
			if not is_instance_valid(e) or e.dead:
				break
			hero.global_position.x = 300.0
			if e.hitstop_f > 0:
				continue
			var tex: int = e.body_sprite.texture.get_rid().get_id() if e.body_sprite.texture != null else 0
			run = run + 1 if tex == last else 1
			last = tex
			var k: String = "%s/%s" % [e.state, e.clip]
			worst[k] = maxi(int(worst.get(k, 0)), run)
		print("R21B CYCLE %-15s %s" % [id, str(worst)])
		for k2: String in worst:
			if (k2.begins_with("tell") or k2.begins_with("attack")) and int(worst[k2]) > 30 or (k2.begins_with("recover") and int(worst[k2]) > 24):
				bad.append("%s %s %d" % [id, k2, int(worst[k2])])
		if is_instance_valid(e):
			e.queue_free()
		await _wait(2)
	assert_array(bad).is_empty()
