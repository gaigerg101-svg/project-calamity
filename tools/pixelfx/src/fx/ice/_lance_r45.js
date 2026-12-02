// The projectile recipe (a hot head, a wake that thins behind it, motes shed along the way, light riding the head) is adapted from ice/ice-lance.js, itself adapted from Sprite Fusion's open-source energy bolt
// (https://www.spritefusion.com/pixel-art-vfx/energy), MIT License, Copyright (c) 2026 Hugo Duprez.
// Run 45 lane B (GG asked twice for pixelfx-made projectiles): Rimefang's ICE LANCE, three drafts of one idea (lance-r45-a, -b, -c): a faceted ice spear flying right, its point
// crimson-hot (the danger colour, never gold), a short frost wake behind it, a few embers shed from the tip, a light pulse along the ridge. No rings of dots, no big wake.
import { fit, cycle, fly, clamp, TAU, WHITE } from "../../core/index.js";

const HOT = fit(["#5a1e2e", "#9a1d3c", "#e0314a", "#ff7a66", "#fff0e8"], 5);

// the spear: row by row a white top edge, a lit upper facet, a bright ridge, a cool lower facet, a deep keel, a dark rim; the last `hotLen` px before the point burn crimson to white
function spear(p, C, o, pulse, glint) {
  const L = o.length, H = o.half, T = o.taper, hot = o.hotLen, cone = o.cone;
  const half = (x) => {
    if (x > -T) return H * (-x / T) + 0.3;
    if (cone) return clamp(0.9 + (-x - T) / (L - T) * (H - 0.9), 0.9, H);
    return x < -L + 3 ? H * (0.7 + 0.3 * ((x + L) / 3)) : H;
  };
  const hh = cone ? H : H;
  p.shade(-L - 1, -hh - 2, 1, hh + 2, (x, y, o2) => {
    if (x > 0 || x < -L) return;
    const h = half(x);
    if (Math.abs(y) > h + 0.5) {
      if (Math.abs(y) < h + 1.5) o2.c = x > -hot ? HOT[0] : C[1];
      return;
    }
    const v = y / Math.max(0.5, h), k = clamp((x + hot) / hot, 0, 1);  // k: 0 at the start of the hot point, 1 at the tip
    if (x > -1.5) return (o2.c = HOT[4]);
    if (x > -hot) {
      const t = k + (v < -0.2 ? 0.18 : v > 0.35 ? -0.22 : 0);
      return (o2.c = t > 0.8 ? HOT[4] : t > 0.55 ? HOT[3] : t > 0.28 ? HOT[2] : HOT[1]);
    }
    if (v > -0.3 && v < 0.35 && Math.abs(x - pulse) < 2.5) return (o2.c = WHITE);
    if (v < -0.3 && Math.abs(x - glint) < 1) return (o2.c = WHITE);
    o2.c = v < -0.72 ? C[7] : v < -0.36 ? C[6] : v < -0.18 ? C[5] : v < 0.38 ? C[4] : v < 0.78 ? C[2] : C[1];
  });
}

export function drawLance(p, t, o, D) {
  const C = fit(o.palette, 8), S = o.seed, L = o.length, ph = t / D, W = o.wake;
  // the wake: a short ribbon of frost narrowing behind the spear
  p.each(-L - W, -9, -L + 3, 9, (x, y, sx, sy) => {
    const u = (-L + 3 - x) / W, w = o.half * 0.9 * (1 - u) ** 0.8 + 0.4, v = Math.abs(y) / w;
    if (v >= 1) return;
    const a = (1 - v * v) * (1 - u) ** 1.3;
    if (a < 0.06) return;
    p.blendPx(sx, sy, v < 0.3 && u < 0.35 ? C[5] : v < 0.65 ? C[4] : C[3], a * 0.85);
  });
  // frost peeling off the shaft: small puffs left behind
  cycle(t, D, o.puffs, S, (g) => g.range(0.25, 0.4), (age, life, r) => {
    const x0 = r.range(-L + 2, -10), [x, y] = fly(x0, r.range(-2, 2), -r.range(120, 190), r.sign() * r.range(6, 22), age, 0, 2.2);
    const k = age / life, rad = 1.0 + 3.6 * k, a = 0.5 * (1 - k) ** 1.3;
    p.disc(x, y, rad, k < 0.3 ? C[6] : C[5], (d) => a * (1 - d * d));
  });
  // embers shed from the hot point: crimson, then dark, falling back
  cycle(t, D, o.embers, S + 1, (g) => g.range(0.18, 0.3), (age, life, r) => {
    const [x, y] = fly(r.range(-o.hotLen, -2), r.range(-2, 2), -r.range(150, 240), r.range(-30, 30), age, 40, 1.4);
    const k = age / life;
    if (k > 0.85 && (age * 30) % 2 < 1) return;
    p.px(x, y, k < 0.35 ? HOT[3] : k < 0.7 ? HOT[2] : HOT[1]);
  });
  // two speed lines streaming past
  cycle(t, D, 6, S + 2, (g) => g.range(0.14, 0.22), (age, life, r) => {
    const y = r.sign() * r.range(o.half + 2, o.half + 7), x = r.range(-14, 0) - age * r.range(260, 340), l = r.range(5, 11), k = age / life;
    p.line(x, y, x + l, y, (u) => (u > 0.7 ? C[6] : C[4]), (u) => u * (1 - k) * 1.3);
  });
  const pulse = -L + ((ph * 2) % 1) * (L + 4), glint = -((ph * 2 + 0.5) % 1) * L * 1.2;
  spear(p, C, o, pulse, glint);
  p.glow(0, 0, 9, HOT[3], 0.5);
  p.glow(-o.hotLen * 0.5, 0, 14, HOT[2], 0.22);
  p.glow(-L * 0.4, 0, 22, C[3], 0.14);
}
