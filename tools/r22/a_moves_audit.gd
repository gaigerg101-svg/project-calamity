extends Node2D
## Run 22 lane A (item 1; Run 21 lane E's audit, plus the lag / ease fields) (item 1, GG: "find the clunkiest moves on the ground and in the air yourself (pops, long holds, snaps)"):
## a scripted tour of every hero move used in play (idle, run start / stop / turn, jump rise / apex / fall / land, double jump, dash, air
## dash, hard land, the sword's 3 swings + air + up, magic casts, bow shots), on a plain floor, headless, numbers only. Per tick: the body
## drawing on screen (clip:frame, its picture hash), his drawn body's box and torso centre relative to his feet (DrawnOverlap, body layers
## only), the segment. With --gear the Seraph Wings + Ember Greaves are worn and the wing root's gap to his drawn back is logged too.
##   python tools/godot_slot.py --timeout 300 -- --headless --path . res://tools/r22/a_moves_audit.tscn -- --out=<abs json> [--f2=row=on|off] [--gear]
## Then: python tools/r22/a_moves_pops.py <json>

const FLOOR_Y: float = 300.0
const TORSO_H: float = 22.0
var hero: Hero
var out_path: String = ""
var rows: Array[Dictionary] = []
var _seg: String = ""
var _aim: Vector2 = Vector2.RIGHT
var _gear: bool = false
var _extra: bool = false  ## --extra: the moves the Run 21 tour never played (parry, hurt, the right-click specials, down / up air, a wall)
var _left: bool = false  ## --left: the same tour facing left (every move_right is move_left, every aim mirrored)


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
		elif a == "--gear":
			_gear = true
		elif a == "--left":
			_left = true
		elif a == "--extra":
			_extra = true
	if out_path == "":
		out_path = ProjectSettings.globalize_path("res://proofs/r22/a/audit.json")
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
		rows.append(_row())


func _mirror(a: StringName) -> StringName:
	return &"move_left" if _left and a == &"move_right" else (&"move_right" if _left and a == &"move_left" else a)


func press(a: StringName) -> void:
	Input.action_press(_mirror(a))


func release(a: StringName) -> void:
	Input.action_release(_mirror(a))


