import { fit } from "../../core/index.js";
import { clip, bayer } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Night 02 B3, lane B), in the manner of holy/holy-pillar and holy/smite: a COLUMN of light that stands on the
// floor and goes up out of the screen. A thin line first, then it swells to full width, a white core inside a pale body inside a gold
// edge that breaks into a dither, motes rise through it, a flat ring of light on the floor; it holds, then narrows and is gone.
// 15 frames at 30 fps. `palette`: gold (the pillars) or violet (the time stop's sigils). The origin is the floor point, centre.
export const meta = {
  name: "World holy column",
  desc: "A column of light that swells, holds and narrows: a white core, a pale body, a broken gold edge, rising motes, a ring on the floor.",
  tags: ["holy", "pillar", "column", "light", "one-shot"],
  size: [60, 240],
  origin: [30, 236],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0"], half: 14, seed: 3, height: 232 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), u = t / meta.duration, H = o.height ?? 232;
  // the width over the life: a line, a rush to full, a hold with a shimmer, a narrowing
  const w = u < 0.07 ? 1 : u < 0.2 ? 1 + (o.half - 1) * ((u - 0.07) / 0.13) ** 0.6 : u < 0.62 ? o.half + 1.2 * Math.sin(u * 60) : o.half * Math.max(0, 1 - (u - 0.62) / 0.38);
  const wi = Math.round(w);
  if (wi < 1) return;
  for (let y = 0; y < H; y++) {
    for (let x = -wi; x <= wi; x++) {
      const k = Math.abs(x) / Math.max(1, wi);
      let c;
      if (k < 0.3) c = C[4];                                           // white core
      else if (k < 0.62) c = C[3];                                     // pale body
      else if (k < 0.86) c = ((x + y) & 1) ? C[3] : C[2];              // a dither into the gold
      else c = bayer(x, y) < 0.5 ? C[2] : (bayer(x, y + 2) < 0.4 ? C[1] : null);  // the broken edge
      if (c !== null && !(y > H - 30 && bayer(x + 1, y) < (y - (H - 30)) / 30)) q.px(x, -y, c);  // the top thins into the dark in a dither
    }
  }
  // motes rising through it
  for (let i = 0; i < 9; i++) {
    const x = ((i * 53) % (2 * wi + 1)) - wi, y = ((u * 260 + i * 41) % H);
    q.px(x * 0.8, -y, C[4]);
  }
  // the flat ring of light on the floor
  const rr = wi * 1.9 + 4;
  q.ellipse(0, 0, rr, 3, u < 0.5 ? C[4] : C[2]);
  if (u < 0.2) q.ellipse(0, 0, rr * 1.5, 4, C[3]);
}
