// CALAMITY ADDITION (Night 02 A4): the body of pixelfx arcane/arcane-beam (a white core, banded violet edges, pulses running down it; same repo, same
// licence), cut into a SEAMLESS segment `length` px long so the game lays segments end to end along the aim (16 angles are pre-rendered; a long beam
// in one sheet would not fit the effect sheet budget). SOLID pixels, no dither: a 2 px white core, a pale band, two violet bands (Arcanum 3 and 2) and
// a wobbling edge. Every wobble and pulse repeats exactly every `length` px, so segment k + 1 continues segment k. One shot: the beam swells in over the
// first drawings, holds, thins out. Origin = the segment's start, on the beam's axis.
import { PAL, fit, fract, TAU, WHITE } from "../../core/index.js";

const D = 0.5;

export const meta = {
  name: "Arcane ray",
  desc: "A violet beam segment: a solid white core, banded violet edges, bright pulses running down it; segments tile end to end. One shot.",
  tags: ["arcane", "beam", "ray", "magic", "directional", "one-shot", "calamity"],
  size: [64, 48],
  origin: [8, 24],
  duration: D,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: PAL.arcane, length: 40, width: 5.2, seed: 10 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = t / D, L = o.length, K = TAU / L;
  // the swell: in over the first 3 drawings, held, thinning out over the last third
  const env = ph < 0.2 ? ph / 0.2 : ph > 0.62 ? Math.max(0, (1 - ph) / 0.38) : 1;
  if (env < 0.12) return;
  const W = o.width * env;
  // a shader, so the rotated copies (16 aims) stay solid: every destination pixel asks "what colour am I?". The segment runs 2 px past L so the next
  // one (placed every L px, rounded to a whole pixel) overlaps it and no seam shows; every term repeats over L.
  p.shade(0, -Math.ceil(W) - 2, L + 2, Math.ceil(W) + 3, (x, y) => {
    const w = W * (1 + 0.07 * Math.sin(x * K * 2 - ph * TAU * 4));
    const q = Math.abs(y - 0.5);  // distance from the axis, which lies between rows 0 and 1
    if (q > w) return;
    const pulse = fract(x / L - ph * 3) < 0.1 ? 1 : 0;
    let lv = q < 1.0 ? 0 : q < 2.2 ? 1 : q < w - 1.6 ? 2 : q < w - 0.6 ? 3 : 4;
    lv = Math.max(0, lv - pulse);
    return [WHITE, C[6], C[4], C[3], C[2]][lv];
  });
}
