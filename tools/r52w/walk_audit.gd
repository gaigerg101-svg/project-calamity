extends Node
## Run 52 W: the room audit's launcher. The walkthrough's own launcher (tools/bots/walkthrough.gd, driver = false) plus the room observer on the root:
## the observer outlives every scene change and reads the game per tick (tools/r52w/room_observer.gd -> --audit_out=<file>).
## The walk itself, its arguments (--start --stop_at --joins --join_every --lean --max --dmg --class) and its checks are the lead's walkthrough, unchanged.


func _ready() -> void:
	F2Tunables.persist = false  # the rows below are registered before the walkthrough's own setup turns persistence off
	SnowPass.register_f2()  # the climb out only leads into the Snow with its row registered (the title does it in a BEGIN walk)
	LockTrunk.register_f2()  # a Snow beat never passes the Forest that registers R45 ARENA LOCKS: without it the trail's lock (x 9880-10500) is silently absent
	if OS.get_cmdline_user_args().has("--begin_warm"):  # what BEGIN's start does (Chain.warm_route_art): every kind's art on worker threads, each behind its own R52 ROOMS row
		RoomWarm.warm("forest")
		RoomWarm.warm("snow")
	var o: Node = Node.new()
	o.set_script(load("res://tools/r52w/room_observer.gd"))
	o.name = "RoomObserver"
	get_tree().root.add_child.call_deferred(o)
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)
