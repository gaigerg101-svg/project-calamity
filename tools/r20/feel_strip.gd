extends Node2D
## Run 20 lane A: the feel strips' stage. A plain floor, the real hero (PixelLab body, Crisp), the real PixelCamera, and a script of
## presses (the same Input.action_press path as the keyboard) that acts out every feel item in turn. tools/r20/feel_strips.py runs it
## under Movie Maker twice (the R20 FEEL rows OFF = Run 19, ON = now) and cuts 12 fps contact sheets per segment from the frames.
## Writes the segment list to res://proofs/r20/feel/strip_<label>.json (label from -- --label=<x>).

const FLOOR_Y: float = 300.0
var hero: Hero
var cam: PixelCamera
var frame: int = 0
var segs: Array[Dictionary] = []
var _seg_name: String = ""
var _seg_from: int = 0


func _ready() -> void:
	name = "World"
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("1b1f33")
	bg.position = Vector2(-3000, -2000)
	bg.size = Vector2(9000, 5000)
	bg.z_index = -100
	add_child(bg)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	add_child(fx)
	_floor(Rect2(-2000, FLOOR_Y, 2600, 400))
	_floor(Rect2(600, FLOOR_Y + 380, 3000, 400))  # a ledge down to a lower floor (the fall)
	for x: int in range(-2000, 3600, 64):
		var post: ColorRect = ColorRect.new()  # marks on the floor so the scroll reads
		post.color = Color("3a3f5c")
		post.size = Vector2(2, 8)
		post.position = Vector2(float(x), (FLOOR_Y if x < 600 else FLOOR_Y + 380.0) - 8.0)
		add_child(post)
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	HeroHud.enabled = false
	hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	hero.position = Vector2(0, FLOOR_Y)
	add_child(hero)
	hero.has_double_jump = true
	cam = PixelCamera.new()
	cam.room_rect = Rect2(-3000, -2000, 9000, 5000)
	add_child(cam)
	cam.target_path = cam.get_path_to(hero)
	cam.make_current()
	cam.reset()
	_run.call_deferred()


func _floor(r: Rect2) -> void:
	MoveKit.box(self, r)
	var c: ColorRect = ColorRect.new()
	c.color = Color("2a2d40")
	c.position = r.position
	c.size = r.size
	add_child(c)


func _physics_process(_d: float) -> void:
	frame += 1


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


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	await wait(20)
	seg("run_turn_stop")
	Input.action_press(&"move_right")
	await wait(30)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	await wait(24)
	Input.action_release(&"move_left")
	await wait(14)
	seg("jump_double_land")
	await press(&"jump", 14)
	await wait(10)
	await press(&"jump", 10)
	await wait(50)
	seg("dash")
	await press(&"dash", 2)
	await wait(26)
	seg("slash_then_jump")
	await press(&"attack_a", 2)
	await wait(2)
	await press(&"jump", 12)
	await wait(40)
	seg("air_swing_lands")
	await press(&"jump", 12)
	await wait(12)
	await press(&"attack_a", 2)
	await wait(36)
	seg("hit_reel_jump")
	hero.take_hit(1, hero.global_position + Vector2(20, 0))
	await wait(4)
	await press(&"jump", 2)
	await wait(4)
	hero.take_hit(1, hero.global_position + Vector2(20, 0))  # a second blow 10 ticks in (stun-lock check)
	await wait(56)
	seg("fall_off_ledge")
	hero.global_position = Vector2(520, FLOOR_Y)
	cam.reset()
	await wait(6)
	Input.action_press(&"move_right")
	await wait(60)
	Input.action_release(&"move_right")
	await wait(10)
	seg("")
	var label: String = "now"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--label="):
			label = a.trim_prefix("--label=")
	var f: FileAccess = FileAccess.open("res://proofs/r20/feel/strip_%s.json" % label, FileAccess.WRITE)
	f.store_string(JSON.stringify({"segments": segs, "frames": frame}, "  "))
	f.close()
	get_tree().quit(0)
