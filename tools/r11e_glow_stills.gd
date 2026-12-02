extends Node
## Run 11 lane E: before / after stills of the projectile glows (the glow box GG saw, docs/reports/run11/gg_shots/2,3,5). Windowed
## (lights need a real renderer):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r11e_glow_stills.tscn -- --tag=before
## For the combat lab and the rain room: a magic bolt, a bow arrow, the bow laser and the magic beam in flight, saved as
## proofs/r11e/<room>_<shot>_<tag>.png. Each frame is saved a second time with every glow light switched off (..._nolight.png):
## the difference is exactly what the lights add. The light textures in use are dumped once (tex_<w>x<h>_<tag>.png) and logged.

const OUT: String = "res://proofs/r11e/"
const ROOMS: Dictionary[String, String] = {
	"combat_lab": "res://rooms/combat/combat_lab.tscn",
	"rain_room": "res://rooms/light/rain_room.tscn",
	"desire_arena": "res://rooms/boss/desire_arena.tscn",
	"pitch_room": "res://rooms/light/pitch_room.tscn",
	"enemy_hall": "res://rooms/enemies/enemy_hall.tscn",
}

var tag: String = "now"
var only: String = ""
var skip: String = ""
var plain: bool = false  ## one still after 1 s, with and without the glow lights (plain_<room>_<on|off>.png): auras, lanterns, pickups
var glint: bool = false  ## a sword hit on the nearest dummy (glint_<room>_<n>.png) and an Ichor shard on the floor (ichor_<room>.png)
var rain: bool = false  ## the rain room: him standing and mid-jump, rain clear round him OFF / ON (rain_<on|off>_<pose>.png)
var hair: bool = false  ## one still per awakening stage 0-6 (hair_<room>_<stage>.png)
var tiers: bool = false  ## a bolt and an arrow at tiers 5 and 8 (tier<N>_<room>_<shot>.png)
var fills: String = ""  ## "0.2,0.35": only a hero still per hero_fill value of the room's rig (fill_<room>_<v>.png)
var probe: String = ""  ## a still stem: hide each canvas item near the light in turn and log what changes (finding the glow box)
var log_lines: PackedStringArray = PackedStringArray()
var _dumped: Dictionary[String, bool] = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--plain="):
			plain = a.substr(8) == "1"
		elif a.begins_with("--glint="):
			glint = a.substr(8) == "1"
		elif a.begins_with("--rain="):
			rain = a.substr(7) == "1"
		elif a.begins_with("--hair="):
			hair = a.substr(7) == "1"
		elif a.begins_with("--tiers="):
			tiers = a.substr(8) == "1"
		elif a.begins_with("--fills="):
			fills = a.substr(8)
		elif a.begins_with("--skip="):
			skip = a.substr(7)
		elif a.begins_with("--probe="):
			probe = a.substr(8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await get_tree().process_frame
	for room_id: String in ROOMS.keys():
		if only != "" and not only.split(",").has(room_id) or skip != "" and skip.split(",").has(room_id):
			continue
		await _room(room_id)
	var f: FileAccess = FileAccess.open(OUT + "glow_stills_%s.txt" % tag, FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit(0)


func _room(room_id: String) -> void:
	var room: Node = (load(ROOMS[room_id]) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	await _physics(20)
	if plain:
		await _physics(60)
		for on: bool in [true, false]:
			F2Tunables.set_value(&"r10e_glow_lights", on)
			await _physics(2)
			get_tree().paused = true
			await _frames(2)
			await _save("plain_%s_%s_%s.png" % [room_id, "on" if on else "off", tag])
			get_tree().paused = false
		F2Tunables.set_value(&"r10e_glow_lights", true)
		var rg: LightRig = LightRig.of(get_tree())
		if rg != null:
			log_lines.append("plain %s lights %d" % [room_id, rg.used])
		room.queue_free()
		await _frames(4)
		return
	if glint:
		var dummy: Node2D = null
		var bd: float = INF
		for n: Node in room.find_children("*", "StrawDummy", true, false):
			var dd: float = (n as Node2D).global_position.distance_to(hero.global_position)
			if dd < bd:
				bd = dd
				dummy = n as Node2D
		hero.combat.set_slot(&"a", &"ferrum")
		await _physics(20)
		if dummy != null:
			hero.global_position = Vector2(dummy.global_position.x - 34.0, hero.global_position.y)
		await _physics(10)
		hero.input.mouse_override = hero.global_position + Vector2(200.0, -24.0)
		var hits: Array[int] = [0]
		var cb: Callable = func(_a: Node, _v: Node, _p: Vector2, _d: int) -> void: hits[0] += 1
		Events.hit_landed.connect(cb)
		Input.action_press(&"attack_a")
		var shot_n: int = 0
		for t: int in 40:
			await _physics(1)
			if t == 3:
				Input.action_release(&"attack_a")
			if hits[0] > 0 and shot_n < 3:
				get_tree().paused = true
				await _frames(2)
				await _save("glint_%s_%d_%s.png" % [room_id, shot_n, tag])
				get_tree().paused = false
				shot_n += 1
		Events.hit_landed.disconnect(cb)
		log_lines.append("%s glint hits %d stills %d" % [room_id, hits[0], shot_n])
		IchorDrop.spawn(get_tree(), hero.global_position + Vector2(60.0, -6.0), 1)
		await _physics(30)
		await _save("ichor_%s_%s.png" % [room_id, tag])
		room.queue_free()
		await _frames(4)
		return
	if rain:
		for pose: String in ["stand", "jump"]:
			if pose == "jump":
				Input.action_press(&"jump")
				await _physics(12)
			for on: bool in [false, true]:
				F2Tunables.set_value(&"r11e_rain_clear", on)
				await _frames(2)
				await _save("rain_%s_%s_%s.png" % ["on" if on else "off", pose, tag])
			Input.action_release(&"jump")
			await _physics(40)
		F2Tunables.set_value(&"r11e_rain_clear", true)
		var wx: RainWeather = room.get(&"weather") as RainWeather
		if wx != null:
			wx.strike(320.0)
			await _physics(1)
			await _save("lightning_%s_%s.png" % [room_id, tag])
		room.queue_free()
		await _frames(4)
		return
	if hair:
		var cam_l: float = -INF
		var cam: Camera2D = room.get_node_or_null(^"Camera") as Camera2D
		if cam != null:
			cam_l = float(cam.limit_left)
		# stand him by the room's left wall (the first solid column from his start going left), so the light has stone to touch
		var space: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(hero.global_position + Vector2(0, -20), hero.global_position + Vector2(-2000, -20))
		q.exclude = [hero.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			hero.global_position.x = (hit["position"] as Vector2).x + 14.0
		await _physics(10)
		for st: int in 7:
			F2Tunables.set_value(&"r3_awaken", float(st))
			await _physics(6)
			await _save("hair_%s_%d_%s.png" % [room_id, st, tag])
		F2Tunables.set_value(&"r3_awaken", 0.0)
		room.queue_free()
		await _frames(4)
		return
	if tiers:
		for tier: int in [5, 8]:
			for w: StringName in [&"arcanum", &"sagitta"]:
				WeaponTiers.forced[w] = tier
				hero.combat.set_slot(&"a", w)
				hero.combat.gain_mana(100.0)
				await _physics(30)
				hero.input.mouse_override = hero.global_position + Vector2(300.0, -26.0)
				Input.action_press(&"attack_a")
				await _physics(2)
				Input.action_release(&"attack_a")
				await _physics(12)
				await _save("tier%d_%s_%s_%s.png" % [tier, room_id, w, tag])
				await _physics(40)
		WeaponTiers.forced.clear()
		room.queue_free()
		await _frames(4)
		return
	if fills != "":
		var rig: LightRig = LightRig.of(get_tree())
		for v: String in fills.split(","):
			rig.hero_fill = float(v)
			await _physics(12)
			var mats: PackedStringArray = PackedStringArray()
			for c: Node in hero.find_children("*", "CanvasItem", true, false):
				var ci: CanvasItem = c as CanvasItem
				if ci.is_visible_in_tree() and (ci is Sprite2D or ci is AnimatedSprite2D):
					var m: Material = ci.material if ci.material != null else (ci.get_parent() as CanvasItem).material if ci.use_parent_material else null
					mats.append("%s:%s" % [ci.name, "rig" if m == rig.hero_mat else ("none" if m == null else str(m.get_instance_id()))])
			log_lines.append("fill %s %s fill_comp %s lift %s | %s" % [room_id, v, rig.hero_mat.get_shader_parameter(&"fill_comp"), rig.hero_mat.get_shader_parameter(&"lift"), " ".join(mats)])
			await _save("fill_%s_%s.png" % [room_id, v])
		room.queue_free()
		await _frames(4)
		return
	for w: StringName in [&"arcanum", &"sagitta"]:
		hero.combat.set_slot(&"a", w)
		Loadout._rmb[String(w)] = ""
		hero.combat.gain_mana(100.0)
		await _physics(30)
		var shot: String = "bolt" if w == &"arcanum" else "arrow"
		hero.input.mouse_override = hero.global_position + Vector2(300.0, -26.0)
		Input.action_press(&"attack_a")
		await _physics(2)
		Input.action_release(&"attack_a")
		for t: int in [8, 14]:
			await _physics(6 if t == 8 else 6)
			await _pair(room, "%s_%s_t%02d_%s" % [room_id, shot, t, tag])
		await _physics(50)
	for w: StringName in [&"sagitta", &"arcanum"]:
		hero.combat.set_slot(&"a", w)
		Loadout._rmb[String(w)] = ""
		hero.combat.gain_mana(100.0)
		await _physics(30)
		var shot: String = "laser" if w == &"sagitta" else "beam"
		hero.input.mouse_override = hero.global_position + Vector2(300.0, -30.0)
		Input.action_press(&"attack_b")
		var seen: int = -1
		for t: int in 60:
			await _physics(1)
			hero.combat.gain_mana(100.0)
			if t == 34:
				Input.action_release(&"attack_b")
			if seen < 0 and not get_tree().get_nodes_in_group(&"beams").is_empty():
				seen = t
			if seen >= 0 and t >= seen + 4:
				break
		Input.action_release(&"attack_b")
		log_lines.append("%s %s beam_seen_tick %d" % [room_id, shot, seen])
		await _pair(room, "%s_%s_%s" % [room_id, shot, tag])
		await _physics(60)
	room.queue_free()
	await _frames(4)


## The frame as it is, then the same frame with every glow light off; logs and dumps the lights in use.
func _pair(room: Node, stem: String) -> void:
	get_tree().paused = true
	await _frames(2)
	await _save(stem + ".png")
	var rig: LightRig = room.get_node_or_null(^"Lighting") as LightRig
	var was: Array[Light2D] = []
	if rig != null:
		for l: BandedLight in rig.lights:
			if l.enabled:
				was.append(l)
		for l: PointLight2D in rig.beam_lights:
			if l.enabled:
				was.append(l)
	for l: Light2D in was:
		var pl: PointLight2D = l as PointLight2D
		var tx: Texture2D = pl.texture
		var sz: Vector2i = Vector2i(tx.get_size()) if tx != null else Vector2i.ZERO
		log_lines.append("%s light %s at %s screen %s tex %dx%d energy %.2f color %s scale %.2f offset %s" % [stem, pl.name, pl.global_position, pl.get_global_transform_with_canvas().origin, sz.x, sz.y, pl.energy, pl.color.to_html(false), pl.texture_scale, pl.offset])
		var key: String = "%dx%d" % [sz.x, sz.y]
		if tx != null and not _dumped.has(key):
			_dumped[key] = true
			tx.get_image().save_png(ProjectSettings.globalize_path(OUT + "tex_%s_%s.png" % [key, tag]))
		l.enabled = false
	await _frames(3)
	await _save(stem + "_nolight.png")
	for l: Light2D in was:
		l.enabled = true
	if probe != "" and stem.begins_with(probe) and not was.is_empty():
		await _probe(room, (was[0] as Node2D).get_global_transform_with_canvas().origin)
	get_tree().paused = false


## Every visible CanvasItem whose drawn rect covers a point 8 px up-right of the light: hidden one at a time, the pixel there logged.
func _probe(room: Node, at: Vector2) -> void:
	await _frames(3)
	var pts: Array[Vector2i] = [Vector2i(at) + Vector2i(8, -9), Vector2i(at) + Vector2i(8, 9), Vector2i(at) + Vector2i(-8, -9)]
	var base: Array[Color] = await _px(pts)
	log_lines.append("probe at %s base %s" % [at, base])
	pts = [Vector2i(at) + Vector2i(10, -10), Vector2i(at) + Vector2i(10, 10)]
	log_lines.append("probe corners base %s" % [await _px(pts)])
	var rig: LightRig = room.get_node_or_null(^"Lighting") as LightRig
	if rig != null and rig.lights[0].enabled and rig.lights[1].enabled:
		var g0: BandedLight = rig.lights[0]
		var g1: BandedLight = rig.lights[1]
		g1.enabled = false
		log_lines.append("probe Glow1 OFF -> %s" % [await _px(pts)])
		g1.enabled = true
		var t1: Texture2D = g1.texture
		g1.texture = g0.texture
		log_lines.append("probe Glow1 same tex as Glow0 -> %s" % [await _px(pts)])
		g1.texture = t1
		var t0: Texture2D = g0.texture
		var big: Image = Image.create(40, 40, false, Image.FORMAT_RGBA8)
		big.fill(Color.BLACK)
		big.blit_rect(t0.get_image(), Rect2i(0, 0, 24, 24), Vector2i(8, 8))
		g0.texture = ImageTexture.create_from_image(big)
		log_lines.append("probe Glow0 padded to 40x40 -> %s" % [await _px(pts)])
		await _save("probe_padded.png")
		g0.texture = t0
		await _frames(2)
	var stack: Array[Node] = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		var ci: CanvasItem = n as CanvasItem
		if ci == null or not ci.is_visible_in_tree() or n is Control and not (n is ColorRect):
			continue
		ci.visible = false
		var now: Array[Color] = await _px(pts)
		ci.visible = true
		var diff: bool = false
		for i: int in pts.size():
			if not now[i].is_equal_approx(base[i]):
				diff = true
		if diff:
			var mat: String = str(ci.material.get_class()) if ci.material != null else "-"
			var cim: String = ""
			if ci.material is CanvasItemMaterial:
				cim = " blend %d light_mode %d" % [(ci.material as CanvasItemMaterial).blend_mode, (ci.material as CanvasItemMaterial).light_mode]
			log_lines.append("probe HIDE %s (%s) z %d light_mask %d mat %s%s -> %s" % [ci.get_path(), ci.get_class(), ci.z_index, ci.light_mask, mat, cim, now])


func _px(pts: Array[Vector2i]) -> Array[Color]:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var out: Array[Color] = []
	for p: Vector2i in pts:
		out.append(img.get_pixelv(p))
	return out


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	src.convert(Image.FORMAT_RGBAF)
	var img: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y)
			c = c.linear_to_srgb()
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(OUT + file))
