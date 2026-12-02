class_name StorySlot
extends Marker2D
## Run 37 W: an invisible marker where a story beat goes later (docs/goal37/STORY_SLOTS.md). Data only: no text, no draw, no trigger.
## Group "story_slot"; `slot_id` is SL0..SL6; the room lists them (SnowRoom.slots) and the lead copies the built positions into the report.

@export var slot_id: String = ""


func _ready() -> void:
	add_to_group(&"story_slot")
	visible = false