func _release_all() -> void:
	for a: StringName in [&"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"jump", &"dash"]:
		Input.action_release(a)


func land() -> void:
	var n: int = 0
	while not hero.is_on_floor() and n < 200:
		await wait(1)
		n += 1


func tap(a: StringName, hold: int = 2) -> void:
	press(a)
	await wait(hold)
	release(a)


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	hero.combat.set_slot(&"a", &"ferrum")
	if _gear:
		Loadout.test_mode = true
		for id: StringName in [&"seraph_wings", &"ember_greaves"]:
			if not Inventory.owns(id):
				Inventory.buy(id)
			Inventory.equip(id)
	await get_tree().physics_frame
	_seg = "idle"
	await wait(60)
	_seg = "run_start"
	press(&"move_right")
	await wait(70)
	_seg = "stop"
	release(&"move_right")
	await wait(40)
	_seg = "turn"
	press(&"move_right")
	await wait(40)
	release(&"move_right")
	press(&"move_left")
	await wait(40)
	release(&"move_left")
	await wait(30)
	_seg = "jump"
	press(&"jump")
	await wait(14)
	release(&"jump")
	await land()
	await wait(30)
	_seg = "jump_run"
	press(&"move_right")
	await wait(30)
	press(&"jump")
	await wait(14)
	release(&"jump")
	await land()
	await wait(30)
	release(&"move_right")
	await wait(30)
	_seg = "double_jump"
	await tap(&"jump", 10)
	await wait(10)
	await tap(&"jump", 10)
	await land()
	await wait(30)
	_seg = "dash"
	await tap(&"dash", 3)
	await wait(40)
	_seg = "dash_run"
	press(&"move_right")
	await wait(30)
	await tap(&"dash", 3)
	await wait(30)
	release(&"move_right")
	await wait(30)
	_seg = "dash_air"
	await tap(&"jump", 10)
	await tap(&"dash", 3)
	await land()
	await wait(30)
	_seg = "hard_land"
	hero.global_position.y = FLOOR_Y - 260.0
	hero.velocity = Vector2.ZERO
	await wait(2)
	await land()
	await wait(40)
	_seg = "sword_combo"
	for i: int in 3:
		await tap(&"attack_a", 2)
		await wait(14)
	await wait(30)
	_seg = "sword_run"
	press(&"move_right")
	await wait(25)
	for i2: int in 3:
		await tap(&"attack_a", 2)
		await wait(14)
	release(&"move_right")
	await wait(40)
	_seg = "sword_air"
	await tap(&"jump", 12)
	await tap(&"attack_a", 2)
	await land()
	await wait(40)
	_seg = "sword_up"
	_aim = Vector2(-0.1 if _left else 0.1, -1.0).normalized()
	press(&"move_up")
	await tap(&"attack_a", 2)
	await wait(30)
	release(&"move_up")
	_aim = Vector2.LEFT if _left else Vector2.RIGHT
	await wait(20)
	_seg = "magic"
	hero.combat.set_slot(&"a", &"arcanum")
	await wait(4)
	for i3: int in 2:
		await tap(&"attack_a", 2)
		await wait(20)
	await wait(30)
	_seg = "magic_air"
	await tap(&"jump", 12)
	await tap(&"attack_a", 2)
	await land()
	await wait(30)
	_seg = "bow"
	hero.combat.set_slot(&"a", &"sagitta")
	await wait(4)
	await tap(&"attack_a", 2)
	await wait(40)
	_seg = "bow_air"
	await tap(&"jump", 12)
	await tap(&"attack_a", 2)
	await land()
	await wait(30)
	if _extra:
		await _run_extra()
	_seg = "end"
	_release_all()
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows}))
	f.close()
	print("R21E audit rows %d -> %s" % [rows.size(), out_path])
	get_tree().quit(0)


