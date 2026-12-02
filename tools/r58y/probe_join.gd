extends Node
## Run 58 lane Y: lists every drawn node of the Snow-to-Wasteland join (rooms/snow/join.tscn) with its kind, script and rect, to find the
## two striped placeholder columns of still 0756. Raw: python tools/godot_slot.py --timeout 120 -- --headless --path . res://tools/r58y/probe_join.tscn

func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	await get_tree().process_frame
	GameState.reset()
	SnowRoom.register_f2()
	SnowRoom.entry = Vector2(900, 320)
	Kit.force_active = 1
	Kit.reset_story()
	var room: Node = (load("res://rooms/snow/join.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for _i: int in 40:
		await get_tree().physics_frame
	_walk(room, 0)
	get_tree().quit()


func _walk(n: Node, depth: int) -> void:
	var ci: CanvasItem = n as CanvasItem
	if ci != null and ci.is_visible_in_tree():
		var info: String = ""
		if n is Sprite2D:
			var s: Sprite2D = n as Sprite2D
			info = "tex=%s size=%s pos=%s" % [s.texture.resource_path if s.texture else "-", s.texture.get_size() if s.texture else Vector2.ZERO, s.global_position]
		elif n is ColorRect:
			info = "rect=%s col=%s" % [Rect2((n as ColorRect).global_position, (n as ColorRect).size), (n as ColorRect).color]
		elif n is Node2D:
			info = "pos=%s" % (n as Node2D).global_position
		var scr: Script = n.get_script() as Script
		print("R58Y NODE %s%s [%s] %s %s" % ["  ".repeat(mini(depth, 6)), n.name, n.get_class(), scr.resource_path if scr else "", info])
	for c: Node in n.get_children():
		_walk(c, depth + 1)
