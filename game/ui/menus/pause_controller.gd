# MIT License. Adapted from Maaack's Godot-Menus-Template (https://github.com/Maaack/Godot-Menus-Template),
# addons/maaacks_menus_template/base/nodes/utilities/pause_menu_controller.gd at commit 8f80355 (v1.7.2).
# Copyright (c) 2022-present Marek Belski.
# Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
# documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
# rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
# persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice
# and this permission notice shall be included in all copies or substantial portions of the Software.
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
# WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
# COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
# OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#
# Changes for Calamity Demo 3 (Day 01): static types; no PackedScene (our menu is drawn in code); the controller owns
# get_tree().paused and remembers the GUI focus like the original; adds a one-physics-tick frame step while paused
# (never Engine.time_scale): it unpauses, lets exactly one physics tick run, and pauses again from its own
# _physics_process (process_physics_priority puts it after every other node of the tick).
class_name PauseController
extends Node
## Pauses the game for the playtest menu and steps it one physics tick at a time.
## The menu calls pause() / resume(); step_one() runs one tick while paused (frame step).

signal stepped(count: int)

var paused_by_us: bool = false
var steps: int = 0  ## physics ticks run by step_one()

var _step_pending: bool = false
var _initial_focus_control: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000000  # after every other node of the same tick


func pause() -> void:
	if not is_inside_tree():
		return
	_initial_focus_control = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	paused_by_us = true


func resume() -> void:
	if not is_inside_tree():
		return
	_step_pending = false
	if paused_by_us:
		get_tree().paused = false
	paused_by_us = false
	if is_instance_valid(_initial_focus_control) and _initial_focus_control.is_inside_tree():
		_initial_focus_control.grab_focus()
	_initial_focus_control = null


func is_paused() -> bool:
	return is_inside_tree() and get_tree().paused


## One physics tick while paused: unpause now, pause again at the end of the next physics tick.
func step_one() -> void:
	if not is_inside_tree() or not get_tree().paused or _step_pending:
		return
	_step_pending = true
	get_tree().paused = false


func _physics_process(_delta: float) -> void:
	if _step_pending:
		_step_pending = false
		get_tree().paused = true
		paused_by_us = true
		steps += 1
		stepped.emit(steps)
