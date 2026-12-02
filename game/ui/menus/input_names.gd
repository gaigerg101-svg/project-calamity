# MIT License. Adapted from Maaack's Godot-Menus-Template (https://github.com/Maaack/Godot-Menus-Template),
# addons/maaacks_menus_template/base/nodes/utilities/input_helper.gd (InputEventHelper.get_text and its name tables)
# at commit 8f80355 (v1.7.2). Copyright (c) 2022-present Marek Belski.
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
# Changes for Calamity Demo 3 (Day 01): static types; short upper-case labels that fit a 16 px pixel-font row
# ("PAD A", "PAD LB", "L STICK X+"); one generic (Xbox-style) pad naming.
class_name InputNames
extends RefCounted
## Short, upper-case names for input events (the controls rows of the playtest menu).

const JOY_BUTTON_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "PAD A",
	JOY_BUTTON_B: "PAD B",
	JOY_BUTTON_X: "PAD X",
	JOY_BUTTON_Y: "PAD Y",
	JOY_BUTTON_LEFT_SHOULDER: "PAD LB",
	JOY_BUTTON_RIGHT_SHOULDER: "PAD RB",
	JOY_BUTTON_LEFT_STICK: "PAD L3",
	JOY_BUTTON_RIGHT_STICK: "PAD R3",
	JOY_BUTTON_START: "PAD START",
	JOY_BUTTON_GUIDE: "PAD HOME",
	JOY_BUTTON_BACK: "PAD BACK",
	JOY_BUTTON_DPAD_UP: "DPAD UP",
	JOY_BUTTON_DPAD_DOWN: "DPAD DOWN",
	JOY_BUTTON_DPAD_LEFT: "DPAD LEFT",
	JOY_BUTTON_DPAD_RIGHT: "DPAD RIGHT",
	JOY_BUTTON_MISC1: "PAD MISC",
}
const JOY_AXIS_NAMES: Dictionary[int, String] = {
	JOY_AXIS_TRIGGER_LEFT: "PAD LT",
	JOY_AXIS_TRIGGER_RIGHT: "PAD RT",
}
const MOUSE_BUTTONS: Array[String] = ["NONE", "MOUSE L", "MOUSE R", "MOUSE MID", "WHEEL UP", "WHEEL DOWN", "WHEEL L", "WHEEL R",
	"MOUSE BACK", "MOUSE FWD"]  ## Run 11 D: the two side buttons (8, 9)


static func short(event: InputEvent) -> String:
	if event == null:
		return "-"
	if event is InputEventJoypadButton:
		return JOY_BUTTON_NAMES.get((event as InputEventJoypadButton).button_index, "PAD %d" % (event as InputEventJoypadButton).button_index)
	if event is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = event as InputEventJoypadMotion
		if JOY_AXIS_NAMES.has(m.axis):
			return JOY_AXIS_NAMES[m.axis]
		var plus: bool = m.axis_value > 0.0
		match m.axis:
			JOY_AXIS_LEFT_X:
				return "L STICK " + ("RIGHT" if plus else "LEFT")
			JOY_AXIS_LEFT_Y:
				return "L STICK " + ("DOWN" if plus else "UP")
			JOY_AXIS_RIGHT_X:
				return "R STICK " + ("RIGHT" if plus else "LEFT")
			JOY_AXIS_RIGHT_Y:
				return "R STICK " + ("DOWN" if plus else "UP")
		return "AXIS %d" % m.axis
	if event is InputEventMouseButton:
		var i: int = (event as InputEventMouseButton).button_index
		return MOUSE_BUTTONS[i] if i < MOUSE_BUTTONS.size() else "MOUSE %d" % i
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return OS.get_keycode_string(code).to_upper()
	return event.as_text().to_upper()
