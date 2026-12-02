extends Node2D
## Run 21 lane A (P2, the bow audit): every bow shot in every aim band (up, up-forward, forward, down-forward; down in the air), standing,
## running and in the air, a quick tap and a full charge, on a plain floor. Headless, numbers only (lean): per tick the body drawing on screen
## (clip:frame and its texture cell), his drawn body's box relative to his feet (DrawnOverlap.drawn_rect, his body layers only), the bow hand.
## Per shot it reports:
##   clips   the body clips the shot showed (a "_air" band showing a standing clip in the air = a missing drawing)
##   torso   the largest jump of his torso (his drawn pixels in the top 22 rows: head, chest, arms) between two ticks (px, relative to his feet):
##           THE pop number (a run cycle's legs move the box, not the torso)
##   pop     the largest jump of the drawn body's box centre between two ticks of the shot (px, relative to his feet)
##   edge    the largest jump of any edge of that box
##   hold    the longest run of ticks the SAME body picture stayed on screen (a held charge counts from its full-draw tick: player-held)
##   bowpop  the largest jump of the bow hand between two ticks
##   python tools/godot_slot.py --timeout 300 -- --headless --path . res://tools/r21/a_bow_audit.tscn -- --out=<abs json> [--f2=row=value]

const FLOOR_Y: float = 300.0
const TORSO_H: float = 22.0
const BANDS: Dictionary = {"up": Vector2(0.15, -1.0), "upfwd": Vector2(1.0, -1.0), "fwd": Vector2(1.0, 0.0), "downfwd": Vector2(1.0, 1.0), "down": Vector2(0.15, 1.0)}
var hero: Hero
var out_path: String = ""
var shots: Array[Dictionary] = []
var _aim: Vector2 = Vector2.RIGHT


func _ready() -> void:
	name = "World"
	Loadout.persist = false
	F2Tunables.persist = false
	HeroHud.enabled = false
	HeroHud.card_seen = true
	var f2: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--f2="):
			f2.append(a.substr(5))
	if out_path == "":
		out_path = ProjectSettings.globalize_path("res://proofs/r21/a_bow/audit.json")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	add_child(fx)
	MoveKit.box(self, Rect2(-3000, FLOOR_Y, 9000, 400))
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	for kv: String in f2:
		var p: PackedStringArray = kv.split("=", false, 1)
		if p.size() == 2:
			F2Tunables.set_value(StringName(p[0]), p[1] == "true" or p[1] == "on")
	hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	hero.position = Vector2(0, FLOOR_Y)
	add_child(hero)
	_run.call_deferred()


func _physics_process(_d: float) -> void:
	if hero != null:
		hero.input.mouse_override = hero.global_position + Vector2(0.0, -26.0) + _aim * 120.0


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _release_all() -> void:
	for a: StringName in [&"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"jump"]:
		Input.action_release(a)


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	hero.combat.set_slot(&"a", &"sagitta")
	await wait(20)
	var kinds: Array[String] = ["quick", "charge"]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds.assign(a.substr(8).split(",", false))
	var ctxs: Array[String] = ["stand", "run", "air"]
	for a2: String in OS.get_cmdline_user_args():
		if a2.begins_with("--ctx="):
			ctxs.assign(a2.substr(6).split(",", false))
	for ctx: String in ctxs:
		for band: String in ["up", "upfwd", "fwd", "downfwd", "down"]:
			if band == "down" and ctx != "air":
				continue  # the bow turns no lower than 45 degrees down on the ground
			for kind: String in kinds:
				await _shot(ctx, band, kind)
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"shots": shots}, " "))
	f.close()
	for s: Dictionary in shots:
		print("R21A bow %-6s %-8s %-6s torso %4.1f pop %4.1f edge %4.1f hold %3d (%s) bowpop %4.1f clips %s" % [s["ctx"], s["band"], s["kind"], float(s["torso"]), float(s["pop"]),
			float(s["edge"]), int(s["hold"]), s["hold_at"], float(s["bowpop"]), ",".join(s["clips"] as Array)])
	get_tree().quit(0)


func _shot(ctx: String, band: String, kind: String) -> void:
	_release_all()
	hero.global_position = Vector2(hero.global_position.x, FLOOR_Y)
	hero.velocity = Vector2.ZERO
	await wait(30)
	_aim = (BANDS[band] as Vector2).normalized()
	if ctx == "run":
		Input.action_press(&"move_right")
		await wait(20)
	elif ctx == "back":  # Run 21 A: back-pedalling: moving left, aiming right (the bow faces the aim)
		Input.action_press(&"move_left")
		await wait(20)
	elif ctx == "air":
		Input.action_press(&"jump")
		await wait(12)
		Input.action_release(&"jump")
		await wait(4)
	var rows: Array[Dictionary] = []
	var act: StringName = &"attack_b" if kind.begins_with("special") else &"attack_a"  # Run 21 A: the right-click charged shot (sagitta_charge)
	Input.action_press(act)
	var hold_n: int = 2 if kind == "quick" else (14 if kind == "special_small" else 40)
	var t: int = 0
	var started: bool = false
	while t < 140:
		if t == hold_n:
			Input.action_release(act)
		await wait(1)
		t += 1
		var rn: MoveRunner = hero.combat.runner
		var running: bool = rn.running and rn.data != null and rn.data.type == &"sagitta"
		if running:
			started = true
		elif started and t > hold_n + 2:
			break
		rows.append(_row(rn))
	_release_all()
	shots.append(_score(ctx, band, kind, rows))
	await wait(10)
	while not hero.is_on_floor():
		await wait(1)


