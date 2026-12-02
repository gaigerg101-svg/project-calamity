extends Node
## Run 19 lane A: the attack gallery as frames, for contact sheets (tools/r19/gallery_sheets.py). Windowed with --write-movie (lossless PNG),
## the finale room at phase N with DesireGallery on (god mode, every attack in order, named on screen); the hero runs back and forth a
## little so the patterns aim at a moving target. Writes a per-frame log: [frame, move id, its tick, hero x, hero y].
##   python tools/godot_slot.py --timeout 300 -- --path . --fixed-fps 60 --write-movie <dir>/f.png res://tools/r19/gallery_capture.tscn -- --phase=1 --max=2800 --log=<dir>/log.json

var room: FinaleRoom = null
var phase: int = 1
var max_f: int = 2800
var log_path: String = ""
var rows: Array = []
var _t: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			phase = int(a.trim_prefix("--phase="))
		elif a.begins_with("--max="):
			max_f = int(a.trim_prefix("--max="))
		elif a.begins_with("--log="):
			log_path = a.trim_prefix("--log=")
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	DesireGallery.phase = phase
	FinaleRoom.start_checkpoint = phase
	FinaleRoom.skip_beats = true
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)


func _physics_process(_delta: float) -> void:
	_t += 1
	var h: Hero = room.hero
	var d: DesireFinale = room.desire
	# he runs a few steps one way, then the other (every 90 ticks), so aimed patterns lead a moving target
	var dir: int = 1 if (_t / 90) % 2 == 0 else -1
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if (_t / 45) % 2 == 0:
		Input.action_press(&"move_right" if dir > 0 else &"move_left")
	var mt: int = 0
	if d.state == &"tall":
		mt = d.tall.t
	elif d.state == &"crawl":
		mt = d.crawl.t
	elif d.state == &"sky":
		mt = d.sky.t
	# Run 20 B (the attack audit): + its position, drawing, clip, blink, and the drawn pixels it shares with him
	var blink: bool = d.state == &"tall" and d.tall.blink_t >= 0
	rows.append([_t, String(d.move_id), mt, roundi(h.global_position.x), roundi(h.global_position.y), roundi(d.global_position.x), roundi(d.global_position.y),
		d.visual.drawing, String(d.visual.anim), blink, DrawnOverlap.shared(d, h), String(d.state)])
	var g: DesireGallery = room.get_node_or_null(^"AttackGallery") as DesireGallery
	var done: bool = g != null and g.shown.size() > DesireGallery.ids_for(phase).size()
	if _t >= max_f or done:
		if log_path != "":
			var f: FileAccess = FileAccess.open(log_path, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(rows))
				f.close()
		get_tree().quit(0)
