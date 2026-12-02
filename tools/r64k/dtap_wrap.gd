extends Node
## Run 64 K (P6): Run 62's corrected-hop probe (tools/r62b/dtap_probe.gd, used BY PATH, never copied) with FEEL > R64 POLISH pinned, so the cost of
## the double-tap's return is read on the same 20 person-paced hops Run 62 read (20 of 20 dashed at 16 ticks, a turning press counting).
##   --polish=on|off   FEEL > R64 POLISH (on: the tight double-tap: 10 ticks, same direction, no turning press, no jump in the last 6 ticks)
##   --window=<ticks> --guard=<ticks>   the rule's numbers (default: R64KDash's 10 / 6)
## Every other argument goes to the Run 62 probe (--mode=air|ground --n=20 --seed=1 --gg=<abs copy> --cap=<abs dir>).
##   python tools/godot_slot.py --timeout 300 -- --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/r64k/dtap_wrap.tscn -- --polish=on --mode=air
## Prints "R64K DTAP CONFIG ..." and the probe's own "R62B DTAP ..." lines.


func _ready() -> void:
	var polish: bool = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--polish="):
			polish = a.substr(9) == "on"
		elif a.begins_with("--window="):
			R64KDash.window_override = int(a.substr(9))
		elif a.begins_with("--guard="):
			R64KDash.jump_guard_override = int(a.substr(8))
	R64Scope.register_f2()
	F2Tunables.set_value(R64Scope.ROW_POLISH, polish)
	R64KDash.force_setting = 1  # the player's SETTINGS > DOUBLE-TAP DASH at its default (ON)
	print("R64K DTAP CONFIG polish=%s window=%d guard=%d setting=%s" % [str(polish), R64KDash.window(), R64KDash.jump_guard(), str(R64KDash.setting())])
	var probe: Node = (load("res://tools/r62b/dtap_probe.gd") as GDScript).new() as Node
	add_child(probe)
