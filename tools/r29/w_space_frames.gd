extends "res://tools/r28/w_space_frames.gd"
## Run 29 W: Run 28's story-space frames (the hero at the left / middle / right / door stops, Run 26 frames.json) with F2 WORLD >
## R29 FOREST + ROAD PROPS set by --props=1|0 first, so the road's recoloured props and the redrawn bridge can be judged beside Run 28's.


func _ready() -> void:
	F2Tunables.persist = false
	ShowcaseRoute.register_f2()
	F2Tunables.set_value(ShowcaseRoute.PROPS_ROW, "--props=1" in OS.get_cmdline_user_args())
	super()
