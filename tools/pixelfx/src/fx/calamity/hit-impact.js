// CALAMITY ADDITION. The everyday hit, drawn small enough for a 48 px hero: a 2-frame white flash (diamond core, one long ray along
// the blow, a short stub behind, two unequal arms across), then a cone of streaks that decelerate, droop and cool white to crimson.
// Origin = the contact point. Directions come from the `aim` option (radians, 0 = right, clockwise on screen), so the droop stays downwards
// at every angle; the game picks the nearest of the pre-rendered aims and mirrors with flip_h.
// The cross-flare shape (long ray, white diamond) is adapted from pixelfx impacts/hit-spark, which in turn adapts Sprite Fusion's open-source impact
// (https://www.spritefusion.com/pixel-art-vfx/impact), MIT License, Copyright (c) 2026 Hugo Duprez.
import { Rng, fit, smooth, clamp } from "../../core/index.js";

export const meta = {
  name: "Hit impact",
  desc: "A small, punchy hit at the contact point: a white diamond flash with a long ray along the blow, then a fan of streaks that slow, droop and cool from white to crimson.",
  tags: ["impact", "hit", "spark", "combat", "directional", "one-shot", "calamity"],
  size: [64, 64],
  origin: [32, 32],
  duration: 0.3,
  loop: false,
  fps: 30,
  bg: "ground",
  // palette: Ferrum ramp dark to bright, then the white heart (art/palette.json ramps.ferrum + white)
  options: { palette: ["#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"], aim: 0, seed: 7 },
};

// one ray of the cross: fat at the root, a hair at the tip, white cooling outward
function ray(p, a, L, w, C) {
  const c = Math.cos(a), s = Math.sin(a);
  for (let d = 1; d <= L; d += 0.5) {
    const u = d / L, hw = w * Math.pow(1 - u, 1.4);
    const col = u < 0.45 ? C[4] : u < 0.8 ? C[3] : C[2];
    p.px(c * d, s * d, col);
    if (hw > 0.5) for (const e of [-0.5, 0.5]) p.px(c * d - s * e, s * d + c * e, u < 0.4 ? C[4] : C[3]);
  }
}

// the core: a crisp white diamond with a salmon rim
function diamond(p, r, C) {
  for (let dy = -r - 1; dy <= r + 1; dy++)
    for (let dx = -r - 1; dx <= r + 1; dx++) {
      const m = Math.abs(dx) + Math.abs(dy);
      if (m <= r) p.px(dx, dy, C[4]);
      else if (m === r + 1) p.px(dx, dy, C[3]);
    }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 5), R = new Rng(o.seed), A = o.aim, tilt = R.range(-0.06, 0.06);
  // the flash: two frames of cross, then only the long ray lingers
  const arms = [
    [A + tilt, 15, 2], [A + Math.PI + tilt, 5, 2], [A - Math.PI / 2 + tilt, 8, 2], [A + Math.PI / 2 + tilt, 5, 2], [A - Math.PI / 4 + tilt, 3, 1],
  ];
  if (t < 0.025) {
    for (const [a, L, w] of arms) ray(p, a, L, w, C);
    diamond(p, 3, C);
  } else if (t < 0.058) {
    for (const [a, L, w] of arms) ray(p, a, L * 1.3, w * 0.6, C);
    diamond(p, 2, C);
  } else if (t < 0.092) {
    ray(p, arms[0][0], arms[0][1] * 1.35, 0.6, [C[0], C[1], C[2], C[3], C[3]]);
    p.px(0, 0, C[4]);
  }
  // the fan: streaks thrown along the blow, braked by drag, drooping a little, cooling white -> crimson
  const TAU = 0.085, G = 190;
  for (let i = 0; i < 10; i++) {
    const a = A + R.range(-0.62, 0.62), v = R.range(170, 310), life = R.range(0.17, 0.27), t0 = i > 7 ? R.range(0.01, 0.03) : 0;
    const s = t - 0.017 - t0;
    if (s < 0 || s > life) continue;
    const at = (q) => {
      const k = TAU * (1 - Math.exp(-Math.max(q, 0) / TAU));
      return [Math.cos(a) * v * k, Math.sin(a) * v * k + 0.5 * G * q * q];
    };
    const [x, y] = at(s), [x0, y0] = at(s - 0.03), u = s / life;
    const col = u < 0.38 ? C[4] : u < 0.62 ? C[3] : u < 0.85 ? C[2] : C[1];
    p.line(x0, y0, x, y, col, clamp(1.6 - u * 1.2, 0, 1));
  }
  // a few hot chips knocked off, one pixel each
  for (let i = 0; i < 4; i++) {
    const a = A + R.range(-1.0, 1.0), v = R.range(80, 170), life = R.range(0.15, 0.24), s = t - 0.025;
    if (s < 0 || s > life) continue;
    const k = TAU * (1 - Math.exp(-s / TAU)), u = s / life;
    p.dot(Math.cos(a) * v * k, Math.sin(a) * v * k + 0.5 * G * s * s, u < 0.5 ? C[3] : C[2], 1 - smooth(0.6, 1, u));
  }
}
