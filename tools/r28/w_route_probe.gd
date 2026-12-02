extends Node
## Run 28 W: the Forest's end of the route, walked for real: ForestRoute.enter -> the Forest (its bot seam) -> the far edge -> (with
## F2 BOSSES > R28 FOREST BOSS on) lane B's Sapheart arena (its bot seam) -> ForestRoute.to_card -> the Cairnspire card -> the title
## (outside a chain). God mode, DAMAGE x10 (the walk's rule). Each tick calls WalkForest.tick like the walkthrough does. Logs every scene
## change with its time and the worst frame; prints "R28W ROUTE ..." and quits at the title or after MAX_S.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/w_route_probe.tscn -- [--boss=1]

const MAX_S: float = 150.0

var boss: bool = false
var t: int = 0
var scenes: Array[String] = []
var last_path: String = ""
var worst: float = 0.0
var worst_at: String = ""
var last_us: int = 0
var done: bool = false


func _ready() -> void:
	if name != "RouteDriver":  # the scene the probe starts in is freed by the first scene change: the driver lives on the root
		var d: Node = (load("res://tools/r28/w_route_probe.gd") as GDScript).new() as Node
		d.name = "RouteDriver"
		get_tree().root.add_child.call_deferred(d)
		set_process(false)
		set_physics_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	boss = OS.get_cmdline_user_args().has("--boss=1")
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	F2Tunables.set_value(&"r28_forest_boss", boss)
	ForestRoute.warm()
	for i: int in 120:
		await get_tree().process_frame
	ForestRoute.enter(get_tree())
	last_us = Time.get_ticks_usec()


func _process(_d: float) -> void:
	if done:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - last_us) / 1000.0
	last_us = now
	var sc: Node = get_tree().current_scene
	var path: String = sc.scene_file_path if sc != null else ""
	if ms > worst and t > 5:
		worst = ms
		worst_at = path.get_file()
	if path != last_path:
		scenes.append("%.1fs %s" % [float(t) / 60.0, path.get_file()])
		last_path = path


func _physics_process(_d: float) -> void:
	if done:
		return
	t += 1
	var sc: Node = get_tree().current_scene
	if sc != null:
		WalkForest.tick(self, sc)
	if (sc != null and sc.scene_file_path.ends_with("title.tscn")) or float(t) / 60.0 > MAX_S:
		done = true
		print("R28W ROUTE boss=%s reached_title=%s seconds=%.1f worst=%.0f ms (%s) scenes=%s" % [str(boss), str(sc != null and sc.scene_file_path.ends_with("title.tscn")),
			float(t) / 60.0, worst, worst_at, str(scenes)])
		get_tree().quit(0)
