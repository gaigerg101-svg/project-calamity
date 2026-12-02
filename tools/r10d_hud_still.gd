extends Node
## Run 10 lane D: stills of the new HUD in the combat lab (no tape: a still per state). Windowed (headless cannot render):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10d_hud_still.tscn
## Writes proofs/r10/d/hud_<state>.png (1x, 640x360) and hud_<state>_top_3x.png (the top-left 200x64 at 3x).

const OUT: String = "res://proofs/r10/d/"


func _ready() -> void:
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: HeroHud = hero.get_node_or_null(^"HeroHud") as HeroHud
	if hud == null:
		hud = HeroHud.attach(hero)
	Loadout.ichor = 12
	await _frames(4)
	await _save("hud_full", hud)  # the room card is up (it lives 1.5 s)
	print("[hud-still] room card '%s' %d" % [hud.room_title, hud.room_f])
	# a hit: 5 -> 3, the rim flashes and the lost chunk shows
	hero.hp = 3
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _save("hud_hit", hud)
	await _frames(40)
	hero.combat.mana = 18.0
	Events.hud_toast.emit("ICHOR +2", &"gain")
	Events.hud_toast.emit("NOT ENOUGH ICHOR", &"warn")
	await _frames(8)
	await _save("hud_toast", hud)
	hero.hp = 1
	for i: int in 50:
		await get_tree().physics_frame
		if hud.pulse_f % HeroHud.PULSE_F == 2:
			break
	await _save("hud_low", hud)
	hero.hp = hero.max_hp
	hero.combat.mana = hero.combat.mana_max
	hero.combat.weapon = &"sagitta"
	await _frames(6)
	await _save("hud_bow_tag", hud)
	# the boss bar in the one style (a stand-in boss: health, started, state) and an interaction prompt
	var fake: _FakeBoss = _FakeBoss.new()
	fake.health = Health.new()
	fake.health.max_hp = 100
	fake.health.hp = 62
	add_child(fake)
	add_child(fake.health)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 41
	add_child(layer)
	var bar: BossBar = BossBar.new()
	bar.title = "SEREN"
	bar.boss = fake
	layer.add_child(bar)
	var pr: _Prompt = _Prompt.new()
	pr.size = Vector2(640, 360)
	layer.add_child(pr)
	await _frames(100)
	await _save("hud_boss_prompt", hud)
	hud.show_card()
	await _frames(4)
	await _save("hud_keycard", hud)
	hud.dismiss_card()
	Events.hero_died.emit(hero.global_position)
	for i: int in 30:
		await get_tree().physics_frame
	await _save("hud_death", hud)
	var dimg: Image = get_viewport().get_texture().get_image()
	print("[hud-still] boss bar shown during death: %s" % bar.visible)
	Events.hero_respawned.emit(hero.global_position)
	hud._show_room_card()
	hud.room_title = str(HeroHud.ROOM_NAMES["combat_lab"])  # the still's scene is not the room: name it by hand
	hud.room_f = HeroHud.ROOM_F
	await _frames(3)
	await _save("hud_room_card", hud)
	for i: int in HeroHud.ROOM_F - 14:
		await get_tree().physics_frame
	await _save("hud_room_fading", hud)
	print("[hud-still] parts: %s" % ", ".join(hud.parts.keys().map(func(k: StringName) -> String: return String(k))))
	print("[hud-still] root %s, flight shown %s, special '%s' unlocked %s" % [hud.get_node_or_null(^"Root") != null, hud.flight_shown(), hud.special_name(), hud.special_unlocked()])
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(file: String, _hud: HeroHud) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img = _to_srgb(img)  # the project renders 2D in HDR (linear)
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
	var top: Image = img.get_region(Rect2i(0, 0, 200, 64))
	top.resize(600, 192, Image.INTERPOLATE_NEAREST)
	top.save_png(ProjectSettings.globalize_path(OUT + file + "_top_3x.png"))
	print("[hud-still] saved %s" % file)


class _FakeBoss extends Node:
	var health: Health
	var started: bool = true
	var state: StringName = &"fight"
	var phase: int = 1


class _Prompt extends Control:
	func _draw() -> void:
		UiStyle.prompt(self, Vector2(560, 300), "E", "OPEN")
