extends Node
## Run 06 lane B proof scene: the combat lab (floor, lit greybox), and on the 4th dash (the Ram look in the capture cycle) a steel wall stands 70 px ahead of him
## so the wall crack has a wall to crack. capture.py --scene res://tools/r6b_dash_proof.tscn --tape tests/tapes/r6/dash_modes.json --extra "--dash_cycle"
## `--dash_cycle` (DashLook) shows dash, blink, hook, ram, ember on the 1st to 5th dash and then again.

const LAB: String = "res://rooms/combat/combat_lab.tscn"

var _dashes: int = 0


func _ready() -> void:
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	add_child(lab)
	Events.hero_rolled.connect(_on_dash)


func _on_dash(pos: Vector2, facing: int) -> void:
	_dashes += 1
	if _dashes % 5 != 4:
		return
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "ProofWall"
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(20.0, 160.0)
	cs.shape = rs
	body.add_child(cs)
	var vis: ColorRect = ColorRect.new()
	vis.color = Color("4a4166")
	vis.size = Vector2(20.0, 160.0)
	vis.position = Vector2(-10.0, -80.0)
	body.add_child(vis)
	var top: ColorRect = ColorRect.new()
	top.color = Color("766c98")
	top.size = Vector2(20.0, 2.0)
	top.position = Vector2(-10.0, -80.0)
	body.add_child(top)
	add_child(body)
	body.global_position = Vector2(pos.x + float(facing) * 78.0, pos.y - 80.0)
