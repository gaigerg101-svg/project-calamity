extends Node
## Run 13 lane D: the aura's wisps headless: how many, how long their ribbons are (px). python tools/godot_slot.py --timeout 60 -- --headless --path . res://tools/r13d_aura_probe.tscn

func _ready() -> void:
	F2Tunables.persist = false
	var h: Node2D = Node2D.new()
	h.position = Vector2(200, 200)
	add_child(h)
	var a: Aura = Aura.attach(h, &"storm", 1.0)
	for i: int in 120:
		await get_tree().physics_frame
	var n: int = 0
	var longest: float = 0.0
	var pts: int = 0
	for k: int in Aura.MAX_WISPS:
		if a._kind[k] == 4:
			n += 1
			var r: PackedVector2Array = a._wisp[k]
			pts = maxi(pts, r.size())
			if r.size() > 1:
				longest = maxf(longest, r[0].distance_to(r[r.size() - 1]))
	print("[aura-probe] wisps %d, most points %d, longest ribbon %.1f px, alive %d" % [n, pts, longest, a.alive()])
	get_tree().quit(0)
