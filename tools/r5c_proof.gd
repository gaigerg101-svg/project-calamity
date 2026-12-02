extends Node
## Run 05 lane C proof scene: the combat lab with two extra straw dummies, so one tape can show the weaving bolts, the missiles and the chain.
## capture.py --scene res://tools/r5c_proof.tscn --tape tests/tapes/r5/c2_proj.json ...

const LAB: String = "res://rooms/combat/combat_lab.tscn"


func _ready() -> void:
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	add_child(lab)
	await get_tree().physics_frame
	var specs: Array = Bridge.tape.get("extra_straw", []) as Array
	for i: int in specs.size():
		var xy: Array = specs[i] as Array
		var s: StrawDummy = StrawDummy.new()
		s.name = "Extra%d" % i
		lab.add_child(s)
		s.global_position = Vector2(float(xy[0]), float(xy[1]))
		s.health.max_hp = 99999
		s.health.hp = s.health.max_hp
	_picks = Bridge.tape.get("paths", []) as Array


## Tape key "paths": [[frame, "ferrum", "a"], ...] = from that frame the weapon follows that path (UpgradePaths.pick), so one tape can run several
## paths one after the other. The tier comes from the tape's own "tiers" key (WeaponTiers). tools/paths/capture_paths.py writes these tapes.
var _picks: Array = []
var _next_pick: int = 0


func _physics_process(_delta: float) -> void:
	if not Bridge.playing:
		return
	while _next_pick < _picks.size() and Bridge.frame >= int((_picks[_next_pick] as Array)[0]):
		var st: Array = _picks[_next_pick] as Array
		UpgradePaths.pick(StringName(String(st[1])), StringName(String(st[2])))
		_next_pick += 1
