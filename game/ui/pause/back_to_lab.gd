class_name BackToLab
extends RefCounted
## Run 16 lane D (GG, 11-12 Nov: "a Back to Lab button in the normal pause menu, because some rooms (boss rooms) have no door out").
## Esc > BACK TO LAB: from any room (a boss room, each phase of the finale, the opening fall, the showcase chain) straight to the lab hub, safely:
## the beat in hand is ended (no letterbox, zoom, slow or time stop left behind), the showcase chain and the finale's checkpoint are forgotten, the
## shot pool is emptied, and the lab loads from its start with a new hero (full health, full mana). Nothing is saved or changed in his gear.

const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"

static var count: int = 0  ## times it ran (tests)
static var last_from: String = ""  ## the scene he left (tests, the log)


static func go(tree: SceneTree) -> void:
	if tree == null:
		return
	count += 1
	last_from = tree.current_scene.scene_file_path if tree.current_scene != null else ""
	clear_state(tree)
	print("[back-to-lab] from %s" % last_from)
	tree.change_scene_to_file.call_deferred(LAB_SCENE)


## Everything that outlives a room, put back: time, the beat in hand, the showcase chain, the finale's checkpoint, the shot pool, held keys.
static func clear_state(tree: SceneTree) -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	Beats.clear()  # the beat in hand lands (its marks run), the bars and the zoom go, the sound dip ends
	Showcase.stop()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Projectile.clear_pool()
	GameState.door_arrival = &""  # the lab's own start, not a door
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple"]:
		if InputMap.has_action(a):
			Input.action_release(a)
