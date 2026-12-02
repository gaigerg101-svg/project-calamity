// CALAMITY ADDITION (Run 25 lane C): the Mote Moth's dart. A moth of the swarm darts at him in a straight line (any angle), so the effect
// stays where it launched and has no direction: the swarm's scatter of wings. Three takes (v): 0 tiny wings shed from the launch, flapping as
// they flutter out and down; 1 a burst of wing-scale dust with a few glints, drifting; 2 a handful of wings spiralling out and away.
// Origin = the moth's body where it launches. Original design; core helpers only.
import { Rng, fit, hex, smooth, clamp, ease, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Moth dart",
  desc: "The swarm's scatter of wings where a moth darts: tiny wings shed and flutter away, flapping.",
  tags: ["enemy", "swarm", "wings", "critter", "one-shot", "calamity"],
  size: [64, 56],
  origin: [32, 26],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  // animal family: the bone ramp (art/palette.json ramps.bone) + a dusk violet for the wings' dark side
  options: { palette: ["#766c98", "#b5b4d0", "#f8f2e0"],  // (critic, 15 Nov: the bone tan read near gold)
   dark: "#4a4166", v: 0, seed: 11 },
};

// a wing: two lobes joined at a 1 px body; open (flat) or shut (raised) by the flap phase. (critic, 15 Nov: "a few dark wing scraps" at 1x:
// the big wing is now 7 px across, bright bone over a dark under-edge)
function wing(p, x, y, flap, C, dk, big) {
  const up = flap > 0;
  p.px(x, y, C[2]);
  if (big) {
    for (const sx of [-1, 1]) {
      p.px(x + sx, y - (up ? 1 : 0), C[2]);
      p.px(x + 2 * sx, y - (up ? 2 : 0), C[2]);
      p.px(x + 3 * sx, y - (up ? 2 : 1), C[1]);
      p.px(x + 2 * sx, y + (up ? -1 : 1), dk);
      p.px(x + sx, y + 1, C[1]);
    }
    return;
  }
  if (big) {
    p.px(x - 1, y - (up ? 1 : 0), C[2]);
    p.px(x + 1, y - (up ? 1 : 0), C[2]);
    p.px(x - 2, y - (up ? 2 : 0), C[1]);
    p.px(x + 2, y - (up ? 2 : 0), C[1]);
    if (!up) {
      p.px(x - 1, y + 1, dk);
      p.px(x + 1, y + 1, dk);
    }
  } else {
    p.px(x - 1, y - (up ? 1 : 0), C[2]);
    p.px(x + 1, y - (up ? 1 : 0), C[2]);
  }
}

export function create(o) {
  const C = fit(o.palette, 3), DK = hex(o.dark), Rg = new Rng(o.seed), v = o.v | 0;
  const ps = new Particles({ rng: Rg, ground: () => Infinity });
  const n = v === 2 ? 6 : 10;  // (in game, 15 Nov: 8 -> 10, every wing the big one: the 1x read was faint)
  const wings = [];
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 + Rg.range(-0.4, 0.4);
    wings.push({ a, sp: Rg.range(34, 70), d: Rg.range(0, 0.06), f: Rg.range(10, 16), big: true, spin: Rg.range(3, 6) * (Rg.chance(0.5) ? 1 : -1) });
  }
  let t = 0, burst = false;
  return {
    update(dt) {
      t += dt;
      if (!burst) {
        burst = true;
        if (v === 1)
          for (let i = 0; i < 22; i++) {
            const a = Rg.range(0, Math.PI * 2), sp = Rg.range(15, 70);
            ps.spawn(i % 5 === 0 ? P.MOTE : P.DUST, 0, 0, Math.cos(a) * sp, Math.sin(a) * sp, Rg.range(0.3, 0.55), i % 5 === 0 ? C[2] : i % 2 ? C[1] : C[0], Rg.range(0.8, 1.6));
          }
        else
          for (let i = 0; i < 6; i++) ps.spawn(P.MOTE, Rg.range(-2, 2), Rg.range(-2, 2), Rg.range(-20, 20), Rg.range(-20, 10), Rg.range(0.2, 0.35), C[2]);
      }
      ps.update(dt);
    },
    draw(p) {
      if (v === 0 || v === 2) {
        for (const w of wings) {
          const u = (t - w.d) / 0.5;
          if (u < 0 || u >= 1) continue;
          const e = ease.outQuad(u);
          let x, y;
          if (v === 0) {
            x = Math.cos(w.a) * w.sp * 0.5 * e;
            y = Math.sin(w.a) * w.sp * 0.5 * e + 14 * u * u; // flutter down
            x += Math.sin(u * w.f) * 1.5;
          } else {
            const r = w.sp * 0.45 * e, aa = w.a + w.spin * u;
            x = Math.cos(aa) * r;
            y = Math.sin(aa) * r * 0.8 - 6 * u;
          }
          if (u > 0.7 && ((Math.floor(t * 30) + Math.round(w.a * 10)) % 3 === 0)) continue; // flicker out
          wing(p, x, y, Math.sin(u * w.f * 2), C, DK, w.big || v === 2);
        }
        if (t < 0.08) { // the launch puff: a 3-step lit blot
          const r = 3 * (1 - t / 0.08) + 1;
          p.disc(0, 0, r, C[0], 1);
          p.disc(-0.5, -0.5, r * 0.6, C[1], 1);
        }
      }
      ps.draw(p);
    },
  };
}
