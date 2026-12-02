class_name LabMenu
extends PlaytestMenu
## Day 01: the old F2 lab menu is now the tabbed playtest menu (game/ui/menus/playtest_menu.gd). This thin subclass
## keeps the old name and path so every room that still makes a LabMenu (the combat lab loads this file by path) gets
## the new menu: `var menu: LabMenu = LabMenu.new(); menu.hero = hero; ui_layer.add_child(menu)`.
## The Night 01 calls still work: set_slot / set_slot_a / set_tier / toggle_awakened, rows(), row_index, is_open.


func set_slot(slot: StringName, type: StringName) -> void:
	set_value(&"slot_a" if slot == &"a" else &"slot_b", type)
	if is_open:
		_refresh_rows()


func set_slot_a(type: StringName) -> void:
	set_slot(&"a", type)


func set_tier(t: int) -> void:
	set_value(&"tier", t)


func _can_set_slot() -> bool:
	return _combat_has(&"set_slot")


func _can_set_tier() -> bool:
	return _combat_has(&"set_tier")


func _slot_text(slot: StringName) -> String:
	return value_text({"id": &"slot_a" if slot == &"a" else &"slot_b", "kind": &"choice"})


func _tier_text() -> String:
	return value_text({"id": &"tier", "kind": &"choice"})
