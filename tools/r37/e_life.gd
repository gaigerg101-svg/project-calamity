extends Node
## Run 37 lane E: stills of the Snow's ambient life in a real Snow piece (windowed, 640x360, sRGB stills).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r37/e_life.tscn -- \
##     --out=<abs dir> --scene=res://rooms/snow/trail.tscn --x=300 --y=310 [--run=150] [--wait=120] [--every=30] [--right=1]
## He stands (or runs right for --run ticks, then stands) from (x, y); a still every --every ticks from the start; quits after --run + --wait ticks.

var out: String = ""
var scene_path: String = "res://rooms/snow/trail.tscn"
var start: Vector2 = Vector2(300.0, 310.0)
var run_f: int = 0
var wait_f: int = 120
var every: int = 30
var _t: int = 0
var _room: SnowRoom = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--run="):
			run_f = int(a.substr(6))
		elif a.begins_with("--wait="):
			wait_f = int(a.substr(7))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	SnowLife.register_f2()
	F2Tunables.set_value(SnowLife.ROW, true)  # the row ships OFF: the harness turns it on
	SnowRoom.scene_handler = func(_p: String) -> void: pass
	SnowRoom.entry = start
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	_room.hero.invulnerable = true


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	_t += 1
	if _t == 60:  # let him settle on the ground first
		if run_f > 0:
			Input.action_press(&"move_right")
	if run_f > 0 and _t >= 60 and _t < 60 + run_f:  # a hop whenever a step stops him (the trail's first rise is 24 px)
		var h: Hero = _room.hero
		if h.is_on_floor() and absf(h.velocity.x) < 20.0 and (_t - 60) % 20 == 5:
			Input.action_press(&"jump")
		elif (_t - 60) % 20 == 12:
			Input.action_release(&"jump")
	if run_f > 0 and _t == 60 + run_f:
		Input.action_release(&"move_right")
	if _t >= 60 and (_t - 60) % every == 0:
		_shot("t%05d" % (_t - 60))
	if _t % 60 == 0 and _t >= 60:
		var l: SnowLife = get_tree().get_first_node_in_group(&"snow_life") as SnowLife
		if l != null:
			print("R37E LIFE t=%d hero=(%.0f,%.0f) vx=%.0f floor=%s sub=%s prints=%d/%d moth_srcs=%d crows=%d scattered=%d" % [_t, _room.hero.global_position.x, _room.hero.global_position.y, _room.hero.velocity.x, str(_room.hero.is_on_floor()), l.sub_id(), l.prints.marks.size(), l.prints.stamped, l.moths.sources.size(), l.crows.birds.size(), l.crows.scattered])
		else:
			print("R37E LIFE none")
	if _t >= 60 + run_f + wait_f:
		Input.action_release(&"move_right")
		Input.action_release(&"jump")
		get_tree().quit(0)


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
