// CALAMITY ADDITION (Run 03 A1). The dash's start burst, drawn like the pixelfx impacts/impact-frame (white frame, inverted frame, burst
// lines pulling out past the edge) but small: a 38 px starburst for a hero who dashes to the RIGHT. Frame 0: a solid white spiky star
// (the hit-frame), frame 1: the same star inverted into the dark steel with white lines rushing out of it, frames 2 to 7: a ring of
// radial spike lines pulls outward and thins (white, steel, lavender), the lines behind him (to the LEFT) run longer than the ones in front.
// Origin = the centre of the burst (the hero's body centre). Solid pixels only (the tail frames dither), no light buffer.
// Original design; the frame idea is adapted in spirit from pixelfx impacts/impact-frame (itself after anime impact frames).
import { Rng, fit, clamp, ease, TAU } from "../../core/index.js";

export const meta = {
  name: "Dash burst",
  desc: "A small impact-frame starburst at the start of a dash: a white spiky star, an inverted frame, then radial lines pull out and thin away.",
  tags: ["dash", "impact", "burst", "anime", "movement", "one-shot", "calamity"],
  size: [58, 52],
  origin: [32, 26],
  duration: 0.27,
  loop: false,
  fps: 30,
  bg: "dark",
  // palette: the steel ramp of art/palette.json, dark to bright
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], lines: 15, seed: 19 },
};

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
const FPS = 30;

// the spiky star core: its radius at angle a (changes a little every frame)
const star = (a, ph, k) => (6.2 + 3.2 * Math.abs(Math.sin(a * 4 + ph)) + 2.4 * Math.abs(Math.sin(a * 9 + ph * 2.3)) + 1.1 * Math.sin(a * 17 + ph)) * k;

export function draw(p, t, o) {
  const C = fit(o.palette, 4), R = new Rng(o.seed);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= 8) return; // eight frames, then empty
  const N = o.lines;
  // the lines: fixed per seed, each its own angle, inner radius, length and weight; longer behind him (toward -x)
  const lines = Array.from({ length: N }, (_, i) => {
    const a = ((i + R.range(0.1, 0.9)) / N) * TAU, back = 0.5 - 0.5 * Math.cos(a); // 1 straight back (left), 0 forward
    return { a, inner: R.range(2, 5), len: (R.range(3.5, 6.5) + back * 3.5) * (R.chance(0.2) ? 1.3 : 1), thick: R.chance(0.22) };
  });
  const ph = [R.range(0, TAU), R.range(0, TAU)];
  if (f < 2) {
    // frame 0 white star on nothing, frame 1 the dark star with white lines rushing out of it
    const inv = f === 1, k = f === 0 ? 1 : 1.12;
    p.shade(-26, -26, 26, 26, (x, y, out) => {
      const rho = Math.hypot(x, y * 1.05), a = Math.atan2(y, x), core = star(a, ph[f], k);
      if (rho > core) return;
      out.c = inv ? (rho < core - 2.2 ? C[0] : C[1]) : rho < core - 1.6 ? C[3] : C[2];
      out.a = 1;
    });
    if (inv)
      for (const l of lines) {
        const c = Math.cos(l.a), s = Math.sin(l.a), r0 = star(l.a, ph[1], 1.12) + 1;
        for (let d = r0; d <= r0 + l.len * 1.2; d += 0.5) p.px(c * d, s * d * 0.9, d < r0 + l.len * 0.6 ? C[3] : C[2]);
      }
    return;
  }
  // frames 2..7: the lines pull out and thin, the rim of the star ring stays a moment
  const g = f - 2, u = g / 5;
  for (const l of lines) {
    const c = Math.cos(l.a), s = Math.sin(l.a);
    const r0 = 9 + ease.outQuad(clamp(u * 1.1)) * (3.5 + l.len * 0.45) + l.inner * 0.3;
    const len = Math.max(1, l.len * 1.15 * (1 - u * 0.7));
    for (let d = 0; d <= len; d += 0.5) {
      const dd = d / len;
      const keep = 1 - clamp((u - 0.4) / 0.6) * 0.95 * (0.35 + dd * 0.65);
      const x = c * (r0 + d), y = s * (r0 + d) * 0.9;
      if (keep < BAYER[((Math.round(y) & 3) << 2) | (Math.round(x) & 3)]) continue;
      p.px(x, y, dd < 0.34 ? (u < 0.5 ? C[3] : C[2]) : dd < 0.7 ? C[2] : C[1]);
      if (l.thick && g < 3 && dd < 0.5) p.px(x - s * 0.9 * 0.5 + 0.0, y + c * 0.5, C[2]);
    }
  }
  // a crack ring of single pixels where the core was, hot for two frames
  if (g < 3) {
    const rr = 8 + g * 3;
    for (let i = 0; i < 36; i++) {
      if ((i + g) % 3 === 0) continue;
      const a = (i / 36) * TAU;
      p.px(Math.cos(a) * rr, Math.sin(a) * rr * 0.9, g === 0 ? C[3] : g === 1 ? C[2] : C[1]);
    }
  }
}
