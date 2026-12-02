extends Node
## Run 25 lane A (item 3): how many hit effects stack on one hit point, and how far each is drawn from the contact point. Headless, numbers only.
## In a real Trials room the hero hits straw dummies (one, then a group of 3 packed 12 px apart) with every weapon x hit kind: the sword combo,
## the cleave (the sword's right click), the bolt, the beam, the arrow, the charged arrow, and the parry (a Thrall swings, he parries).
## Every tick: every hit-layer sprite alive under /World/Effects (HitFxCap.is_hit_layer), clustered by RADIUS px: the biggest cluster = the
## layers on one hit point at once. Each new layer: its drawing's centre (the opaque pixels of its biggest frame) against the point it was
## spawned at (the contact point). Both with F2 FX > R25 HIT FX CAP OFF (before) and ON (after).
##   python tools/godot_slot.py --timeout 400 -- --headless --path . res://tools/r25/a_fx_stack_probe.tscn -- [--out=<json>]

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const KINDS: Array[String] = ["sword_combo", "cleave", "bolt", "beam", "arrow", "charged_arrow", "parry"]

var room: TrialsRoom
var hero: Hero
var out_path: String = ""
var stills: String = ""  ## --stills=<dir> (windowed): a still every 3 ticks of the first 72 of each run, for the strip
var only: String = ""  ## --only=<kind>
var groups: Array[int] = [1, 3]  ## --group=3
var _seen: Dictionary = {}  ## sprite instance id -> true (offset measured)
var _m: Dictionary = {}
var _tag: String = ""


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
			out_path = a.substr(6)
		elif a.begins_with("--stills="):
			stills = a.substr(9)
			DirAccess.make_dir_recursive_absolute(stills)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--group="):
			groups = [int(a.substr(8))]
	await get_tree().process_frame
	Loadout.test_mode = true
	Trials.active = true
	Trials.room_index = 0
	var table: Dictionary = {}
	for cap: bool in [false, true]:
		F2Tunables.set_value(HitFxCap.ROW, cap)
		for group: int in groups:
			for kind: String in KINDS:
				if only != "" and kind != only:
					continue
				_tag = "%s_x%d_%s" % [kind, group, "after" if cap else "before"]
				var r: Dictionary = await _run(kind, group)
				table["%s|%d|%s" % [kind, group, "after" if cap else "before"]] = r
				print("R25A STACK %-13s x%d %-6s layers max %d  offsets mean %.1f max %.1f px  over-body %d  (%d spawns: %s)" % [kind, group, "after" if cap else "before", r["max_layers"], r["off_mean"], r["off_max"], r["over_body"], r["spawns"], ",".join(r["ids"])])
	if out_path != "":
		var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(table, " "))
		f.close()
	print("R25A STACK done")
	get_tree().quit()


func _build() -> void:
	if is_instance_valid(room):
		room.get_parent().remove_child(room)
		room.queue_free()
		await _phys(2)
	room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(3)
	hero = room.hero
	hero.invulnerable = true
	hero.combat.set_option(&"infinite_mana", true)
	hero.global_position.x = 200.0
	hero.facing = 1
	room.waves = []
	await _phys(10)


func _run(kind: String, group: int) -> Dictionary:
	await _build()
	var fy: float = hero.global_position.y
	var dx: float = 40.0 if kind in ["sword_combo", "cleave", "parry"] else 150.0
	if kind != "parry":
		for i: int in group:
			var d: StrawDummy = StrawDummy.new()
			d.position = Vector2(hero.global_position.x + dx + 12.0 * float(i), fy)
			room.add_child(d)
			d.health.max_hp = 99999
			d.health.hp = 99999
	else:
		for i: int in group:
			var e: IchorEnemy = room.spawn(&"ichor_thrall", hero.global_position.x + 30.0 + 12.0 * float(i))
			if e != null:
				e.health.max_hp = 99999
				e.health.hp = 99999
	var w: StringName = &"ferrum" if kind in ["sword_combo", "cleave", "parry"] else (&"arcanum" if kind in ["bolt", "beam"] else &"sagitta")
	hero.combat.select_weapon(w)
	hero.input.mouse_override = hero.global_position + Vector2(dx + 12.0, -24.0)
	await _phys(10)
	_seen.clear()
	_m = {"max_layers": 0, "offs": [], "over_body": 0, "spawns": 0, "ids": {}}
	for t: int in 240:
		_drive(kind, t)
		await _phys(1)
		_measure()
		if stills != "" and t < 72 and t % 3 == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
			img.save_png("%s/%s_%03d.png" % [stills, _tag, t])
			print("R25A STILL %s %d %d %d" % [_tag, t, roundi(sp.x), roundi(sp.y)])
	for a: StringName in [&"attack_a", &"attack_b", &"parry"]:
		Input.action_release(a)
	var offs: Array = _m["offs"]
	var mean: float = 0.0
	var mx: float = 0.0
	for o: Variant in offs:
		mean += float(o)
		mx = maxf(mx, float(o))
	mean = mean / float(maxi(offs.size(), 1))
	return {"max_layers": _m["max_layers"], "off_mean": snappedf(mean, 0.1), "off_max": snappedf(mx, 0.1), "over_body": _m["over_body"], "spawns": _m["spawns"], "ids": (_m["ids"] as Dictionary).keys()}