func _row(rn: MoveRunner) -> Dictionary:
	var spr: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame) if spr.sprite_frames != null else null
	var pic: String = _pic_hash(tex)
	var legs: Variant = hero.visual.get(&"legs")
	if legs is AnimatedSprite2D and (legs as AnimatedSprite2D).visible:
		pic += "|L%s:%d" % [(legs as AnimatedSprite2D).animation, (legs as AnimatedSprite2D).frame]
	pic += "|f%d" % int(spr.flip_h)
	var r: Rect2 = DrawnOverlap.drawn_rect(hero, true)
	var feet: Vector2 = hero.global_position
	# the torso: his drawn pixels in the top TORSO_H rows (head, chest, arms): a body pop shows here; the run's legs do not
	var tm: Dictionary = DrawnOverlap._drawn_mask(hero, Rect2(r.position, Vector2(r.size.x, TORSO_H)), true)
	var tx: float = 0.0
	var ty: float = 0.0
	for k: Variant in tm.keys():
		tx += float((k as Vector2i).x)
		ty += float((k as Vector2i).y)
	var tn: float = float(maxi(tm.size(), 1))
	var bl: Variant = hero.visual.get(&"bow_layer")
	var hand: Vector2 = Vector2.INF
	if bl is BowLayer:
		hand = (bl as BowLayer).hand_local()
	return {"anim": String(spr.animation), "fr": spr.frame, "pic": pic, "move": String(rn.data.id) if rn.running and rn.data != null else "",
		"mf": rn.frame, "hold_f": rn.data.hold_f if rn.running and rn.data != null else -1,
		"x0": r.position.x - feet.x, "y0": r.position.y - feet.y, "x1": r.end.x - feet.x, "y1": r.end.y - feet.y,
		"hand": [hand.x, hand.y] if hand != Vector2.INF else [], "floor": hero.is_on_floor(), "tx": tx / tn - feet.x, "ty": ty / tn - feet.y}


var _hashes: Dictionary = {}


## The body picture's own pixels (two cells of one sheet with the same drawing are the same picture: a hold, not a change).
func _pic_hash(tex: Texture2D) -> String:
	if tex == null:
		return ""
	var key: String = "%d:%s" % [tex.get_rid().get_id(), str((tex as AtlasTexture).region) if tex is AtlasTexture else ""]
	if _hashes.has(key):
		return String(_hashes[key])
	var img: Image = HeroWarmup.frame_image(tex)
	var h: String = key
	if img != null:
		if tex is AtlasTexture and img.get_size() != Vector2i((tex as AtlasTexture).region.size):
			img = img.get_region(Rect2i((tex as AtlasTexture).region))
		h = str(hash(img.get_data()))
	_hashes[key] = h
	return h


func _score(ctx: String, band: String, kind: String, rows: Array[Dictionary]) -> Dictionary:
	var pop: float = 0.0
	var edge: float = 0.0
	var bowpop: float = 0.0
	var torso: float = 0.0
	var hold: int = 0
	var hold_at: String = ""
	var run: int = 0
	var clips: Array[String] = []
	var moves: Array[String] = []
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		if String(r["move"]) == "":
			continue
		if not clips.has(String(r["anim"])):
			clips.append(String(r["anim"]))
		if not moves.has(String(r["move"])):
			moves.append(String(r["move"]))
		var player_held: bool = int(r["hold_f"]) >= 0 and int(r["mf"]) >= int(r["hold_f"]) and (String(r["move"]).contains("charge") or String(r["move"]).contains("draw"))
		if i > 0 and String(rows[i - 1]["move"]) != "":
			var p: Dictionary = rows[i - 1]
			var cx: float = (float(r["x0"]) + float(r["x1"])) * 0.5 - (float(p["x0"]) + float(p["x1"])) * 0.5
			var cy: float = (float(r["y0"]) + float(r["y1"])) * 0.5 - (float(p["y0"]) + float(p["y1"])) * 0.5
			pop = maxf(pop, maxf(absf(cx), absf(cy)))
			torso = maxf(torso, Vector2(float(r["tx"]) - float(p["tx"]), float(r["ty"]) - float(p["ty"])).length())
			for k: String in ["x0", "y0", "x1", "y1"]:
				edge = maxf(edge, absf(float(r[k]) - float(p[k])))
			if (r["hand"] as Array).size() == 2 and (p["hand"] as Array).size() == 2:
				bowpop = maxf(bowpop, Vector2(float(r["hand"][0]) - float(p["hand"][0]), float(r["hand"][1]) - float(p["hand"][1])).length())
			if String(r["pic"]) == String(p["pic"]) and not player_held:
				run += 1
			else:
				run = 1
		else:
			run = 1
		if run > hold:
			hold = run
			hold_at = "%s:%d" % [r["anim"], int(r["fr"])]
	return {"ctx": ctx, "band": band, "kind": kind, "pop": snappedf(pop, 0.1), "torso": snappedf(torso, 0.1), "edge": snappedf(edge, 0.1), "hold": hold, "hold_at": hold_at,
		"bowpop": snappedf(bowpop, 0.1), "clips": clips, "moves": moves, "rows": rows}
