extends Node
## Run 61 O: which node draws the white block at the Root Thrall's feet (the readers' "white glow"): the ATTACK room by a jump, the pixel at
## P read after hiding each visible CanvasItem in turn (windowed: it renders). Prints the culprit(s).

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const P: Vector2i = Vector2i(550, 316)
var room: Node2D = null
var f: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--yard="):
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(4)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)


func _px() -> Color:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	return img.get_pixelv(P)


func _process(_d: float) -> void:
	f += 1
	if f != 40:
		return
	print("WHITE base pixel %s" % _px())
	var tx: Texture2D = load("res://assets/world/tutorial58/r60o_ring_posts.png") as Texture2D
	if tx != null:
		var im: Image = tx.get_image()
		print("WHITE posts tex %s %dx%d px(19,10)=%s px(5,12)=%s" % [tx.resource_path, im.get_width(), im.get_height(), im.get_pixel(19, 10), im.get_pixel(5, 12)])
	for st: Node in room.find_children("*", "R60ThrallStep", true, false):
		st.set(&"visible", true)
		print("WHITE step lit %s done %s pos %s" % [st.get(&"lit"), st.get(&"done"), (st as Node2D).global_position])
	var items: Array[Node] = room.find_children("*", "CanvasItem", true, false)
	for n: Node in items:
		var ci: CanvasItem = n as CanvasItem
		if not ci.visible:
			continue
		ci.visible = false
		var c: Color = _px()
		ci.visible = true
		if c.r < 0.95 or c.g < 0.95 or c.b < 0.95:
			var sc: Script = n.get_script() as Script
			print("WHITE culprit %s [%s %s] parent %s pixel %s" % [n.get_path(), n.get_class(), sc.resource_path if sc != null else "", n.get_parent().name, c])
	RenderingServer.force_draw()
	var shot: Image = get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	shot.linear_to_srgb()
	shot.save_png(ProjectSettings.globalize_path("res://proofs/r61/o/white_probe_room05_yard%s.png" % ("1" if R61Scope.yard() else "0")))
	print("WHITE done %d items" % items.size())
	get_tree().quit(0)
