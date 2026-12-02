extends "res://tools/r29/w_strip.gd"
## Run 30 lead: Run 29 W's Forest strip + every static collider (world space) in colliders.json beside frames.json, for
## `python tools/r30/checks30.py overlay|floating <dir>`. Same args as tools/r29/w_strip.gd.

var _acc: Dictionary = {}


func _physics_process(d: float) -> void:
	super(d)
	if not done:
		ColliderDump.collect(get_tree().root, _acc)


func _finish() -> void:
	ColliderDump.collect(get_tree().root, _acc)
	ColliderDump.write(out, _acc)
	super()
