extends Node
## Run 61 O: what stands at the Root Thrall's feet in the ATTACK room (the readers' "white glow"): its node tree with classes, sizes, colours.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
var room: Node2D = null
var f: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(4)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)


func _dump(n: Node, depth: int) -> void:
	var extra: String = ""
	if n is CanvasItem:
		extra += " vis=%s z=%d mod=%s self_mod=%s" % [(n as CanvasItem).visible, (n as CanvasItem).z_index if n is Node2D else 0, (n as CanvasItem).modulate, (n as CanvasItem).self_modulate]
	if n is Node2D:
		extra += " pos=%s" % (n as Node2D).global_position.round()
	if n is Sprite2D:
		var s: Sprite2D = n as Sprite2D
		extra += " tex=%s" % (s.texture.resource_path if s.texture != null else "null")
	var sc: Script = n.get_script() as Script
	print("%s%s [%s%s]%s" % ["  ".repeat(depth), n.name, n.get_class(), (" " + sc.resource_path) if sc != null else "", extra])
	for c: Node in n.get_children():
		_dump(c, depth + 1)


func _physics_process(_d: float) -> void:
	f += 1
	if f == 40:
		var e: Node = room.find_child("R60Thrall", true, false)
		print("THRALL ", e)
		if e != null:
			_dump(e, 0)
		for n: Node in room.find_children("*", "R60ThrallStep", true, false):
			_dump(n, 0)
		get_tree().quit(0)
