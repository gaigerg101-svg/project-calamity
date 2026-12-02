extends Node2D
## Run 20 lane A (GG live 11:05: "more polish all around with basic attack animations"): the hero's basic attacks, one after another, on a
## plain floor with the real camera, for per-tick strips (tools/r20/attack_strips.py runs it under Movie Maker). Every tick it logs the body
## drawing (clip:frame), the move and its tick, the sword layer (shown, offset from his feet, cell), his x and the effects alive.
## Writes res://proofs/r20/attacks/log_<label>.json (-- --label=<x>).

const FLOOR_Y: float = 300.0
var hero: Hero
var cam: PixelCamera
var frame: int = 0
var segs: Array[Dictionary] = []
var rows: Array[Dictionary] = []
var _seg_name: String = ""
var _seg_from: int = 0
var fx_root: Node2D


func _ready() -> void:
	name = "World"
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("1b1f33")
	bg.position = Vector2(-3000, -2000)
	bg.size = Vector2(9000, 5000)
	bg.z_index = -100
	add_child(bg)
	fx_root = Node2D.new()
	fx_root.name = "Effects"
	add_child(fx_root)
	MoveKit.box(self, Rect2(-3000, FLOOR_Y, 9000, 400))
	var c: ColorRect = ColorRect.new()
	c.color = Color("2a2d40")
	c.position = Vector2(-3000, FLOOR_Y)
	c.size = Vector2(9000, 400)
	add_child(c)
	for x: int in range(-3000, 6000, 32):
		var post: ColorRect = ColorRect.new()  # floor marks every 32 px: a foot slide reads against them
		post.color = Color("4a4f6c")
		post.size = Vector2(1, 4)
		post.position = Vector2(float(x), FLOOR_Y - 4.0)
		add_child(post)
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	HeroHud.enabled = false
	hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	hero.position = Vector2(0, FLOOR_Y)
	add_child(hero)
	cam = PixelCamera.new()
	cam.room_rect = Rect2(-3000, -2000, 9000, 5000)
	cam.look_ahead_px = 0  # the strips want him in the middle of the view (the lead is not what is judged here)
	cam.dash_lead_px = 0
	cam.sprint_lead_px = 0
	cam.follow_x = 1.0
	cam.max_step_x = 64
	add_child(cam)
	cam.target_path = cam.get_path_to(hero)
	cam.make_current()
	cam.reset()
	_run.call_deferred()


func _physics_process(_d: float) -> void:
	frame += 1
	if hero == null or _seg_name == "":
		return
	var v: Node = hero.visual
	var spr: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var sw: Sprite2D = v.get(&"sword") as Sprite2D
	var rn: MoveRunner = hero.combat.runner
	var effects: Array[String] = []
	for n: Node in fx_root.get_children():
		if n is AnimatedSprite2D and (n as AnimatedSprite2D).visible:
			var a: AnimatedSprite2D = n as AnimatedSprite2D
			effects.append("%s:%d" % [a.animation, a.frame])
	rows.append({"f": frame, "seg": _seg_name, "anim": String(spr.animation), "fr": spr.frame, "x": hero.global_position.x,
		"sx": spr.global_position.x, "move": String(rn.data.id) if rn.running and rn.data != null else "", "mf": rn.frame,
		"hit": hero.combat.hitbox.active, "sword": sw != null and sw.visible,
		"swx": (sw.global_position.x - hero.global_position.x) if sw != null else 0.0,
		"swy": (sw.global_position.y - hero.global_position.y) if sw != null else 0.0,
		"swf": sw.frame if sw != null else -1, "vx": hero.velocity.x, "floor": hero.is_on_floor(), "fx": effects})


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func seg(n: String) -> void:
	if _seg_name != "":
		segs.append({"name": _seg_name, "from": _seg_from, "to": frame})
	_seg_name = n
	_seg_from = frame


func press(a: StringName, hold: int) -> void:
	Input.action_press(a)
	await wait(hold)
	Input.action_release(a)


func home() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_up")
	Input.action_release(&"move_down")
	await wait(30)


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	await wait(20)
	seg("sword_123_standing")
	for k: int in 3:
		await press(&"attack_a", 2)
		await wait(16)
	await wait(30)
	seg("sword_123_running")
	Input.action_press(&"move_right")
	await wait(16)
	for k: int in 3:
		await press(&"attack_a", 2)
		await wait(16)
	await wait(24)
	await home()
	seg("sword_up_standing")
	Input.action_press(&"move_up")
	await press(&"attack_a", 2)
	await wait(30)
	await home()
	seg("sword_air")
	await press(&"jump", 14)
	await wait(6)
	await press(&"attack_a", 2)
	await wait(40)
	seg("sword_air_down")
	await press(&"jump", 14)
	await wait(10)
	Input.action_press(&"move_down")
	await press(&"attack_a", 2)
	await wait(40)
	await home()
	seg("cast_standing")
	hero.combat.set_slot(&"a", &"arcanum")
	await wait(4)
	await press(&"attack_a", 2)
	await wait(30)
	seg("cast_running")
	Input.action_press(&"move_right")
	await wait(16)
	await press(&"attack_a", 2)
	await wait(30)
	await home()
	seg("bow_standing")
	hero.combat.set_slot(&"a", &"sagitta")
	await wait(4)
	await press(&"attack_a", 2)
	await wait(36)
	seg("bow_running")
	Input.action_press(&"move_right")
	await wait(16)
	await press(&"attack_a", 2)
	await wait(36)
	await home()
	seg("")
	var label: String = "now"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--label="):
			label = a.trim_prefix("--label=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proofs/r20/attacks"))
	var f: FileAccess = FileAccess.open("res://proofs/r20/attacks/log_%s.json" % label, FileAccess.WRITE)
	f.store_string(JSON.stringify({"segments": segs, "rows": rows, "frames": frame}))
	f.close()
	get_tree().quit(0)
