extends "res://tools/r25/a_live_big.gd"
## Run 25 lane A (item 2 deliverable): the flash probe. Every tick of a big moment (the bow at a shrine, the Anchor Greaves and the Storm
## Choker at an altar, the shipping look: F2 FX > R25 BIG MOMENTS ON) in a real Trials room, windowed: the screen's mean luminance (Rec. 709,
## sRGB). FAIL when it rises more than 25 % inside 3 ticks (a dim is a fall, never a rise; its return must be stepped). No stills.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/a_flash_probe.tscn -- --out=<dir> [--room=0]
## Prints "R25A FLASH PROBE PASS|FAIL" and writes <out>/flash_probe.json.


func _fight() -> void:
	save_stills = false
	looks = [String(BigMoment.style)]  # the shipping look
	await super._fight()
