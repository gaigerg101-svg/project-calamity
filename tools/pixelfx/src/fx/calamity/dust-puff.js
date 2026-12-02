// CALAMITY ADDITION. Jump and land dust for a 48 px hero, drawn at 8-24 px: a few round puffs, each shaded in three lit steps (light from the
// top left) with a dark underside, rolling out along the floor and dissolving through the library's ordered dither. No translucency, no glow:
// every pixel is opaque, so the sheet is alpha 0/255 by construction.  kind: "jump" (a small kick at the take-off) or "land" (two fatter
// puffs and a skid line sliding out from the feet).  Origin = the floor point under the hero's feet.
// Original design; uses only core helpers (Rng, ease, smooth) from pixelfx.
import { Rng, fit, smooth, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Dust puff",
  desc: "Jump and land dust: round three-step puffs roll out from the feet along the floor, swell a little, then shrink and dither away.",
  tags: ["dust", "movement", "jump", "land", "ground", "one-shot", "calamity"],
  size: [32, 20],
  origin: [16, 18],
  duration: 0.42,
  loop: false,
  fps: 30,
  bg: "ground",
  // palette: dark to light, the steel ramp of art/palette.json (ramps.steel)
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], kind: "land", seed: 5 },
};

// per kind: puffs per side as [start x, end x, end rise, start r, end r, delay s, life s]
const KINDS = {
  land: { skid: 0.07, side: [[2, 8, 2, 2.4, 3.4, 0, 0.36], [1, 4, 3.5, 1.7, 2.3, 0.03, 0.3]] },
  jump: { skid: 0, side: [[1, 6, 1.5, 1.6, 2.6, 0, 0.3], [0, 3, 3.5, 1.2, 1.8, 0.04, 0.26]] },
};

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
  const K = KINDS[o.kind] ?? KINDS.land, C = fit(o.palette, 4), R = new Rng(o.seed);
  // the skid: a one-pixel line shoved along the floor in the first frames of a landing
  if (K.skid && t < K.skid) {
    const w = 3 + Math.round(ease.outQuad(t / K.skid) * 6);
    for (let x = -w; x <= w; x++) p.px(x, -1, Math.abs(x) > w - 2 ? C[1] : C[2]);
  }
  for (const side of [-1, 1])
    for (const [x0, x1, rise, r0, r1, delay, life] of K.side) {
      const j = R.range(0.9, 1.1), u = clamp((t - delay * j) / (life * j), 0, 1);
      if (t < delay * j || u >= 1) continue;
      const e = ease.outQuad(u), r = (r0 + (r1 - r0) * clamp(u * 1.6, 0, 1)) * (1 - 0.45 * smooth(0.6, 1, u));
      const cx = side * (x0 + (x1 - x0) * e * j), cy = -r * 0.85 - rise * e;
      puff(p, cx, cy, r, 1 - smooth(0.55, 1, u), C);
    }
}
