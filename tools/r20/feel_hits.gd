extends Node
## Run 20 lane A: Desire hit-feedback capture. Loads the finale at checkpoint --cp=1|2|3 (beats skipped), waits for Desire's fight
## form (tall | crawl | sky), then puts the hero beside it every 50 ticks and swings (the real sword, real key path). Logs, per hit, the
## drawn frame and Desire's screen position to res://proofs/r20/feel/hits_cp<N>.json; tools/r20/feel_hits.py cuts per-tick crops.

const FORMS: Dictionary = {1: &"tall", 2: &"crawl", 3: &"sky"}
var cp: int = 1
var room: FinaleRoom
var hits: Array[Dictionary] = []
var log_rows: Array[Dictionary] = []
var f0: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cp="):
			cp = int(a.trim_prefix("--cp="))
	f0 = Engine.get_frames_drawn()
	HeroHud.enabled = false
	FinaleRoom.skip_beats = true
	FinaleRoom.start_checkpoint = cp
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child.call_deferred(room)
	Events.hit_landed.connect(_on_hit)
	_run.call_deferred()


func _on_hit(attacker: Node, victim: Node, pos: Vector2, dmg: int) -> void:
	if attacker is Hero and victim == room.desire:
		hits.append({"frame": Engine.get_frames_drawn() - f0, "pos": [pos.x, pos.y], "dmg": dmg, "screen": _screen(room.desire.global_position)})


func _screen(p: Vector2) -> Array:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return [320, 180]
	var c: Vector2 = cam.get_screen_center_position()
	return [roundi(p.x - c.x + 320.0), roundi(p.y - c.y + 180.0)]


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if is_instance_valid(room) and room.desire != null:
			log_rows.append({"frame": Engine.get_frames_drawn() - f0, "d": _screen(room.desire.global_position), "h": _screen(room.hero.global_position), "state": String(room.desire.state)})


func _run() -> void:
	await wait(5)
	var hero: Hero = room.hero
	hero.invulnerable = true
	if cp == 2:
		hero.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	for i: int in 600:
		await wait(1)
		if room.desire.state == FORMS[cp]:
			break
	await wait(60)
	for k: int in 6:
		var d: Node2D = room.desire
		var side: float = -1.0 if hero.global_position.x < d.global_position.x else 1.0
		hero.global_position = d.global_position + Vector2(side * 34.0, 0.0)
		hero.velocity = Vector2.ZERO
		hero.facing = -int(side)
		Input.action_press(&"attack_a")
		await wait(3)
		Input.action_release(&"attack_a")
		await wait(47)
	var f: FileAccess = FileAccess.open("res://proofs/r20/feel/hits_cp%d.json" % cp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"cp": cp, "hits": hits, "rows": log_rows}))
	f.close()
	get_tree().quit(0)
