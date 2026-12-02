extends Node2D
## Run 13 lane C: the BEAT SAMPLER. Reached by the BEATS door on the lab's start strip (Q in front of it). One post per beat in data/beats: stand at a post and press Q.
## In here a beat always plays in full and ignores its own cooldown; the 3-second gap between beats still holds (the line at the top says when one was refused).
## The stone idol at the far right stands in for a boss, several screens away, so a boss intro has somewhere to travel to. Beyond it a tall shaft with walls and planks, for the camera.
## Tape keys: spawn [x, y], beat_play [[frame, "id"], ...] (with "beats": true in the tape).

const TILE: int = 16
const W: int = 200
const H: int = 50
const FLOOR_ROW: int = 44
const POSTS_FROM: int = 10  ## the first post's column
const POST_GAP: int = 4  ## columns between posts
const SHAFT_FROM: int = 180
const IDOL_COL: int = 170
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const BG_COLOR: Color = Color(0.11, 0.12, 0.16)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera

var door: RoomDoor
var idol: Node2D
var posts: Dictionary[StringName, BeatTrigger] = {}
var legend: Label
var _last: String = ""


static func rows() -> PackedStringArray:
	var g: Array = []
	for y: int in H:
		var row: Array = []
		for x: int in W:
			row.append("#" if x < 2 or x >= W - 2 or y < 2 or y >= FLOOR_ROW else ".")
		g.append(row)
	# the shaft: a wall to climb, planks to the top
	for y: int in range(10, FLOOR_ROW - 5):
		(g[y] as Array)[SHAFT_FROM] = "#"
	for i: int in 6:
		var y: int = FLOOR_ROW - 6 - i * 6
		for x: int in range(SHAFT_FROM + 4 + (i % 2) * 5, SHAFT_FROM + 10 + (i % 2) * 5):
			(g[y] as Array)[x] = "-"
	(g[FLOOR_ROW - 1] as Array)[4] = "1"
	(g[FLOOR_ROW - 1] as Array)[7] = "P"
	var out: PackedStringArray = PackedStringArray()
	for y: int in H:
		out.append("".join(PackedStringArray(g[y] as Array)))
	return out


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	var built: Dictionary = RoomKit.build(self, rows(), hero)
	var room: Rect2 = built["rect"]
	hero.position = built["start"]
	hero.kill_y = room.end.y + 64.0
	_door(built["marks"] as Dictionary)
	_idol()
	_posts()
	if GameState.door_arrival != &"" and door != null:
		hero.position = door.position + Vector2(24.0, 0.0)
	GameState.door_arrival = &""
	if Bridge.playing and Bridge.tape.has("spawn"):
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(Bridge.tape.get("facing", 1))
	cam.room_rect = room
	cam.limit_left = int(room.position.x)
	cam.limit_top = int(room.position.y)
	cam.limit_right = int(room.end.x)
	cam.limit_bottom = int(room.end.y)
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	legend = Label.new()
	legend.add_theme_font_override(&"font", DamageNumber.pixel_font())
	legend.add_theme_font_size_override(&"font_size", 16)
	legend.add_theme_color_override(&"font_color", Color("b5b4d0"))
	legend.position = Vector2(8, 290)
	ui.add_child(legend)
	_refresh_legend()
	var panel: TuningPanel = TuningPanel.new()
	panel.hero = hero
	ui.add_child(panel)
	RelicSet.apply_live_defaults(hero)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)


func _door(marks: Dictionary) -> void:
	var at: Array = marks.get("1", [])
	if at.is_empty():
		return
	door = RoomDoor.new()
	door.name = "Door_lab"
	door.door_id = &"lab"
	door.target_scene = LAB_SCENE
	door.target_door = &"sampler"
	door.mood = Color("b5b4d0")
	door.title = "lab"
	door.position = at[0] as Vector2
	add_child(door)


