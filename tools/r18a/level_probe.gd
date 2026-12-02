extends Node
## Run 18 lane A: THE LEVEL PROBE (brief: "run a level probe, 'where can a player stand untouched?', with every balance batch").
## It loads the finale at a phase, stands a hero who does nothing at sample spots across the play space (each for `--hold` seconds, his health
## topped up), and counts the hits each spot takes. A spot with 0 hits is a place a player can stand untouched: a cheese spot.
## Prints one line `PROBE {json}`: {phase, hold_s, spots: [[x, y, hits]], untouched: [[x, y]]}.
##
##   python tools/godot_slot.py --timeout 400 -- --headless --fixed-fps 60 --path . res://tools/r18a/level_probe.tscn -- --from=2 --hold=12

var room: FinaleRoom = null
var spots: Array[Vector2] = []
var hits: Array[int] = []
var i: int = 0
var t: int = 0
var hold_f: int = 720
var from: int = 2
var warm: int = 180


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.trim_prefix("--from="))
		elif a.begins_with("--hold="):
			hold_f = int(float(a.trim_prefix("--hold=")) * 60.0)
	HeroHud.card_seen = true
	GameState.reset()
	FinaleRoom.start_checkpoint = from
	FinaleRoom.skip_beats = true
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	Events.hero_hurt.connect(func(_p: Vector2, _d: int) -> void:
		if i < hits.size():
			hits[i] += 1)
	if from == 1:
		for x: int in range(120, 1080, 80):
			spots.append(Vector2(float(x), float(FinaleRoom.FLOOR_Y)))
	else:
		for x: int in range(FinaleRoom.LEDGE_X0 + 16, FinaleRoom.LEDGE_END - 16, 64):
			spots.append(Vector2(float(x), float(FinaleRoom.LEDGE_Y)))
		spots.append(Vector2(1200.0, 304.0))  # the breach sill (the Lip): closed once he has stood on the deck
	for s: Vector2 in spots:
		hits.append(0)


func _physics_process(_delta: float) -> void:
	if warm > 0:
		warm -= 1
		return
	var h: Hero = room.hero
	h.max_hp = 99
	h.hp = 99
	room.desire.health.hp = maxi(room.desire.health.hp, 2)  # it never dies: the probe is about the space
	if t == 0 and i < spots.size():
		h.global_position = spots[i] + Vector2(0.0, -1.0)
		h.velocity = Vector2.ZERO
	t += 1
	if t >= hold_f:
		t = 0
		i += 1
	if i >= spots.size():
		var out: Array = []
		var free: Array = []
		for k: int in spots.size():
			out.append([spots[k].x, spots[k].y, hits[k]])
			if hits[k] == 0:
				free.append([spots[k].x, spots[k].y])
		print("PROBE " + JSON.stringify({"phase": from, "hold_s": float(hold_f) / 60.0, "spots": out, "untouched": free}))
		get_tree().quit(0)
