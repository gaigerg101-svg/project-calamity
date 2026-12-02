extends Node
## Run 52 W: what the Cairnspire card costs the frame it appears in, cold and with JoinInk.warm'd beforehand (the lead's polish item: forest:card 569 ms).
##   python tools/godot_slot.py --timeout 100 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r52w/card_probe.tscn -- [--warm=1]
var runner: bool = false
var t: int = 0
var warm: bool = false
var last_us: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	if not runner:  # the launcher: the logic lives on the root so the scene change does not free it
		var n: Node = Node.new()
		n.set_script(get_script())
		n.set(&"runner", true)
		get_tree().root.add_child.call_deferred(n)
		return
	for a: String in OS.get_cmdline_user_args():
		if a == "--warm=1":
			warm = true
	if warm:
		JoinInk.warm(target())
		if target() == ForestRoute.CARD_SCENE:
			JoinInk.warm("res://art/story/cairnspire_card.png")


func target() -> String:
	return String(Showcase.SCENES[&"finale"]) if OS.get_cmdline_user_args().has("--target=finale") else ForestRoute.CARD_SCENE


func _physics_process(_d: float) -> void:
	if not runner:
		return
	t += 1
	var now: int = Time.get_ticks_usec()
	if t == 180:
		print("CARDPROBE warm=%s: changing scene" % warm)
		last_us = now
		get_tree().change_scene_to_file.call_deferred(target())
	elif t > 180 and t < 230:
		print("CARDPROBE tick %d frame %.1f ms" % [t - 180, float(now - last_us) / 1000.0])
		last_us = now
	elif t >= 230:
		get_tree().quit()
