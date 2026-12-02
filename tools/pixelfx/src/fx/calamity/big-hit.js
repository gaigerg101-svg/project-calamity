// CALAMITY ADDITION (Run 22 lane A): calamity/crit-hit WITHOUT the broken ring (GG_WANTS A11/F5: the ring arcs read as a crosshair, Run 17 cut them): the big burst for a combo's last hit and the charged shot.
// Option `shape`: "star" = the crit-hit starburst (a bigger one, held a little longer) with its lens flare, sparks, shards and glints; "fan" = a forward fan of long rays (a cut going through), "spokes" = ten even rays all round, each with the same sparks and shards.
// Adapted from calamity/crit-hit (MIT), itself from pixelfx impacts/crit-hit: a `spark` option scales spark and shard speed so the cell fits the 48 px impact budget.
// The star, its key frames and the spark spray are adapted from Sprite Fusion's open-source impact
// (https://www.spritefusion.com/pixel-art-vfx/impact), MIT License, Copyright (c) 2026 Hugo Duprez.
import { Particles, Bits, Lights, P, B, Rng, fit, clamp, smooth, ease, TAU, WHITE } from "../../core/index.js";
import { spikes, star } from "../impacts/_lib.js";

export const meta = {
  name: "Big hit (Calamity, no ring)",
  desc: "A big hit without a ring: a jagged starburst (or a forward fan of rays) slams in white and overshoots, sparks streak off, shards tumble to the floor under a big flare.",
  tags: ["impact", "hit", "big", "combat", "directional", "one-shot"],
  size: [216, 136],
  origin: [84, 106],
  duration: 0.9,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { spark: 0.42, palette: ["#2a0510", "#5c0a1c", "#a3142a", "#e0302c", "#ff7a2a", "#ffc23d", "#fff09a", "#ffffff"], height: 26, aim: 0.12, seed: 3, shape: "star" },
};

// the star's key frames: [from t, scale, thickness, alpha, colors (rim, body, inner, core) as steps of the ramp]
const KEYS = [
  [0, 1, 1, 1, [6, 7, 7, 7]],
  [0.03, 1.35, 1, 1, [2, 5, 6, 7]],
  [0.07, 1.1, 0.8, 1, [2, 4, 5, 6]],
  [0.11, 1.28, 0.34, 1, [1, 2, 3, 4]],
  [0.15],
];

// the flare: one streak along the blow (long ahead of the hit, a stub behind), no upright streak: that crossed it into a plus (the "crosshair")
function flare(p, x, y, L, k, C, A) {
  const dx = Math.cos(A), dy = Math.sin(A), nx = -dy, ny = dx;
  for (const s of [-1, 1]) {
    const len = Math.round(s > 0 ? L : L * 0.3);
    for (let d = 1; d <= len; d++) {
      const u = d / len, a = u < 0.7 ? 1 : k * (1.6 - u);
      p.dot(x + s * dx * d, y + s * dy * d, u < 0.35 ? WHITE : u < 0.7 ? C[6] : C[5], a);
      if (u < 0.42) for (const e of [-1, 1]) p.dot(x + s * dx * d + nx * e, y + s * dy * d + ny * e, u < 0.2 ? C[6] : C[5], u < 0.3 ? 1 : k);
    }
  }
  p.glowLine(x - dx * L * 0.3, y - dy * L * 0.3, x + dx * L, y + dy * L, 6, C[6], 0.5 * k);
}

