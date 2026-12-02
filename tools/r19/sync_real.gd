extends Node
## Run 19 lane C: the beat sync on the REAL audio clock (the B1 numbers critic). Windowed, with the real audio driver (no Dummy): the
## conductor plays GG's Desire theme through a BEGIN run's music in order (the entrance and its reveal, phase 1, the late stage, the
## transformation's cut and slam, phase 2, the edge, phase 3, the ride into the choice, the kill's impact), and 40 beat-held releases
## (each waits Music.ticks_to_next_beat() frames, then notes itself). Every beat signal, jump, cut, cue and release is logged with the
## audible song position (playback + since last mix - output latency), its nearest beat and the error:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed res://tools/r19/sync_real.tscn
## Writes proofs/r19/music/sync_log.json and prints the summary.

var _wait: int = -1


func _ready() -> void:
	F2Tunables.persist = false
	await get_tree().process_frame
	Music.reset_for_test()
	Music.load_maps()
	var owner_node: Node = Node.new()
	owner_node.add_to_group(Music.OWNER_GROUP)
	add_child(owner_node)
	var plan: Array = [["entrance", 16.0], ["p1_late", 8.0], ["transform", 2.0], ["!window_break", 3.0], ["!transform_slam", 8.0],
		["edge", 5.0], ["p3", 10.0], ["ride", 8.0], ["choice", 3.0], ["!final_impact", 4.0]]
	for step: Array in plan:
		var what: String = step[0]
		if what.begins_with("!"):
			Music.cue(StringName(what.substr(1)))
		else:
			Music.play_section(StringName(what))
		var t_end: float = float(Time.get_ticks_msec()) + float(step[1]) * 1000.0
		while float(Time.get_ticks_msec()) < t_end:
			await _release()
	var rep: Dictionary = Music.sync_report()
	Music.write_sync_log(ProjectSettings.globalize_path("res://proofs/r19/music/sync_log.json"))
	print("R19C sync real: %s" % JSON.stringify(rep))
	print("R19C sync real: audible clock = %s, output latency %.1f ms" % [str(not Music.virtual_clock and DisplayServer.get_name() != "headless"), AudioServer.get_output_latency() * 1000.0])
	get_tree().quit(0)


## A beat-held release, the way lane A's volleys wait: ticks_to_next_beat() frames, then it fires (noted with the audible position).
func _release() -> void:
	var n: int = Music.ticks_to_next_beat()
	for i: int in n:
		await get_tree().process_frame
	Music.sync_note("release", "beat-held")
	for i: int in 20:
		await get_tree().process_frame
