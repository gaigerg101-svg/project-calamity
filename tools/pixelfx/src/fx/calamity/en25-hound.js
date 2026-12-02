// CALAMITY ADDITION (Run 25 lane C): the Bloat Hound's charge. It locks on, then bolts along the floor; the effect is the launch and the
// streak it leaves: Three takes (v): 0 speed streaks along the floor stretching forward from the launch, dust kicked back off its paws;
// 1 claw rakes gouged into the floor at the launch with chips thrown back; 2 a trail of swollen drool dropped along the run, splatting.
// Origin = the floor under the Hound's feet where it launches; faces right (the charge direction). Original design; core helpers only.
import { Rng, fit, hex, smooth, clamp, ease, Particles, Bits, B, P } from "../../core/index.js";

export const meta = {
  name: "Hound charge",
  desc: "The Bloat Hound bolts: speed streaks stretch forward along the floor, dust kicks back off its paws.",
  tags: ["enemy", "charge", "dash", "dust", "one-shot", "calamity"],
  size: [120, 40],
  origin: [30, 34],
  duration: 0.55,
  loop: false,
  fps: 30,
  bg: "ground",
  // animal family: the bone ramp (art/palette.json ramps.bone) + the hound's swollen ichor-sac wine for the dark step
  options: { palette: ["#766c98", "#b5b4d0", "#f8f2e0"],  // (critic, 15 Nov: the bone tan read near gold) lavender-steel to bone white
   dark: "#4a4166", sac: "#7a3f48", v: 0, seed: 7 },
};

function puff(p, cx, cy, r, a, C, dk) {
  if (r < 0.8 || a <= 0) return;
  p.shade(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, (x, y, out) => {
    const dx = x - cx, dy = y - cy;
    if (dx * dx + dy * dy > r * r) return;
    const lit = (-0.55 * dx - 0.75 * dy) / r;
    out.c = lit > 0.4 ? C[2] : lit > -0.15 ? C[1] : lit > -0.6 ? C[0] : dk;
    out.a = a;
  });
}

export function create(o) {
  const C = fit(o.palette, 3), DK = hex(o.dark), Rg = new Rng(o.seed), v = o.v | 0;
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  const bits = new Bits({ ground: () => 0 });
  const lines = [[-3, 0, 0.75], [-9, 5, 0.6], [-15, 10, 0.45]].map(([y, d, k]) => ({ y, d: d / 100, k, j: Rg.range(0.85, 1.15) }));
  const drops = [];
  if (v === 2) for (let i = 0; i < 6; i++) drops.push({ x: 8 + i * 14 + Rg.range(-3, 3), t: 0.02 + i * 0.035, r: Rg.range(2.4, 3.4) });
  let t = 0, kicked = false;
  return {
    update(dt) {
      t += dt;
      if (!kicked) {
        kicked = true;
        for (let i = 0; i < (v === 1 ? 10 : 6); i++) {
          const a = Math.PI + Rg.range(-0.15, 0.6) * -1, sp = Rg.range(60, 150);
          if (v === 1) bits.add({ kind: B.CHUNK, x: 2, y: -1, vx: -sp, vy: -Rg.range(40, 120), g: 1, s: Rg.chance(0.4) ? 2 : 1, c: Rg.chance(0.5) ? C[1] : C[0], life: Rg.range(0.3, 0.5), bounce: 0.3, drag: 1.5 });
          else ps.spawn(P.DUST, Rg.range(-2, 4), -1, Math.cos(a) * sp, -Rg.range(10, 50), Rg.range(0.25, 0.45), C[1], Rg.range(1, 2));
        }
      }
      ps.update(dt);
      bits.update(dt);
    },
    draw(p) {
      if (v === 0) {
        // the streaks: each line's head runs forward fast, its tail follows later; 1 px, bright head, bone body, dim tail
        for (const L of lines) {
          const head = 96 * ease.outQuart(clamp((t - L.d) / (0.22 * L.j), 0, 1)) * L.k;
          const tail = 96 * ease.inQuad(clamp((t - L.d - 0.1) / (0.36 * L.j), 0, 1)) * L.k;
          for (let x = Math.floor(tail); x < head; x++) {
            const u = (x - tail) / Math.max(1, head - tail);
            p.px(x, L.y, u > 0.85 ? C[2] : u > 0.35 ? C[1] : C[0]);
          }
        }
        const w = clamp(t / 0.42, 0, 1); // the kick: three puffs thrown back off the paws, rolling and shrinking
        for (const [bx, by, br, bd] of [[-5, -3, 4.5, 0], [-12, -5, 3.4, 0.03], [-2, -7, 2.8, 0.05]]) {
          const ww = clamp((t - bd) / 0.4, 0, 1);
          puff(p, bx - 10 * ease.outQuad(ww), by - 3 * ww, br * ease.outQuad(Math.min(1, ww * 2.2)) * (1 - 0.7 * smooth(0.45, 1, ww)), 1 - smooth(0.75, 1, ww), C, DK);
        }
      }
      if (v === 1) {
        // three claw rakes gouged forward from the launch: dark grooves with a lit lip, drawn fast, fading from the back
        for (let k = 0; k < 3; k++) {
          const len = 30 * ease.outQuart(clamp((t - k * 0.02) / 0.1, 0, 1)), y = -2 + k * 2, x0 = 2 + k * 4;
          const gone = smooth(0.25, 0.55, t);
          for (let x = 0; x < len; x++) {
            if (x / Math.max(1, len) < gone) continue;
            const yy = y;
            p.px(x0 + x, yy, DK);
            p.px(x0 + x, yy - 1, C[x > len - 4 ? 2 : 1]);
          }
        }
      }
      if (v === 2) {
        // drool dropped along the run: each drop falls 10 px, splats into a flat lens, then shrinks
        for (const d of drops) {
          const u = (t - d.t) / 0.4;
          if (u < 0 || u >= 1) continue;
          const fall = clamp(u / 0.25, 0, 1), y = -10 + 10 * ease.inQuad(fall);
          if (fall < 1) {
            p.disc(d.x, y, d.r * 0.7, C[1], 1);
            p.dot(d.x - 0.5, y - 0.5, C[2], 1);
          } else {
            const s = (u - 0.25) / 0.75, w = d.r * (1.5 + 1.8 * ease.outQuad(Math.min(1, s * 3))) * (1 - smooth(0.5, 1, s));
            for (let x = -w; x <= w; x++) {
              p.px(d.x + x, -1, Math.abs(x) > w - 1 ? C[0] : C[1]);
              if (Math.abs(x) < w * 0.5) p.px(d.x + x, -2, C[1]);
            }
            if (s < 0.4) p.px(d.x, -3, C[2]);
          }
        }
        // and the run's low streak under them
        const head = 90 * ease.outQuart(clamp(t / 0.25, 0, 1)), tail = 90 * ease.inQuad(clamp((t - 0.08) / 0.35, 0, 1));
        for (let x = Math.floor(tail); x < head; x++) p.px(x, -4, (x - tail) / Math.max(1, head - tail) > 0.8 ? C[2] : C[0]);
      }
      ps.draw(p);
      bits.draw(p);
    },
  };
}
