extends "res://tests/r54_b_den_pan_test.gd"
## Run 62 lane B (the flip proof's red, 20:5x): Run 54's den pan suite (tests/r54_b_den_pan_test.gd) with STORY > R62 NO DIALOGUE pinned OFF: the full
## entrance (Run 61's `steps`) keeps R54's pan peak. The parent runs at the defaults (NO DIALOGUE ON since the flip: Rimefang's `r62_steps`).


func before_test() -> void:
	super()
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	# R63 begin: the twelve R63 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r63_off_test.gd is their proof
	R63Scope.register_f2()
	for r63_id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(r63_id, false)
	# R63 end
	# R64 begin: the two R64 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r64_off_test.gd is their proof
	R64Scope.register_f2()
	for r64_id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(r64_id, false)
	# R64 end
