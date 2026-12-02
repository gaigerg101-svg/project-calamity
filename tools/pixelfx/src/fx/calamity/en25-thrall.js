// CALAMITY ADDITION (Run 25 lane C): the Ichor Thrall's censer blow. The Thrall swings its censer on a chain from behind its shoulder down
// in front of it; the effect is that swing: the censer's path left as a band of incense smoke, and where the blow ends, sparks and a rolling
// puff. Three takes (v): 0 the smoke crescent (lit leading edge, wisps peeling off its back), 1 a thin swing line shedding ash along its whole
// length, 2 a short crescent that ends in a billow of incense. Origin = the floor under the Thrall's feet; faces right.
// Original design; core helpers only.
import { Rng, fit, hex, smooth, clamp, ease, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Thrall censer blow",
  desc: "The censer's swing from behind the shoulder down in front: a smoke crescent along the arc, sparks and a puff where it ends.",
  tags: ["enemy", "melee", "censer", "smoke", "one-shot", "calamity"],
  size: [84, 72],
  origin: [30, 64],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "ground",
  // (critic, 15 Nov: six of ten effects shared one lime) the censer's own ember (art/palette.json ramps.ember) over the Thrall's wine
  options: { palette: ["#3b221f", "#7a3f48", "#c07a62", "#efb893"], shadow: "#4e1030", v: 0, seed: 3 },
};

// the censer's arc: centre at the shoulder, from behind-up (A0) to front-down (A1), radius R; the swing takes SWING seconds
const CX = 0, CY = -28, R = 20, A0 = -2.6, A1 = 0.7, SWING = 0.12;  // (in game, 15 Nov: R 25 -> 20, thinner, the lime's top step only at the head)
const arcPt = (a, r = R) => [CX + Math.cos(a) * r, CY + Math.sin(a) * r];

function puff(p, cx, cy, r, a, C, sh) {
  if (r < 0.8 || a <= 0) return;
  p.shade(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, (x, y, out) => {
    const dx = x - cx, dy = y - cy;
    if (dx * dx + dy * dy > r * r) return;
    const lit = (-0.55 * dx - 0.75 * dy) / r;
    out.c = lit > 0.45 ? C[2] : lit > -0.1 ? C[1] : lit > -0.6 ? C[0] : sh;
    out.a = a;
  });
}

export function create(o) {
  const C = fit(o.palette, 4), SH = hex(o.shadow), Rg = new Rng(o.seed), v = o.v | 0, dur = 0.6;
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  const [ex, ey] = arcPt(A1);
  let t = 0, burst = false, lastA = A0;
  return {
    update(dt) {
      t += dt;
      const head = A0 + (A1 - A0) * ease.outQuad(clamp(t / SWING, 0, 1));
      if (v === 1 && t <= SWING + dt) // ash shed along the arc as the censer passes
        for (let a = lastA; a < head; a += 0.12) {
          const [x, y] = arcPt(a + Rg.range(-0.05, 0.05), R + Rg.range(-2, 2));
          ps.spawn(P.FLAKE, x, y, Rg.range(-10, 10), Rg.range(-6, 14), Rg.range(0.3, 0.5), Rg.chance(0.4) ? C[2] : C[1]);
        }
      if (v === 0 && t <= SWING + 0.06) // wisps peel off the crescent's back edge and rise
        for (let a = Math.max(A0, head - 1.6); a < head - 0.4; a += 0.5)
          if (Rg.chance(0.35)) {
            const [x, y] = arcPt(a, R - 4);
            ps.spawn(P.VAPOUR, x, y, Rg.range(-6, 6), Rg.range(-22, -10), Rg.range(0.25, 0.4), C[1], Rg.range(1.2, 2));
          }
      lastA = head;
      if (!burst && t >= SWING) {
        burst = true;
        for (let i = 0; i < 7; i++) {
          const a = Rg.range(-1.0, 0.6), sp = Rg.range(60, 140);
          ps.spawn(P.SPARK, ex, ey, Math.cos(a) * sp, Math.sin(a) * sp - 25, Rg.range(0.12, 0.28), i % 3 ? C[2] : C[3]);
        }
      }
      ps.update(dt);
    },
    draw(p) {
      const head = A0 + (A1 - A0) * ease.outQuad(clamp(t / SWING, 0, 1));
      const fade = 1 - smooth(SWING + 0.04, 0.44, t);
      if (v !== 1 && fade > 0.02) {
        // the crescent: the band shrinks from its tail as it fades; banded across its width (wine underside, two greens, a lit 1 px lead)
        const len = (v === 2 ? 1.5 : 2.2) * (0.35 + 0.65 * fade), tail = Math.max(A0, head - len), thick = v === 2 ? 2.6 : 3.4;
        const rise = smooth(SWING, dur, t) * 4;
        for (let a = tail; a <= head; a += 0.015) {
          const k = (a - tail) / Math.max(0.01, head - tail), th = thick * Math.sin(Math.PI * Math.min(1, 0.08 + k * 1.05)) * (0.5 + 0.5 * fade);
          if (th < 0.6) continue;
          for (let d = -th; d <= th; d += 0.5) {
            const [x, y] = arcPt(a, R + d);
            const u = (d + th) / (2 * th);
            const c = u > 0.78 ? C[2] : u > 0.4 ? C[1] : u > 0.15 ? C[0] : SH;
            p.dot(x, y - rise * (1 - k), k > 0.9 && u > 0.5 ? C[3] : c, 1);
          }
        }
      }
      if (v === 1 && fade > 0.02) {
        // a thin swing line: 2 px, bright at the censer, the old part greying out
        for (let a = Math.max(A0, head - 1.9 * fade); a <= head; a += 0.012) {
          const k = (a - (head - 1.9 * fade)) / (1.9 * fade);
          const [x, y] = arcPt(a);
          p.dot(x, y, k > 0.75 ? C[3] : k > 0.35 ? C[2] : C[1], 1);
          p.dot(x - Math.cos(a), y - Math.sin(a), k > 0.5 ? C[1] : C[0], 1);
        }
      }
      if (t < SWING + 0.05) {
        const [hx, hy] = arcPt(head);
        p.disc(hx, hy, 2.4, C[2], 1);
        p.dot(hx - 1, hy - 1, C[3], 1);
      }
      if (t >= SWING) {
        // the puff where the blow ends: lit top-left, rolling forward and up, then shrinking away
        const w = clamp((t - SWING) / 0.42, 0, 1), big = v === 2 ? 7 : 4.2;
        const r = big * ease.outQuad(Math.min(1, w * 1.8)) * (1 - 0.6 * smooth(0.55, 1, w)), a = 1 - smooth(0.7, 1, w);
        const px = ex + 7 * ease.outQuad(w), py = ey - 5 * w;
        const lobes = v === 2 ? [[0, 0, 1], [-0.7, 0.35, 0.7], [0.75, 0.2, 0.72], [0.1, -0.75, 0.62]] : [[0, 0, 1], [0.7, 0.25, 0.6]];
        for (const [lx, ly, lk] of lobes) puff(p, px + lx * r, py + ly * r, r * lk, a, C, SH);
      }
      ps.draw(p);
    },
  };
}
