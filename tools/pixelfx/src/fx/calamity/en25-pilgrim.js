// CALAMITY ADDITION (Run 25 lane C): the Warded Pilgrim's shove. He walks behind a reliquary door and SHOVES with it; the effect is the
// push of that door. Three takes (v): 0 the door's afterimage (its arched outline) driven forward and thinning out, a skid of dust at its foot;
// 1 a front of air: a tall band of short horizontal streaks sliding forward, dust rolling at the floor; 2 the door's impact: a burst of dust
// puffs and stone chips thrown forward from its face. Origin = the floor under the Pilgrim's feet; faces right. Original design; core only.
import { Rng, fit, smooth, clamp, ease, Particles, Bits, B, P } from "../../core/index.js";

export const meta = {
  name: "Pilgrim shove",
  desc: "The Pilgrim shoves with his reliquary door: the door's arched afterimage is driven forward, dust skids at its foot.",
  tags: ["enemy", "shove", "push", "door", "dust", "one-shot", "calamity"],
  size: [96, 64],
  origin: [28, 56],
  duration: 0.55,
  loop: false,
  fps: 30,
  bg: "ground",
  // human family: the enemy green ramp (art/palette.json ramps.enemy) + the door's stone grey for dust
  options: { palette: ["#1f4420", "#3f9a2a", "#86e03a", "#d4ff86"], stone: ["#4a4166", "#766c98", "#b5b4d0"], v: 0, seed: 17 },
};

const FACE = 14, H = 40, W = 16; // the door's face x, its height and width (an arched slab)

function puff(p, cx, cy, r, a, S) {
  if (r < 0.8 || a <= 0) return;
  p.shade(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, (x, y, out) => {
    const dx = x - cx, dy = y - cy;
    if (dx * dx + dy * dy > r * r) return;
    const lit = (-0.55 * dx - 0.75 * dy) / r;
    out.c = lit > 0.35 ? S[2] : lit > -0.25 ? S[1] : S[0];
    out.a = a;
  });
}

function doorOutline(p, x, c, cTop) {
  // the arched slab's outline: two posts and a round head, 1 px
  for (let y = -H + W / 2; y <= -1; y++) {
    p.px(x, y, c);
    p.px(x + W, y, c);
  }
  for (let a = Math.PI; a <= Math.PI * 2 + 0.001; a += 0.08) p.px(x + W / 2 + Math.cos(a) * W / 2, -H + W / 2 + Math.sin(a) * W / 2, cTop);
}

export function create(o) {
  const C = fit(o.palette, 4), S = fit(o.stone, 3), Rg = new Rng(o.seed), v = o.v | 0;
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  const bits = new Bits({ ground: () => 0 });
  const rows = [];
  for (let i = 0; i < 9; i++) rows.push({ y: -4 - i * 4 - Rg.int(0, 2), d: Rg.range(0, 0.06), len: Rg.range(6, 14) });
  let t = 0, burst = false;
  return {
    update(dt) {
      t += dt;
      if (!burst) {
        burst = true;
        if (v === 2) {
          for (let i = 0; i < 14; i++) bits.add({ kind: B.CHUNK, x: FACE + 2, y: -Rg.range(4, 34), vx: Rg.range(60, 160), vy: -Rg.range(10, 90), g: 1, s: Rg.chance(0.5) ? 2 : 1, c: Rg.chance(0.5) ? S[2] : S[1], life: Rg.range(0.3, 0.5), bounce: 0.25, drag: 1.2 });
          for (let i = 0; i < 4; i++) ps.spawn(P.SPARK, FACE + 2, -Rg.range(10, 30), Rg.range(80, 150), Rg.range(-40, 20), Rg.range(0.08, 0.16), C[3]);
        }
      }
      ps.update(dt);
      bits.update(dt);
    },
    draw(p) {
      const w = clamp(t / 0.4, 0, 1), push = 34 * ease.outQuart(w);
      if (v === 0) {
        // three afterimages of the door, each further ahead and dimmer; the lead one bright, they thin out from the back
        for (let k = 2; k >= 0; k--) {
          const lag = k * 0.05, u = clamp((t - lag) / 0.4, 0, 1);
          if (u <= 0 || u >= 1 || t > 0.42 + lag * 0.5) continue;
          const x = FACE + 34 * ease.outQuart(u) * (1 - k * 0.22);
          doorOutline(p, Math.round(x), k === 0 ? C[2] : k === 1 ? C[1] : C[0], k === 0 ? C[3] : C[1]);
        }
      }
      if (v === 1 && t < 0.42) {
        // a front of air: short streaks stacked up the door's height, each sliding forward, longest in the middle
        for (const r of rows) {
          const u = clamp((t - r.d) / 0.36, 0, 1);
          if (u <= 0 || u >= 1) continue;
          const head = FACE + 40 * ease.outQuart(u), len = r.len * (1 - u * 0.6);
          for (let x = Math.floor(head - len); x < head; x++) p.px(x, r.y, x > head - 3 ? C[3] : x > head - len * 0.6 ? C[2] : C[1]);
        }
      }
      if (t < 0.5) {
        // dust at the door's foot: rolling forward (all takes), bigger for the impact take
        const n = v === 2 ? 3 : 2;
        for (let i = 0; i < n; i++) {
          const uu = clamp((t - i * 0.04) / 0.45, 0, 1);
          const r = (v === 2 ? 6.5 : 4.2) * ease.outQuad(Math.min(1, uu * 2.2)) * (1 - 0.7 * smooth(0.45, 1, uu)) * (1 - i * 0.2);
          puff(p, FACE + 4 + (v === 2 ? 14 + i * 9 : push) * ease.outQuad(uu) * (0.6 + 0.3 * i), -r * 0.8 - (v === 2 ? (i % 2) * 4 : 0), r, 1 - smooth(0.75, 1, uu), S);
        }
      }
      ps.draw(p);
      bits.draw(p);
    },
  };
}
