extends Node
## Run 25 lane L (L2 acceptance): the measured light check, windowed (lights don't draw headless), no captures kept (numbers only).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/l_light_check.tscn -- [--room=chapel] [--secs=30] [--out=<json>]
## A fight in the room (its own waves, him invulnerable, moved along the room every 5 s). Every 6th tick the tree pauses and the same frame is
## drawn three ways: (1) as the game shows it (lights ON), (2) the room lights, the rig, the ambient and his rim taken off (the Run 24 frame),
## (3) as (2) without him (his pixels = where (2) and (3) differ). It measures:
##   anchors  every room light within 6 px of its manifest anchor (the anchor read from the manifest, carried by the layer's own transform)
##   washed   his pixels' mean colour ON vs OFF, against the bound: the Run 10 HERO KEY's own lift (LIFT_REF) measured on the same frame
##   danger   on frames with danger (red tell) pixels: their max(r,g,b) >= every on-screen light pool's (the 90th percentile of max(r,g,b) in its
##            core band, his and the danger pixels left out) in >= 95% of those frames
##   gold     gold pixels (hue 18-61 deg, s >= 0.35, v >= 0.45) the lights ADD (ON minus OFF), Ichor shards' discs left out
##   frame    the frame times (ms) of the unpaused ticks: p50 / p95 (indicative; the gate is the lead's)
## Prints "R25L CHECK {json}" and PASS / FAIL.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const ANCHOR_PX: float = 6.0
const LIFT_REF: float = 0.2  ## the Run 10 HERO KEY's lift (LightRig.lift's default)
const DANGER_SHARE: float = 0.95
const EVERY: int = 6
const DANGER_MIN_PX: int = 12  ## a red tell's mark and rim are dozens of px; 4 stray red px (a spark, an eye) are not a tell on screen

