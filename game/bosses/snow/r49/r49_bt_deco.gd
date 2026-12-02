class_name R49BtDeco
extends RefCounted
## Run 49 lane F: the decorators and leaves of the den brain's tree: Inverter (the opposite of its child), TimeLimiter (its child may run `limit_f` ticks, then it
## fails and the child resets), Waiter (RUNNING for a number of ticks, then SUCCESS), and two leaves that call the brain: Cond (a bool from a Callable) and Act
## (a Status from a Callable).
##
## Ported from wheafun/bread-adventure (https://github.com/wheafun/bread-adventure) src/unit/common/behavior_tree/inverter.gd, time_limiter.gd, waiter.gd
## and decorator_node.gd, Copyright 2025 Wheafun Studio, Apache License 2.0 (http://www.apache.org/licenses/LICENSE-2.0; notice in r49_bt.gd and docs/LICENSES.md).
## CHANGED by Project Calamity (Run 49): RefCounted and tick-counted, not Nodes with Timer children (a Timer keeps running through the boss's hit-stop):
## the clock is `ctx["now"]` (the boss's tick); `limit_f` / `ticks` are whole ticks; the random offset uses a seeded RandomNumberGenerator; Cond and Act are new
## (the original's leaves are scene nodes); the original's debug prints are gone.


class Inverter:
	extends R49Bt

	func _init(child: R49Bt = null) -> void:
		if child != null:
			add(child)

	func tick(ctx: Dictionary) -> int:
		if children.size() != 1:
			return Status.FAILURE  # one child only (the original prints and fails)
		var st: int = children[0].run(ctx)
		if st == Status.SUCCESS:
			return Status.FAILURE
		if st == Status.FAILURE:
			return Status.SUCCESS
		return Status.RUNNING


class TimeLimiter:
	extends R49Bt
	var limit_f: int = 60
	var offset_f: int = 0  ## +- ticks, random
	var ignore_child: bool = false  ## keep running until the time is up whatever the child answers
	var rng: RandomNumberGenerator = null
	var t0: int = 0
	var t_end: int = 0

	func _init(limit: int = 60, child: R49Bt = null) -> void:
		limit_f = limit
		if child != null:
			add(child)

	func enter(ctx: Dictionary) -> void:
		t0 = int(ctx.get("now", 0))
		var off: int = 0
		if offset_f > 0 and rng != null:
			off = rng.randi_range(-offset_f, offset_f)
		t_end = t0 + maxi(1, limit_f + off)

	func tick(ctx: Dictionary) -> int:
		if children.size() != 1:
			return Status.FAILURE
		var st: int = children[0].run(ctx)
		if not ignore_child and st != Status.RUNNING:
			return st
		if int(ctx.get("now", 0)) >= t_end:
			children[0].reset(ctx)
			return Status.FAILURE
		return Status.RUNNING


class Waiter:
	extends R49Bt
	var ticks: int = 30
	var offset_f: int = 0
	var rng: RandomNumberGenerator = null
	var on_done: Callable = Callable()  ## called once when the wait ends by itself (not on a reset)
	var until: int = 0

	func _init(n: int = 30) -> void:
		ticks = n

	func enter(ctx: Dictionary) -> void:
		var off: int = 0
		if offset_f > 0 and rng != null:
			off = rng.randi_range(-offset_f, offset_f)
		until = int(ctx.get("now", 0)) + maxi(0, ticks + off)

	func tick(ctx: Dictionary) -> int:
		if int(ctx.get("now", 0)) >= until:
			if on_done.is_valid():
				on_done.call()
			return Status.SUCCESS
		return Status.RUNNING


## A leaf asking the brain a yes/no question: `fn(ctx) -> bool`.
class Cond:
	extends R49Bt
	var fn: Callable = Callable()

	func _init(f: Callable = Callable(), lbl: String = "") -> void:
		fn = f
		label = lbl

	func tick(ctx: Dictionary) -> int:
		return Status.SUCCESS if fn.is_valid() and bool(fn.call(ctx)) else Status.FAILURE


## A leaf doing something: `fn(ctx) -> Status` (SUCCESS / FAILURE / RUNNING).
class Act:
	extends R49Bt
	var fn: Callable = Callable()

	func _init(f: Callable = Callable(), lbl: String = "") -> void:
		fn = f
		label = lbl

	func tick(ctx: Dictionary) -> int:
		if not fn.is_valid():
			return Status.FAILURE
		return int(fn.call(ctx))
