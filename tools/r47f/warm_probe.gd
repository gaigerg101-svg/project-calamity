extends Node
## Run 47 lane F: what the pre-read of the extension's sheets saves. Windowed (a real renderer): times the first-use read-back of each extension sheet (the work
## DrawnOverlap and DesireFinale.body_span did in the middle of a fight, Run 26 L: 41-47 ms for r15's sheet), then times the warm itself and checks the caches.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r47f/warm_probe.tscn -- --f2.r47f_fluid_hall=on --f2.r47f_fluid_cloister=on --f2.r47f_fluid_fall=on


func _ready() -> void:
	DesireVisual.r47_warm = false
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()
	var res: Array[String] = []
	if DesireVisual.x_phases.is_empty():
		print("WARM_PROBE no extension merged (rows OFF or no sheet)")
		get_tree().quit()
		return
	for k: String in ["body", "flash"]:
		var t: Texture2D = DesireVisual._x_tex[k] as Texture2D
		var t0: int = Time.get_ticks_usec()
		var im: Image = t.get_image()
		var cold: float = float(Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		var im2: Image = im.duplicate() as Image
		if im2.is_compressed():
			im2.decompress()
		var dup: float = float(Time.get_ticks_usec() - t0) / 1000.0
		res.append("%s %dx%d: get_image %.1f ms + duplicate/decompress %.1f ms" % [k, im.get_width(), im.get_height(), cold, dup])
	var r15: Texture2D = DesireVisual._body_tex
	var t1: int = Time.get_ticks_usec()
	var im15: Image = r15.get_image()
	res.append("r15 body %dx%d: get_image %.1f ms (what Run 26 L pre-read)" % [im15.get_width(), im15.get_height(), float(Time.get_ticks_usec() - t1) / 1000.0])
	DesireVisual.r47_warm = true
	var t2: int = Time.get_ticks_usec()
	DesireVisual._x_warm(DesireVisual._x_tex["body"] as Texture2D)
	DesireVisual._x_warm(DesireVisual._x_tex["flash"] as Texture2D)
	var warm: float = float(Time.get_ticks_usec() - t2) / 1000.0
	var cached: bool = DrawnOverlap._img_cache.has((DesireVisual._x_tex["body"] as Texture2D).get_rid()) and DesireFinale._span_img.has((DesireVisual._x_tex["flash"] as Texture2D).get_rid().get_id())
	print("WARM_PROBE phases ", DesireVisual.x_phases, " | ", " | ".join(res), " | warm both sheets %.1f ms, caches filled %s" % [warm, str(cached)])
	get_tree().quit()
