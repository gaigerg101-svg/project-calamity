extends Node
## Run 58 F: the BEGIN walk (tools/bots/walkthrough.gd, BY PATH: never a copy) with the story lines at TalkSpeed AUTO: each line whole at
## once and gone 0.4 s later, as a player who presses through every line (Jump twice) meets them. Test mode on for that alone (TalkSpeed
## only acts in test mode). The walk's own arguments after `--` (python tools/r58f/walk_talk.py ...).

func _ready() -> void:
	Loadout.test_mode = true
	TalkSpeed.mode = &"auto"
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)
