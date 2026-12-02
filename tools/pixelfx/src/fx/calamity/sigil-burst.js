// CALAMITY ADDITION. The Arcanum sigil burst: a flash at the caster's chest, then three rings of light rushing out (each with a ring of rune
// ticks), the last the full reach, and sparks flung off the rim. Everything is opaque pixels (translucency is the library's ordered dither).
// Origin = the burst centre. `reach` is the radius of the last ring in px (the push area).
// Original design from core painter helpers; the rings-and-runes read follows pixelfx arcane/mana-burst. Palette = the Arcanum ramp.
import { fit, rand, ease, WHITE, TAU, clamp } from "../../core/index.js";

export const meta = {
  name: "Sigil burst",
  desc: "A flash at the chest and three rune rings rushing outward to a full reach, sparks flung off the rim, then it thins away.",
  tags: ["arcane", "burst", "area", "one-shot", "calamity"],
  size: [128, 112],
  origin: [64, 56],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], reach: 52, seed: 4 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), reach = o.reach, S = o.seed;
  // 1. the flash (two drawings): a white disc and a cross of rays
  if (t < 0.07) {
    p.circle(0, 0, t < 0.034 ? 6 : 4, WHITE);
    const L = t < 0.034 ? 14 : 9;
    p.line(-L, 0, L, 0, C[3]);
    p.line(0, -L, 0, L, C[3]);
  }
  // 2. three rings, born 0.05 s apart, each rushing out with an ease and thinning at the end
  for (let k = 0; k < 3; k++) {
    const born = k * 0.05, life = 0.26, u = clamp((t - born) / life, 0, 1);
    if (t < born || u >= 1) continue;
    const r = reach * (0.3 + 0.7 * ease.outCubic(u)) * (0.62 + 0.19 * k);
    const col = u < 0.35 ? C[3] : u < 0.7 ? C[2] : C[1];
    const n = Math.ceil(r * TAU * 1.2);
    for (let j = 0; j < n; j++) {
      if (u > 0.55 && j % 2) continue;
      const a = (j / n) * TAU;
      p.px(Math.cos(a) * r, Math.sin(a) * r * 0.86, col);
      if (k === 2 && u < 0.5) p.px(Math.cos(a) * (r - 1), Math.sin(a) * (r - 1) * 0.86, col); // the leading ring is 2 px thick
    }
    // rune ticks riding the ring: short radial dashes, turning with the age
    const ticks = 10 + 2 * k;
    for (let j = 0; j < ticks; j++) {
      const a = (j / ticks) * TAU + u * (k % 2 ? -1 : 1) * 0.9, x = Math.cos(a), y = Math.sin(a) * 0.86;
      p.line(x * (r - 3), y * (r - 3), x * (r - 1), y * (r - 1), j % 3 ? C[2] : WHITE);
    }
  }
  // 3. sparks flung off the rim
  if (t > 0.08 && t < 0.4) {
    const u = (t - 0.08) / 0.32;
    for (let i = 0; i < 14; i++) {
      const a = rand(i, S) * TAU, d = reach * (0.5 + 0.55 * ease.outCubic(u)) * (0.8 + 0.2 * rand(i, S + 1));
      if (u > 0.6 && i % 2) continue;
      p.px(Math.cos(a) * d, Math.sin(a) * d * 0.86 - u * 4, i % 3 ? C[3] : WHITE);
    }
  }
}
