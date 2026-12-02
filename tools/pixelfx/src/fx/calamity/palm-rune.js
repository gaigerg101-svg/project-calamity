// CALAMITY ADDITION. A small rune ring turning at the casting palm, facing the viewer (not on the floor): a broken outer ring that turns
// one way, an inner diamond that turns the other, four ticks, a bright heart that pulses. Loops. Origin = the ring centre. 22 px across.
// Original design from core painter helpers (ring, line, px). Palette = the Arcanum ramp (dark to bright, then white).
import { fit, WHITE, TAU } from "../../core/index.js";

export const meta = {
  name: "Palm rune",
  desc: "A small rune ring at the palm: a broken outer ring turning one way, an inner diamond turning the other, ticks and a pulsing heart.",
  tags: ["arcane", "rune", "cast", "palm", "loop", "calamity"],
  size: [28, 28],
  origin: [14, 14],
  duration: 0.8,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], r: 9, seed: 2 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), ph = t / meta.duration, R = o.r, fr = Math.floor(t * 30 + 1e-6);
  // the outer ring: eight dashes, six drawn, turning with the loop
  const base = ph * TAU;
  for (let i = 0; i < 8; i++) {
    if (i % 4 === 3) continue;
    const a0 = base + (i * TAU) / 8, a1 = a0 + TAU / 12;
    p.arc(0, 0, R, 1, a0, a1, i % 2 ? C[2] : C[3]);
  }
  p.ring(0, 0, R - 3, 1, C[1]);
  // the inner diamond, turning the other way
  const q = -ph * TAU;
  for (let i = 0; i < 4; i++) {
    const a = q + (i * TAU) / 4, b = q + ((i + 1) * TAU) / 4, r = R - 4;
    p.line(Math.cos(a) * r, Math.sin(a) * r, Math.cos(b) * r, Math.sin(b) * r, C[2]);
  }
  // ticks at the four quarters
  for (let i = 0; i < 4; i++) {
    const a = (i * TAU) / 4 + Math.PI / 4;
    p.px(Math.cos(a) * (R + 2), Math.sin(a) * (R + 2), C[3]);
  }
  // the heart pulses between two sizes
  const big = Math.floor(ph * 6) % 2;
  p.circle(0, 0, big ? 2.2 : 1.4, C[3]);
  p.px(0, 0, WHITE);
  if (fr % 6 === 0) p.px(R + 3, 0, WHITE);
}
