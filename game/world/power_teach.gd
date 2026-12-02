class_name PowerTeach
extends RefCounted
## Run 45 W (GG 22 Nov: "the game needs to teach you ... in a way that doesn't halt the progress, it feels natural, take a lot of inspiration from Zelda"): the one F2 row of the teaching pass.
## F2 WORLD > R45 POWER TEACH. ON (default):
##   * an unlock NEVER pauses him: UnlockBeat keeps its cap, its clip and the icon's flight but no longer holds his input (Run 34's stop of up to 1.5 s is the OFF side);
##   * the hook shrine of the Snow takes by walking: any step on its ledge from the altar to the gap's lip gives the grapple (GG walked past the altar: it needed him to stand within 22 px);
##   * every hook ring wears the RingIndicator (far / locked / in reach / aimed).
## OFF = Run 44 exactly. Registered by the Loadout autoload (every entry path); a suite that never registers it runs the OFF side, so the Run 34 / 35 unlock suites keep pinning the stop.

const ROW: StringName = &"r45w_teach"


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R45 POWER TEACH",
		"ON (Run 45, GG 22 Nov: \"teach it like Zelda ... in a way that doesn't halt the progress\"; \"the indicators that show areas you should grapple need to be better\"): an unlock never pauses him (the key cap, the clip and the icon's flight play over live play); the Snow's hook shrine gives the grapple to any step on its ledge (not only a stand beside the altar); every hook ring shows far / locked / in reach / aimed marks. OFF: Run 44 (a stop of up to 1.5 s, the altar takes within 22 px, the bare rings)", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)
