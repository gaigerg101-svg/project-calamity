// CALAMITY ADDITION (Run 25 lane C): the Gullet Miner's spit, where the acid glob lands (the puddle line itself is the game's). Three takes
// (v): 0 a splash crown: droplets thrown up and out in a crown, falling back, a flat splat spreading on the floor; 1 a hissing splat: the
// glob flattens into a wide lens with bubbles popping on it and two curls of fume; 2 a sizzle burst: short droplets fanned low along the floor
// both ways, a ring of tiny spatter dots set into the floor (solid, not a dotted line). Origin = the floor point where it lands.
// Original design; core helpers only.
import { Rng, fit, smooth, clamp, ease, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Miner acid splash",
  desc: "The Miner's acid glob lands: a crown of droplets thrown up and falling back, a splat spreading on the floor.",
  tags: ["enemy", "acid", "splash", "liquid", "one-shot", "calamity"],
  size: [72, 40],
  origin: [36, 32],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "ground",
  // amalgam family: the amalgam ramp (art/palette.json ramps.amalgam)
  options: { palette: ["#443060", "#774a78", "#b0687a", "#e8b6c0"], v: 0, seed: 23 },
};

export function create(o) {
  const C = fit(o.palette, 4), Rg = new Rng(o.seed), v = o.v | 0;
  const drops = [];
  const n = v === 0 ? 16 : v === 2 ? 12 : 4;  // (in game, 15 Nov: 11 -> 16 and bigger drops: the 1x read was faint)
  for (let i = 0; i < n; i++) {
    const side = i % 2 ? 1 : -1;
    const a = v === 0 ? -Math.PI / 2 + side * Rg.range(0.15, 0.75) : v === 2 ? (side > 0 ? -Rg.range(0.08, 0.45) : -Math.PI + Rg.range(0.08, 0.45)) : -Math.PI / 2 + Rg.range(-0.6, 0.6);
    const sp = v === 0 ? Rg.range(70, 115) : v === 2 ? Rg.range(70, 140) : Rg.range(30, 60);
    drops.push({ x: 0, y: -1, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, r: Rg.range(1.1, 1.8), live: true, landT: -1, lx: 0 });
  }
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  const bubbles = v === 1 ? [[-6, 0.06], [3, 0.12], [8, 0.2], [-2, 0.26]] : [];
  let t = 0, fumed = false;
  return {
    update(dt) {
      t += dt;
      for (const d of drops) {
        if (!d.live) continue;
        d.vy += 520 * dt;
        d.x += d.vx * dt;
        d.y += d.vy * dt;
        if (d.y >= 0 && d.vy > 0) {
          d.live = false;
          d.landT = t;
          d.lx = d.x;
        }
      }
      if (v === 1 && !fumed && t > 0.1) {
        fumed = true;
        for (let i = 0; i < 3; i++) ps.spawn(P.VAPOUR, Rg.range(-6, 6), -2, Rg.range(-6, 6), Rg.range(-26, -14), Rg.range(0.35, 0.5), C[1], Rg.range(1.4, 2.2));
      }
      ps.update(dt);
    },
    draw(p) {
      // the splat on the floor: a flat lens spreading from the landing point, dark rim, lit top row, shrinking at the end
      const u = clamp(t / 0.55, 0, 1), w = (v === 1 ? 13 : 12) * ease.outQuart(Math.min(1, u * 3)) * (1 - 0.5 * smooth(0.6, 1, u));
      if (w > 0.5 && u < 1)
        for (let x = -Math.round(w); x <= Math.round(w); x++) {
          const edge = Math.abs(x) > w - 1.5;
          p.px(x, 0, edge ? C[0] : C[1]);
          if (Math.abs(x) < w * 0.7) p.px(x, -1, edge ? C[1] : Math.abs(x) < w * 0.25 ? C[3] : C[2]);
          if (v === 1 && Math.abs(x) < w * 0.35) p.px(x, -2, C[1]);
        }
      for (const d of drops) {
        if (d.live) {
          p.px(d.x, d.y, C[3]);
          p.px(d.x, d.y + 1, C[2]);
          if (d.r > 1.5) p.px(d.x + 1, d.y + 1, C[1]);
          if (v === 2) p.px(d.x - Math.sign(d.vx), d.y, C[1]);
        } else if (t - d.landT < 0.22) {
          const k = (t - d.landT) / 0.22; // a tiny splat where it fell
          p.px(d.lx, 0, C[1]);
          if (k < 0.5) { p.px(d.lx - 1, 0, C[2]); p.px(d.lx + 1, 0, C[2]); }
        }
      }
      for (const [bx, bt] of bubbles) {
        const k = (t - bt) / 0.14;
        if (k < 0 || k >= 1) continue;
        if (k < 0.7) p.disc(bx, -2 - k * 2, 1 + k, C[2], 1), p.px(bx - 1, -3 - k * 2, C[3]);
        else { p.px(bx - 2, -3, C[3]); p.px(bx + 2, -3, C[3]); p.px(bx, -5, C[2]); }
      }
      if (t < 0.06) { // the hit: a short bright slap
        p.disc(0, -2, 3.5 - t * 30, C[2], 1);
        p.px(0, -3, C[3]);
      }
      ps.draw(p);
    },
  };
}
