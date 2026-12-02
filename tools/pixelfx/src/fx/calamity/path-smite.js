import { ease, fit, rand, seg, smooth, TAU, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the Ichor extra of every path finisher (data/upgrade_paths.json "ichor_extra" = path_smite). A small
// fork written for a 48 px hero from the idea of pixelfx holy/smite (a column of light from above and a burst where it lands). The library smite is
// 2+ s; a finisher extra lasts under 0.7 s: a thin line drops, swells to a gold column with a white core, holds, then narrows away, motes rising
// along it and a flat ring at the foot. The origin is the hero's feet 8 px ahead of him; the column stands 46 px in front of that, beside the path's
// own finisher.
export const meta = {
  name: "Path: Smite (Ichor extra)",
  desc: "A thin line drops from the sky, swells into a gold column with a white core, motes rise along it, a ring spreads at the foot, it narrows away.",
  tags: ["finisher", "holy", "smite", "column", "gold", "ichor", "one-shot", "path"],
  size: [170, 130],
  origin: [30, 120],
  duration: 0.66,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#8a4410", "#8a4410", "#e08a14", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], height: 92, seed: 41 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 8), cx = 46, Hh = o.height, fr = Math.floor(t * 30 + 1e-6);
  const drop = ease.outQuart(seg(t, 0, 0.07)), top = Hh * drop;
  const w = (t < 0.07 ? 0.7 : 1 + 6.5 * ease.outQuart(seg(t, 0.07, 0.17))) * (1 - smooth(0.34, 0.62, t));
  if (w > 0.3 && top > 1) {
    for (let y = 0; y > -top; y--) {
      const f = -y / Hh, hw = w * (1 - 0.35 * f) + 0, ih = Math.floor(hw);
      for (let dx = -ih; dx <= ih; dx++) {
        const q = Math.abs(dx) / Math.max(0.8, hw);
        // the edge flickers out in dither so the column breathes without a glow
        if (q > 0.9 && (dx + y + fr) % 2) continue;
        p.px(cx + dx, y, q > 0.8 ? C[3] : q > 0.55 ? C[4] : q > 0.3 ? C[5] : t < 0.2 ? WHITE : C[6]);
      }
    }
    // the head of the line as it drops
    if (t < 0.07) { p.px(cx, -top, WHITE); p.px(cx, -top - 1, C[5]); }
  }
  // the flash and the flat ring at the foot
  if (t > 0.04 && t < 0.4) {
    const k = ease.outQuart(seg(t, 0.04, 0.3)), R = 6 + 16 * k, RY = Math.max(1, R * 0.28);
    for (let s = 0; s < Math.round(R * 9); s++) {
      const a = (s / Math.round(R * 9)) * TAU;
      p.px(cx + R * Math.cos(a), -1 + RY * Math.sin(a), t < 0.16 ? C[6] : t < 0.28 ? C[5] : C[3]);
    }
    if (t < 0.12) for (let x = -10; x <= 10; x++) p.px(cx + x, 0, x * x < 40 ? WHITE : C[5]);
  }
  // motes rising along the column
  for (let i = 0; i < 12; i++) {
    const ts = 0.08 + 0.2 * rand(o.seed, i, 1), age = t - ts, life = 0.3;
    if (age < 0 || age > life) continue;
    const x = cx + (rand(o.seed, i, 2) - 0.5) * 2 * 11, y = -3 - age * (70 + 50 * rand(o.seed, i, 3));
    p.px(x, y, age < life * 0.5 ? C[6] : C[4]);
  }
}
