extends Node
## Run 61 O (N13's second moment): the mana hint at the first boss's start. The watcher started as the yard would start it, then JUMP TO >
## THE SAPHEART (the Forest's boss, the Rot Serpent with R58 BOSS STANDARD): stills every 30 ticks for --secs into --out (windowed, sRGB),
## and the hint's log printed each second. `--yard=1` sets STORY > R61 YARD.

const HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")
var out_dir: String = ""
var secs: float = 14.0
var f: int = 0


var worker: bool = false


func _ready() -> void:
	if not worker:  # the launcher (the main scene, freed by the jump's scene change) makes the worker on the root, which lives on
		var w: Node = (load("res://tools/r61o/hint_boss.gd") as GDScript).new() as Node
		w.set(&"worker", true)
		w.name = "R61OHintBoss"
		get_tree().root.add_child.call_deferred(w)
		set_process(false)
		return
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--yard="):
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	process_mode = Node.PROCESS_MODE_ALWAYS
	HINT.reset()
	HINT.watch(get_tree(), true)
	JumpTo.go.call_deferred(get_tree(), "sapheart")


func _process(_d: float) -> void:
	f += 1
	if f % 60 == 0:
		var b: Node = get_tree().get_first_node_in_group(&"bosses")
		print("R61O HINTBOSS t %.1f log %s boss %s started %s scene %s" % [float(f) / 60.0, HINT.log, b.name if b != null else "-", b.get(&"started") if b != null else "-", get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "-"])
	if f % 30 == 0 and out_dir != "":
		RenderingServer.force_draw()
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("f%04d.png" % f))
	if f >= int(secs * 60.0):
		get_tree().quit(0)
