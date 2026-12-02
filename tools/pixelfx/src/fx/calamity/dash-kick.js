// CALAMITY ADDITION (Run 03 A1). The dash's kick-off dust for a hero who dashes to the RIGHT from the ground: the push shoves four fat
// puffs backwards (to the LEFT) and low along the floor, a one-pixel skid line is torn along the floor in the first frames, and four
// specks of grit are thrown up and back. Each puff is shaded in three lit steps (light from the top left) with a dark underside and
// dissolves through the library's ordered dither. Reuses the puff shading of calamity/dust-puff (jump and land); this one is fatter,
// lower and goes one way only. Origin = the floor point under the hero's feet at the start of the dash. Opaque pixels only.
// Original design; uses only core helpers (Rng, ease, smooth, clamp).
import { Rng, fit, smooth, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Dash kick",
  desc: "Dash kick-off dust: five fat three-step puffs shoved backwards along the floor, a skid line and flying grit, then dithering away.",
  tags: ["dust", "dash", "movement", "ground", "one-shot", "calamity"],
  size: [60, 28],
  origin: [44, 25],
  duration: 0.46,
  loop: false,
  fps: 30,
  bg: "ground",
  // palette: the steel ramp of art/palette.json (ramps.steel), dark to bright
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], seed: 5 },
};

// puffs: [start x, end x (negative = behind), end rise, start r, end r, delay s, life s]
const PUFFS = [
  [4, -9, 0.5, 4.6, 6.4, 0, 0.38],
  [1, -18, 1.0, 4.0, 5.8, 0.01, 0.4],
  [-2, -28, 1.8, 3.2, 4.8, 0.03, 0.38],
  [5, -4, 4.2, 2.8, 4.0, 0.02, 0.32],
  [-6, -34, 2.6, 2.0, 3.0, 0.06, 0.32],
];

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
  // the skid line: a pixel line torn along the floor behind the feet in the first frames
  if (t < 0.1) {
    const w = 5 + Math.round(ease.outQuad(t / 0.1) * 22);
    for (let x = 3; x >= -w; x--) p.px(x, -1, x < -w + 3 ? C[1] : x > -2 ? C[3] : C[2]);
  }
  for (const [x0, x1, rise, r0, r1, delay, life] of PUFFS) {
    const j = R.range(0.92, 1.08), u = clamp((t - delay * j) / (life * j), 0, 1);
    if (t < delay * j || u >= 1) continue;
    const e = ease.outQuart(u), r = (r0 + (r1 - r0) * clamp(u * 1.5, 0, 1)) * (1 - 0.5 * smooth(0.6, 1, u));
    const cx = x0 + (x1 - x0) * e * j, cy = -r * 0.8 - rise * e;
    puff(p, cx, cy, r, 1 - smooth(0.5, 1, u), C);
  }
  // grit: four specks thrown up and back, falling back to the floor
  for (let i = 0; i < 6; i++) {
    const vx = -R.range(70, 160), vy = -R.range(55, 115), d = R.range(0, 0.04), s = Math.max(0, t - d);
    if (t < d) continue;
    const x = 1 + vx * s, y = vy * s + 190 * s * s - 2;
    if (y > -1 || s > 0.3) continue;
    p.dot(x, y, i & 1 ? C[3] : C[2], 1 - smooth(0.18, 0.3, s));
  }
}
