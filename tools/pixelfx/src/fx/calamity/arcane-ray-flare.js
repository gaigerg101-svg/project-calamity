// CALAMITY ADDITION (Night 02 A4): the two ends of the Arcanum beam, from the source flare and the end flare of pixelfx arcane/arcane-beam (same repo,
// same licence): `end: 0` = the flare at the palm (a bright disc in violet rings, four rays spinning), `end: 1` = the impact at the far end (a hotter
// disc, a fan of rays sprayed back along the beam, sparks thrown back). Solid pixels. One shot, swelling with the beam. Origin = the disc's centre.
import { PAL, fit, rand, TAU, WHITE } from "../../core/index.js";

const D = 0.5;

export const meta = {
  name: "Arcane ray flare",
  desc: "The palm flare (end 0) or the impact (end 1) of the Arcanum beam: a bright disc in violet rings with rays.",
  tags: ["arcane", "beam", "flare", "impact", "one-shot", "calamity"],
  size: [48, 48],
  origin: [24, 24],
  duration: D,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: PAL.arcane, end: 0, seed: 10 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = t / D, fr = Math.floor(t * 30 + 1e-6);
  const env = ph < 0.15 ? ph / 0.15 : ph > 0.55 ? Math.max(0, (1 - ph) / 0.45) : 1;
  if (env < 0.1) return;
  const R = (o.end ? 6.5 : 5.5) * env;
  // rays: four spinning at the palm, a fan sprayed back along the beam at the end
  const n = o.end ? 7 : 4;
  for (let i = 0; i < n; i++) {
    const a = o.end ? Math.PI + (i - (n - 1) / 2) * 0.42 + Math.sin(ph * TAU * 3 + i) * 0.08 : ph * TAU * 2.5 + (i * TAU) / n;
    const l = (o.end ? 11 : 9) * env * (0.75 + 0.25 * Math.sin(ph * TAU * 6 + i * 1.7));
    p.line(Math.cos(a) * R * 0.6, Math.sin(a) * R * 0.6, Math.cos(a) * l, Math.sin(a) * l, i % 2 ? C[6] : WHITE);
  }
  p.circle(0, 0, R + 1.5, C[2]);
  p.circle(0, 0, R, C[4]);
  p.circle(0, 0, R * 0.72, C[6]);
  p.circle(0, 0, R * 0.42, WHITE);
  // sparks thrown back from the end, each on its own line, cooling as they go
  if (o.end) {
    for (let i = 0; i < 9; i++) {
      const a = Math.PI + (rand(i, o.seed) - 0.5) * 2.1, k = ((ph * 1.6 + i * 0.11) % 1), d = R + 4 + k * 17;
      if (k > 0.85 || rand(fr, i) < 0.15) continue;
      p.px(Math.cos(a) * d, Math.sin(a) * d, k < 0.4 ? WHITE : k < 0.7 ? C[6] : C[4]);
    }
  }
}
