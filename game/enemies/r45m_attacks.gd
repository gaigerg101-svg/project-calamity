class_name R45mAttacks
extends RefCounted
## Run 45 lane M (GG 22 Nov: "a lot of the enemy attack animations are still really poor", the Snow ones "don't even look like they're attacking"): the ONE F2 row of the redone
## enemy attacks (F2 WORLD > R45 REAL ATTACKS, ON by default since the lead played them, 15:25 Run 45) and the per-kind switch.
##   * every redone enemy keeps its new clips in an EXTRA sheet (assets/enemies/<...>/<id>_r45.png, listed in the shipped sheet's json under "extra": EnemyArt reads it) and its new
##     numbers in its data json under "r45m": {"on": true, "attacks": {<attack id>: {tell_f, active_f, recover_f, clip_tell, clip_attack, clip_recover, rect, ...}}}
##   * the row ON and the kind's "r45m.on" true = the new clips and numbers; either OFF = Run 44 exactly (the shipped clips, the shipped numbers);
##   * a kind that fails the lead's eye gets "on": false in its data and nothing else changes.

const ROW: StringName = &"r45m_attacks"
const TAB: String = "WORLD"


static func register_f2() -> void:
	IchorIcon.register_f2()  # the Ichor row lives beside this one (WORLD tab), registered in the same setup
	F2Tunables.add_toggle(TAB, ROW, "R45 REAL ATTACKS", "ON (Run 45 M, GG 22 Nov: 'the Snow enemies don't even look like they're attacking'): the redone enemies attack with new drawn clips (a wind-up that changes the silhouette, a strike with a smear, a recovery) and new numbers (data/enemies/<id>.json r45m; the Mawroot and the Crow are bigger). OFF: Run 44's clips and numbers", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## True when this enemy's data asks for the new clips and the row is ON.
static func kind_on(data: Dictionary) -> bool:
	if not on():
		return false
	var d: Variant = data.get("r45m", null)
	return d is Dictionary and bool((d as Dictionary).get("on", false))
