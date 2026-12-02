extends Node
## Run 61 lane B (GG live 13:36, the ring snap): a person-paced strip of ONE sloppy swing on a Snow ring. JUMP TO snow_shrine (the S2 hook shrine,
## the grapple owned: R61 ROUTE ON gives it with the Rot Serpent), the hero on the altar, the cursor put ~40 px off the shrine's ring (down-right
## of it), E pressed once; 1x stills every 3 ticks for 1.6 s (sRGB, as the walk grabs them) into --out. Prints "R61B SNAP {...}" (snapped, hooked).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r61b/snap_strip.tscn -- --out=<dir> --f2.r61_feel=on --f2.r61_route=on

var driver: bool = false
var out_dir: String = ""
var _t: int = 0
var _phase: int = 0
var _hero: Hero = null
var _ring: Node2D = null
var _shots: int = 0
var _snap0: int = 0


func _ready() -> void:
	if not driver:
		var d: Node = Node.new()
		d.set_script(load("res://tools/r61b/snap_strip.gd"))
		d.set(&"driver", true)
		d.name = "SnapStrip"
		get_tree().root.add_child.call_deferred(d)
		return
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r61/b/snap_strip")
	DirAccess.make_dir_recursive_absolute(out_dir)
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	SnowRoom.spawn_on = false
	await get_tree().process_frame
	JumpTo.go(get_tree(), "snow_shrine")


func _physics_process(_d: float) -> void:
	_t += 1
	if _t > 60 * 40:
		print("R61B SNAP TIMEOUT")
		get_tree().quit(1)
		return
	match _phase:
		0:
			_hero = get_tree().get_first_node_in_group(&"hero") as Hero
			var shrine: Node2D = get_tree().get_first_node_in_group(&"snow_shrine") as Node2D
			if _hero == null or shrine == null or not _hero.is_inside_tree() or _t < 90:
				return
			_ring = shrine.get(&"ring") as Node2D
			_hero.global_position = shrine.global_position + Vector2(-10.0, -2.0)
			_hero.velocity = Vector2.ZERO
			_phase = 1
			_t = 0
		1:
			if _t == 40:  # settled on the walk line
				_snap0 = R61BFeel.snaps
				_hero.grapple.aim_point = _ring.global_position + Vector2(34.0, 22.0)  # a person's sloppy point: about 40 px off, down-right
				Input.action_press(&"grapple")
			if _t == 44:
				Input.action_release(&"grapple")
			if _t >= 36 and (_t - 36) % 3 == 0 and _shots < 32:
				_grab()
			if _t >= 36 + 96:
				_hero.grapple.aim_point = null
				var hooked: bool = _hero.grapple.anchor_node == _ring
				print("R61B SNAP %s" % JSON.stringify({"snapped": R61BFeel.snaps - _snap0, "hooked_the_ring": hooked, "ring": [roundi(_ring.global_position.x), roundi(_ring.global_position.y)],
					"cursor_off_px": snappedf(Vector2(34.0, 22.0).length(), 0.1), "feel": R61Scope.feel(), "shots": _shots, "out": out_dir}))
				get_tree().quit(0)


func _grab() -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join("%03d.png" % _shots))
	_shots += 1
