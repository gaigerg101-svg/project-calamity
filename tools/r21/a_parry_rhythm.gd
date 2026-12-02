extends Node2D
## Run 21 lane A (P3 follow-up): the walkthrough's Fall rhythm on a plain floor, numbers only. The walk's Fall fighter taps attack every
## 2 ticks within reach and parry every 36 ticks (tools/bots/walkthrough.gd, stage "fall"). Per setting of R20 PARRY INTO ATTACK, NO GAP and
## R20 KEEP DASH IN MOVES: how many ticks of 1200 his sword hitbox is live, how many swings reach their hit, which moves ran.
##   python tools/godot_slot.py --timeout 200 -- --headless --path . res://tools/r21/a_parry_rhythm.tscn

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


func _run() -> void:
	await get_tree().physics_frame
	hero.combat.set_slot(&"a", &"ferrum")
	for setting: Array in [[false, false], [true, false], [false, true], [true, true]]:
		F2Tunables.set_value(&"r20a_parry_no_gap", setting[0])
		F2Tunables.set_value(&"r20a_keep_dash", setting[1])
		for i: int in 60:
			await get_tree().physics_frame
		var live: int = 0
		var hits: int = 0
		var was: bool = false
		var moves: Dictionary = {}
		for t: int in 1200:
			if t % 2 == 0:
				Input.action_press(&"attack_a")
			else:
				Input.action_release(&"attack_a")
			if t % 36 == 0:
				Input.action_press(&"parry")
			else:
				Input.action_release(&"parry")
			await get_tree().physics_frame
			var on: bool = hero.combat.hitbox.active
			if on:
				live += 1
			if on and not was:
				hits += 1
			was = on
			var rn: MoveRunner = hero.combat.runner
			if rn.running and rn.data != null:
				moves[String(rn.data.id)] = int(moves.get(String(rn.data.id), 0)) + 1
		Input.action_release(&"attack_a")
		Input.action_release(&"parry")
		print("R21A rhythm no_gap=%s keep_dash=%s  hitbox live %d ticks, swings that reached their hit %d, ticks per move %s" % [setting[0], setting[1], live, hits, str(moves)])
	get_tree().quit(0)
