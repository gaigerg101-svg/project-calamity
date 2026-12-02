extends Node
## Run 16 lane B, last session: one of Desire's moves in the REAL finale room (lane A's AI plays it on lane B's drawings, with the room's
## light and effects), saved as 1x crops round Desire every 5 ticks (12 fps) from the tick the move starts.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16b/room_shots.tscn -- --move=lunge --cp=1 --ticks=110 --out=<abs dir>
## --cp: the finale checkpoint (1 the Hall, 2 the Cloister, 3 the Fall). The move is asked for through lane A's own test hook (forced_next); the
## hero stands where he spawns and is kept alive. Writes <out>/<move>_<tick>.png (220x150). Never writes GG's files: persist switches off first.

const CROP: Vector2i = Vector2i(220, 150)

var out: String = ""
var move: StringName = &"lunge"
var cp: int = 1
var ticks: int = 110
var first: String = ""  ## --first=<id>: the move id to start capturing on (a string's first hit); default the move itself


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--move="):
			move = StringName(a.substr(7))
		elif a.begins_with("--cp="):
			cp = int(a.substr(5))
		elif a.begins_with("--first="):
			first = a.substr(8)
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	for _i: int in 150:
		await get_tree().physics_frame
	var d: DesireFinale = room.desire as DesireFinale
	var hero: Hero = room.get_node_or_null(^"Hero") as Hero
	var want: String = String(move) if first == "" else first
	var waited: int = 0
	var asked: bool = false
	while not String(d.move_id).begins_with(want) and waited < 900:
		if hero != null:
			hero.hp = hero.max_hp
		if not asked and String(d.move_id) == "" and String(d.forced_next) == "":
			d.forced_next = move  # lane A's own test hook: the brain plays this next, from its start band, with its full tell
			asked = true
		elif asked and waited % 240 == 239 and String(d.move_id) == "" and String(d.forced_next) == "":
			asked = false  # it was dropped (a stage break or a set-piece came first): ask again
		await get_tree().physics_frame
		waited += 1
	print("room_shots: ", move, " cp ", cp, " stage ", room.stage, " started after ", waited, " ticks as '", d.move_id, "' state ", d.state)
	for t: int in ticks + 1:
		if hero != null:
			hero.hp = hero.max_hp
		if t % 5 == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			var sp: Vector2 = d.get_global_transform_with_canvas().origin
			var at: Vector2i = Vector2i(int(sp.x) - CROP.x / 2, int(sp.y) - CROP.y + 22).clamp(Vector2i.ZERO, Vector2i(640, 360) - CROP)
			img.get_region(Rect2i(at, CROP)).save_png(out.path_join("%s_%03d.png" % [move, t]))
		await get_tree().physics_frame
	print("room_shots: end, move_id '", d.move_id, "' state ", d.state, " anim ", d.visual.anim)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	get_tree().quit(0)
