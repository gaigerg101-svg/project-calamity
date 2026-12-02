extends Node
## Run 28 F: quit while Desire's outline-flash thread runs (Chain.warm_desire_start); exit 0 and no crash = the wait at quit held.
##   python tools/godot_slot.py --timeout 60 -- --path . --windowed res://tools/r28/f_desire_quit.tscn

var _f: int = 0


func _process(_d: float) -> void:
	_f += 1
	if _f == 2:
		Chain.warm_desire_start()
		print("R28F DESIRE TASK ", Chain._desire_task)
	if _f == 6:
		print("R28F QUIT running=", Chain._desire_task >= 0 and not WorkerThreadPool.is_task_completed(Chain._desire_task))
		get_tree().quit(0)
