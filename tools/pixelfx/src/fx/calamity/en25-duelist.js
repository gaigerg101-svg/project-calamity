// CALAMITY ADDITION (Run 25 lane C): the Gilt Duelist's thrust. A fencer: each blow is a straight thrust at chest height. Three takes (v):
// 0 a needle streak: a thin line drawn out to the point in two frames, the point flashing, the line pulled back into the blade;
// 1 a pierce: the streak plus a small cone of air split around the point (two diagonal shards, no cross); 2 a lunge wake: three stacked
// short streaks peeling off behind the point like a wake, the point leaving a single glint. Never gold (gold is the parry tell's).
// Origin = the floor under the Duelist's feet; faces right. Original design; core helpers only.
import { fit, hex, smooth, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Duelist thrust",
  desc: "A fencer's thrust: a needle streak shot out to the point at chest height, the point flashes, the streak pulls back.",
  tags: ["enemy", "thrust", "rapier", "pierce", "one-shot", "calamity"],
  size: [88, 40],
  origin: [20, 34],
  duration: 0.4,
  loop: false,
  fps: 30,
  bg: "ground",
  // human family: the enemy green ramp + the blade's steel (art/palette.json ramps.steel)
  options: { palette: ["#2e2742", "#4a4166", "#b5b4d0", "#f8f2e0"], steel: "#766c98", v: 0, seed: 19 },  // (critic: its own hue, the blade's steel)
};

const Y = -27, X0 = 22, REACH = 30;  // (in game, 15 Nov: 52 -> 30: the long streak read as a shot)

export function draw(p, t, o) {
  const C = fit(o.palette, 4), ST = hex(o.steel), v = o.v | 0;
  const out = ease.outExpo(clamp(t / 0.07, 0, 1)), back = ease.inQuad(clamp((t - 0.1) / 0.2, 0, 1));
  const tip = X0 + REACH * out, tail = X0 + (REACH - 4) * back;
  if (t < 0.3) {
    // the streak: 1 px core, a 1 px dim underline for its first half; brightest at the point
    for (let x = Math.floor(tail); x <= tip; x++) {
      const u = (x - tail) / Math.max(1, tip - tail);
      p.px(x, Y, u > 0.9 ? C[3] : u > 0.55 ? ST : u > 0.25 ? C[2] : C[1]);
      if (u < 0.6 && v !== 2) p.px(x, Y + 1, C[0]);
    }
  }
  if (t >= 0.06 && t < 0.2) {
    // the point: a short bright diamond flash
    const k = 1 - (t - 0.06) / 0.14, r = Math.round(1 + 2 * k);
    for (let d = -r; d <= r; d++) {
      p.px(tip + d, Y, d === 0 ? C[3] : C[2]);
      if (Math.abs(d) < r) p.px(tip + d * 0.5, Y - (r - Math.abs(d)) * 0.5, C[2]);
    }
  }
  if (v === 1 && t >= 0.05 && t < 0.28) {
    // the air split round the point: two shards slanting back from it (above and below), thinning
    const u = clamp((t - 0.05) / 0.23, 0, 1), len = 8 * ease.outQuad(u) * (1 - smooth(0.6, 1, u));
    for (let i = 1; i <= len; i++) {
      p.px(tip - i, Y - Math.round(i * 0.55), i < 3 ? C[3] : C[2]);
      p.px(tip - i, Y + Math.round(i * 0.55), i < 3 ? C[2] : C[1]);
    }
  }
  if (v === 2 && t < 0.32) {
    // a wake: three short streaks behind the point, offset up and down, each peeling away later
    for (const [dy, d] of [[-3, 0.03], [3, 0.05], [-6, 0.08]]) {
      const u = clamp((t - d) / 0.22, 0, 1);
      if (u <= 0 || u >= 1) continue;
      const hx = X0 + REACH * 0.85 * ease.outQuart(u), len = 14 * (1 - u);
      for (let x = Math.floor(hx - len); x < hx; x++) p.px(x, Y + dy * (0.6 + u), x > hx - 3 ? C[2] : C[1]);
    }
  }
}
