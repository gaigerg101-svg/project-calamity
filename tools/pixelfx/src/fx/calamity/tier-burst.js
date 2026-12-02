// CALAMITY ADDITION (Run 22 lane A, lead's fix on tierup_looks.png): ring-less tier-up looks, no circle and no cross, nothing painted over his body.
// shape "embers": a flash along the floor and embers and sparks rising round his boots (Ferrum's tier-up). shape "helix": two strands of motes winding up round him (Arcanum's tier-up). shape "rise": a short spoked star at his chest and motes thrown out and up, embers rising (the pulse of the big tiers 4 and 8).
// Origin = his feet. Particles from the pixelfx core (MIT); every colour from the palette option, never the library's fire ramps.
import { Particles, Lights, P, Rng, fit, clamp, TAU, WHITE } from "../../core/index.js";
import { star } from "../impacts/_lib.js";

export const meta = {
  name: "Tier burst (Calamity, no ring)",
  desc: "A tier-up without a ring or a cross: embers rise round the boots after a flash along the floor, or a spoked star at the chest throws motes out and up.",
  tags: ["upgrade", "tier", "burst", "embers", "one-shot"],
  size: [112, 120],
  origin: [56, 108],
  duration: 1.4,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2a0510", "#4e1030", "#9a1d3c", "#e0314a", "#e8823a", "#ff7a66", "#f8f2e0", "#ffffff"], seed: 5, shape: "embers" },
};

const KEYS = [
  [0, 1, 1, 1, [6, 7, 7, 7]],
  [0.03, 1.3, 1, 1, [2, 5, 6, 7]],
  [0.07, 1.05, 0.78, 1, [2, 4, 5, 6]],
  [0.11, 1.2, 0.34, 1, [1, 2, 3, 4]],
  [0.15],
];

export function create(o) {
  const C = fit(o.palette, 8), R = new Rng(o.seed), floor = () => 0;
  const ps = new Particles({ rng: R, ground: floor, sparks: [C[7], C[6], C[5], C[3]] });
  const lights = new Lights();
  const rise = o.shape === "rise", helix = o.shape === "helix";
  const CY = -28;
  let sp = [];
  if (rise) {
    sp = Array.from({ length: 10 }, (_, i) => ({ a: (i / 10) * TAU + R.range(-0.05, 0.05), len: (i % 2 ? 9 : 17) * R.range(0.92, 1.08), w: i % 2 ? 1.4 : 2 }));
    lights.add(0, CY, 56, C[5], 0.5, 0.45);
    for (let i = 0; i < 28; i++) {
      const a = R.range(0, TAU), v = R.range(38, 95);
      ps.spawn(P.MOTE, Math.cos(a) * 5, CY + Math.sin(a) * 5, Math.cos(a) * v, Math.sin(a) * v - 20, R.range(0.3, 0.55), R.pick([C[7], C[6], C[5], C[5]]), 0.8, R.range(0, 0.06));
    }
    for (let i = 0; i < 26; i++) ps.spawn(P.EMBER, R.range(-16, 16), CY + R.range(-14, 20), R.range(-10, 10), -R.range(18, 50), R.range(0.5, 0.9), 0, R.chance(0.35) ? 2 : 1, R.range(0.05, 0.4));
  } else if (helix) {
    lights.add(0, -30, 50, C[5], 0.35, 0.8);
    for (let i = 0; i < 22; i++) ps.spawn(P.EMBER, R.range(-16, 16), R.range(-10, -2), R.range(-8, 8), -R.range(25, 60), R.range(0.6, 1.1), 0, 1, R.range(0.1, 0.7));
  } else {
    lights.add(0, -6, 60, C[5], 0.5, 0.5);
    for (let i = 0; i < 84; i++) ps.spawn(P.EMBER, R.range(-16, 16), R.range(-8, 0), R.range(-12, 12), -R.range(45, 125), R.range(0.8, 1.4), 0, R.chance(0.5) ? 2 : 1, R.range(0, 0.6));
    for (let i = 0; i < 16; i++) {
      const s = R.chance(0.5) ? 1 : -1;
      ps.spawn(P.SPARK, s * R.range(2, 10), -R.range(2, 8), s * R.range(15, 70), -R.range(110, 220), R.range(0.3, 0.6), WHITE, 1, R.range(0, 0.25));
    }
  }
  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      lights.update(dt);
    },
    draw(p) {
      if (!rise && t < 0.2) {
        // a flash along the floor, thick and white at the heart
        const k = 1 - t / 0.2, L = Math.round(26 * (0.5 + 0.5 * clamp(t / 0.05)));
        for (let d = -L; d <= L; d++) {
          const u = Math.abs(d) / L;
          p.dot(d, -1, u < 0.3 ? WHITE : u < 0.65 ? C[6] : C[5], k);
          if (u < 0.5) p.dot(d, -2, u < 0.25 ? C[6] : C[5], k * 0.8);
        }
        p.glowLine(-L, -1, L, -1, 5, C[5], 0.45 * k);
      }
      if (helix) {
        const head = clamp(t / 0.8), tail = clamp((t - 0.4) / 0.8);
        for (const sd of [0, 1])
          for (let j = 0; j <= 34; j++) {
            const u = j / 34;
            if (u > head || u < tail) continue;
            const a = sd * Math.PI + u * 10 + t * 5, x = Math.cos(a) * (14 - 5 * u), y = -3 - u * 64, front = Math.sin(a) > 0;
            const c = u > 0.82 ? WHITE : u > 0.55 ? C[6] : u > 0.3 ? C[5] : C[4];
            p.dot(x, y, front ? c : C[3], 1);
            if (front) p.dot(x, y - 1, C[4], 0.8);
          }
      }
      ps.draw(p);
      if (rise)
        for (let i = 0; i < KEYS.length - 1; i++)
          if (t >= KEYS[i][0] && t < KEYS[i + 1][0]) {
            const [, sc, th, a, cols] = KEYS[i];
            star(p, 0, CY, sp, sc, th, cols.map((j) => C[j]), a, 2.4);
          }
      lights.draw(p);
    },
  };
}
