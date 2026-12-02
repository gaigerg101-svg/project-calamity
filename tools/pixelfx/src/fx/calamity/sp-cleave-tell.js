// CALAMITY ADDITION (Run 10 C2, lane C): the Charged Cleave's hold tell (lead, b3): while he holds the chop, a crimson glow gathers on the
// ground under the blade and grows, sparks rising off it faster and faster; at the full charge it is bright and wide (0.43 s = 26 ticks).
// Drawn in the manner of the library's charge-up effects (arcane/spell-charge, lightning/charge-up): a growing ground ellipse in hard ramp
// steps plus rising motes.
import { fit, Rng, WHITE } from "../../core/index.js";

export const meta = {
  name: "sp-cleave-tell",
  desc: "Charged Cleave hold: a crimson ground glow that grows under the blade, motes rising faster as the charge fills.",
  tags: ["calamity", "special", "charge", "tell", "one-shot"],
  size: [64, 40],
  origin: [32, 34],
  duration: 0.44,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"], seed: 3 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), u = Math.min(1, t / meta.duration), R = new Rng(o.seed);
  const rx = 6 + 18 * u, ry = 1.5 + 2.5 * u;
  p.shade(-rx - 1, -ry - 1, rx + 1, ry + 1, (x, y) => {
    const q = (x / rx) ** 2 + (y / ry) ** 2;
    if (q > 1) return undefined;
    return q < 0.15 * u ? WHITE : q < 0.45 ? (u > 0.6 ? C[3] : C[2]) : q < 0.8 ? C[1] : C[0];
  });
  for (let i = 0; i < 14; i++) {
    const x0 = R.range(-rx, rx), sp = R.range(30, 70) * (0.5 + u), st = R.range(0, 0.4);
    const age = t - st;
    if (age < 0) continue;
    const y = -age * sp;
    if (y < -30) continue;
    p.px(x0, y, age < 0.08 ? WHITE : C[3]);
  }
}
