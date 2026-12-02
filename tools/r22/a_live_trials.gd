extends Node
## Run 22 lane A: LIVE stills of the hero in lane C's Trials rooms (the real scene, windowed): a small bot (nearest enemy: walk, swing, a jump now and then; the hero invulnerable) fights the room's own waves;
## a still every 20 ticks (--mode=hurt: a blow standing, running, in the air; --mode=parry --lead=3 --close=32: a thrall, the guard pressed off its tell). --mode=ward: the Warded Pilgrim's ward: the hero hooks it (E) and the stills run every 3 ticks through the throw, the rope, the yank and the stun.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/a_live_trials.tscn -- --out=<dir> --room=0 [--mode=ward] [--x=<hero x>] [--ticks=700]

const ROOM: String = "res://rooms/trials/trials_room.tscn"
var out: String = "user://a_live_trials"
var room_i: int = 0
var mode: String = "fight"
var hero_x: float = -1.0
var n_ticks: int = 700
var lead_f: int = 8
var close_px: float = 0.0
var room: TrialsRoom
var hero: Hero
var _t: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--room="):
			room_i = int(a.substr(7))
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--x="):
			hero_x = float(a.substr(4))
		elif a.begins_with("--ticks="):
			n_ticks = int(a.substr(8))
		elif a.begins_with("--close="):
			close_px = float(a.substr(8))
		elif a.begins_with("--lead="):
			lead_f = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Loadout.test_mode = true
	Trials.active = true
	Trials.room_index = room_i
	room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(3)
	hero = room.hero
	hero.invulnerable = true
	hero.combat.set_option(&"infinite_mana", true)
	if hero_x >= 0.0:
		hero.global_position.x = hero_x
		room.cam.reset()
	await _phys(20)
	if mode == "ward":
		await _ward()
	elif mode == "hurt":
		await _hurt()
	elif mode == "parry":
		await _parry()
	else:
		await _fight()
	print("R22A LIVE TRIALS done ", out)
	get_tree().quit()


func _fight() -> void:
	var shots: int = 0
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		if t % 20 == 0:
			await _shot("room%d_%03d" % [room_i, shots])
			shots += 1


## The Warded Pilgrim walks at him; the hero stands off, aims at the ward's hook point and presses E.
func _ward() -> void:
	var p: IchorEnemy = room.spawn(&"warded_pilgrim", hero.global_position.x + 150.0)
	await _phys(30)
	var shots: int = 0
	var hooked: bool = false
	for t: int in 330:
		var ring: Node2D = null
		for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
			if (n as Node2D).global_position.distance_to(hero.global_position) < 200.0:
				ring = n as Node2D
				break
		if ring != null:
			hero.input.mouse_override = ring.global_position
			if not hooked and t % 40 == 0:
				Input.action_press(&"grapple")
				hooked = true
			elif t % 40 == 3:
				Input.action_release(&"grapple")
				hooked = false
		await _phys(1)
		if t % 3 == 0 and t >= 25:
			await _shot("ward_%03d" % shots)
			shots += 1
	Input.action_release(&"grapple")
	print("R22A pilgrim ", p != null, " ward_up ", p.get(&"ward_up") if p != null else "-")


## --mode=hurt: he takes a blow standing, running and in the air (not invulnerable); a still every 2 ticks from the blow.
func _hurt() -> void:
	hero.invulnerable = false
	hero.hp = hero.max_hp
	Events.parried.connect(func(_v: Node, _h: HitInfo, _p: bool) -> void: print("R22A parried"))
	var shots: int = 0
	for case_i: int in 3:
		for a: StringName in [&"move_left", &"move_right", &"jump"]:
			Input.action_release(a)
		await _phys(40)
		hero._hurt_safe_until = 0
		if case_i == 1:
			Input.action_press(&"move_right")
			await _phys(25)
		elif case_i == 2:
			Input.action_press(&"jump")
			await _phys(14)
			Input.action_release(&"jump")
		print("R22A hurt case ", case_i, " state ", hero.state, " hp ", hero.hp)
		var hit: bool = hero.take_hit(1, hero.global_position + Vector2(-26.0, -10.0))
		print("R22A take_hit ", hit, " state ", hero.state, " hp ", hero.hp)
		for t: int in 44:
			if t > 0:
				await _phys(1)
			if t % 2 == 0:
				await _shot("hurt%d_%03d" % [case_i, t])
				shots += 1
		print("R22A after state ", hero.state, " hurt_iframes ", hero.hurt_iframes)
		Input.action_release(&"move_right")
		hero._hurt_safe_until = 0


