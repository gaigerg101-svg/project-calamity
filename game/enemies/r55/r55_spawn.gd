class_name R55Spawn
extends RefCounted
## Run 55 lane N (the lead's stub at step 0, filled by lane N): the ONE placement hook for the new enemy types. Called by R55Overlay.apply only
## while R55Scope.new_enemies() (WORLD > R55 NEW ENEMIES; never the showcase route, never the finale), with this room's entries of
## data/enemies/r55/placements.json: [{"kind": "<enemy id>", "x": 0, "y": 0, "wake": 240}, ...] ([] when the room has none).
## Row OFF = this is never called: Run 54 exactly. A room has an entry only after the lead's look and a real-damage balance run (ANSWERS 7).
##
## The Snow and the Wasteland stream their chunks round the camera, so the floor under a spot far ahead does not exist yet: each entry is a
## small R55Spawn.Pending node that puts the enemy in only when he comes within ARM_PX of the spot (its chunk is loaded by then), with the
## entry's wake range (IchorEnemy.wake_px: it stands until he is that close), and takes it out again while he is farther than DROP_PX (its chunk
## may unload under it); a killed one never comes back in this room.

const ARM_PX: float = 420.0
const DROP_PX: float = 1100.0
static var log: Array[String] = []  ## tests: "<area>/<id>:<kind>" per enemy placed


static func apply(room: Node2D, area: String, id: String, entries: Array) -> void:
	if room == null or not R55Scope.new_enemies():
		return
	for v: Variant in entries:
		if not (v is Dictionary):
			continue
		var e: Dictionary = v as Dictionary
		var kind: StringName = StringName(String(e.get("kind", "")))
		var scene: String = R55Hall.scene(kind)
		if scene == "":
			continue
		var p: Pending = Pending.new()
		p.name = "R55Pending_%s" % String(kind)
		p.kind = kind
		p.scene_path = scene
		p.at = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		p.wake = float(e.get("wake", 240.0))
		p.tag = "%s/%s:%s" % [area, id, kind]
		room.add_child(p)
		log.append(p.tag)


class Pending extends Node2D:
	var kind: StringName = &""
	var scene_path: String = ""
	var at: Vector2 = Vector2.ZERO
	var wake: float = 240.0
	var tag: String = ""
	var foe: IchorEnemy = null
	var killed: bool = false

	func _physics_process(_delta: float) -> void:
		if killed:
			return
		var room: Node = get_parent()
		var hero: Node2D = room.get("hero") as Node2D if room != null else null
		if hero == null or not is_instance_valid(hero):
			return
		if foe != null and not is_instance_valid(foe):
			foe = null
			killed = true  # it died (an enemy frees itself after its death): never back in this room
			return
		if foe != null and foe.dead:
			killed = true
			return
		var d: float = hero.global_position.distance_to(at)
		if foe == null and d <= ARM_PX:
			var e: IchorEnemy = (load(scene_path) as PackedScene).instantiate() as IchorEnemy
			e.position = at
			e.wake_px = wake
			room.add_child(e)
			foe = e
		elif foe != null and d > DROP_PX:
			foe.queue_free()  # its floor may unload: it comes back fresh when he returns
			foe = null
