extends "res://rooms/enemies/enemy_hall.gd"
## Run 12 lane A: THE GAUNTLET (GG's answer 4: "a lab room, the Enemy Hall layout, no new art, enemies already placed in a run of
## platforms, so I can test movement and combat together"). Reached by the door "gauntlet" on the lab's start strip (Q in front of it); its
## own door at the left goes back. The Enemy Hall's art and keys, plus T: put every enemy back.
## The run, left to right: rising planks; a shaft between two walls (wall-jump up it, or walk under the hanging wall and climb); the Hall's
## three planks under a stone slab (grapple up and hang); a tall pillar to hug with the hook; a high plank at the far end.
## A tape may set "enemies" as in the Hall; then the placed set stays away.

## [id, x, height above the floor]
const PLACED: Array[Array] = [
	[&"warded_pilgrim", 360.0, 0.0],
	[&"bloat_hound", 520.0, 0.0],
	[&"gullet_miner", 760.0, 0.0],
	[&"gilt_duelist", 860.0, 0.0],
	[&"bloat_hound", 992.0, 120.0],
	[&"ox_carrier", 1170.0, 0.0],
	[&"bloat_hound", 1370.0, 180.0],
	[&"lens_warden", 1400.0, 0.0],
	[&"hollow_acolyte", 1510.0, 0.0],
]


func _ready() -> void:
	super()
	if not (Bridge.playing and Bridge.tape.has("enemies")):
		place_all()


func place_all() -> void:
	clear_enemies()
	for row: Array in PLACED:
		_spawn_one(row[0] as StringName, float(row[1]), -float(row[2]), {})


func _build_room() -> void:
	_block(Rect2(0, FLOOR_Y, ROOM.size.x, ROOM.size.y - FLOOR_Y), false)
	_block(Rect2(-32, 0, 32, ROOM.size.y), false)
	_block(Rect2(ROOM.size.x, 0, 32, ROOM.size.y), false)
	# rising planks
	_block(Rect2(170, 272, 80, 8), true)
	_block(Rect2(300, 232, 80, 8), true)
	_block(Rect2(430, 192, 96, 8), true)
	# the wall-jump shaft: a hanging wall and a pillar, 40 px apart
	_block(Rect2(584, 0, 16, 230), false)  # comes down from the top of the room: a wall floating in the air made no sense on the stills
	_block(Rect2(640, 176, 32, 144), false)
	# the Hall's three planks, under a slab to grapple and hang from
	_block(Rect2(800, 256, 96, 8), true)
	_block(Rect2(944, 200, 96, 8), true)
	_block(Rect2(1090, 256, 96, 8), true)
	_block(Rect2(900, 0, 180, 88), false)  # an overhang from the top of the room, for the same reason
	# the far end: a tall pillar to hug with the hook, a high plank behind it
	_block(Rect2(1250, 140, 40, 180), false)
	_block(Rect2(1310, 140, 160, 8), true)


func _door() -> void:
	super()
	door.title = "lab"
	if GameState.last_door == &"":
		door.target_door = &"gauntlet"


func _refresh_legend() -> void:
	if legend == null:
		return
	var alive: int = 0
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead:
			alive += 1
	legend.text = "GAUNTLET\nT PUT THEM BACK\n5-8 Z X C V ADD ONE\n9 GROUP  0 CLEAR\nALIVE %d  KILLED %d" % [alive, deaths]


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_T:
		place_all()
		return
	super(event)
