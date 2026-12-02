extends Node
## Run 06 lane C proof scene: the grimoire skill screen over the combat lab, driven by a script of steps (no tape). Each STILL line says which
## movie frame is a good still. Run through the capture lock:
##   python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --who C -- python tools/godot_slot.py --timeout 150 -- --path . --write-movie <dir>/f.png --fixed-fps 60 --resolution 640x360 --windowed --audio-driver Dummy res://tools/r6c_tree_proof.tscn
## Steps are [tick, command, argument]. Commands: open, page, select, take, test, tier, still, quit.

const LAB: String = "res://rooms/combat/combat_lab.tscn"

var _tick: int = 0
var _hero: Hero
var _screen: SkillTreeScreen
var _steps: Array = [
	[10, "open", ""],
	[40, "still", "sword_t1"],
	[44, "select", "tier:2"],
	[64, "still", "sword_t1_hover_tier2"],
	[66, "take", ""],
	[68, "take", ""],
	[70, "select", "tier:3"],
	[71, "take", ""],
	[72, "select", "tier:4:b"],
	[96, "still", "sword_fork_hover_ember"],
	[98, "take", ""],
	[100, "select", "tier:5:b"],
	[101, "take", ""],
	[102, "select", "tier:5:a"],
	[126, "still", "sword_other_path"],
	[128, "select", "alt:spin_slash"],
	[150, "still", "sword_alt_spin"],
	[152, "page", "arcanum"],
	[154, "select", "tier:4:b"],
	[178, "still", "magic_fork_hover_starfall"],
	[180, "select", "alt:rune_pillar"],
	[200, "still", "magic_alt_rune"],
	[202, "page", "movement"],
	[216, "still", "movement"],
	[218, "page", "accessories"],
	[232, "still", "gear"],
	[234, "test", "on"],
	[236, "page", "ferrum"],
	[238, "tier", "6"],
	[240, "select", "tier:7:b"],
	[266, "still", "sword_test_mode"],
	[268, "page", "sagitta"],
	[270, "select", "tier:4:a"],
	[296, "still", "bow_fork_hover_frost"],
	[298, "page", "umbra"],
	[300, "select", "alt:life_steal"],
	[326, "still", "daggers_alt_life_steal"],
	[328, "page", "movement"],
	[330, "select", "skill:grapple"],
	[356, "still", "movement_grapple_hover"],
	[358, "close", ""],
	[362, "esc_settings", ""],
	[390, "still", "esc_settings_test_mode"],
	[392, "quit", ""],
]
var _next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the screen pauses the game: the script of steps must keep running
	Loadout.persist = false
	Loadout.reset_to_defaults()
	WeaponTiers.clear_forced()
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	add_child(lab)
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROOF lab up, heroes: ", get_tree().get_nodes_in_group(&"hero").size())
	_hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if _hero == null:
		push_error("proof: no hero")
		get_tree().quit(1)
		return
	for c: Node in _hero.get_children():
		if c is SkillTreeScreen:
			_screen = c as SkillTreeScreen
	if _screen == null:
		_screen = SkillTreeScreen.attach(_hero)
	SkillTree.reset()
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	if OS.get_cmdline_user_args().has("--previews"):
		_steps = _preview_steps()


## `-- --previews`: every tier and every right-click move of the four weapons, each hovered for 10 ticks and stilled (the preview window of each, to be cropped).
func _preview_steps() -> Array:
	var out: Array = [[10, "open", ""]]
	var t: int = 14
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta", &"umbra"]:
		out.append([t, "page", String(w)])
		t += 2
		for n: Dictionary in TreePages.nodes(w):
			if n["kind"] in [&"tier", &"alt"]:
				out.append([t, "select", String(n["id"])])
				out.append([t + 10, "still", "pv_%s_%s" % [w, String(n["id"]).replace(":", "-")]])
				t += 14
	out.append([t + 2, "quit", ""])
	return out


func _physics_process(_delta: float) -> void:
	if _screen == null:
		return
	_tick += 1
	while _next < _steps.size() and int((_steps[_next] as Array)[0]) <= _tick:
		var st: Array = _steps[_next]
		_next += 1
		var arg: String = str(st[2])
		match str(st[1]):
			"open":
				_screen.open()
			"page":
				_screen.set_page(StringName(arg))
			"select":
				_screen.select(StringName(arg))
			"take":
				print("PROOF take -> ", _screen.take())
			"test":
				Loadout.set_value("test_mode", arg == "on")
			"tier":
				TreePages.set_tier(_screen.page, int(arg))
				_screen._shown_tier = -1
				_screen._refresh()
			"close":
				_screen.close()
			"esc_settings":
				var menu: Control = get_tree().root.find_child("PlaytestMenu", true, false) as Control
				menu.call("set_pause_open", true)
				var pm: PauseMenu = menu.get("pause_menu") as PauseMenu
				pm.call("_go", &"settings")
				pm.row_index = pm.rows().size() - 2
				pm.queue_redraw()
			"still":
				print("PROOF_STILL %s tick=%d frame=%d" % [arg, _tick, Engine.get_frames_drawn()])
			"quit":
				get_tree().quit()