func _drive(kind: String, t: int) -> void:
	match kind:
		"sword_combo", "bolt", "arrow":
			if t % 14 == 0:
				Input.action_press(&"attack_a")
			elif t % 14 == 3:
				Input.action_release(&"attack_a")
		"cleave", "beam":
			if t % 60 == 0:
				Input.action_press(&"attack_b")
			elif t % 60 == 30:
				Input.action_release(&"attack_b")
		"charged_arrow":
			if t % 80 == 0:
				Input.action_press(&"attack_a")
			elif t % 80 == 70:
				Input.action_release(&"attack_a")
		"parry":
			if t % 10 == 0:
				Input.action_press(&"parry")
			elif t % 10 == 2:
				Input.action_release(&"parry")


func _measure() -> void:
	var live: Array[AnimatedSprite2D] = []
	for n: Node in FxSpawner.fx_root(get_tree()).get_children():
		var s: AnimatedSprite2D = n as AnimatedSprite2D
		if s == null or s.is_queued_for_deletion() or not s.visible:
			continue
		var id: StringName = StringName(String(s.name).get_slice("@", 0))
		if not HitFxCap.is_hit_layer(id):
			continue
		live.append(s)
		if not _seen.has(s.get_instance_id()):
			_seen[s.get_instance_id()] = true
			_m["spawns"] = int(_m["spawns"]) + 1
			(_m["ids"] as Dictionary)[String(id)] = true
			var c: Variant = _drawn_centre(s)
			if c != null:
				var contact: Vector2 = s.get_meta(&"contact", s.global_position) as Vector2
				(_m["offs"] as Array).append(((c as Vector2) - contact).length())
				if _over_body(s):
					_m["over_body"] = int(_m["over_body"]) + 1
	for a: AnimatedSprite2D in live:
		var k: int = 0
		var ca: Vector2 = a.get_meta(&"contact", a.global_position) as Vector2
		for b: AnimatedSprite2D in live:
			if ca.distance_to(b.get_meta(&"contact", b.global_position) as Vector2) <= HitFxCap.RADIUS:
				k += 1
		_m["max_layers"] = maxi(int(_m["max_layers"]), k)


## The world centre of the opaque pixels of the sprite's biggest frame (flip-aware).
func _drawn_centre(s: AnimatedSprite2D) -> Variant:
	var best: Texture2D = null
	var area: int = -1
	for i: int in s.sprite_frames.get_frame_count(s.animation):
		var tx: Texture2D = s.sprite_frames.get_frame_texture(s.animation, i)
		if tx == null:
			continue
		var img: Image = tx.get_image()
		if img == null:
			continue
		var u: Rect2i = img.get_used_rect()
		if u.size.x * u.size.y > area:
			area = u.size.x * u.size.y
			best = tx
	if best == null:
		return null
	var im: Image = best.get_image()
	var used: Rect2i = im.get_used_rect()
	var size: Vector2 = Vector2(im.get_size())
	var cx: float = float(used.position.x) + float(used.size.x) * 0.5
	var cy: float = float(used.position.y) + float(used.size.y) * 0.5
	if s.flip_h:
		cx = size.x - cx
	var local: Vector2 = Vector2(cx, cy) + s.offset - (size * 0.5 if s.centered else Vector2.ZERO)
	return s.global_position + local


## A layer drawn in front of him (z >= his) covering more than half his body box (his 48 px drawing, 16 x 40 round his centre).
func _over_body(s: AnimatedSprite2D) -> bool:
	if s.z_index < 0 or s.show_behind_parent:
		return false
	var body: Rect2 = Rect2(hero.global_position + Vector2(-8.0, -40.0), Vector2(16.0, 40.0))
	var tx: Texture2D = s.sprite_frames.get_frame_texture(s.animation, 0)
	if tx == null:
		return false
	var size: Vector2 = tx.get_size()
	var r: Rect2 = Rect2(s.global_position + s.offset - (size * 0.5 if s.centered else Vector2.ZERO), size)
	var inter: Rect2 = r.intersection(body)
	return inter.get_area() > body.get_area() * 0.5


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