func _row() -> Dictionary:
	var spr: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame) if spr.sprite_frames != null else null
	var pic: String = _pic_hash(tex)
	var legs: Variant = hero.visual.get(&"legs")
	var lname: String = ""
	if legs is AnimatedSprite2D and (legs as AnimatedSprite2D).visible:
		lname = "%s:%d" % [(legs as AnimatedSprite2D).animation, (legs as AnimatedSprite2D).frame]
		pic += "|L" + lname
	pic += "|f%d" % int(spr.flip_h)
	var r: Rect2 = DrawnOverlap.drawn_rect(hero, true)
	var feet: Vector2 = hero.global_position
	var tm: Dictionary = DrawnOverlap._drawn_mask(hero, Rect2(r.position, Vector2(r.size.x, TORSO_H)), true)
	var tx: float = 0.0
	var ty: float = 0.0
	for k: Variant in tm.keys():
		tx += float((k as Vector2i).x)
		ty += float((k as Vector2i).y)
	var tn: float = float(maxi(tm.size(), 1))
	var rn: MoveRunner = hero.combat.runner
	var face: float = -1.0 if spr.flip_h else 1.0
	var d: Dictionary = {"seg": _seg, "anim": String(spr.animation), "fr": spr.frame, "pic": pic, "legs": lname,
		"move": String(rn.data.id) if rn.running and rn.data != null else "",
		"x0": r.position.x - feet.x, "y0": r.position.y - feet.y, "x1": r.end.x - feet.x, "y1": r.end.y - feet.y,
		"tx": (tx / tn - feet.x) * face, "ty": ty / tn - feet.y, "floor": hero.is_on_floor(), "vx": hero.velocity.x, "vy": hero.velocity.y}
	# his whole drawn body (feet-relative, facing right), for the best-overlay pop in e_moves_pops.py
	var bm: Dictionary = DrawnOverlap._drawn_mask(hero, r, true)
	var pts: PackedInt32Array = PackedInt32Array()
	for k2: Variant in bm.keys():
		var q: Vector2i = k2 as Vector2i
		pts.append(int(roundf((float(q.x) - feet.x) * face)) + 64)
		pts.append(int(roundf(float(q.y) - feet.y)) + 96)
	d["m"] = Array(pts)
	d["lag"] = float(hero.visual.get(&"_att_lag"))
	var ed: Variant = hero.visual.get(&"_r21e_d")
	d["r21e"] = [(ed as Vector2).x, (ed as Vector2).y] if ed is Vector2 else [0.0, 0.0]
	var sl: Variant = hero.visual.get(&"_r22_slide")
	d["slide"] = float(sl) if sl != null else 0.0
	d["off"] = [spr.offset.x * face, spr.offset.y]
	# the exact pictures on screen (for the offline strips): atlas path, region, flip, top-left relative to his feet
	var lays: Array = []
	var sprs: Array[AnimatedSprite2D] = []
	if legs is AnimatedSprite2D and (legs as AnimatedSprite2D).visible:
		sprs.append(legs as AnimatedSprite2D)
	sprs.append(spr)
	for s2: AnimatedSprite2D in sprs:
		if s2.sprite_frames == null or not s2.visible:
			continue
		var at: AtlasTexture = s2.sprite_frames.get_frame_texture(s2.animation, s2.frame) as AtlasTexture
		if at == null or at.atlas == null:
			continue
		var sz: Vector2 = at.region.size
		var tl: Vector2 = s2.global_position + s2.offset - (sz * 0.5 if s2.centered else Vector2.ZERO) - feet
		lays.append({"p": _tex_path(at.atlas), "r": [at.region.position.x, at.region.position.y, sz.x, sz.y], "fl": s2.flip_h, "x": tl.x, "y": tl.y})
	if _gear and hero.visual is HeroPLVisual and (hero.visual as HeroPLVisual).paper_doll != null:
		for L: Dictionary in (hero.visual as HeroPLVisual).paper_doll._layers:
			var n: Sprite2D = L["node"] as Sprite2D
			if not is_instance_valid(n) or not n.visible or n.texture == null:
				continue
			var rr: Rect2 = n.region_rect
			var wtl: Vector2 = n.global_position + n.offset - feet
			var wl: Dictionary = {"p": _tex_path(n.texture), "r": [rr.position.x, rr.position.y, rr.size.x, rr.size.y], "fl": n.flip_h, "x": wtl.x, "y": wtl.y}
			if String(L["z"]) == "front":
				lays.append(wl)
			else:
				lays.insert(0, wl)
	d["lay"] = lays
	if _gear:
		d.merge(_gear_row(), true)
	return d


## The wing root's gap to his drawn body (px: 0 = the root pixel touches a body pixel) and the wing pose.
func _gear_row() -> Dictionary:
	var v: HeroPLVisual = hero.visual as HeroPLVisual
	if v == null or v.paper_doll == null:
		return {}
	for l: Variant in v.gear_debug()["layers"] as Array:
		var L: Dictionary = l as Dictionary
		if String(L["id"]) != "seraph_wings":
			continue
		var out: Dictionary = {"wing_pose": String(L.get("pose", "")), "wing_cell": int(L.get("cell", -1)), "wing_vis": bool(L.get("visible", false))}
		for L2: Dictionary in v.paper_doll._layers:
			if String(L2["id"]) != "seraph_wings":
				continue
			var n: Sprite2D = L2["node"] as Sprite2D
			var root: Vector2i = L2["root"]
			var cell: Vector2i = L2["cell"]
			var rx: float = float(cell.x - 1 - root.x) if n.flip_h else float(root.x)
			var landed: Vector2 = n.position + Vector2(rx, float(root.y))  # where the wing's root pixel is drawn (hero-local)
			out["wing_gap"] = _body_gap(hero.to_global(landed) + Vector2(0.5, 0.5))
			out["wing_dy"] = int(L2.get("dy", 0))
			out["wing_root"] = [landed.x, landed.y]
		return out
	return {}


