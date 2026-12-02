extends "res://tools/r22/a_live_trials.gd"
## Run 25 lane A (item 2): LIVE captures of the big moment in a real Trials room (windowed), and the flash probe.
## For each kind (weapon = the bow at a shrine, boots = the Anchor Greaves at an altar, accessory = the Storm Choker at an altar) and each look
## (K = OFF: Run 24's moment or the plain card; A, B, C = BigMoment.style), the moment plays on the hero standing in the room; every rendered
## frame's mean luminance is measured (the flash probe: FAIL when it rises > 25 % inside 3 ticks); a still every 5 ticks (12 fps) is saved
## for the pick sheet and the strips (tools/r25/a_big_sheet.py lays them out).
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/a_live_big.tscn -- --out=<dir> --room=0 [--looks=K,A,B,C] [--kinds=weapon,boots,accessory]

const KINDS: Dictionary = {"weapon": &"sagitta", "boots": &"anchor_greaves", "accessory": &"storm_choker", "stone": &"well_stone_1"}
const EVERY_F: int = 5
const RISE_MAX: float = 0.25
const RISE_WINDOW_F: int = 3

var looks: Array[String] = ["K", "A", "B", "C"]
var kinds: Array[String] = ["weapon", "boots", "accessory"]
var report: Dictionary = {}
var save_stills: bool = true  ## the flash probe (tools/r25/a_flash_probe.gd) measures only


## --lights=1: the room with lane L's R25 ROOM LIGHTS on (its rig, its dim), set before the room is built.
func _ready() -> void:
	F2Tunables.persist = false
	if OS.get_cmdline_user_args().has("--lights=1"):
		RoomLights.register_f2()
		F2Tunables.set_value(RoomLights.ROW, true)
	await super._ready()


func _fight() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--looks="):
			looks.assign(a.substr(8).split(","))
		elif a.begins_with("--kinds="):
			kinds.assign(a.substr(8).split(","))
	F2Tunables.set_value(CheatsPage.OPEN_DOORS, true)  # a clear room, as at a real shrine or altar (no wave in the shot)
	room.call(&"_open_doors")
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		e.queue_free()
	hero.global_position.x = 260.0
	room.cam.reset()
	await _phys(30)
	var all_ok: bool = true
	for kind: String in kinds:
		for look: String in looks:
			var key: StringName = KINDS[kind] as StringName
			F2Tunables.set_value(BigMoment.ROW, look != "K")
			if look != "K":
				BigMoment.style = StringName(look)
			if Loadout.moment != null:
				Loadout.moment.clear_card()
			await _phys(40)
			var wm: WeaponMoment = hero.get_node("WeaponMoment") as WeaponMoment
			wm._last_f.clear()
			var at: Vector2 = hero.global_position + Vector2(36.0, -30.0)
			var t0: int = Engine.get_physics_frames()
			if kind == "weapon":
				wm.play(key)
			else:
				BigMoment.reward(hero, key, &"worn", at)
			var lum: Array[float] = []  # per physics tick since the start (the last rendered frame's value)
			var next_shot: int = 0
			while Engine.get_physics_frames() - t0 <= BigMoment.MAX_F + 4:
				await RenderingServer.frame_post_draw
				var t: int = Engine.get_physics_frames() - t0
				var img: Image = get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.linear_to_srgb()
				var m: float = _mean_lum(img)
				while lum.size() <= t:
					lum.append(m)
				if save_stills and t >= next_shot:
					var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
					print("R25A SHOT %s %s %d %d %d" % [kind, look, next_shot, roundi(sp.x), roundi(sp.y)])
					img.save_png("%s/b_%s_%s_%03d.png" % [out, kind, look, next_shot])
					next_shot += EVERY_F
			var worst: float = 0.0
			var worst_t: int = -1
			for i: int in lum.size():
				for j: int in range(maxi(0, i - RISE_WINDOW_F), i):
					if lum[j] > 0.001:
						var rise: float = (lum[i] - lum[j]) / lum[j]
						if rise > worst:
							worst = rise
							worst_t = i
			var ok: bool = worst <= RISE_MAX
			all_ok = all_ok and ok
			report["%s_%s" % [kind, look]] = {"worst_rise": snappedf(worst, 0.001), "at_tick": worst_t, "ok": ok, "lum_min": snappedf(lum.min(), 0.001), "lum_start": snappedf(lum[0], 0.001), "dim": String(BigMoment.last.get("dim", "")) if look != "K" else "-"}
			print("R25A FLASH %s %s worst rise %.1f%% at tick %d (%s) lum %.3f -> min %.3f" % [kind, look, worst * 100.0, worst_t, "ok" if ok else "FAIL", lum[0], lum.min()])
	F2Tunables.set_value(BigMoment.ROW, true)
	var f: FileAccess = FileAccess.open("%s/flash_probe.json" % out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"ok": all_ok, "rise_max": RISE_MAX, "window_f": RISE_WINDOW_F, "moments": report}, " "))
		f.close()
	print("R25A FLASH PROBE %s" % ("PASS" if all_ok else "FAIL"))


## Mean luminance (Rec. 709) of the picture, every 4th pixel each way.
func _mean_lum(img: Image) -> float:
	var s: float = 0.0
	var n: int = 0
	for y: int in range(0, img.get_height(), 4):
		for x: int in range(0, img.get_width(), 4):
			var c: Color = img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			n += 1
	return s / float(maxi(n, 1))
