extends Node2D
## Run 21 lane A (P2): the bow's band groups for strips (tools/r21/a_bow_strips.py runs this under Movie Maker, 5-min cap). The same shots
## with F2 BODY > R21 BOW BANDS FINISHED OFF (Run 20) then ON, on a plain floor with the real camera on him. Logs every tick:
## frame, segment, body clip:frame. Writes res://proofs/r21/a_bow/strip_log.json.

const FLOOR_Y: float = 300.0
const BANDS: Dictionary = {"up": Vector2(0.15, -1.0), "upfwd": Vector2(1.0, -1.0), "fwd": Vector2(1.0, 0.0), "downfwd": Vector2(1.0, 1.0), "down": Vector2(0.15, 1.0)}
const SHOTS: Array = [["ground", "stand", "up"], ["ground", "run", "up"], ["air", "air", "up"], ["air", "air", "upfwd"], ["air", "air", "downfwd"],
	["air", "air", "down"], ["airfwd", "air", "fwd"]]
var hero: Hero
var cam: PixelCamera
var frame: int = 0
var rows: Array = []
var segs: Array = []
var _seg: String = ""
var _seg_from: int = 0
var _aim: Vector2 = Vector2.RIGHT


func _ready() -> void:
	name = "World"
	Loadout.persist = false
	F2Tunables.persist = false
	HeroHud.enabled = false
	HeroHud.card_seen = true
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("1b1f33")
	bg.position = Vector2(-3000, -2000)
	bg.size = Vector2(9000, 5000)
	bg.z_index = -100
	add_child(bg)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	add_child(fx)
	MoveKit.box(self, Rect2(-3000, FLOOR_Y, 9000, 400))
	var c: ColorRect = ColorRect.new()
	c.color = Color("2a2d40")
	c.position = Vector2(-3000, FLOOR_Y)
	c.size = Vector2(9000, 400)
	add_child(c)
	for x: int in range(-3000, 6000, 32):
		var post: ColorRect = ColorRect.new()
		post.color = Color("4a4f6c")
		post.size = Vector2(1, 4)
		post.position = Vector2(float(x), FLOOR_Y - 4.0)
		add_child(post)
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	hero.position = Vector2(0, FLOOR_Y)
	add_child(hero)
	cam = PixelCamera.new()
	cam.room_rect = Rect2(-3000, -2000, 9000, 5000)
	cam.look_ahead_px = 0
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
	if hero == null:
		return
	hero.input.mouse_override = hero.global_position + Vector2(0.0, -26.0) + _aim * 120.0
	if _seg != "":
		var spr: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
		rows.append([frame, _seg, "%s:%d" % [spr.animation, spr.frame], hero.global_position.x, hero.global_position.y])


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _release_all() -> void:
	for a: StringName in [&"move_right", &"move_left", &"attack_a", &"jump"]:
		Input.action_release(a)


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	hero.combat.set_slot(&"a", &"sagitta")
	await wait(20)
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var shots: Array = SHOTS
	if only == "eye":  # Run 21 A: the eye on the up band: standing, back-pedalling and in the air
		shots = [["eye", "stand", "up"], ["eye", "back", "up"], ["eye", "back", "upfwd"], ["eye", "back", "downfwd"], ["eye", "air", "up"]]
	for on: bool in [false, true]:
		F2Tunables.set_value(&"r21a_bow_bands", on)
		for s: Variant in shots:
			var sh: Array = s as Array
			_release_all()
			hero.velocity = Vector2.ZERO
			await wait(24)
			_aim = (BANDS[String(sh[2])] as Vector2).normalized()
			if String(sh[1]) == "run":
				Input.action_press(&"move_right")
				await wait(18)
			elif String(sh[1]) == "back":
				Input.action_press(&"move_left")
				await wait(18)
			elif String(sh[1]) == "air":
				Input.action_press(&"jump")
				await wait(12)
				Input.action_release(&"jump")
				await wait(3)
			_seg = "%s|%s|%s|%s" % [sh[0], "on" if on else "off", sh[1], sh[2]]
			_seg_from = frame
			Input.action_press(&"attack_a")
			await wait(2)
			Input.action_release(&"attack_a")
			await wait(34)
			segs.append({"name": _seg, "from": _seg_from, "to": frame})
			_seg = ""
			_release_all()
			while not hero.is_on_floor():
				await wait(1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proofs/r21/a_bow"))
	var f: FileAccess = FileAccess.open("res://proofs/r21/a_bow/strip_log.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"segments": segs, "rows": rows}))
	f.close()
	get_tree().quit(0)
