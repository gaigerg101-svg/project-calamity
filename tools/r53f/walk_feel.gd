extends Node
## Run 53 lane F: the R52 room audit's launcher (tools/r52w/walk_audit.gd, by path: the same observer and the lead's walkthrough, unchanged) plus
## lane F's per-tick feel log (tools/r53f/feel_log.gd: the camera every tick, hits, knockback, hurts, landings; --feel_out=, --feel_pics=).


func _ready() -> void:
	F2Tunables.persist = false
	SnowPass.register_f2()
	LockTrunk.register_f2()
	var o: Node = Node.new()
	o.set_script(load("res://tools/r52w/room_observer.gd"))
	o.name = "RoomObserver"
	get_tree().root.add_child.call_deferred(o)
	var f: Node = Node.new()
	f.set_script(load("res://tools/r53f/feel_log.gd"))
	f.name = "FeelLog"
	get_tree().root.add_child.call_deferred(f)
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)
