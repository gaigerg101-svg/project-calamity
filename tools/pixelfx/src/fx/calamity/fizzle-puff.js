// CALAMITY ADDITION. The Arcanum fizzle: a spell with no mana behind it fails at the palm. A few grey-violet puffs rise and thin away
// (three lit steps, light from the top left, like the dust puff) and three dim sparks fall. Small (about 20 px) and weak on purpose.
// Origin = the palm. Original design from core helpers (Rng, ease, smooth); cousin of pixelfx spawn/poof, shrunk to hand size.
import { Rng, fit, smooth, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Fizzle puff",
  desc: "A failed cast: a few small grey-violet puffs rise from the palm and thin away, three dim sparks fall.",
  tags: ["arcane", "fizzle", "fail", "one-shot", "calamity"],
  size: [32, 32],
  origin: [16, 24],
  duration: 0.45,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff"], seed: 6 },
};

function puff(p, cx, cy, r, C) {
  if (r < 0.7) return;
  p.shade(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, (x, y, out) => {
    const dx = x - cx, dy = y - cy;
    if (dx * dx + dy * dy > r * r) return;
    const lit = (-0.55 * dx - 0.75 * dy) / r;
    out.c = lit > 0.45 ? C[3] : lit > -0.05 ? C[2] : lit > -0.55 ? C[1] : C[0];
    out.a = 1;
  });
}

export function draw(p, t, o) {
  const C = fit(o.palette, 4), R = new Rng(o.seed);
  for (let i = 0; i < 4; i++) {
    const dx = R.range(-6, 6), delay = i * 0.03, life = R.range(0.26, 0.36), u = clamp((t - delay) / life, 0, 1);
    if (t < delay || u >= 1) continue;
    const e = ease.outQuad(u), r = (1.6 + 1.6 * clamp(u * 1.5, 0, 1)) * (1 - 0.5 * smooth(0.55, 1, u));
    puff(p, dx * e, -3 - 9 * e, r, C);
  }
  for (let i = 0; i < 3; i++) {
    const u = clamp((t - 0.02) / 0.3, 0, 1);
    if (u >= 1 || (u > 0.6 && i % 2)) continue;
    p.px((i - 1) * 6 * ease.outQuad(u), -4 + 7 * u * u - 5 * u, i ? C[2] : C[3]);
  }
}