export function create(o) {
  const K = o.spark ?? 0.42; // CALAMITY: sparks fly K times as fast so the whole effect fits the impact size budget
  const C = fit(o.palette, 8), R = new Rng(o.seed), X = 0, Y = -o.height, A = o.aim, floor = () => 0;
  const ps = new Particles({ rng: R, ground: floor, sparks: [C[7], C[6], C[5], C[3]] });
  const bits = new Bits({ ground: floor }), lights = new Lights();
  let sp;
  if (o.shape === "fan") {
    // a forward fan of long rays: the cut going through, one long centre ray, shorter at the edges, a few short stubs behind
    sp = Array.from({ length: 7 }, (_, i) => {
      const u = (i - 3) / 3;
      return { a: A + u * 0.95 + R.range(-0.07, 0.07), len: 25 * (1 - 0.42 * Math.abs(u)) * R.range(0.9, 1.1), w: R.range(2.2, 2.9) * (1 - 0.25 * Math.abs(u)) };
    });
    for (let i = 0; i < 4; i++) sp.push({ a: A + Math.PI + (i - 1.5) * 0.7 + R.range(-0.1, 0.1), len: R.range(6, 9), w: R.range(1.6, 2.0) });
  } else if (o.shape === "spokes") {
    // ten even rays all round (a heavy blow that goes every way: the charged cleave), thin teeth between
    sp = Array.from({ length: 10 }, (_, i) => ({ a: A + (i / 10) * TAU + R.range(-0.05, 0.05), len: (i % 2 ? 11 : 19) * R.range(0.92, 1.08), w: i % 2 ? 1.5 : 2.2 }));
  } else {
    sp = spikes(R, 14, A, { len: [12, 17], w: [1.9, 2.6], fwd: 1.5, back: 0.6, jag: 0.5 });
    [...sp].sort((a, b) => b.len - a.len).slice(0, 2).forEach((s) => (s.len *= 1.3));
  }

  lights.add(X, Y, 84, C[5], 0.6, 0.5);
  lights.add(X, Y, 30, WHITE, 0.7, 0.1);
  lights.add(X, -4, 44, C[4], 0.3, 0.45);
  // sparks: most sprayed on along the blow, a few kicked back
  for (let i = 0; i < 36; i++) {
    const back = R.chance(0.22), a = (back ? A + Math.PI : A) + R.range(-1, 1) * (back ? 0.6 : 0.8), v = R.range(170, 430) * (back ? 0.6 : 1);
    ps.spawn(P.SPARK, X, Y, Math.cos(a) * v * K, Math.sin(a) * v * K - 50, R.range(0.15, 0.5), WHITE, 1, R.chance(0.3) ? R.range(0, 0.04) : 0);
  }
  // shards: bright splinters that tumble down, bounce and settle
  for (let i = 0; i < 10; i++) {
    const a = A + R.range(-1, 1) * 1.1 - 0.35, v = R.range(110, 280);
    bits.add({ kind: B.SHARD, x: X, y: Y, vx: Math.cos(a) * v * K, vy: Math.sin(a) * v * K - 40, g: 0.8, drag: 0.7, bounce: 0.35, life: R.range(0.55, 0.85), a: R.range(0, TAU), va: R.range(-25, 25), s: R.range(2, 4.5), c: R.pick([C[7], C[6], C[6], C[5]]) });
  }
  // embers of light drifting up and off, and glints that pop round the star after the hit
  for (let i = 0; i < 12; i++) {
    const a = A - Math.PI / 2 + R.range(-1.4, 1.4), v = R.range(35, 110);
    ps.spawn(P.MOTE, X + Math.cos(a) * 4, Y + Math.sin(a) * 4, Math.cos(a) * v * K, Math.sin(a) * v * K - 15, R.range(0.35, 0.7), R.pick([C[6], C[5], C[5]]), 0.6, R.range(0, 0.05));
  }
  for (let i = 0; i < 5; i++) {
    const a = R.range(0, TAU), d = R.range(14, 34);
    ps.spawn(P.STAR, X + Math.cos(a) * d, Y + Math.sin(a) * d * 0.8, 0, -4, R.range(0.22, 0.38), R.chance(0.5) ? C[6] : WHITE, R.range(1.6, 3), R.range(0.08, 0.32));
  }

  let t = 0;
  return {
    update(dt) {
      t += dt;
      ps.update(dt);
      bits.update(dt);
      lights.update(dt);
    },
    draw(p) {
      bits.draw(p);
      ps.draw(p);
      // the flare blooms as the star collapses
      const f = (t - 0.04) / 0.28;
      if (f > 0 && f < 1) {
        flare(p, X, Y, 46 * Math.pow(1 - f, 1.3), 1 - f, C, A);
        p.glow(X, Y, 56, C[5], 0.4 * (1 - f));
      }
      // the starburst slams in: a white frame, an overshoot, a settle, then it breaks up
      for (let i = 0; i < KEYS.length - 1; i++)
        if (t >= KEYS[i][0] && t < KEYS[i + 1][0]) {
          const [, sc, th, a, cols] = KEYS[i];
          star(p, X, Y, sp, sc, th, cols.map((j) => C[j]), a, 2.6);
        }
      const pop = Math.exp(-t / 0.05);
      if (pop > 0.02) {
        p.glow(X, Y, 44, C[5], 0.4 * pop);
        p.glow(X, Y, 12, WHITE, 0.6 * pop);
      }
      lights.draw(p);
    },
  };
}
