class_name DeepForest
extends RefCounted
## Run 31 F (GG notes 16, 17: "it should feel long", "more rooms and things to do before the first boss"): the Deep Forest, the new rooms
## between the Forest's far edge and the Sapheart (rooms/forest/deep.tscn + deep.json, chunks d<N>; designs in docs/goal31/ITER_F.md).
## F2 WORLD > R31 DEEP FOREST (ON): the Forest's edge walks into the Deep, the Deep's edge goes on as the Forest's did (the Sapheart, or
## the card). OFF = Run 30 (the Forest's edge -> the Sapheart).

const ROW: StringName = &"r31_deep_forest"
const SCENE: String = "res://rooms/forest/deep.tscn"
const DATA_PATH: String = "res://rooms/forest/deep.json"


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R31 DEEP FOREST", "ON (Run 31 F, GG notes 16 + 17): past the Forest's far edge, the Deep Forest's new rooms (the glowcap hollow, the flooded stretch with its log, ...) before the Sapheart. OFF: Run 30 (the Forest's edge -> the Sapheart)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true) and ResourceLoader.exists(SCENE)


## The Forest's far edge (called by ForestRoom for the main layout only).
static func enter(tree: SceneTree) -> void:
	ForestRoute.log.append("deep")
	ForestRoute._go(tree, SCENE)
