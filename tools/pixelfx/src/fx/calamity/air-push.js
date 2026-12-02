// CALAMITY ADDITION (Run 18 lane B). The double jump's push off the air, for a 48 px hero: under his boots a short burst of round puffs
// shoved DOWN and out (the air he kicked), each shaded in three lit steps like dust-puff's, with two pale streaks torn straight down
// between them; it all dithers away through the library's ordered dither. No ring, no gold, no translucency (alpha 0/255).
// Origin = the point under his boots where he pushed off. Original design; uses only core helpers.
import { Rng, fit, smooth, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Air push",
  desc: "A double jump's push off the air: round puffs shoved down and out from the boots with two streaks torn straight down, dithering away.",
  tags: ["air", "jump", "double jump", "movement", "one-shot", "calamity"],
  size: [44, 34],
  origin: [22, 4],
  duration: 0.4,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], seed: 7 },
};

// puffs per side: [start x, end x, end drop, start r, end r, delay s, life s]
const SIDE = [[2, 12, 6, 2.6, 4.2, 0, 0.36], [1, 7, 12, 2.2, 3.4, 0.02, 0.34], [0, 3, 17, 1.8, 2.8, 0.05, 0.3]];

function puff(p, cx, cy, r, alpha, C) {
  if (r < 0.7 || alpha <= 0) return;
  p.shade(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, (x, y, out) => {
    const dx = x - cx, dy = y - cy;
    if (dx * dx + dy * dy > r * r) return;
    const lit = (-0.55 * dx - 0.75 * dy) / r; // top-left light
    out.c = lit > 0.45 ? C[3] : lit > -0.05 ? C[2] : lit > -0.55 ? C[1] : C[0];
    out.a = alpha;
  });
}

export function draw(p, t, o) {
  const C = fit(o.palette, 4), R = new Rng(o.seed);
  // two streaks torn straight down from the boots (bright head, steel body), first in the burst and first to go
  for (const sx of [-2, 2]) {
    const u = clamp(t / 0.22, 0, 1);
    if (u >= 1) continue;
    const head = 2 + Math.round(ease.outQuad(u) * 24), len = Math.round(10 * (1 - u)) + 3;
    for (let k = 0; k < len; k++) {
      const y = head - k;
      if (y < 1) break;
      const fade = k / len + u * 0.6;
      if (fade > 0.95 && (sx + y) % 2) continue;
      p.px(sx, y, k === 0 ? C[3] : k < 3 ? C[2] : C[1]);
    }
  }
  for (const side of [-1, 1])
    for (const [x0, x1, drop, r0, r1, delay, life] of SIDE) {
      const j = R.range(0.9, 1.1), u = clamp((t - delay * j) / (life * j), 0, 1);
      if (t < delay * j || u >= 1) continue;
      const e = ease.outQuad(u), r = (r0 + (r1 - r0) * clamp(u * 1.6, 0, 1)) * (1 - 0.45 * smooth(0.6, 1, u));
      const cx = side * (x0 + (x1 - x0) * e * j), cy = r * 0.6 + drop * e;
      puff(p, cx, cy, r, 1 - smooth(0.5, 1, u), C);
    }
}
