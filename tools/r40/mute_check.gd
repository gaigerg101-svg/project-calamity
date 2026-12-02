extends SceneTree
func _initialize() -> void:
	await process_frame
	await process_frame
	var out: Array[String] = []
	for b: int in AudioServer.bus_count:
		out.append("%s muted=%s" % [AudioServer.get_bus_name(b), AudioServer.is_bus_mute(b)])
	print("MUTECHECK ", ", ".join(out))
	quit()
