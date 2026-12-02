"""Run 51 lane Q: insert head 1-2's `# R51` hunks (each at ONE site, asserted) into rimefang_r46.gd. Run once; a second run finds them and stops."""
from __future__ import annotations

from pathlib import Path

P = Path(__file__).resolve().parents[2] / "game/bosses/snow/rimefang_r46.gd"


def rep(s: str, a: str, b: str) -> str:
    n = s.count(a)
    assert n == 1, (n, a[:80])
    return s.replace(a, b)


def main() -> None:
    s = P.read_text(encoding="utf-8")
    if "R51QFixes" in s:
        print("already applied")
        return
    # 1. the floor guard: after every tick's drawing (every state), RimefangR46._place
    s = rep(s, """	fsm.start(&"plan")


## The brain lets go (the plea, the end): no ring, no rider, no move.
""", """	fsm.start(&"plan")


# R51 begin: lane Q (AUDIT 2, 3, 5; F2 SNOW BOSS > R51 FIXES): after every tick's drawing, in every state, the floor guard lifts the drawing so no drawn
# pixel sits under the footing he stands on (in the air: the den floor). Run 45's dive drawing sank 96 px, the hop's 51 px (game/bosses/snow/r51/r51_q_fixes.gd)
func _place() -> void:
	super._place()
	if R51QFixes.on():
		R51QFixes.floor_guard(self)


# R51 end
## The brain lets go (the plea, the end): no ring, no rider, no move.
""")
    # 2. the plea in the air: _end_brain snaps his feet to the floor; draw him standing there at once (the plea's freeze showed the flight drawing 55 px up)
    s = rep(s, """	if on_wall or foot.is_empty() or absf(_pos.y - stand_y()) > 2.0:
		settle_on(landing_point(_pos + Vector2(float(-wall_side) * 50.0 if on_wall else 0.0, 0.0)))
""", """	if on_wall or foot.is_empty() or absf(_pos.y - stand_y()) > 2.0:
		settle_on(landing_point(_pos + Vector2(float(-wall_side) * 50.0 if on_wall else 0.0, 0.0)))
		# R51 begin: lane Q (AUDIT 4): a plea that starts in the air (a hit mid-bound / mid-pounce) drew the last flight drawing 55 px over his snapped feet
		# through the plea's freeze, then popped: draw him standing on the spot at once
		if R51QFixes.on():
			draw_seg("idle", &"tell", 0.0, "", "stalk")
			_place()
		# R51 end
""")
    # 3. the break in the air: bound down to the break's spot first (stage 0) instead of roaring where he hangs
    s = rep(s, """	_den_stage = 0 if (not foot.is_empty() and String(foot.get("breaks", "")) == _den_cid and _den_cid != "") else 1
	_den_st_t = 0
""", """	_den_stage = 0 if (not foot.is_empty() and String(foot.get("breaks", "")) == _den_cid and _den_cid != "") else 1
	_den_st_t = 0
	# R51 begin: lane Q (AUDIT 4): a break that starts in the air (any hit at the threshold, mid-pounce or mid-bound) bounds him to the break's spot first;
	# Run 50 roared where he hung (~70 ticks floating) and dropped him 86 px in one tick
	if R51QFixes.on() and not on_wall and absf(_pos.y - stand_y()) >= 1.0:
		_den_stage = 0
	# R51 end
""")
    # 4. the landing hold (AUDIT 8): a bound that lands while he is still far shows its landing before the next bound
    s = rep(s, """func _den_come_into_view() -> bool:
	if mv.has("lp_from"):
""", """func _den_come_into_view() -> bool:
	# R51 begin: lane Q (AUDIT 8, F2 SNOW BOSS > R51 FIXES): a bound that lands while he is still far shows its landing (R51QFixes.LAND_HOLD_F ticks) before
	# the next bound; Run 50 bounded again the next tick (flight d12 -> flight d0 flipped, a 46 px pop, no landing drawing)
	if R51QFixes.on():
		if mv.has("lp_from"):
			var r51_landed: bool = bound_to_hero_footing()
			if r51_landed:
				R51QFixes.mark_landed(self)
				return _den_far() and not on_wall  # still far: PLAN waits on the landing (no idle tick between)
			return true
		if not on_wall and _den_far() and R51QFixes.landing_hold(self):
			return true
	# R51 end
	if mv.has("lp_from"):
""")
    P.write_text(s, encoding="utf-8", newline="\n")
    print("applied 4 hunks")


if __name__ == "__main__":
    main()
