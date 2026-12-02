class_name TalkKey
extends RefCounted
## Run 59 F (N13; GG 30 Nov 18:20: "space should not be what presses through dialouge becaus ethen uou just jump"): with STORY > R59 TALK
## KEY (R59Scope.talk_key()) words on screen move on with the interact key AS BOUND (Q today; E is the grapple and never does) or Enter
## (ui_accept without what jump also is: Space and the pad's A are both ui_accept and jump). Space (jump) and attack do nothing to a line.
## The scenes' hold-to-skip (SkipHold) is on the same keys; Esc stays a skip key. OFF: Run 58 exactly (jump, attack_a and interact move a
## line on; the hold is on jump and Esc).
##   TalkKey.on()  TalkKey.just_pressed()  TalkKey.down()  TalkKey.action()

## The row (one place; every hunk asks this or R59Scope.talk_key()).
static func on() -> bool:
	return R59Scope.talk_key()


## The action whose key the caps draw: interact with the row ON, jump OFF (Run 58's cap).
static func action() -> StringName:
	return &"interact" if on() else &"jump"


## A press that moves a line on, this physics tick (the row ON).
static func just_pressed() -> bool:
	if InputMap.has_action(&"interact") and Input.is_action_just_pressed(&"interact"):
		return true
	return _enter_just()


## The talk keys held (the hold-to-skip; the row ON).
static func down() -> bool:
	if InputMap.has_action(&"interact") and Input.is_action_pressed(&"interact"):
		return true
	return InputMap.has_action(&"ui_accept") and Input.is_action_pressed(&"ui_accept") and not _jump_down()


static func _enter_just() -> bool:
	return InputMap.has_action(&"ui_accept") and Input.is_action_just_pressed(&"ui_accept") and not _jump_down()


static func _jump_down() -> bool:
	return InputMap.has_action(&"jump") and Input.is_action_pressed(&"jump")


## Run 59 F (critic 8): the press that moves a line on is the line's. While a line is up, and for AFTER_F ticks after one closes, the
## world's readers of interact (the hero's InputSampler: doors, talk, beat triggers, the flask; the yard's TOUCH lesson asks this too) see
## no press. Row OFF: never blocked (Run 58).
const AFTER_F: int = 6
static var line_closed_frame: int = -1000


static func world_blocked() -> bool:
	if not on():
		return false
	return StoryLines.busy() or Engine.get_physics_frames() - line_closed_frame <= AFTER_F
