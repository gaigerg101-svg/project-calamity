// CALAMITY ADDITION (Run 10 C2, lane C): Starfall (pick 27, weather/shooting-stars). The library effect is a whole night sky (a 320 x 180
// starfield with meteors crossing it over 10 s); a special needs only its meteors, falling on one area. So this draws the meteors the way
// shooting-stars draws them (a white head, a train cooling through the ramp behind it, a burst where it lands), five of them, steep,
// staggered over 0.25 s, landing across the area. Same repo, same licence; the glint is the library's sparkle.
import { fit, sparkle, Rng, WHITE } from "../../core/index.js";

export const meta = {
  name: "sp-starfall",
  desc: "Starfall: five meteors streak down steeply onto an area, white heads, violet trains, a burst of light where each lands.",
  tags: ["calamity", "special", "meteor", "star", "one-shot"],
  size: [128, 100],
  origin: [64, 96],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], seed: 4 },
};

const N = 5, FALL = 0.24, TRAIN = 34, H = 88;

export function draw(p, t, o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed);
  for (let i = 0; i < N; i++) {
    const delay = (i / (N - 1)) * 0.2 + R.range(-0.015, 0.015), xe = -50 + (i / (N - 1)) * 88 + R.range(-5, 5), lean = R.range(10, 18);
    const u = (t - delay) / FALL;
    if (u < 0) continue;
    const x0 = xe + lean, y0 = -H;
    if (u < 1) {
      // falling: the head and its train
      const hx = x0 + (xe - x0) * u, hy = y0 + (0 - y0) * u, dx = (xe - x0) / H, len = Math.min(TRAIN, H * u);
      const bx = hx + (x0 - xe) * (len / H), by = hy - len;
      const col = (k) => (k > 0.85 ? WHITE : k > 0.6 ? C[4] : k > 0.3 ? C[3] : C[2]);
      p.line(bx, by, hx, hy, col, (k) => 0.25 + 0.75 * k);
      p.line(bx + 1, by + 2, hx + 1, hy, col, (k) => (k > 0.4 ? 0.2 + 0.8 * k : 0));
      p.rect(hx - 1, hy - 1, 3, 3, C[4]);
      p.px(hx, hy, WHITE);
      p.px(hx + 1, hy - 1, WHITE);
      p.glow(hx, hy, 6, C[3], 0.6);
    } else {
      // landed: a burst of light on the ground that shrinks away, its train lingering a moment as it cools
      const a = (t - delay - FALL) / 0.22;
      if (a < 1) {
        sparkle(p, xe, -2, 10 * (1 - a), WHITE, C[3], 0.8);
        if (a < 0.5) p.line(xe + (x0 - xe) * 0.12, -H * 0.12 * (1 - a), xe, -1, C[2], 0.6 * (1 - a * 2));
      }
    }
  }
}