## --mode=parry: a thrall comes at him; he guards on a cycle (a press every 20 ticks); stills every 2 ticks, the parry events counted.
func _parry() -> void:
	hero.invulnerable = false
	hero.hp = hero.max_hp
	var parries: Array[int] = [0, 0]
	Events.parried.connect(func(_v: Node, _h: HitInfo, perfect: bool) -> void:
		parries[0] += 1
		parries[1] += int(perfect)
		print("R22A parried perfect=", perfect, " tick ", _t))
	var e: IchorEnemy = room.spawn(&"ichor_thrall", hero.global_position.x + 90.0)
	var shots: int = 0
	var held: int = 0
	var fired: bool = false
	var stepped: bool = false
	for t: int in n_ticks:
		_t = t
		if is_instance_valid(e) and not bool(e.get(&"dead")):
			hero.input.mouse_override = e.global_position
		# the press is timed off the thrall's own tell (the gold glint): 8 ticks before the blow, held 3 ticks (--lead=N moves it)
		if close_px > 0.0 and is_instance_valid(e) and e.state == &"tell" and e.state_f <= 3 and not stepped:
			stepped = true  # the thrall stands off just out of reach of a still guard (45 px, its blow reaches ~43): he steps in, as a player does
			hero.global_position.x = e.global_position.x + signf(hero.global_position.x - e.global_position.x) * close_px
		if lead_f >= 0 and is_instance_valid(e) and e.state == &"tell" and e.state_f >= 26 - lead_f and not fired:
			held = 3
			fired = true
		elif is_instance_valid(e) and e.state != &"tell":
			fired = false
		if held > 0:
			Input.action_press(&"parry")
			held -= 1
		else:
			Input.action_release(&"parry")
		await _phys(1)
		if t % 2 == 0 and t >= 20:
			await _shot("parry_%03d" % shots)
			shots += 1
		if is_instance_valid(e) and e.state == &"attack" and t % 2 == 0:
			print("R22A atk t", t, " f ", e.state_f, " dx ", snappedf(hero.global_position.x - e.global_position.x, 0.1), " dy ", snappedf(hero.global_position.y - e.global_position.y, 0.1), " inv ", hero.invulnerable, " dash ", hero.dash_iframes, " extra ", hero.extra_iframes, " hurtbox ", hero.combat.hurtbox.enabled, " rect ", e.atk.get("rect", "-"), " hero_rect ", hero.combat.hurtbox.global_rect())
		if t >= 130 and t <= 210 and t % 6 == 0:
			var names: Array[String] = []
			for n: Node in FxSpawner.fx_root(get_tree()).get_children():
				names.append(String(n.name).get_slice("@", 0))
			print("R22A t", t, " hero ", hero.state, " hp ", hero.hp, " enemy ", (e.state if is_instance_valid(e) else "-"), " fx ", names)
	Input.action_release(&"parry")
	print("R22A parry totals ", parries, " hp ", hero.hp, " of ", hero.max_hp)


func _bot(t: int) -> void:
	var tgt: Node2D = null
	var best: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if bool(n.get(&"dead")) or not (n is Node2D):
			continue
		var d: float = absf((n as Node2D).global_position.x - hero.global_position.x)
		if d < best:
			best = d
			tgt = n as Node2D
	for a: StringName in [&"move_left", &"move_right", &"attack_a"]:
		Input.action_release(a)
	if tgt == null:
		Input.action_press(&"move_right")
		return
	var dx: float = tgt.global_position.x - hero.global_position.x
	hero.input.mouse_override = tgt.global_position + Vector2(0.0, -20.0)
	if absf(dx) > 46.0:
		Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
	if absf(dx) < 80.0 and t % 3 != 0:
		Input.action_press(&"attack_a")
	if t % 110 == 55 and hero.is_on_floor():
		Input.action_press(&"jump")
	else:
		Input.action_release(&"jump")


func _shot(label: String) -> void:
	if label.begins_with("ward_") and int(label.substr(5)) >= 80:
		var names: Array[String] = []
		for n: Node in FxSpawner.fx_root(get_tree()).get_children():
			if n is AnimatedSprite2D:
				names.append(String(n.name).get_slice("@", 0))
		print("R22A FX ", label, " ", names)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png("%s/%s.png" % [out, label])


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