func _idol() -> void:
	idol = _Idol.new()
	idol.name = "Idol"
	idol.position = Vector2(IDOL_COL * TILE + 8, FLOOR_ROW * TILE)
	idol.add_to_group(&"beat_target")
	add_child(idol)


func _posts() -> void:
	var ids: Array[StringName] = Beats.book.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var i: int = 0
	for id: StringName in ids:
		var p: BeatTrigger = BeatTrigger.new()
		p.name = "Post_" + String(id)
		p.beat_id = id
		p.row = i % 3
		p.position = Vector2((POSTS_FROM + i * POST_GAP) * TILE + 8, FLOOR_ROW * TILE)
		p.fired.connect(fire)
		add_child(p)
		posts[id] = p
		i += 1


## Plays a beat the way the room does: in full, the boss being the idol.
func fire(id: StringName) -> void:
	var ctx: Dictionary = {"sampler": true, "boss": idol, "text": "A NAME", "hook": idol, "objective": idol}
	if id == &"reflected_kill":  # a stand-in shot flying from him to the idol, for the camera to ride
		var shot: _Shot = _Shot.new()
		shot.position = hero.global_position + Vector2(0, -28)
		shot.to = idol.global_position + Vector2(0, -44)
		add_child(shot)
		ctx["shot"] = shot
	if id == &"area_arrival":
		ctx["boss"] = idol.global_position + Vector2(0, -200)
	var ok: bool = Beats.play(id, ctx)
	var why: String = "" if Beats.log.is_empty() else String(Beats.log.back().get("result", ""))
	_last = "%s: %s" % [String(id).to_upper(), "PLAYING" if ok else _plain(why)]
	_refresh_legend()


static func _plain(why: String) -> String:
	match why:
		"gap":
			return "TOO SOON, THE 3 S RULE"
		"busy":
			return "ANOTHER IS PLAYING"
		"off":
			return "OFF IN F2 BEATS"
		"hostile":
			return "A HIT IS LIVE"
	return why.to_upper()


func _process(_delta: float) -> void:
	if legend != null:
		legend.visible = not Beats.is_playing()  # b2 critic: the room's line read as debug text over a scene


func _refresh_legend() -> void:
	if legend != null:
		legend.text = "BEAT SAMPLER   Q PLAY   JUMP OR ESC SKIPS A SCENE\n" + _last


class _Idol:
	extends Node2D
	## A stand-in boss: a stone figure with one eye, about boss height (its face 44 px up).
	func _ready() -> void:
		queue_redraw()

	func beat_focus() -> Vector2:
		return global_position + Vector2(0, -44)

	func _draw() -> void:
		var ink: Color = Color("0b0912")
		var stone: Color = Color("4a4166")
		var lit: Color = Color("766c98")
		var wine: Color = Color("6a1f3a")
		draw_rect(Rect2(-22, -72, 44, 72), ink)
		draw_rect(Rect2(-21, -71, 42, 70), stone)
		draw_rect(Rect2(-21, -71, 42, 3), lit)
		draw_rect(Rect2(-10, -56, 20, 16), ink)
		draw_rect(Rect2(-7, -52, 14, 8), wine)
		draw_rect(Rect2(-2, -50, 4, 4), Color("f8f2e0"))
		draw_rect(Rect2(-14, -28, 28, 2), ink)


class _Shot:
	extends Node2D
	## A stand-in reflected shot: 7 px a tick in whole pixels toward `to`, then gone.
	var to: Vector2 = Vector2.ZERO

	func _ready() -> void:
		queue_redraw()

	func _physics_process(_delta: float) -> void:
		var d: Vector2 = to - position
		if d.length() <= 7.0:
			queue_free()
			return
		position = (position + d.normalized() * 7.0).round()

	func _draw() -> void:
		draw_rect(Rect2(-3, -2, 6, 4), Color("f8f2e0"))
		draw_rect(Rect2(-7, -1, 4, 2), Color("b5b4d0"))
