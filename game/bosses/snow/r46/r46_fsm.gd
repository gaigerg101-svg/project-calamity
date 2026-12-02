class_name R46Fsm
extends RefCounted
## Run 46 lane F: the small state machine Rimefang's new brain runs on.
## Its SHAPE is ported from CodingQuests/godot-state-machine (state_machine/StateMachine.gd + State.gd, MIT License,
## Copyright (c) 2026 CodingQuests; logged in docs/LICENSES.md):
##   * one state runs at a time; each has enter() / exit() / tick();
##   * a state leaves by asking for the next one by NAME (`go(name)`, the original's `transitioned` signal), so states never hold each other;
##   * outside code (a stagger, a phase break, the plea) forces a change with `change_state(name)`;
##   * `state_changed(from, to)` for logs and the debug read.
## What changed from the original: it is a RefCounted ticked by the boss's own fixed 60 Hz `_tick` (Actor: hit-stop per entity skips the whole tick),
## not a Node tree on `_physics_process` (that would keep running through the boss's hit-stop and the Beats freeze); states are RefCounted too.
##
## MIT License, Copyright (c) 2026 CodingQuests. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
## associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy,
## modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so,
## subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions
## of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
## MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
## DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE
## OR OTHER DEALINGS IN THE SOFTWARE.

signal state_changed(from_state: StringName, to_state: StringName)

var states: Dictionary[StringName, R46State] = {}
var current: R46State = null
var history: Array[StringName] = []  ## the last 64 state names (tests, the probe)
var _pending: StringName = &""


func add(s: R46State) -> void:
	s.fsm = self
	states[s.name] = s


func start(state_name: StringName) -> void:
	current = null
	_pending = &""
	_enter(state_name, &"")


## One fixed tick: the state's tick, then any change it asked for (a change asked inside enter() is taken at once, one level deep).
func tick() -> void:
	if current == null:
		return
	current.t += 1
	current.tick()
	_apply()


## Asked by the running state: leave for `state_name` after this tick.
func go(state_name: StringName) -> void:
	_pending = state_name


## Forced from outside (a stagger, a phase break): exit the running state now and enter `state_name`.
func change_state(state_name: StringName) -> void:
	_pending = &""
	var from: StringName = current.name if current != null else &""
	if current != null:
		current.exit()
	_enter(state_name, from)


func is_in(state_name: StringName) -> bool:
	return current != null and current.name == state_name


func name_now() -> StringName:
	return current.name if current != null else &""


func _apply() -> void:
	var guard: int = 0
	while _pending != &"" and guard < 4:
		guard += 1
		var nxt: StringName = _pending
		_pending = &""
		var from: StringName = current.name if current != null else &""
		if current != null:
			current.exit()
		_enter(nxt, from)


func _enter(state_name: StringName, from: StringName) -> void:
	var s: R46State = states.get(state_name, null) as R46State
	if s == null:
		push_warning("R46Fsm: no state %s" % state_name)
		return
	current = s
	s.t = 0
	history.append(state_name)
	if history.size() > 64:
		history.pop_front()
	s.enter()
	state_changed.emit(from, state_name)
