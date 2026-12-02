extends Node
## Run 60 O (M7, the wow): the yard's ring at the spar's end (JUMP TO > THE SPAR's start: Seren's spar_stop, then Desire's waking, the pick,
## control back), filmed IN GAME with the ROW set (STORY > R60 OPENING on|off from --opening=), one grab every --every= ticks (sRGB, force_draw
## first), for --secs= seconds, into --out=<dir>/fNNNN.png (NNNN = the tick). The walk's pick (Story.bot_class = sword). `tools/r60o/wow_film.py`.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"

var out_dir: String = ""
var every: int = 5
var secs: float = 32.0
var opening: bool = true
var room: Node2D = null
var f: int = 0
var notes: Array[String] = []
var hold_at: int = -1  ## R61O (NEXT 3): hold the talk key (interact) from this tick for 45 ticks (a person who holds to skip the waking's beat)
var room_i: int = -1  ## --room=<i>: open the yard at lesson room i (JUMP TO's set_jump_lesson) instead of the spar's end


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--every="):
			every = maxi(1, int(a.trim_prefix("--every=")))
		elif a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--opening="):
			opening = a.trim_prefix("--opening=") == "on"
		elif a.begins_with("--room="):
			room_i = int(a.trim_prefix("--room="))
		# R61O begin
		elif a.begins_with("--hold_at="):
			hold_at = int(a.trim_prefix("--hold_at="))
		elif a.begins_with("--yard="):
			F2Tunables.persist = false
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
		# R61O end
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.persist = false
	Loadout.register_f2()
	F2Tunables.set_value(R60Scope.ROW_OPENING, opening)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	Story.bot_class = &"sword"
	# R62T begin: a person who has not picked yet (the pick waits: what he sees while it waits), and any --f2.<row>=<v> after the load
	if OS.get_cmdline_user_args().has("--person"):
		Story.bot_class = &""
	F2Tunables._apply_cmdline()
	# R62T end
	if room_i >= 0:
		(load("res://rooms/story/tutorial58/tutorial58.gd") as GDScript).call(&"set_jump_lesson", room_i)
	else:
		JumpTo.last = "spar"
		JumpTo.log.append("spar")
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)


func _physics_process(_d: float) -> void:
	f += 1
	if room == null:
		return
	# R61O begin
	if hold_at > 0 and f == hold_at:
		Input.action_press(&"interact")
		print("R61O HOLD down %d" % f)
	if hold_at > 0 and f == hold_at + 45:
		Input.action_release(&"interact")
		print("R61O HOLD up %d" % f)
	# R61O end
	var st: String = "%s|%s|wake=%s|woke=%s|pick=%s|line=%s" % [str(room.get(&"t58")), str(room.get(&"stage")), str(room.get(&"r57_waking")), str(room.get(&"r57_woke")), String(Story.picked), String(StoryLines.current.id) if StoryLines.busy() and StoryLines.current != null else ""]
	if notes.is_empty() or notes.back().split(" ", false, 1)[1] != st:
		notes.append("%d %s" % [f, st])
		print("R60O_WOW %d %s" % [f, st])
	if f % every == 0 and f >= 10:
		RenderingServer.force_draw()
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("f%04d.png" % f))
	if f >= int(secs * 60.0):
		var fl: FileAccess = FileAccess.open(out_dir.path_join("notes.txt"), FileAccess.WRITE)
		fl.store_string("\n".join(notes) + "\n")
		fl.close()
		get_tree().quit(0)
