// CALAMITY ADDITION (Run 26 lane C): the Mote Moth's dart, redrawn so the wings READ at 1x. The Run 25 critic: "the Moth's wing flecks at +14
// are still a few white pixels". Every wing is now a solid drawn sprite (9 px across, a dark body, a lit upper wing, a mid lower wing) that
// FLAPS (an open and a raised drawing alternating), never a 1 px fleck. Three takes (v):
// 0 five wings shed from the launch, flapping as they flutter out and sink;
// 1 three big wings (13 px) drift off like leaves, rocking, then break into two flecks each;
// 2 the dart's wake: two wings peel off backwards from the launch (opposite the dart is unknown: one each side), flapping hard, and fall.
// Origin = the moth's body where it launches. Original design; core helpers only.
import { Rng, fit, hex, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Moth dart (R26)",
  desc: "Solid flapping wings shed where a moth darts: readable at 1x, never a fleck.",
  tags: ["enemy", "swarm", "wings", "critter", "one-shot", "calamity"],
  size: [72, 60],
  origin: [36, 26],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  // the bone-lavender ramp (no tan: the Run 25 critic's gold rule) + a dusk violet for the body and the dark edge
  options: { palette: ["#766c98", "#b5b4d0", "#f8f2e0"], dark: "#4a4166", v: 0, seed: 11 },
};

// 9 x 5 wings: 2 = lit, 1 = mid, 3 = the dark body / edge
const OPEN = [
  "22.....22",
  "222.3.222",
  "122232221",
  ".11.3.11.",
  "..1...1..",
];
const UP = [
  ".2.....2.",
  ".22...22.",
  "..22322..",
  "..11311..",
  "....3....",
];
// 13 x 7 big wings (take 1)
const BIG_OPEN = [
  "222.......222",
  "2222.....2222",
  "12222.3.22221",
  "1122223222211",
  ".111..3..111.",
  "..11.....11..",
  "...1.....1...",
];
const BIG_UP = [
  "..22.....22..",
  "..222...222..",
  "...2223222...",
  "...1123211...",
  "....11311....",
  ".....131.....",
  "......3......",
];

export function create(o) {
  const C = fit(o.palette, 3), DK = hex(o.dark), Rg = new Rng(o.seed), v = o.v | 0;
  const pal = { 1: C[1], 2: C[2], 3: DK };
  const wings = [];
  const n = v === 0 ? 5 : v === 1 ? 3 : 2;
  for (let i = 0; i < n; i++) {
    const a = v === 2 ? (i === 0 ? Math.PI * 0.85 : Math.PI * 0.15) : (i / n) * Math.PI * 2 - Math.PI / 2 + Rg.range(-0.3, 0.3);
    wings.push({ a, sp: Rg.range(v === 1 ? 26 : 36, v === 1 ? 40 : 56), d: i * 0.025, rate: Rg.range(0.09, 0.13), ph: Rg.int(0, 3) });
  }
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      for (const w of wings) {
        const u = (t - w.d) / 0.52;
        if (u < 0 || u >= 1) continue;
        const e = ease.outQuad(u);
        let x = Math.cos(w.a) * w.sp * 0.5 * e, y = Math.sin(w.a) * w.sp * 0.5 * e;
        if (v === 0) { y += 12 * u * u; x += Math.sin(u * 12) * 1.5; }
        if (v === 1) { y += 10 * u * u; x += Math.sin(u * 7) * 3; }
        if (v === 2) { y += 18 * u * u - 4 * u; }
        const up = Math.floor((t + w.ph * 0.033) / (v === 2 ? 0.066 : w.rate)) % 2 === 1;
        if (v === 1) {
          if (u > 0.72) { // break into two flecks: still 2x2 solid, never 1 px
            const k = (u - 0.72) / 0.28;
            for (const s of [-1, 1]) p.rect(Math.round(x + s * (3 + 6 * k)), Math.round(y + 8 * k), 2, 2, C[1]);
            continue;
          }
          const rows = up ? BIG_UP : BIG_OPEN;
          p.sprite(rows, pal, Math.round(x) - 6, Math.round(y) - 3);
        } else {
          if (u > 0.8 && Math.floor(t * 30) % 2 === 0) continue; // a short blink out
          const rows = up ? UP : OPEN;
          p.sprite(rows, pal, Math.round(x) - 4, Math.round(y) - 2);
        }
      }
      if (t < 0.07) { // the launch: a small dark-lit blot where it left (no flash)
        p.disc(0, 0, 2.5, DK, 1);
        p.disc(-0.5, -0.5, 1.3, C[1], 1);
      }
    },
  };
}
