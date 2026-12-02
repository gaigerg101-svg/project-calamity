extends "res://tests/r12_a_chain_test.gd"
## Run 61 lane B (the lead's flip proof, 12:2x): Run 12's "every press acts on its press tick" suite (tests/r12_a_chain_test.gd) run again with
## FEEL > R61 FEEL ON. N24's x0.85 air step left Crisp's 1 px press tick at 0.85 px (no whole-pixel move: "air -> drift: 1 dead ticks"); the
## press tick now keeps the preset's full step (R61BFeel.air_step_mult). The OFF side is r12_a_chain_test itself (the row's default is OFF).
## Pins: R61 FEEL ON here (after the parent's clear_for_test).


func before_test() -> void:
	super()
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_FEEL, true)
