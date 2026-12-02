// CALAMITY ADDITION (Run 26 lane C): the Ox-Carrier's slam, its FIRST frames redrawn. The Run 25 critic: "the Ox's +4 frame keeps a pale
// gold-cream arc and floor flash (the +14 is grey)". Gold means parry only: no bright bar, no white chips, no cream at the impact; the
// slam reads by its stone and its dark. Three takes (v), the same crack running out both ways along the floor (70 px):
// 0 the dark split: the impact is a dark wedge opening in the floor, the crack's lip in mid stone, stone chunks (mid and dark only) jump;
// 1 the dust heave: a low grey dust bank thrown along the floor both ways from the hooves, the crack under it, no sparks at all;
// 2 the ember crack: the dark split of 0 plus a short run of ember-wine embers (no peach) in the crack's mouth, dying in 6 frames.
// 3 (retake 2, the judge: take 0 "barely reads: a few pale specks, almost gone by +14"): the rubble wave: a ridge of heaved slabs 4-7 px tall
//   with lit tops runs out both ways along the floor (the slam's own shockwave, 70 px in 0.3 s), tumbling chunks thrown off its front, a dark
//   crack left behind it, settling as it goes; the same cool lavender-grey stone, no cream, no flash.
// Origin = the floor under the hooves (the impact point). Original design; core helpers only.
import { Rng, fit, hex, smooth, clamp, ease, Bits, B, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Ox slam (R26)",
  desc: "The Ox-Carrier slams: the floor splits dark both ways, stone jumps; no bright flash, no cream, no gold.",
  tags: ["enemy", "slam", "quake", "crack", "stones", "one-shot", "calamity"],
  size: [160, 56],
  origin: [80, 46],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "ground",
  // the stone ramp (steel without its white) + ember-wine (no peach)
  options: { palette: ["#2e2742", "#4a4166", "#766c98", "#b5b4d0"], ember: ["#3b221f", "#7a3f48"], v: 0, seed: 31 },
};

const REACH = 70;

export function create(o) {
  const C = fit(o.palette, 4), E = o.ember.map(hex), Rg = new Rng(o.seed), v = o.v | 0;
  const bits = new Bits({ ground: () => 0 });
  const ps = new Particles({ rng: Rg, ground: () => 0 });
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
      if (v === 3)
        for (let s = 6; s < run; s += 7)
          for (const side of [-1, 1]) {
            const key = side * s;
            if (thrown.has(key)) continue;
            thrown.add(key);
            bits.add({ kind: B.CHUNK, x: side * (s + Rg.range(-2, 2)), y: -3, vx: side * Rg.range(15, 45), vy: -Rg.range(50, 110), g: 1, s: Rg.chance(0.6) ? 3 : 2, c: Rg.chance(0.5) ? C[3] : C[2], life: Rg.range(0.3, 0.5), bounce: 0.25, drag: 0.6 });
          }
      if (v !== 1 && v !== 3)
        for (let s = 10; s < run; s += 14)
          for (const side of [-1, 1]) {
            const key = side * s;
            if (thrown.has(key)) continue;
            thrown.add(key);
            for (let i = 0; i < 2; i++) bits.add({ kind: B.CHUNK, x: side * (s + Rg.range(-3, 3)), y: -1, vx: side * Rg.range(5, 25), vy: -Rg.range(50, 120) * (1 - s / (REACH * 1.6)), g: 1, s: Rg.chance(0.5) ? 3 : 2, c: Rg.chance(0.6) ? C[2] : C[1], life: Rg.range(0.35, 0.5), bounce: 0.25, drag: 0.6 });
          }
      if (!burst) {
        burst = true;
        for (let i = 0; i < 5; i++) bits.add({ kind: B.CHUNK, x: Rg.range(-4, 4), y: -2, vx: Rg.range(-70, 70), vy: -Rg.range(80, 160), g: 1, s: 2, c: i % 2 ? C[2] : C[1], life: Rg.range(0.4, 0.6), bounce: 0.3, drag: 0.5 });
        if (v === 1)
          for (let i = 0; i < 14; i++) {
            const side = i % 2 ? 1 : -1;
            ps.spawn(P.DUST, side * Rg.range(2, 10), -2, side * Rg.range(40, 110), -Rg.range(4, 22), Rg.range(0.35, 0.6), i % 3 ? C[1] : C[2], Rg.range(2.0, 3.4));
          }
        else for (let i = 0; i < 3; i++) ps.spawn(P.DUST, Rg.range(-6, 6), -2, Rg.range(-40, 40), -Rg.range(10, 30), Rg.range(0.35, 0.55), C[1], Rg.range(1.5, 2.4));
        if (v === 2)
          for (let i = 0; i < 5; i++) bits.add({ kind: B.SHARD, x: Rg.range(-3, 3), y: -1, vx: Rg.range(-50, 50), vy: -Rg.range(20, 60), g: 1, s: 1, c: E[1], life: Rg.range(0.12, 0.2), bounce: 0, drag: 0.8 });
      }
      bits.update(dt);
      ps.update(dt);
    },
    draw(p) {
      const run = REACH * ease.outQuad(clamp(t / 0.25, 0, 1)), fade = smooth(0.35, 0.68, t);
      for (const c of crack) {
        const ax = Math.abs(c.x);
        if (ax > run || ax / REACH < fade) continue;
        const tip = ax > run - 5 && t < 0.3;
        p.px(c.x, c.y, C[0]);
        p.px(c.x, c.y + 1, C[0]);
        p.px(c.x, c.y - 1, tip && v === 2 ? E[1] : C[1]); // the lip: mid stone (no light); take 2's running tip an ember-wine
        if (c.fork) { p.px(c.x + Math.sign(c.x), c.y + c.fork, C[0]); p.px(c.x + 2 * Math.sign(c.x), c.y + 2 * c.fork, C[0]); }
      }
      if (v === 3 && t < 0.62) { // the rubble wave: a ridge of slabs, highest at the running front, settling behind it
        const front = REACH * ease.outQuad(clamp(t / 0.36, 0, 1));
        const life = 1 - smooth(0.4, 0.62, t);
        for (const side of [-1, 1])
          for (let x = 2; x <= Math.min(front, REACH); x++) {
            const d = front - x;
            const hh = Math.round((d < 16 ? 4 + 5 * Math.sin(((16 - d) / 16) * Math.PI * 0.5) : Math.max(0, 4 - (d - 16) / 8)) * life);
            if (hh <= 0) continue;
            const slab = Math.floor(x / 5) % 2;
            for (let y = 0; y < hh; y++) {
              const top = y === hh - 1;
              p.px(side * x, -y, top ? C[3] : (x % 5 === 0 ? C[0] : (slab ? C[2] : C[1])));
            }
          }
      }
      if (t < 0.2) { // the impact: a dark wedge opening in the floor under the hooves (a dark, never a flash)
        const w = Math.round(3 + 6 * ease.outQuad(clamp(t / 0.1, 0, 1)));
        for (let x = -w; x <= w; x++) {
          const h = Math.max(1, Math.round(3 * (1 - Math.abs(x) / (w + 1))));
          for (let y = 0; y < h; y++) p.px(x, -1 + y, y === 0 && Math.abs(x) === w ? C[1] : C[0]);
          if (v === 2 && t < 0.12 && Math.abs(x) < 3) p.px(x, 0, E[x === 0 ? 1 : 0]);
        }
      }
      ps.draw(p);
      bits.draw(p);
    },
  };
}
