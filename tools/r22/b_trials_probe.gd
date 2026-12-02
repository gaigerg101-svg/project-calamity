extends Node
## Run 22 lane B: the level-up moment in the Trials (lead's probe). Plays room 0 of the Trials by its real death path (IchorEnemy.die(): drops, shards, the
## counter, Inventory.earn_ichor), and prints: Ichor earned vs the bar, every level-up card in order, the ticks the card was up, the ticks it overlapped a
## live enemy or the hero on screen (max in a row; the lead's limit is 30), and the shrine (SkillTreeScreen.open_for + closed). Windowed, capped at 5 min:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/b_trials_probe.tscn -- room=0|1|2

var room: TrialsRoom
var hero: Hero
var card: Node
var up_ticks: int = 0
var overlap_ticks: int = 0
var overlap_run: int = 0
var overlap_max: int = 0
var cards: Array[String] = []


func _ready() -> void:
	GrimoireHelp.persist = false
	Trials.active = true
	Trials.room_index = 0
	for a: String in OS.get_cmdline_user_args():  # `-- room=2` plays the loft
		if a.begins_with("room="):
			Trials.room_index = int(a.get_slice("=", 1))
	Trials.stats = {}
	room = (load("res://rooms/trials/trials_room.tscn") as PackedScene).instantiate() as TrialsRoom
	add_child(room)
	await _phys(30)
	hero = room.hero
	Loadout.xp = 0
	Loadout.set_level(1)
	Loadout.moment.clear_card()
	card = Loadout.moment.get_node(^"LevelCard")
	Loadout.leveled_up.connect(func(lv: int, c: String) -> void: cards.append("tick %d: %s" % [Engine.get_physics_frames(), c]))
	var earned0: int = Loadout.xp
	var killed: int = 0
	var guard: int = 0
	while not room.exit_open and guard < 60 * 150:
		guard += 1
		if room.alive() == 0 and room.wave < room.waves.size():
			hero.position.x = maxf(hero.position.x, float((room.waves[room.wave] as Dictionary).get("at", 0)) + 4.0)  # a wave starts when he passes its `at`
		await _phys(1)
		if guard % 15 == 0:
			for e: IchorEnemy in room.spawned:
				if is_instance_valid(e) and not e.dead:
					e.die()  # a real death: shards, the counter, earn_ichor
					killed += 1
					break
		_measure()
		hero.hp = hero.max_hp  # the probe is about the card and the bar, not about surviving
	await _phys(90)
	print("[trials-probe] waves spawned %d of %d, kills %d, exit open %s, room kills %d, ticks %d" % [room.wave, room.waves.size(), killed, room.exit_open, room.kills, guard])
	print("[trials-probe] bar: xp %d -> level %d, progress %.2f, hud counter shows %s, purse %d" % [Loadout.xp, Loadout.level(), Loadout.level_progress(), (hero.get_node(^"HeroHud") as HeroHud).ichor_text(), Inventory.ichor()])
	print("[trials-probe] Ichor earned %d (Trials.stats dropped %d) for %d kills" % [Loadout.xp - earned0, int(Trials.stats.get("dropped", 0)), killed])
	for c: String in cards:
		print("[trials-probe] " + c)
	print("[trials-probe] card up %d ticks, over a live enemy or the hero %d ticks, longest run %d (limit 30)" % [up_ticks, overlap_ticks, overlap_max])
	if room.shrine != null:
		var sc: SkillTreeScreen = room.shrine.open_grimoire()
		var same: bool = SkillTreeScreen.open_for(hero) == sc
		print("[trials-probe] shrine: opened %s, same Grimoire as open_for %s, Trials.stage %s" % [sc != null and sc.is_open, same, Trials.stage])
		var closed: Array[int] = [0]
		sc.closed.connect(func() -> void: closed[0] += 1)
		sc.close()
		await _phys(4)
		print("[trials-probe] shrine closed signal %d, Trials.stage %s" % [closed[0], Trials.stage])
	get_tree().quit(0)


func _measure() -> void:
	var up: bool = int(card.get("life_f")) > 0
	if not up:
		overlap_run = 0
		return
	up_ticks += 1
	var w: float = maxf(96.0, float(UiStyle.width(String(card.get("text")))) + 24.0)
	var cr: Rect2 = Rect2(floorf((640.0 - w) * 0.5), 40.0, w, 17.0)
	var xf: Transform2D = hero.get_viewport().get_canvas_transform()
	var hit: bool = false
	var rects: Array[Rect2] = [Rect2(hero.global_position + Vector2(-12.0, -48.0), Vector2(24.0, 48.0))]
	for e: IchorEnemy in room.spawned:
		if is_instance_valid(e) and not e.dead:
			rects.append(Rect2(e.global_position + e.hurtbox.rect.position, e.hurtbox.rect.size))
	for r: Rect2 in rects:
		var sr: Rect2 = Rect2(xf * r.position, r.size)
		if sr.intersects(cr):
			hit = true
	if hit:
		overlap_ticks += 1
		overlap_run += 1
		overlap_max = maxi(overlap_max, overlap_run)
	else:
		overlap_run = 0


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
