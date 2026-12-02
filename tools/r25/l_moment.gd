extends "res://tools/r25/a_live_big.gd"
## Run 25 lane L: lane A's live big-moment capture (tools/r25/a_live_big.gd) in a CHAIN room (the Chapel is chain-only), with lane L's room
## lights on: the lead's check of the burst light, the dim and the hero in a lit room. Same arguments as a_live_big, plus the chain.
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/l_moment.tscn -- --out=<dir> --room=4 --lights=1 --looks=K,B --kinds=boots,accessory


func _ready() -> void:
	Trials.chain = true
	Chain.chain_path = "user://tests/l_moment_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	await super._ready()


## --trace=1: every rendered frame's mean luminance (the frame shrunk to 32 x 18) beside RoomLights.cur_k, to find what rises.
var _trace: bool = false
var _tf: int = 0


func _process(_d: float) -> void:
	if not _trace:
		_trace = OS.get_cmdline_user_args().has("--trace=1")
		if not _trace:
			return
	_tf += 1
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var s: float = 0.0
	for y: int in 18:
		for x: int in 32:
			var c: Color = img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	var rl: RoomLights = RoomLights.of(get_tree())
	var cur: Variant = BigMoment.current
	print("L TRACE f=%d lum=%.4f k=%.3f moment=%s t=%s" % [_tf, s / 576.0, rl.cur_k if rl != null else -1.0, str(cur != null), str((cur as Object).get(&"t")) if cur != null else "-"])
