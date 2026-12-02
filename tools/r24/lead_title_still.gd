extends Node
## Run 24 lead: one still of the title card with CONTINUE (a temp checkpoint), BEGIN, THE HALL, OPENING, TRIALS.
## python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/lead_title_still.tscn

const OUT: String = "res://proofs/r24/lead/"
const TEMP: String = "user://tests/r24_title_still_chain.cfg"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	Chain.chain_path = TEMP
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("chain", "step", "room")
	cf.set_value("chain", "room", 2)
	var _e: Error = cf.save(TEMP)
	var t: ShowcaseTitle = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	t.start_handler = func() -> void: pass
	add_child(t)
	await _physics(10)
	t.card_f = ShowcaseTitle.INTRO_F + 40
	await _physics(30)
	await _save("title_continue.png")
	t.entry = 2
	await _physics(8)
	await _save("title_continue_hall_lit.png")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	get_tree().quit()


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	src.convert(Image.FORMAT_RGBA8)
	var _e: Error = src.save_png(ProjectSettings.globalize_path(OUT + file))
