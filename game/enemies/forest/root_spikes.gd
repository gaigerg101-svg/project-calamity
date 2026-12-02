class_name RootSpikes
extends Node2D
## Run 45 lane M (GG 22 Nov: "the tree stump ... there need to be some more challenging and have effects"): the Mawroot's second move. The stump slams its crown and a ROW of root spikes erupts along the floor
## toward him, one after another (a travelling wave: xs from the stump, `gap_f` ticks apart). The path is shown first: a solid crimson bar on the floor under the whole row for `warn_f` ticks (dark, then
## crimson, hot in its last 8 ticks; never dotted); then each spike erupts (brown dirt smoke + the bark-brown spike sheet, assets/fx/r45m) and is dangerous for `active_f` ticks (damage 1, red: dodge it:
## jump, dash or stand past the last spike). Dodge window by design: spike k is up from warn_f + k * gap_f + 4 for active_f ticks. Group `forest_hazard` (ForestHazards.clear removes it).

const GROUP: StringName = &"forest_hazard"
const BAR_LO: Color = Color("5a1e2e")
const BAR_MID: Color = Color("c02a5a")
const BAR_HOT: Color = Color("ff4f88")
const INK: Color = Color("12081a")

var spike_fx: StringName = &"root_spike"  ## Run 45 M: the Snow's stump sets ice_spike / snow_smoke (data r45m.data.roots spike_fx, smoke_fx)
var smoke_fx: StringName = &"dirt_smoke"
var owner_node: Node = null
var origin: Vector2 = Vector2.ZERO  ## the stump's feet
var facing: int = 1
var xs: Array[float] = [50.0, 80.0, 110.0, 140.0]  ## px from the stump along its facing
var warn_f: int = 30
var gap_f: int = 8
var active_f: int = 14
var half_w: float = 7.0
var height: float = 52.0
var damage: int = 1
var age: int = 0
var erupted: int = 0  ## tests: spikes that have erupted
var hits: int = 0  ## tests
var _marked: Array[Array] = []


static func spawn(parent: Node, feet: Vector2, face: int, spec: Dictionary, from: Node) -> RootSpikes:
	var r: RootSpikes = RootSpikes.new()
	r.name = "RootSpikes"
	r.owner_node = from
	r.origin = feet
	r.facing = face
	var arr: Array = spec.get("xs", r.xs) as Array
	r.xs = []
	for v: Variant in arr:
		r.xs.append(float(v))
	r.spike_fx = StringName(String(spec.get("spike_fx", "root_spike")))
	r.smoke_fx = StringName(String(spec.get("smoke_fx", "dirt_smoke")))
	r.warn_f = int(spec.get("warn_f", 30))
	r.gap_f = int(spec.get("gap_f", 8))
	r.active_f = int(spec.get("active_f", 14))
	r.damage = int(spec.get("damage", 1))
	r.z_index = 3
	for _i: int in r.xs.size():
		r._marked.append([] as Array)
	parent.add_child(r)
	r.global_position = Vector2.ZERO
	r.add_to_group(GROUP)
	return r


func spike_pos(i: int) -> Vector2:
	return origin + Vector2(float(facing) * xs[i], 0.0)


## The tick (RootSpikes age) spike `i` becomes dangerous.
func up_at(i: int) -> int:
	return warn_f + i * gap_f + 4


func _physics_process(_delta: float) -> void:
	age += 1
	for i: int in xs.size():
		var t0: int = warn_f + i * gap_f
		if age == t0:
			erupted += 1
			R45mFx.play(get_tree(), spike_fx, spike_pos(i) + Vector2(0.0, 2.0), facing)
			if i == 0:
				R45mFx.play(get_tree(), smoke_fx, origin + Vector2(float(facing) * 24.0, 2.0), facing)
		if age >= up_at(i) and age < up_at(i) + active_f:
			var p: Vector2 = spike_pos(i)
			var rect: Rect2 = Rect2(p + Vector2(-half_w, -height), Vector2(half_w * 2.0, height))
			var m: Array[Hurtbox] = []
			for h: Variant in _marked[i]:
				m.append(h as Hurtbox)
			# R56A begin (BUGS L1 / A1: a stump killed while its row is live; the row goes on with no owner)
			if ForestHazards.hit_hero(get_tree(), rect, owner_node if is_instance_valid(owner_node) else null, damage, p, Vector2(float(facing) * 90.0, -150.0), m):
			# R56A end
				hits += 1
			_marked[i] = m
	queue_redraw()
	if age > warn_f + (xs.size() - 1) * gap_f + 4 + active_f + 20:
		queue_free()


func _draw() -> void:
	if age >= warn_f:
		return  # the spikes themselves are the picture from here
	var x0: float = float(facing) * (xs[0] - 8.0)
	var x1: float = float(facing) * (xs[xs.size() - 1] + 8.0)
	var lo: float = minf(x0, x1)
	var w: float = absf(x1 - x0)
	var hot: bool = age >= warn_f - 8
	var col: Color = BAR_HOT if hot else (BAR_MID if age >= warn_f / 2 else BAR_LO)
	var y: float = origin.y - 1.0
	draw_rect(Rect2(origin.x + lo, y, w, 1.0), INK)
	draw_rect(Rect2(origin.x + lo, y - 1.0, w, 2.0), col)
	for i: int in xs.size():  # a short post at each spike's place: where it will stand
		var px: float = origin.x + float(facing) * xs[i]
		draw_rect(Rect2(px - 1.0, y - 5.0, 2.0, 5.0), col)
