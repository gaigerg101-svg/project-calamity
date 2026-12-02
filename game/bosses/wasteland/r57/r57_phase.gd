class_name R57Phase
extends RefCounted
## Run 57 lane W: the boss's PHASE LAYER, a region that runs beside its move layer (docs/goal57/BOSS_DESIGN.md sections 3 and 10): states, guarded transitions,
## delayed transitions, events. The boss steps it once a tick (tick-counted: a hit-stop freezes it with the boss) and on every blow (a line crossed by a blow is
## taken on that blow).
##
## Ported from derkork/godot-statecharts (https://github.com/derkork/godot-statecharts), files `addons/godot_state_charts/transition.gd` (a transition: its target,
## an optional event, a guard, a delay; `evaluate_guard`), `state_chart_state.gd` (`_process_transitions`: the first transition whose guard holds wins; a delayed
## winner becomes the PENDING transition, kept while it stays the winner and dropped when the state is left; `_state_step` counts the pending delay down and takes it
## at zero) and `parallel_state.gd` (a region whose children are all active at once: here the phase region runs beside the boss's own move state machine).
## MIT License, Copyright (c) 2023 Jan Thomä. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
## documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish,
## distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
## The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS",
## WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
## NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT
## OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE. (docs/LICENSES.md row "godot-statecharts".)
##
## CHANGED by Project Calamity (Run 57, 30 Nov 2026): no Nodes, no editor tooling, no expression guards, no history or save state: a RefCounted region with
## StringName states and transitions held in an array; guards are Callables returning bool; the delay is in TICKS (counted by step(), so hit-stop freezes it)
## instead of seconds; `entered` is a Callable (to, from) instead of signals on state nodes; an `event` transition is taken only through send().

class Transition:
	extends RefCounted
	var from: StringName = &""
	var to: StringName = &""
	var event: StringName = &""  ## &"" = automatic (its guard is evaluated every step)
	var guard: Callable = Callable()  ## () -> bool; an invalid Callable always holds
	var delay_f: int = 0

	func holds() -> bool:
		return not guard.is_valid() or bool(guard.call())


var state: StringName = &""
var transitions: Array[Transition] = []
var entered: Callable = Callable()  ## (to: StringName, from: StringName) -> void
var log: Array[String] = []
var _pending: Transition = null
var _pending_left: int = 0


func _init(start: StringName) -> void:
	state = start


func add(from: StringName, to: StringName, guard: Callable = Callable(), delay_f: int = 0, event: StringName = &"") -> Transition:
	var t: Transition = Transition.new()
	t.from = from
	t.to = to
	t.guard = guard
	t.delay_f = delay_f
	t.event = event
	transitions.append(t)
	return t


## One step: the first automatic transition of the current state whose guard holds wins (statecharts' `_process_transitions`); a delayed winner pends (kept while
## it stays the winner, dropped when none holds); the pending delay counts down and the transition is taken at zero (`_state_step`). Returns true when it moved.
func step() -> bool:
	var win: Transition = null
	for t: Transition in transitions:
		if t.from == state and t.event == &"" and t.holds():
			win = t
			break
	if win == null:
		_pending = null
		_pending_left = 0
		return false
	if win.delay_f <= 0:
		_take(win)
		return true
	if _pending != win:
		_pending = win
		_pending_left = win.delay_f
		return false
	_pending_left -= 1
	if _pending_left <= 0:
		_take(win)
		return true
	return false


## An event: the first transition of the current state on that event whose guard holds is taken at once (a delayed one pends as above).
func send(event: StringName) -> bool:
	for t: Transition in transitions:
		if t.from == state and t.event == event and t.holds():
			if t.delay_f <= 0:
				_take(t)
				return true
			_pending = t
			_pending_left = t.delay_f
			return false
	return false


func _take(t: Transition) -> void:
	var from: StringName = state
	state = t.to
	_pending = null
	_pending_left = 0
	log.append("%s>%s" % [String(from), String(t.to)])
	if entered.is_valid():
		entered.call(t.to, from)
