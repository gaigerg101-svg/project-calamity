class_name WastelandJump
extends RefCounted
## Run 41 B: JUMP TO for the rebuilt Wasteland (data/test/jumps.json rows of kind "wasteland": {x, y, kit}). JumpTo.go calls WastelandJump.go (one line there); the rest is here:
## a fresh BEGIN with the beat's kit, the place's scene, him put at (x, y) through WastelandRoom.entry (the seam the Rib Gate's hand-over uses).


static func go(tree: SceneTree, b: Dictionary) -> void:
	JumpTo._begin(tree, b, true)
	Chain.where = &"forest"
	Chain.grant(&"grapple")  # the chain's own step: JumpTo.give_kit only owns the key; the hook shrine (S2) records the step, a JUMP TO past it has to as well (the swing rooms need it)
	var hard: bool = not b.has("scene") and b.has("x44") and WastelandRoom.hard_on()  # Run 44 D: with R44 HARD WASTELAND ON a place41 beat lands at its place44 spot (x44, y44)
	WastelandRoom.entry = Vector2(float(b.get("x44" if hard else "x", 96.0)), float(b.get("y44" if hard else "y", 320.0)))
	WastelandRoom.killed.clear()
	JumpTo._change(tree, String(b.get("scene", WastelandRoom.PLACE44_SCENE if hard else WastelandRoom.PLACE_SCENE)))  # Run 42 A: the Eye's arena beats name their scene