var room: TrialsRoom = null
var rl: RoomLights = null
var hero_mat0: Material = null
var _emit_px: Dictionary = {}  ## emissive sprite id -> its opaque pixels (texture px)
var dump_dir: String = ""
var perf: int = -1  ## --dump=<dir>: the first frame where a light made parry gold is saved there (on + off)
var frame_ms: Array[float] = []
var res: Dictionary = {"frames": 0, "anchor_worst_px": 0.0, "anchors": 0, "washed": [], "lift_ref": [], "danger_frames": 0, "danger_ok": 0, "gold_added": 0, "pools_seen": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var id: String = "chapel"
	var secs: int = 30
	var out: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			id = a.substr(7)
		elif a.begins_with("--secs="):
			secs = int(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--perf="):  # frame times only: no sampling (1 = lights on, 0 = lights off: the baseline)
			perf = int(a.substr(7))
		elif a.begins_with("--dump="):
			dump_dir = a.substr(7)
	Trials.active = true
	Trials.chain = true
	Chain.chain_path = "user://tests/l_check_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	RoomLights.register_f2()
	F2Tunables.set_value(RoomLights.ROW, perf != 0)
	await get_tree().process_frame
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	hero_mat0 = room.hero.material
	room.hero.invulnerable = true
	rl = RoomLights.of(get_tree())
	var ticks: int = secs * 60
	var last_us: int = Time.get_ticks_usec()
	for t: int in ticks:
		await get_tree().physics_frame
		var now: int = Time.get_ticks_usec()
		frame_ms.append(float(now - last_us) / 1000.0)
		last_us = now
		if t % 120 == 60 and not room.spawned.is_empty():  # into the fight: beside the nearest living enemy, so tells come at him
			for e: IchorEnemy in room.spawned:
				if is_instance_valid(e) and not e.dead:
					room.hero.global_position = Vector2(clampf(e.global_position.x - 48.0, 40.0, room.room_w - 40.0), 320.0)
					room.cam.reset()
					break
		elif t % 300 == 0:
			room.hero.global_position = Vector2(clampf(120.0 + float(t / 300) * (room.room_w - 240.0) / float(maxi(1, ticks / 300)), 80.0, room.room_w - 80.0), 320.0)
			room.cam.reset()
		if perf < 0 and t % EVERY == 0 and t > 30:
			await _sample()
			last_us = Time.get_ticks_usec()
	if perf >= 0:
		var ft: Array[float] = frame_ms.duplicate()
		ft = ft.slice(60)  # the first second: loading
		ft.sort()
		print("R25L PERF room=%s lights=%s p50=%.2f p95=%.2f p99=%.2f n=%d" % [id, "on" if perf == 1 else "off", ft[ft.size() / 2], ft[int(float(ft.size() - 1) * 0.95)], ft[int(float(ft.size() - 1) * 0.99)], ft.size()])
		get_tree().quit()
		return
	_report(id, out)
	get_tree().quit()


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	return img


## The light state: on = as built; off = the Run 24 frame (room lights, rig lights and his rim off, the pictures at white).
func _set_lights(on: bool) -> void:
	for l: Node in room.find_children("*", "Light2D", true, false):
		if not room.hero.is_ancestor_of(l):
			(l as Light2D).visible = on
	for n: String in ["Backdrop_far", "Backdrop_mid", "PlayArt", "PlainArt"]:
		var ci: CanvasItem = room.get_node_or_null(NodePath(n)) as CanvasItem
		if ci != null:
			ci.self_modulate = rl.ambient if on else Color.WHITE
	room.hero.set_light_material(rl.rig.hero_mat if on else hero_mat0)
	var pg: CanvasLayer = room.get_node_or_null(^"PostGrade") as CanvasLayer
	if pg != null:
		pg.visible = on


func _sample() -> void:
	get_tree().paused = true
	var ui: Array[CanvasLayer] = []  # the HUD and the room's labels are no light and no danger (the HUD's red health bar is not a tell)
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var cl: CanvasLayer = n as CanvasLayer
		if cl.layer > 38 and cl.visible:
			cl.visible = false
			ui.append(cl)
	var on_img: Image = await _grab()
	_set_lights(false)
	var off_img: Image = await _grab()
	room.hero.visible = false
	var bare: Image = await _grab()
	room.hero.visible = true
	# the bound: the Run 10 HERO KEY (lift 0.2 + its rim) on the same frame
	room.hero.set_light_material(rl.rig.hero_mat)
	var lift0: Variant = rl.rig.hero_mat.get_shader_parameter(&"lift")
	rl.rig.hero_mat.set_shader_parameter(&"lift", LIFT_REF)
	var ref_img: Image = await _grab()
	rl.rig.hero_mat.set_shader_parameter(&"lift", lift0)
	_set_lights(true)
	for cl: CanvasLayer in ui:
		if is_instance_valid(cl):
			cl.visible = true
	get_tree().paused = false
	res["frames"] = int(res["frames"]) + 1
	_measure(on_img, off_img, bare, ref_img)


func _measure(on_img: Image, off_img: Image, bare: Image, ref_img: Image) -> void:
	var inv: Transform2D = get_viewport().get_canvas_transform()
	# anchors
	for a: Dictionary in rl.anchors:
		var l: Node2D = a["light"] as Node2D
		var parent: Node2D = l.get_parent() as Node2D
		var want: Vector2 = parent.global_transform * (a["at"] as Vector2) if parent != null else (a["at"] as Vector2)
		res["anchor_worst_px"] = maxf(float(res["anchor_worst_px"]), l.global_position.distance_to(want))
	res["anchors"] = rl.anchors.size()
	# his pixels
	var hp: Vector2 = inv * room.hero.global_position
	var x0: int = clampi(int(hp.x) - 24, 0, 639)
	var x1: int = clampi(int(hp.x) + 24, 0, 639)
	var y0: int = clampi(int(hp.y) - 60, 0, 359)
	var y1: int = clampi(int(hp.y) + 2, 0, 359)
	var s_on: Vector3 = Vector3.ZERO
	var s_off: Vector3 = Vector3.ZERO
	var s_ref: Vector3 = Vector3.ZERO
	var n: int = 0
	var mine: Dictionary = {}
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var co: Color = off_img.get_pixel(x, y)
			if co.is_equal_approx(bare.get_pixel(x, y)):
				continue
			mine[Vector2i(x, y)] = true
			var c1: Color = on_img.get_pixel(x, y)
			var c2: Color = ref_img.get_pixel(x, y)
			s_on += Vector3(c1.r, c1.g, c1.b)
			s_off += Vector3(co.r, co.g, co.b)
			s_ref += Vector3(c2.r, c2.g, c2.b)
			n += 1
	if n > 40:
		(res["washed"] as Array).append(((s_on - s_off) / float(n)).length())
		(res["lift_ref"] as Array).append(((s_ref - s_off) / float(n)).length())
	# danger pixels (a red tell: danger_red #ff3b2f, its rim and paint) in the ON frame
	var danger_max: float = -1.0
	var danger_px: Dictionary = {}
	for y: int in 360:
		for x: int in 640:
			var c: Color = on_img.get_pixel(x, y)
			if c.r > 0.78 and c.g < 0.42 and c.b < 0.42 and c.r - c.g > 0.45 and c.r - c.b > 0.4:
				danger_px[Vector2i(x, y)] = true
				danger_max = maxf(danger_max, maxf(c.r, maxf(c.g, c.b)))
	# the sources' own painted pixels (the emissive masks: a flame, a lit pane) are the source, not its pool: left out of the pools
	var own: Dictionary = {}
	for sp: Sprite2D in rl.emissive:
		if not sp.is_visible_in_tree() or sp.texture == null:
			continue
		if not _emit_px.has(sp.get_instance_id()):
			var img: Image = sp.texture.get_image()
			img.convert(Image.FORMAT_RGBA8)
			var pts: PackedVector2Array = PackedVector2Array()
			for yy: int in img.get_height():
				for xx: int in img.get_width():
					if img.get_pixel(xx, yy).a > 0.5:
						pts.append(Vector2(xx, yy))
			_emit_px[sp.get_instance_id()] = pts
		var tf: Transform2D = inv * sp.global_transform
		for q: Vector2 in (_emit_px[sp.get_instance_id()] as PackedVector2Array):
			var sq: Vector2 = (tf * q).floor()
			own[Vector2i(int(sq.x), int(sq.y))] = true
	# light pools on screen: the 90th percentile of max(r,g,b) inside each core band
	var pool_max: float = 0.0
	for l: BandedLight in rl.lights:
		if not l.is_visible_in_tree():
			continue
		var sp: Vector2 = inv * (l.global_position + l.offset)  # a shaped light's picture sits at its offset (a floor pool under its flame)
		var half: float = float(mini(l.texture.get_width(), l.texture.get_height()) - BandedLight.PAD * 2) * 0.5 if l.texture != null else float(l.radius_px)
		var cr: int = maxi(2, int(half * 0.35))
		if sp.x < -cr or sp.x > 640 + cr or sp.y < -cr or sp.y > 360 + cr:
			continue
		var vals: Array[float] = []
		for y: int in range(int(sp.y) - cr, int(sp.y) + cr + 1):
			for x: int in range(int(sp.x) - cr, int(sp.x) + cr + 1):
				if x < 0 or y < 0 or x >= 640 or y >= 360 or Vector2(x, y).distance_to(sp) > float(cr):
					continue
				if mine.has(Vector2i(x, y)) or danger_px.has(Vector2i(x, y)) or own.has(Vector2i(x, y)):
					continue
				var c: Color = on_img.get_pixel(x, y)
				if c.is_equal_approx(off_img.get_pixel(x, y)):
					continue  # not lit by a light (a drawn source: the door's own white threshold, the shrine's flame): not the pool
				vals.append(maxf(c.r, maxf(c.g, c.b)))
		if vals.size() > 4:
			vals.sort()
			pool_max = maxf(pool_max, vals[int(float(vals.size() - 1) * 0.9)])
			res["pools_seen"] = int(res["pools_seen"]) + 1
	if danger_px.size() >= DANGER_MIN_PX:
		res["danger_frames"] = int(res["danger_frames"]) + 1
		if danger_max >= pool_max:
			res["danger_ok"] = int(res["danger_ok"]) + 1
		else:
			print("R25L DANGER LOSES danger_max=%.3f pool_max=%.3f danger_px=%d" % [danger_max, pool_max, danger_px.size()])
	# gold the lights add (Ichor shards' discs left out)
	var shards: Array[Vector2] = []
	for d: Node in get_tree().root.find_children("*", "IchorDrop", true, false):
		shards.append(inv * (d as Node2D).global_position)
	var tells: Array[Vector2] = []  # a gold (parry) tell and the strike after it: gold there is the parry's own, allowed
	for e: IchorEnemy in room.spawned:
		if is_instance_valid(e) and (e.state == &"tell" or e.state == &"attack" or e.state == &"recover") and String(e.atk.get("tell", "")) == "gold":
			tells.append(inv * (e.global_position + Vector2(0.0, -20.0)))
	var added: int = 0
	for y: int in range(0, 360, 2):
		for x: int in range(0, 640, 2):
			var near: bool = false
			for s: Vector2 in shards:
				if s.distance_to(Vector2(x, y)) < float(LightRig.ICHOR_RADIUS + 4):
					near = true
					break
			for tp: Vector2 in tells:
				if tp.distance_to(Vector2(x, y)) < 48.0:
					near = true
					break
			if near:
				continue
			var co: Color = on_img.get_pixel(x, y)
			var cf: Color = off_img.get_pixel(x, y)
			if _gold(co) and not _gold(cf):
				added += 1
			if _parry_gold(co) and not _parry_gold(cf):
				res["parry_gold_added"] = int(res.get("parry_gold_added", 0)) + 1
				if dump_dir != "" and not res.has("dumped"):
					res["dumped"] = "%d,%d" % [x, y]
					on_img.save_png(dump_dir + "/gold_on.png")
					off_img.save_png(dump_dir + "/gold_off.png")
					print("R25L GOLD AT ", x, ",", y, " on ", co.to_html(false), " off ", cf.to_html(false))
	res["gold_added"] = int(res["gold_added"]) + added


## The parry's gold itself (ichor_3 #ffc934 .. ichor_4 #fff08a: hue 44-55): the colour a light must never make.
static func _parry_gold(c: Color) -> bool:
	return c.h * 360.0 >= 38.0 and c.h * 360.0 <= 62.0 and c.s >= 0.45 and c.v >= 0.7


## The broad warm test (hue 18-61, any warm saturated light: amber included), sampled every 2nd px.
static func _gold(c: Color) -> bool:
	return c.h * 360.0 >= 18.0 and c.h * 360.0 <= 61.0 and c.s >= 0.35 and c.v >= 0.45


func _report(id: String, out: String) -> void:
	var w: Array = res["washed"] as Array
	var lr: Array = res["lift_ref"] as Array
	var w_max: float = 0.0
	var lr_min: float = 99.0
	var over: int = 0
	for i: int in w.size():
		w_max = maxf(w_max, float(w[i]))
		lr_min = minf(lr_min, float(lr[i]))
		if float(w[i]) > float(lr[i]) + 0.004:
			over += 1
	var ft: Array[float] = frame_ms.duplicate()
	ft.sort()
	var p50: float = ft[ft.size() / 2] if not ft.is_empty() else 0.0
	var p95: float = ft[int(float(ft.size() - 1) * 0.95)] if not ft.is_empty() else 0.0
	var df: int = int(res["danger_frames"])
	var share: float = float(res["danger_ok"]) / float(df) if df > 0 else 1.0
	var summary: Dictionary = {"room": id, "frames": res["frames"], "anchors": res["anchors"], "anchor_worst_px": res["anchor_worst_px"],
		"washed_max": w_max, "lift_ref_min": lr_min, "washed_over_ref_frames": over, "hero_frames": w.size(), "danger_frames": df, "danger_share": share,
		"pools_seen": res["pools_seen"], "warm_added_px_2x2": res["gold_added"], "parry_gold_added_px_2x2": res.get("parry_gold_added", 0), "frame_p50_ms": p50, "frame_p95_ms": p95,
		"room_lights": rl.lights.size()}
	var ok: bool = float(res["anchor_worst_px"]) <= ANCHOR_PX and over == 0 and share >= DANGER_SHARE
	summary["pass"] = ok
	print("R25L CHECK ", JSON.stringify(summary))
	print("R25L CHECK ", "PASS" if ok else "FAIL")
	if out != "":
		var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(summary, "  "))
			f.close()
