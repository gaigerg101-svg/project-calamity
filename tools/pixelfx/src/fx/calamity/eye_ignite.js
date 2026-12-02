import { fit, sparkle, cycle, TAU, WHITE } from "../../core/index.js";
import { GOLD } from "../holy/_lib.js";

// CALAMITY ORIGINAL (Run 60 lane D, the lead's pick 04:15): holy/sunburst at about half its reach (~48 px across) as a ONE-SHOT for the hero's
// eye igniting at the waking (the first wow): the white core and its turning rays swell in, hold a beat and pull back to nothing; no ring, no
// bubble. Opal ramp at export (never gold). Drawn behind the hero, centred on his eye.
export const meta = {
  name: "Eye ignite",
  desc: "A small white-hot core throws six long and six short rays that swell out, turn a little and pull back to nothing, with glints winking at the tips.",
  tags: ["holy", "sun", "rays", "light", "burst", "calamity"],
  size: [64, 64],
  origin: [32, 32],
  duration: 0.8,
  loop: false,
  fps: 12,
  bg: "dark",
  options: { palette: GOLD, rays: 6, seed: 5 },
};

const K = 0.5, CORE = 3, RING = 4.5, R0 = 4.5;
const frac = (x) => x - Math.floor(x);

function ray(p, C, a, L, w0, k) {
  const ca = Math.cos(a), sa = Math.sin(a), x1 = ca * (R0 + L), y1 = sa * (R0 + L), pad = w0 + 1;
  p.shade(Math.min(0, x1) - pad, Math.min(0, y1) - pad, Math.max(0, x1) + pad, Math.max(0, y1) + pad, (x, y, out) => {
    const along = x * ca + y * sa - R0, u = along / L;
    if (u < 0 || u > 1) return;
    const across = Math.abs(-x * sa + y * ca), w = (w0 / 2) * (1 - u * 0.85) + 0.25;
    if (across > w) return;
    const spine = across < 0.5, rim = across > w - 0.6 && w > 0.9;
    out.c = spine ? (u < 0.4 ? WHITE : u < 0.75 ? C[6] : C[5]) : rim && u > 0.15 ? C[3] : u < 0.3 ? C[6] : u < 0.62 ? C[5] : C[4];
    out.a = u < 0.72 ? k : k * (1 - (u - 0.72) / 0.28) * 1.2;
  });
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), N = o.rays * 2, T = meta.duration, u = t / T;
  const grow = u < 0.35 ? u / 0.35 : u < 0.6 ? 1 : Math.max(0, 1 - (u - 0.6) / 0.4);  // swell, hold, pull back
  if (grow <= 0.02) return;
  const rot = u * ((2 * TAU) / N) * 0.6;
  for (let i = 0; i < N; i++) {
    const a = rot + (i * TAU) / N - TAU / 4, long = i % 2 === 0;
    const L = (long ? 36 : 21) * K * grow;
    if (L < 1.5) continue;
    ray(p, C, a, L, long ? 3 : 2, 1);
    if (long && grow > 0.6) {
      const g = frac(u * 2 + (a * 3) / TAU), r = R0 + g * L;
      if (g < 0.9) p.px(Math.cos(a) * r, Math.sin(a) * r, WHITE);
      else sparkle(p, Math.cos(a) * (R0 + L), Math.sin(a) * (R0 + L), 1 + 2 * Math.sin(((g - 0.9) / 0.1) * Math.PI), WHITE, C[6], 0.5);
    }
  }
  const rr = RING * Math.min(1, grow * 1.4), cr = CORE * Math.min(1, grow * 1.4);
  p.shade(-rr - 2, -rr - 2, rr + 2, rr + 2, (x, y, out) => {
    const d = Math.hypot(x, y);
    if (d > rr) return;
    out.c = d < cr ? WHITE : C[6];
  });
  cycle(t, T, 6, o.seed, (g) => g.range(0.2, 0.4), (age, life, R) => {
    const a = R.range(0, TAU), d = R.range(9, 22) * grow, k = Math.sin((age / life) * Math.PI);
    sparkle(p, Math.cos(a) * d, Math.sin(a) * d, 1 + 1.5 * k, WHITE, C[5], 0.4 * k);
  });
}
