extends GdUnitTestSuite
## Run 25 lane A (leftover; the Run 24 critic: "the bow laser's tail ... ends as an all-white dashed line (ticks 7-8)"): in the taper (the
## last TAPER_F ticks of a beam's life) the travelling pulses stop, so the line that is left is one solid run of pixels with no gaps and
## no pulse bulges of the hot band. Before the taper the pulses still travel (the look is unchanged).

var _line: BeamLine


func before_test() -> void:
	_line = BeamLine.new()
	add_child(_line)
	_line.setup(Vector2i.ZERO, Vector2i(180, -40), [Color("#0c3f4c"), Color("#14808a"), Color("#2ed0be"), Color("#9af5dc")], BeamLine.HALVES_LANCE, 20)


func after_test() -> void:
	_line.queue_free()


## The pixels of the beam's raster this tick (band per pixel).
func _px() -> Dictionary:
	return BeamLine.pixels(BeamLine.raster(_line.a, _line.b, _line.halves_now(), _line.pulse_now()))


func test_the_tail_ends_solid() -> void:
	var dashed_ticks: int = 0
	for t: int in range(_line.life_f - BeamLine.TAPER_F + 1, _line.life_f):
		_line.tick = t
		assert_bool(_line.pulse_now().is_valid()).override_failure_message("pulses in the taper at tick %d" % t).is_false()
		var px: Dictionary = _px()
		# along the major axis every column has the beam, and the hot band never shows on its own in a column (no bulge = no dash)
		var cols: Dictionary = {}
		for p: Vector2i in px.keys():
			cols[p.x] = int(cols.get(p.x, 0)) + 1
		var widths: Array = cols.values()
		var gaps: int = 0
		for x: int in range(0, 181):
			if not cols.has(x):
				gaps += 1
		if gaps > 0 or widths.min() != widths.max() and absi(int(widths.max()) - int(widths.min())) > 1:
			dashed_ticks += 1
	assert_int(dashed_ticks).is_equal(0)


func test_before_the_taper_the_pulses_still_travel() -> void:
	_line.tick = 6
	assert_bool(_line.pulse_now().is_valid()).is_true()
