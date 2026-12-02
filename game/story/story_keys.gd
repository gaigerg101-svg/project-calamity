class_name StoryKeyPrompt
extends OpeningKeyPrompt
## Run 28 O: the R28 spar's lessons as the opening's drawn key caps (OpeningKeyPrompt draws them; its lesson table is the finale's and
## stays as it is). MOVE, JUMP, COMBO (punch, punch, kick), AIR ATTACK (jump, then attack). No parry and no gold on this route.

## lesson id -> [actions shown as caps, the one word under them]
const R28_LESSONS: Dictionary = {
	"jump": [[&"jump"], "JUMP"],
	"hold_jump": [[&"jump"], "HOLD JUMP"],  # Run 31 S: the yard's hay wall
	"combo": [[&"attack_a"], "COMBO"],
	"air_attack": [[&"jump", &"attack_a"], "AIR ATTACK"],
}


func show_lesson(id: String) -> void:
	super("drift" if id == "move" else id)  # the opening's MOVE cap with its arrows


## The R28 lessons first (OFF = exactly Run 33), the hint table's while R34 SHORT HINTS is ON, the opening's table for the rest.
func _spec(id: String) -> Array:
	if HintTable.on() and HintTable.has_cap(id):
		return super(id)
	if R28_LESSONS.has(id):
		return R28_LESSONS[id] as Array
	return super(id)