func _body_gap(p: Vector2) -> float:
	var box: Rect2 = Rect2(p - Vector2(6, 6), Vector2(13, 13))
	var m: Dictionary = DrawnOverlap._drawn_mask(hero, box, true)
	var best: float = 99.0
	for k: Variant in m.keys():
		var q: Vector2 = Vector2(k as Vector2i) + Vector2(0.5, 0.5)
		best = minf(best, maxf(absf(q.x - p.x), absf(q.y - p.y)) - 1.0)
	return maxf(0.0, best)


var _hashes: Dictionary = {}
var _tex_paths: Dictionary = {}


## A texture's res path, or (a dyed bake has none) a PNG of it saved once under proofs/r21/e/tex/ (the strips read it).
func _tex_path(t: Texture2D) -> String:
	if t.resource_path != "":
		return t.resource_path
	var k: int = t.get_rid().get_id()
	if not _tex_paths.has(k):
		var rel: String = "res://proofs/r22/a/tex/%d_%d.png" % [rows.size(), k]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proofs/r22/a/tex"))
		t.get_image().save_png(ProjectSettings.globalize_path(rel))
		_tex_paths[k] = rel
	return String(_tex_paths[k])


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


## Run 22 A: the moves the first tour never played. Same per-tick log; the segments are named for the pops script's weights.
func _run_extra() -> void:
	hero.combat.set_slot(&"a", &"ferrum")
	await wait(4)
	_seg = "parry"
	await tap(&"parry", 2)
	await wait(60)
	_seg = "parry_run"
	press(&"move_right")
	await wait(25)
	await tap(&"parry", 2)
	await wait(50)
	release(&"move_right")
	await wait(30)
	_seg = "hurt"
	hero.take_hit(1, hero.global_position + Vector2(-20.0, -10.0))
	await wait(60)
	_seg = "hurt_air"
	await tap(&"jump", 12)
	await wait(8)
	hero.take_hit(1, hero.global_position + Vector2(-20.0, -10.0))
	await land()
	await wait(40)
	_seg = "rmb_ferrum_tap"
	await tap(&"attack_b", 2)
	await wait(70)
	_seg = "rmb_ferrum_hold"
	press(&"attack_b")
	await wait(45)
	release(&"attack_b")
	await wait(70)
	_seg = "rmb_ferrum_run"
	press(&"move_right")
	await wait(25)
	await tap(&"attack_b", 2)
	await wait(60)
	release(&"move_right")
	await wait(40)
	_seg = "down_air"
	await tap(&"jump", 14)
	await wait(12)
	press(&"move_down")
	await tap(&"attack_a", 2)
	await land()
	release(&"move_down")
	await wait(40)
	_seg = "up_air"
	await tap(&"jump", 14)
	await wait(6)
	_aim = Vector2(0.1, -1.0).normalized()
	press(&"move_up")
	await tap(&"attack_a", 2)
	await land()
	release(&"move_up")
	_aim = Vector2.LEFT if _left else Vector2.RIGHT
	await wait(30)
	_seg = "rmb_arcanum"
	hero.combat.set_slot(&"a", &"arcanum")
	await wait(4)
	press(&"attack_b")
	await wait(35)
	release(&"attack_b")
	await wait(80)
	_seg = "rmb_sagitta"
	hero.combat.set_slot(&"a", &"sagitta")
	await wait(4)
	press(&"attack_b")
	await wait(40)
	release(&"attack_b")
	await wait(80)
	_seg = "wall"
	hero.combat.set_slot(&"a", &"ferrum")
	var wx: float = hero.global_position.x + (140.0 if not _left else -180.0)
	MoveKit.box(self, Rect2(wx, FLOOR_Y - 400.0, 40.0, 400.0))
	press(&"move_right")
	await wait(70)
	await tap(&"jump", 14)
	await wait(40)
	await tap(&"jump", 6)
	await wait(40)
	release(&"move_right")
	await land()
	await wait(40)
