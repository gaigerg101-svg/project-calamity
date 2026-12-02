// CALAMITY ADDITION (Run 24 lane A, item 4): the bow's big hit in its OWN shape, not the puncture's back-spray made bigger. The arrow goes
// THROUGH: a hot shaft of light flashes from just behind the hit point out the far side, its tail drawn forward until it is a point ahead;
// a long flat star at the hit point; the exit spray thrown forward. No ring, no ball, no dotted or dashed streak: every line is solid and
// shrinks from its back end. Built on the core kit of impacts/hit-spark (MIT).
import { Particles, Lights, P, Rng, fit, WHITE } from "../../core/index.js";

export const meta = {
  name: "Pierce through (Calamity)",
  desc: "A shot that goes through: a solid shaft of light out the far side, drawn forward to a point, a long flat star at the hit, sparks sprayed forward.",
  tags: ["impact", "hit", "pierce", "arrow", "bow", "directional", "one-shot"],
  size: [160, 160],
  origin: [80, 94],
  duration: 0.45,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { thick: 1, star: 16, spark: 0.42, palette: ["#06222a", "#0c3f4c", "#14808a", "#2ed0be", "#5fe6cc", "#9af5dc", "#ffffff"], height: 14, aim: 0, seed: 5, reach: 46 },
};

const SHOOT = 0.04, PULL = 0.2; // the shaft reaches its full length, then its tail is drawn forward over PULL

export function create(o) {
  const K = o.spark ?? 0.42;
  const C = fit(o.palette, 7), R = new Rng(o.seed), X = 0, Y = -o.height, A = o.aim, c = Math.cos(A), s = Math.sin(A);
  const ps = new Particles({ rng: R, ground: () => 0, sparks: [C[6], C[5], C[4], C[2]] });
  const lights = new Lights();
  lights.add(X, Y, 30, C[4], 0.35, 0.16);
  lights.add(X + c * 14, Y + s * 14, 18, C[5], 0.4, 0.1);
  // the exit spray: forward, a narrow cone, solid sparks that fall
  for (let i = 0; i < 8; i++) {
    const a = A + R.range(-0.32, 0.32), v = R.range(200, 380);
    ps.spawn(P.SPARK, X + c * 4, Y + s * 4, Math.cos(a) * v * K, Math.sin(a) * v * K - 30, R.range(0.2, 0.38), WHITE, 1, 0);
  }
  // a few chips knocked out the far side
  for (let i = 0; i < 4; i++) {
    const a = A + R.range(-0.5, 0.2), v = R.range(80, 160);
    ps.spawn(P.GRIT, X + c * 3, Y + s * 3, Math.cos(a) * v * K, Math.sin(a) * v * K - R.range(30, 60), R.range(0.3, 0.4), R.pick([C[5], C[4], C[3]]), 1);
  }
  const back = 8, L = o.reach ?? 46;
  let t = 0;
  // a point along the shot's line, `d` px from the hit (negative = behind it), `o` px across
  const at = (d, off = 0) => [X + c * d - s * off, Y + s * d + c * off];
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      lights.update(dt);
    },
    draw(p) {
      // the shaft: head out to L, then the tail is drawn forward to the head; solid all along, hot at the head
      const head = -back + (L + back) * Math.min(1, t / SHOOT);
      const tail = -back + (L + back) * Math.max(0, Math.min(1, (t - SHOOT) / PULL));
      if (head - tail > 0.5) {
        for (let d = tail; d <= head; d += 0.5) {
          const u = (d - tail) / Math.max(1, head - tail);
          const [x, y] = at(d);
          p.px(x, y, u > 0.8 ? WHITE : u > 0.4 ? C[5] : C[4]);
          const thick = o.thick ?? 1;  // the shaft's half-width: teal edges round the white-hot core, thinning toward the tail
          for (let e = 1; e <= thick; e++) {
            if (u < 0.15 * e) continue;
            const [x1, y1] = at(d, e), [x2, y2] = at(d, -e);
            const col = e === 1 ? (u > 0.6 ? C[5] : C[4]) : C[3];
            p.px(x1, y1, col);
            p.px(x2, y2, col);
          }
        }
      }
      // the long flat star at the hit point: long along the shot, short across, shrinking
      const k = 1 - Math.min(1, t / 0.16);
      if (k > 0) {
        const along = Math.round((o.star ?? 16) * k), across = Math.round((o.star ?? 16) * 0.4 * k);
        for (let d = -along; d <= along; d++) {
          const [x, y] = at(d);
          p.px(x, y, Math.abs(d) < along * 0.4 ? WHITE : C[5]);
          if (Math.abs(d) < along * 0.5) { const [xa, ya] = at(d, 1), [xb, yb] = at(d, -1); p.px(xa, ya, C[5]); p.px(xb, yb, C[5]); }
        }
        for (let e = -across; e <= across; e++) {
          const [x, y] = at(0, e);
          p.px(x, y, Math.abs(e) < 2 ? WHITE : C[5]);
        }
        if (t < 0.05) for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) { const [x, y] = at(dx, dy); p.px(x, y, WHITE); }
      }
      ps.draw(p);
      lights.draw(p);
    },
  };
}
