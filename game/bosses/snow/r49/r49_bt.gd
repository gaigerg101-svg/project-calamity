class_name R49Bt
extends RefCounted
## Run 49 lane F: the behaviour-tree base of Rimefang's den brain (R49BtComp: selector, sequence; R49BtDeco: inverter, time limiter, waiter, leaves).
##
## Ported from wheafun/bread-adventure (https://github.com/wheafun/bread-adventure), src/unit/common/behavior_tree/behavior_tree_node.gd, control_node.gd,
## selector.gd, sequence.gd, inverter.gd, time_limiter.gd, waiter.gd and decorator_node.gd.
## Copyright 2025 Wheafun Studio. Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the
## License. You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0 (also docs/LICENSES.md). Unless required by applicable law
## or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either
## express or implied. See the License for the specific language governing permissions and limitations under the License.
## Only the code was read; none of that game's art is used.
##
## CHANGED by Project Calamity (Run 49, 25 Nov 2026), from the original:
##   * a RefCounted, not a Node: the original ticks from `_physics_process(delta)` and times with Timer nodes, so it would keep running through Rimefang's
##     hit-stop and the Beats freezes (the boss's own `_tick` is skipped there; r46_fsm.gd is RefCounted for the same reason). Here `tick(ctx)` is called by
##     the brain and time is the boss's tick count in `ctx["now"]` (60 Hz), never a Timer and never a delta;
##   * `run(ctx)` does the original's `_enter()` / `tick()` / `_exit()` bookkeeping (enter on the first step, exit when the node is no longer RUNNING) in one place;
##   * typed (GDScript static typing everywhere), no log hooks, no `character`, no editor icons, no `export`s: a tree is built in code (R49Selector);
##   * `is_random` shuffles with a seeded RandomNumberGenerator (`rng`), so a fight with a seed replays.

enum Status { RUNNING = 0, SUCCESS = 1, FAILURE = 2 }

var children: Array[R49Bt] = []
var label: String = ""
var entered: bool = false


func add(c: R49Bt) -> R49Bt:
	children.append(c)
	return self


## One step of this node: enter on the first step after a reset, tick, exit once it is no longer RUNNING. The result is a Status.
func run(ctx: Dictionary) -> int:
	if not entered:
		entered = true
		enter(ctx)
	var st: int = tick(ctx)
	if st != Status.RUNNING:
		entered = false
		exit(ctx)
	return st


func enter(_ctx: Dictionary) -> void:
	pass


func exit(_ctx: Dictionary) -> void:
	pass


func tick(_ctx: Dictionary) -> int:
	return Status.RUNNING


## Back to the start (the original's `reset()`): a node that was mid-run exits, and so do its children.
func reset(ctx: Dictionary = {}) -> void:
	for c: R49Bt in children:
		c.reset(ctx)
	if entered:
		entered = false
		exit(ctx)
