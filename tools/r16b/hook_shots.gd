extends Node
## Run 16 lane B: the hook throw pose on the real hero in a real room (the pitch room), saved as crops round him: standing, running, in the
## air, and an up-forward throw. Events.hook_fired is emitted by hand at his hand (the grapple emits the same signal when the hook leaves).
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16b/hook_shots.tscn -- --out=<abs dir>
## Writes <out>/<case>_<tick>.png (96x80 crops), ticks -2..13 round the throw. Never writes GG's files: every persist switch is off first.

const CROP: Vector2i = Vector2i(96, 80)

var out: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r16b/hook_throw")
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	var room: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()  # session 3 (critic): a lit room, not the pitch room
	add_child(room)
	await _frames(30)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	await _frames(20)
	await _case(hero, "stand", Vector2.RIGHT, 0.0, false)
	await _case(hero, "upfwd", Vector2(0.7, -0.7).normalized(), 0.0, false)
	await _case(hero, "run", Vector2.RIGHT, 230.0, false)
	await _case(hero, "air", Vector2.RIGHT, 0.0, true)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _case(hero: Hero, name: String, dir: Vector2, run: float, air: bool) -> void:
	await _frames(24)
	if air:
		hero.global_position.y -= 90.0  # pass 2: setting an upward speed left him standing (the capture showed the ground pose); lifted, he falls through the throw
		hero.velocity = Vector2(0.0, -60.0)
		await _frames(3)
	for t: int in range(-2, 14):
		if run > 0.0:
			hero.velocity.x = run
		if t == 0:
			Events.hook_fired.emit(hero.global_position + Vector2(10.0, -28.0), dir)
		await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var sp: Vector2 = hero.get_global_transform_with_canvas().origin
		var at: Vector2i = Vector2i(int(sp.x) - CROP.x / 2, int(sp.y) - CROP.y + 12)
		at = at.clamp(Vector2i.ZERO, Vector2i(640, 360) - CROP)
		img.get_region(Rect2i(at, CROP)).save_png(out.path_join("%s_%02d.png" % [name, t + 2]))
