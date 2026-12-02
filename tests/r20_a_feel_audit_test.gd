extends GdUnitTestSuite

const Probe := preload("res://tests/r20_a_feel_probe.gd")
## Run 20 lane A: runs the input-to-response probe (tests/r20_a_feel_probe.gd) and writes the table to
## proofs/r20/feel/audit_<label>.json (label from the env var R20A_LABEL, default "now"). docs/design/FEEL_AUDIT.md reads it.


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_probe_writes_the_table() -> void:
	var p: Probe = Probe.new(get_tree())
	var table: Array[Dictionary] = await p.run_all()
	var label: String = OS.get_environment("R20A_LABEL")
	if label == "":
		label = "now"
	Probe.write("res://proofs/r20/feel/audit_%s.json" % label, table)
	for r: Dictionary in table:
		print("FEEL | %-52s | resp %3d | %s" % [r["name"], int(r["resp_f"]), r["note"]])
	assert_int(table.size()).is_greater(20)
