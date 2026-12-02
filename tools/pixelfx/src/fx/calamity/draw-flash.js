// CALAMITY ADDITION. The full-draw tell: the instant a bow reaches full draw a ring snaps in on the string hand and a white diamond pops, then four
// glints fly out and the ring thins away. 6 drawings, about 22 px. Origin = the centre. Palette = the school ramp (dark to bright, then white).
// Original design from core painter helpers (ring, px, line).
import { fit, ease, WHITE, clamp } from "../../core/index.js";

export const meta = {
  name: "Draw flash",
  desc: "A ring snaps in on the hand, a white diamond pops, four glints fly out and the ring thins away: the bow is at full draw.",
  tags: ["tell", "charge", "ready", "one-shot", "calamity"],
  size: [32, 32],
  origin: [16, 16],
  duration: 0.2,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#f8f2e0"] },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), u = clamp(t / meta.duration, 0, 1);
  const r = 10 - 6 * ease.outCubic(clamp(u * 2.2, 0, 1));
  if (u < 0.8) p.ring(0, 0, r, 1, u < 0.4 ? C[4] : C[3], 1);
  if (u < 0.34) {
    for (let d = -3; d <= 3; d++) for (let e = -3; e <= 3; e++) if (Math.abs(d) + Math.abs(e) <= (u < 0.17 ? 3 : 2)) p.px(d, e, WHITE);
  }
  if (u > 0.17 && u < 0.85) {
    const k = (u - 0.17) / 0.68, d = 5 + 9 * ease.outQuad(k);
    for (const [x, y] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      p.px(x * d, y * d, k < 0.5 ? C[4] : C[2]);
      if (k < 0.5) p.px(x * (d - 1), y * (d - 1), C[3]);
    }
  }
}
