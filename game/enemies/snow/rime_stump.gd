class_name RimeStump
extends Mawroot
## Run 38 lane E (item 2, GG 20 Nov: "YOU CAN RECOLOR LIKE TREESTUMP ONE FOR SNOW"). The Mawroot recoloured for the Snow: a frost-rimed stump, the Snow's PARRY lesson (data/enemies/snow_stump.json,
## the Forest's numbers; assets/enemies/snow/stump/ = tools/r38/e_stump_art.py). Everything the Mawroot does it does (rooted, rears, the throat glints gold, the bite, the parried open maw); the one
## new tell detail: as it rears it SHEDS its snow, a handful of pale flecks falling off the crown (6-8 ticks in, 28 ticks long: the shape first, before the gold).
## F2 SNOW BOSS > R38 SNOW STUMP (default ON since Run 39: played in S1 at person pace, 0 hits from it in 3 runs; OFF = the spawn stays an empty marker).

const ROW: StringName = &"r38e_snow_stump"
const FLECKS: Array[Vector3] = [Vector3(-9.0, -40.0, 0.0), Vector3(-4.0, -44.0, 3.0), Vector3(2.0, -46.0, 6.0), Vector3(8.0, -42.0, 2.0), Vector3(13.0, -38.0, 5.0), Vector3(-13.0, -34.0, 8.0), Vector3(5.0, -48.0, 9.0)]

var sheds: int = 0  ## tests


static func register_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, ROW, "R38 SNOW STUMP", "ON (Run 38 E, GG 20 Nov: 'recolor treestump one for snow'): the Rime Stump (the Forest's parry teacher in the Snow's frost: it sheds its snow as it rears; gold throat = F) stands where lane W's layout places it, early in the Fir Line. OFF: the spawn stays an empty marker", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


func _setup() -> void:
	register_f2()
	if not SnowEnemies.gate(self):
		return
	if not enabled():
		set_physics_process(false)
		visible = false
		queue_free.call_deferred()
		return
	super._setup()


func _on_tell_start(id: StringName) -> void:
	super._on_tell_start(id)
	sheds += 1
	var s: SnowShed = SnowShed.new()
	s.name = "SnowShed"
	s.z_index = 3
	add_child(s)


## The snow slides off the crown: 7 pale flecks (1-2 px, whole pixels, no fade) released a few ticks apart, falling with gravity and gone in 28 ticks.
class SnowShed extends Node2D:
	const PALE: Color = Color("b8d8ee")
	const WHITE: Color = Color("e8f4fa")
	var t: int = 0

	func _physics_process(_d: float) -> void:
		t += 1
		if t > 40:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for f: Vector3 in RimeStump.FLECKS:
			var age: float = float(t) - 6.0 - f.z
			if age < 0.0 or age > 28.0:
				continue
			var y: float = f.y + 0.06 * age * age
			var x: float = f.x + sin(age * 0.2 + f.z) * 1.5
			var sz: int = 2 if int(f.z) % 2 == 0 else 1
			draw_rect(Rect2(roundf(x), roundf(y), sz, sz), WHITE if age < 10.0 else PALE)
