extends Node2D
## Run 21 lane A (P4 follow-up): does a weapon's shot keep him on the floor? On a plain floor, attack held (the bots hold it), jump
## pressed at tick T of the shot: ticks until he leaves the floor. Per weapon (ferrum, arcanum, sagitta) and T in 1..20. Headless, numbers only.
##   python tools/godot_slot.py --timeout 200 -- --headless --path . res://tools/r21/a_jump_probe.tscn

const FLOOR_Y: float = 300.0
var hero: Hero


func _ready() -> void:
	name = "World"
	Loadout.persist = false
	F2Tunables.persist = false
	HeroHud.enabled = false
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	add_child(fx)
	MoveKit.box(self, Rect2(-3000, FLOOR_Y, 9000, 400))
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	hero.position = Vector2(0, FLOOR_Y)
	add_child(hero)
	_run.call_deferred()


func _physics_process(_d: float) -> void:
	if hero != null:
		hero.input.mouse_override = hero.global_position + Vector2(200.0, -26.0)


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	hero.combat.set_option(&"infinite_mana", true)
	await wait(20)
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		hero.combat.set_slot(&"a", w)
		var line: Array[String] = []
		for t: int in [1, 3, 6, 10, 14, 18]:
			Input.action_release(&"attack_a")
			Input.action_release(&"jump")
			while not hero.is_on_floor():
				await wait(1)
			await wait(40)
			Input.action_press(&"attack_a")
			await wait(t)
			var mv: String = String(hero.combat.runner.data.id) if hero.combat.runner.running and hero.combat.runner.data != null else "-"
			Input.action_press(&"jump")
			var n: int = 0
			while hero.is_on_floor() and n < 60:
				await wait(1)
				n += 1
			Input.action_release(&"jump")
			line.append("t%d:%s=%d" % [t, mv, n])
		print("R21A jump %s %s" % [w, " ".join(line)])
	Input.action_release(&"attack_a")
	get_tree().quit(0)
