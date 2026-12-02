"""Run 51 lane Q, head 2 (AUDIT 17, the wall swipe's 496 px cling teleport): insert the `# R51` hunks into game/bosses/snow/r50/r50_moves.gd, each at ONE
site (asserted). Run once; a second run finds them and stops."""
from __future__ import annotations

from pathlib import Path

P = Path(__file__).resolve().parents[2] / "game/bosses/snow/r50/r50_moves.gd"


def rep(s: str, a: str, b: str) -> str:
    n = s.count(a)
    assert n == 1, (n, a[:80])
    return s.replace(a, b)


def main() -> None:
    s = P.read_text(encoding="utf-8")
    if "R51QFixes" in s:
        print("already applied")
        return
    s = rep(s, """		if b.on_wall:
			b.drop_from_wall()  # (a bound down, drawn) then the run to this wall
			return false
		return b.run_to(float(cur.get("spot_x", b._pos.x)))
""", """		if b.on_wall:
			b.drop_from_wall()  # (a bound down, drawn) then the run to this wall
			return false
		# R51 begin: lane Q (AUDIT 17, F2 SNOW BOSS > R51 FIXES): the wall's spot on ANOTHER footing: run_to clamps the target to his own footing's end and says
		# "arrived", so the tell's cling_on put him on the wall 496 px away in one tick. He bounds onto the spot itself when the capped bound lands inside
		# POSITION's budget; else the move gives up at once (as Run 50 does for a wall out of the hero's view): never a cling teleport
		if R51QFixes.on():
			var r51_w: Dictionary = cur.get("wall", {}) as Dictionary
			var r51_sx: float = (r51_w.get("pos", b._pos) as Vector2).x + (40.0 if r51_w.get("kind", &"wall_l") == &"wall_l" else -40.0)  # (spot_x was clamped onto HIS footing)
			if not r51_w.is_empty() and (r51_sx < b.foot_x0() - 2.0 or r51_sx > b.foot_x1() + 2.0):
				var r51_to: Vector2 = b.landing_point(Vector2(r51_sx, b.stand_y() - 8.0))
				var r51_px: float = maxf(1.0, float((RimefangR46.r46_data().get("bound", {}) as Dictionary).get("px_f", 10.0)))
				if t + ceili(r51_to.distance_to(b._pos) / r51_px) + 4 >= int(RimefangR46.r46_data().get("position_max_f", 60)):
					cur["void"] = true
					b.log_ev.append("wall_swipe_void")
					b.fsm.go(&"plan")
					return false
				cur["spot_x"] = r51_to.x  # the run after the landing goes to the wall's own spot
				b._bound_settle(r51_to, 22, 60.0)
				return false
		# R51 end
		return b.run_to(float(cur.get("spot_x", b._pos.x)))
""")
    s = rep(s, """	if k == WALL:
		b.cling_on(cur.get("wall", {}) as Dictionary)
""", """	if k == WALL:
		# R51 begin: lane Q (AUDIT 17): never a cling teleport: still > 80 px from the face (POSITION ran out short of it), the move gives up (PLAN picks again)
		if R51QFixes.on() and absf(b._pos.x - (((cur.get("wall", {}) as Dictionary).get("pos", b._pos)) as Vector2).x) > 80.0:
			cur["void"] = true
			b.log_ev.append("wall_swipe_void")
			b.fsm.go(&"plan")
			return
		# R51 end
		b.cling_on(cur.get("wall", {}) as Dictionary)
""")
    P.write_text(s, encoding="utf-8", newline="\n")
    print("applied 2 hunks")


if __name__ == "__main__":
    main()
