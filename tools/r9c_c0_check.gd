extends Node
## Run 09 C0 check (audit V14): in the combat lab every dummy draws before (behind) the hero, and only one "N HITS" label is
## visible after two dummies both have a combo. Prints PASS/FAIL lines. Run: python tools/godot_slot.py --timeout 180 -- --headless --path . res://tools/r9c_c0_check.tscn


func _ready() -> void:
	var ps: PackedScene = load("res://rooms/combat/combat_lab.tscn") as PackedScene
	var room: Node = ps.instantiate()
	add_child(room)
	for i: int in 3:
		await get_tree().process_frame
	var hero: Node = null
	var dummies: Array[StrawDummy] = []
	for c: Node in room.get_children():
		if c is Hero:
			hero = c
		elif c is StrawDummy:
			dummies.append(c as StrawDummy)
	var ok: bool = hero != null and dummies.size() >= 2
	for d: StrawDummy in dummies:
		var behind: bool = d.get_index() < hero.get_index()
		print("C0 draw order: %s index %d, hero index %d -> %s" % [d.name, d.get_index(), hero.get_index(), "behind" if behind else "IN FRONT"])
		ok = ok and behind
	for d: StrawDummy in dummies:
		d.combo = 3
		d._show_combo()
	var shown: int = 0
	for d: StrawDummy in dummies:
		if d._combo_label != null and d._combo_label.visible:
			shown += 1
	print("C0 combo labels visible: %d (want 1)" % shown)
	ok = ok and shown == 1
	print("C0 RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
