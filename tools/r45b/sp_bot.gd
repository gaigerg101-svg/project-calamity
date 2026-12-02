extends "res://tools/r36/b_bot.gd"
## Run 45 lane B: the Run 36 serpent bot (reused BY PATH) taught the root lance: a person reads the crimson path and steps off the line (the seeds' landing glows it already reads).


## Step off a glow, and off the line of a lance in flight (or still showing its path).
func _dodge_globs() -> void:
	var hx: float = hero.global_position.x
	for n: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
		if n is RimefangHazards.Lance:
			var lc: RimefangHazards.Lance = n as RimefangHazards.Lance
			if absf(lc.vel.y) > 0.05:
				var tt: float = (hero.global_position.y - 20.0 - lc._pos.y) / lc.vel.y
				if tt > 0.0 and tt < 90.0:
					var xa: float = lc._pos.x + lc.vel.x * tt
					if absf(xa - hx) < 46.0:
						_press(&"move_right" if hx >= xa else &"move_left", 6)
						return
	super._dodge_globs()
