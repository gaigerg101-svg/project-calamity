// CALAMITY ADDITION (Run 10 C1, lane C): three candidate bodies for the bow laser, each a SEAMLESS beam segment `length` px long that the
// game lays end to end along the aim (like calamity/arcane-ray). Every wobble, pulse, strand and rib repeats every `period` px (20), and
// the pieces sit at multiples of 20 px along the beam, so piece k + 1 continues piece k. Solid pixels (a shader), no dither.
//   style "lance": the banded body of pixelfx arcane/arcane-beam (white core, pale band, two coloured bands, pulses running down it), thinner
//                  and harder-edged than the magic beam.
//   style "helix": arcane-beam's twisting strands: a thin white core and two bright strands crossing round it every half period.
//   style "rail":  scifi/tractor-beam's rings of light climbing the beam: a hard core with bright ribs every 10 px racing outward.
// Same repo, same licence (MIT): arcane-beam's body adapts Sprite Fusion's open-source energy beam, MIT, (c) 2026 Hugo Duprez.
import { PAL, fit, fract, TAU, WHITE } from "../../core/index.js";

const D = 0.4;

export const meta = {
  name: "Bow laser",
  desc: "A teal laser segment in three styles (lance, helix, rail); segments tile end to end. One shot: swells in, holds, thins out.",
  tags: ["beam", "laser", "bow", "directional", "one-shot", "calamity"],
  size: [64, 40],
  origin: [8, 20],
  duration: D,
  loop: false,
  fps: 30,
  bg: "sky",
  options: { palette: PAL.arcane, length: 40, width: 3.6, style: "lance", period: 20 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = t / D, L = o.length, P = o.period, K = TAU / P;
  // in over the first 2 drawings, held, thinning out over the last 40%
  const env = ph < 0.15 ? ph / 0.15 : ph > 0.6 ? Math.max(0, (1 - ph) / 0.4) : 1;
  if (env < 0.15) return;
  const W = o.width * env, R = Math.ceil(W) + 4;
  if (o.style === "muzzle") {
    // the bow laser's muzzle: a small hot disc (at most 9 px across) with two short glints along the beam, just in front of the bow
    const r = 2.6 * env;
    p.circle(0, 0, r + 1, C[2]);
    p.circle(0, 0, r, C[4]);
    p.circle(0, 0, r * 0.6, WHITE);
    if (ph > 0.1 && ph < 0.5) { p.px(-4, 0, C[6]); p.px(4, 0, C[6]); }
    return;
  }
  if (o.style === "helix") {
    p.shade(0, -R, L + 2, R + 1, (x, y) => {
      const yy = y - 0.5, q = Math.abs(yy);
      // two strands, half a turn apart, crossing on the axis twice a period
      for (let s = 0; s < 2; s++) {
        const a = x * K - ph * TAU * 3 + s * Math.PI, off = Math.sin(a) * (W + 0.6);
        if (Math.abs(yy - off) < 0.75) return Math.cos(a) > 0 ? WHITE : C[5];
      }
      if (q < 0.9) return WHITE;
      if (q < 1.9 * env + 0.2) return fract(x / P - ph * 3) < 0.15 ? C[6] : C[4];
      return undefined;
    });
    return;
  }
  if (o.style === "rail") {
    p.shade(0, -R, L + 2, R + 1, (x, y) => {
      const q = Math.abs(y - 0.5);
      // a rib every 10 px, racing down the beam; its rim pushes out past the body as it passes
      const u = fract((x - ph * 90) / 10), rib = u < 0.2;
      const w = W + (rib ? 1.6 : 0);
      if (q > w) return undefined;
      if (q < 1.0) return WHITE;
      if (rib) return q < w - 1 ? C[6] : C[5];
      return q < w - 1.2 ? C[5] : C[3];
    });
    return;
  }
  // lance (default)
  p.shade(0, -R, L + 2, R + 1, (x, y) => {
    const w = W * (1 + 0.08 * Math.sin(x * K - ph * TAU * 4));
    const q = Math.abs(y - 0.5);
    if (q > w) return undefined;
    const pulse = fract(x / P - ph * 3) < 0.12 ? 1 : 0;
    let lv = q < 1.0 ? 0 : q < 1.9 ? 1 : q < w - 0.7 ? 2 : 3;
    lv = Math.max(0, lv - pulse);
    return [WHITE, C[6], C[4], C[2]][lv];
  });
}
