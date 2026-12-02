class_name R49BtComp
extends RefCounted
## Run 49 lane F: the composites of the den brain's tree: Selector (try the children in order until one succeeds; `is_random` = a seeded shuffle each time it
## finishes) and Sequence (run the children in order until one fails).
##
## Ported from wheafun/bread-adventure (https://github.com/wheafun/bread-adventure) src/unit/common/behavior_tree/selector.gd and sequence.gd,
## Copyright 2025 Wheafun Studio, Apache License 2.0 (http://www.apache.org/licenses/LICENSE-2.0; notice in r49_bt.gd and docs/LICENSES.md).
## CHANGED by Project Calamity (Run 49): RefCounted and tick-counted (see r49_bt.gd), typed; the original's `running_child_index` bookkeeping is the child's own
## `entered` flag (R49Bt.run); the shuffle uses a seeded RandomNumberGenerator (Fisher-Yates) and keeps the children's declared order in `children`
## (`order` is the shuffled index list), so a test can read both.


class Selector:
	extends R49Bt
	var is_random: bool = false
	var rng: RandomNumberGenerator = null
	var cur: int = 0  ## the position in `order` of the child that is running (or next)
	var order: Array[int] = []

	func _init(random: bool = false, r: RandomNumberGenerator = null) -> void:
		is_random = random
		rng = r

	func add(c: R49Bt) -> R49Bt:
		super.add(c)
		_reorder()
		return self

	func _reorder() -> void:
		order.clear()
		for i: int in children.size():
			order.append(i)
		if is_random and rng != null:
			for i: int in range(order.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var t: int = order[i]
				order[i] = order[j]
				order[j] = t

	func tick(ctx: Dictionary) -> int:
		if children.is_empty():
			return Status.FAILURE
		while cur < order.size():
			var st: int = children[order[cur]].run(ctx)
			if st == Status.RUNNING:
				return Status.RUNNING
			if st == Status.SUCCESS:
				cur = 0
				_reorder()
				return Status.SUCCESS
			cur += 1  # failed: the next child
			if cur >= order.size():
				cur = 0
				_reorder()
				return Status.FAILURE
		return Status.FAILURE

	func reset(ctx: Dictionary = {}) -> void:
		super.reset(ctx)
		cur = 0
		_reorder()


class Sequence:
	extends R49Bt
	var is_random: bool = false
	var rng: RandomNumberGenerator = null
	var cur: int = 0
	var order: Array[int] = []

	func _init(random: bool = false, r: RandomNumberGenerator = null) -> void:
		is_random = random
		rng = r

	func add(c: R49Bt) -> R49Bt:
		super.add(c)
		_reorder()
		return self

	func _reorder() -> void:
		order.clear()
		for i: int in children.size():
			order.append(i)
		if is_random and rng != null:
			for i: int in range(order.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var t: int = order[i]
				order[i] = order[j]
				order[j] = t

	func tick(ctx: Dictionary) -> int:
		if children.is_empty():
			return Status.FAILURE
		while cur < order.size():
			var st: int = children[order[cur]].run(ctx)
			if st == Status.RUNNING:
				return Status.RUNNING
			if st == Status.FAILURE:
				cur = 0
				_reorder()
				return Status.FAILURE
			cur += 1  # succeeded: the next child
			if cur >= order.size():
				cur = 0
				_reorder()
				return Status.SUCCESS
		return Status.RUNNING

	func reset(ctx: Dictionary = {}) -> void:
		super.reset(ctx)
		cur = 0
		_reorder()
