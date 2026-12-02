// CALAMITY ADDITION (Run 25 lane C): the Lens Warden's shot. A watchman whose eye became a lens fires a charged beam (the beam itself is the
// game's line); the effect is the lens firing. Three takes (v): 0 an iris: the lens's blades snap open as a solid 6-sided aperture that widens
// and breaks into its blades, flung back; 1 a muzzle flare: a short wide cone of heat thrown forward from the lens with two hot droplets of
// glass; 2 a recoil: the shot's kick as a puff of steam behind the lens and three short lines thrown back over its shoulder.
// No ring + cross, no dotted line. Origin = the floor under the Warden; the lens at (LX, LY); faces right. Original design; core helpers only.
import { Rng, fit, hex, smooth, clamp, ease, ngon, Particles, P } from "../../core/index.js";

export const meta = {
  name: "Warden lens fire",
  desc: "The Warden's lens fires: its aperture snaps open as a solid six-bladed iris and its blades are flung back.",
  tags: ["enemy", "lens", "beam", "muzzle", "one-shot", "calamity"],
  size: [92, 56],
  origin: [20, 48],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "ground",
  // human family: the enemy green ramp + the lens's cool glass
  options: { palette: ["#1f4420", "#3f9a2a", "#86e03a", "#d4ff86"], glass: "#b5b4d0", v: 0, seed: 29 },
};

const LX = 26, LY = -27;

export function create(o) {
  const C = fit(o.palette, 4), GL = hex(o.glass), Rg = new Rng(o.seed), v = o.v | 0;
  const ps = new Particles({ rng: Rg, ground: () => 0 });
  const blades = [];
  for (let i = 0; i < 6; i++) blades.push({ a: (i / 6) * Math.PI * 2 + 0.3, sp: Rg.range(30, 55), spin: Rg.range(-8, 8) });
  let t = 0, once = false;
  return {
    update(dt) {
      t += dt;
      if (!once) {
        once = true;
        if (v === 1) for (let i = 0; i < 2; i++) ps.spawn(P.SPARK, LX + 3, LY, Rg.range(70, 120), Rg.range(-50, -10), Rg.range(0.15, 0.25), C[3]);
        if (v === 2) for (let i = 0; i < 4; i++) ps.spawn(P.VAPOUR, LX - 4, LY + Rg.range(-2, 2), -Rg.range(15, 35), -Rg.range(6, 18), Rg.range(0.3, 0.45), C[1], Rg.range(1.5, 2.4));
      }
      ps.update(dt);
    },
    draw(p) {
      if (v === 0) {
        if (t < 0.12) {
          // the aperture: a filled hexagon opening from a point, lit edge, dark rim
          const r = 1 + 6 * ease.outQuart(t / 0.12);
          const pts = ngon(LX, LY, r, 6, 0.3 + t * 3);
          p.poly(pts, C[1], 1);
          const inner = ngon(LX, LY, r * 0.55, 6, 0.3 + t * 3);
          p.poly(inner, C[3], 1);
        } else {
          // the blades flung back: small slanted slivers flying out and falling
          const u = clamp((t - 0.12) / 0.34, 0, 1);
          for (const b of blades) {
            if (u >= 1) continue;
            const d = 7 + b.sp * ease.outQuad(u), x = LX + Math.cos(b.a) * d - 10 * u, y = LY + Math.sin(b.a) * d + 30 * u * u;
            const s = b.spin * u;
            p.px(x, y, C[2]);
            p.px(x + Math.cos(s), y + Math.sin(s), u < 0.5 ? C[3] : C[1]);
            if (u < 0.6) p.px(x - Math.cos(s), y - Math.sin(s), C[1]);
          }
        }
      }
      if (v === 1 && t < 0.22) {
        // the heat cone: rows of short lines fanning forward from the lens, shortening
        const u = t / 0.22, len = 22 * ease.outQuart(Math.min(1, u * 3)) * (1 - u);
        for (let dy = -4; dy <= 4; dy++) {
          const l = len * (1 - Math.abs(dy) / 6);
          for (let x = 0; x < l; x++) p.px(LX + 2 + x, LY + dy * (1 + x / 14), x < 3 ? C[3] : Math.abs(dy) < 2 ? C[2] : C[1]);
        }
        p.disc(LX, LY, 2.5 * (1 - u) + 0.5, GL, 1);
      }
      if (v === 2 && t < 0.3) {
        // the kick: three short lines thrown back over the shoulder; the lens's glint
        const u = t / 0.3;
        for (const [dy, k] of [[-6, 1], [-2, 0.8], [2, 0.6]]) {
          const hx = LX - 6 - 22 * ease.outQuart(u) * k, len = 8 * (1 - u);
          for (let x = 0; x < len; x++) p.px(hx + x, LY + dy - (u * 4) * k, x < 2 ? C[1] : C[2]);
        }
        if (t < 0.1) { p.disc(LX, LY, 2, GL, 1); p.px(LX + 1, LY - 1, C[3]); }
      }
      ps.draw(p);
    },
  };
}
