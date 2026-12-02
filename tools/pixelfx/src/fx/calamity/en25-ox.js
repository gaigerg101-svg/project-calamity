// CALAMITY ADDITION (Run 25 lane C): the Ox-Carrier's slam. It rears up and SLAMS a shockwave along the floor 70 px each way; the effect is
// the slam's ground: Three takes (v): 0 a crack running out both ways along the floor from the impact with stones thrown up off it;
// 1 the floor heaved up: a ridge of broken slabs rising and falling as a wave running out both ways; 2 an impact crater: a burst of rubble
// and dust up from the hooves, a short crack under it. Origin = the floor under the hooves (the impact point). Original design; core only.
import { Rng, fit, hex, smooth, clamp, ease, Bits, B, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Ox slam",
  desc: "The Ox-Carrier slams: a crack runs out both ways along the floor, stones jump up off it and fall.",
  tags: ["enemy", "slam", "quake", "crack", "stones", "one-shot", "calamity"],
  size: [160, 56],
  origin: [80, 46],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "ground",
  // amalgam family: the amalgam ramp (art/palette.json ramps.amalgam) + stone
  // (critic, 15 Nov: the crack and sparks read pale gold at 3x) the crack in stone grey, the sparks ember/rust, no tan
  options: { palette: ["#2e2742", "#4a4166", "#766c98", "#b5b4d0"], stone: ["#2e2742", "#4a4166", "#766c98", "#b5b4d0"], spark: ["#7a3f48", "#c07a62"], v: 0, seed: 31 },
};

const REACH = 70;

export function create(o) {
  const C = fit(o.palette, 4), S = fit(o.stone, 4), Rg = new Rng(o.seed), v = o.v | 0;
  const bits = new Bits({ ground: () => 0 });
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  // the crack's path both ways: a jagged 1 px line with forks, precomputed
  const crack = [];
  for (const side of [-1, 1]) {
    let y = 0;
    for (let x = 1; x <= REACH; x++) {
      if (Rg.chance(0.3)) y = clamp(y + (Rg.chance(0.5) ? 1 : -1), -1, 1);
      crack.push({ x: side * x, y, fork: Rg.chance(0.06) ? (Rg.chance(0.5) ? -1 : 1) : 0 });
    }
  }
  const thrown = new Set();
  let t = 0, burst = false;
  return {
    update(dt) {
      t += dt;
      const run = REACH * ease.outQuad(clamp(t / 0.25, 0, 1));
      if (v === 0 || v === 1)
        for (let s = 8; s < run; s += 12)
          for (const side of [-1, 1]) {
            const key = side * s;
            if (thrown.has(key)) continue;
            thrown.add(key);
            const n = v === 0 ? 3 : 2;
            for (let i = 0; i < n; i++) bits.add({ kind: B.CHUNK, x: side * (s + Rg.range(-3, 3)), y: -1, vx: side * Rg.range(5, 30), vy: -Rg.range(60, 140) * (1 - s / (REACH * 1.6)), g: 1, s: Rg.chance(0.5) ? 3 : 2, c: Rg.chance(0.5) ? S[3] : S[2], life: Rg.range(0.35, 0.55), bounce: 0.25, drag: 0.6 });
          }
      if (!burst) {
        burst = true;
        const nb = v === 2 ? 16 : 5;
        for (let i = 0; i < nb; i++) bits.add({ kind: B.CHUNK, x: Rg.range(-4, 4), y: -2, vx: Rg.range(-90, 90), vy: -Rg.range(90, 200), g: 1, s: Rg.chance(0.5) ? 2 : 1, c: S[Rg.int(1, 3)], life: Rg.range(0.4, 0.65), bounce: 0.3, drag: 0.5 });
        for (let i = 0; i < 6; i++) bits.add({ kind: B.SHARD, x: Rg.range(-3, 3), y: -2, vx: Rg.range(-110, 110), vy: -Rg.range(60, 150), g: 1, s: 1, c: o.spark[i % 2], life: Rg.range(0.15, 0.3), bounce: 0, drag: 0.8 });  // ember sparks
        for (let i = 0; i < (v === 2 ? 6 : 3); i++) ps.spawn(P.DUST, Rg.range(-6, 6), -2, Rg.range(-50, 50), -Rg.range(10, 40), Rg.range(0.35, 0.6), S[2], Rg.range(1.5, 2.6));
      }
      bits.update(dt);
      ps.update(dt);
    },
    draw(p) {
      const run = REACH * ease.outQuad(clamp(t / 0.25, 0, 1)), fade = smooth(0.35, 0.68, t);
      if (v === 0 || v === 2) {
        const reach = v === 2 ? run * 0.35 : run;
        for (const c of crack) {
          const ax = Math.abs(c.x);
          if (ax > reach || ax / REACH < fade) continue;
          const hot = ax > reach - 6 && t < 0.3;
          p.px(c.x, c.y, C[0]);
          p.px(c.x, c.y + 1, C[0]);
          p.px(c.x, c.y - 1, hot ? hex(o.spark[1]) : C[2]);  // the running tip glows ember, the lip stone
          if (c.fork) { p.px(c.x + Math.sign(c.x), c.y + c.fork, C[0]); p.px(c.x + 2 * Math.sign(c.x), c.y + 2 * c.fork, C[0]); }
        }
      }
      if (v === 1 && t < 0.45) {
        // the heave: slabs lifted by the wave front, highest at the front, settling behind it
        for (const side of [-1, 1])
          for (let x = 2; x < Math.min(run, REACH); x += 1) {
            const d = run - x, h = d < 10 ? Math.round(4 * Math.sin((d / 10) * Math.PI)) : 0;
            if (h <= 0) continue;
            for (let y = 0; y < h; y++) p.px(side * x, -y, y === h - 1 ? C[2] : (x % 6 === 0 ? C[0] : S[1]));
          }
      }
      if (t < 0.06) { // the impact: a flat bright bar under the hooves
        for (let x = -10; x <= 10; x++) p.px(x, -1, Math.abs(x) < 5 ? hex(o.spark[1]) : C[2]);
      }
      ps.draw(p);
      bits.draw(p);
    },
  };
}
