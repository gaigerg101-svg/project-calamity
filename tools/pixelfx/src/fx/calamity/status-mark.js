import { bolt, fit, rand, rng, TAU, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the small loop that rides on a body under a status (bleeding, burning, shocked). Written from the
// ideas of pixelfx status/bleeding (beads that swell, run and fall), status/burning (flames clinging to the body) and the library's electrified
// effect (arcs crawling over the body); the library status effects carry their own character (a 60x56 px stage). This one is just the status: 28 px
// wide, 48 px tall, drawn round a body 48 px high whose feet are at the origin, so the game puts it on any hurtbox. `kind` picks which.
// Pure function of the loop phase, so the loop is seamless.
export const meta = {
  name: "Status mark",
  desc: "Bleeding: drops swell on the body, fall and splat. Burning: small flames cling to the body and lick upward. Shocked: short arcs jump over the body.",
  tags: ["status", "bleeding", "burning", "shocked", "dot", "debuff", "loop", "path"],
  size: [40, 60],
  origin: [20, 54],
  duration: 0.6,
  loop: true,
  fps: 20,
  bg: "ground",
  options: { palette: ["#350711", "#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#ffb0a0", "#f8f2e0", "#f8f2e0"], kind: "bleeding", seed: 3 },
};

const cyc = (ph, off) => (((ph + off) % 1) + 1) % 1;

function bleeding(p, C, ph) {
  // three wounds at shoulder, belly and hip height; a bead swells at each (0 to 0.45 of its loop), lets go and falls past the body (to 0.8),
  // then splats on the ground and dries (to 1)
  const W = [[-9, -34, 0.0], [8, -26, 0.34], [-7, -17, 0.67]];
  W.forEach(([x, y, off]) => {
    const k = cyc(ph, off);
    if (k < 0.45) {
      const s = k / 0.45;
      p.px(x, y, C[3]);
      if (s > 0.2) p.px(x, y + 1, C[3]);
      if (s > 0.45) { p.px(x + (x < 0 ? -1 : 1), y + 1, C[2]); p.px(x, y + 2, C[4]); }
      if (s > 0.7) { p.px(x, y + 3, C[4]); p.px(x, y + 2, C[5]); }
    } else if (k < 0.8) {
      const f = (k - 0.45) / 0.35, yy = y + 3 + (-3 - y - 3) * f * f;
      p.px(x, yy, C[5]); p.px(x, yy + 1, C[4]); p.px(x, yy - 1, C[3]);
      if (f > 0.3) p.px(x, yy - 2, C[2]);
    } else {
      const a = (k - 0.8) / 0.2; // the splat: a crown for the first frames, then a stain that dries and shrinks
      const w = a < 0.3 ? 3 : 2;
      for (let d = -w; d <= w; d++) p.px(x + d, -1, a < 0.3 ? C[4] : a < 0.7 ? C[3] : C[2]);
      if (a < 0.3) { p.px(x - w - 1, -2, C[4]); p.px(x + w + 1, -2, C[3]); p.px(x, -3, C[5]); }
    }
  });
  // a heartbeat flush on the chest: a small cross twice a loop
  if (cyc(ph, 0) < 0.1 || cyc(ph, 0.5) < 0.1) { p.px(1, -26, C[5]); p.px(0, -26, C[4]); p.px(2, -26, C[4]); p.px(1, -27, C[4]); p.px(1, -25, C[4]); }
}

function tongue(p, C, x, y, h, wb, sway) {
  const H = Math.max(1, Math.round(h));
  for (let k = 0; k < H; k++) {
    const f = k / H, hw = Math.round(wb * Math.pow(1 - f, 0.75)), cx = x + Math.round(sway * f * f);
    for (let dx = -hw; dx <= hw; dx++) {
      const edge = Math.abs(dx) === hw && hw > 0;
      p.px(cx + dx, y - k, edge ? (f < 0.6 ? C[2] : C[1]) : f < 0.2 ? C[5] : f < 0.5 ? C[4] : C[3]);
    }
  }
}

function burning(p, C, ph, o) {
  // flames clinging to the body at five heights, licking up and flickering out of step; embers rise off them
  const F = [[-9, -9, 9, 0.0], [8, -12, 8, 0.2], [-7, -22, 8, 0.45], [7, -28, 7, 0.7], [0, -36, 9, 0.9], [0, -4, 7, 0.55]];
  F.forEach(([x, y, h, off], i) => {
    const k = cyc(ph, off), fl = 0.7 + 0.3 * Math.sin(k * TAU * 2), sw = Math.sin(k * TAU) * 2 * (x < 0 ? -1 : 1);
    tongue(p, C, x, y, h * fl, h > 8 ? 2 : 1, sw);
    if (h > 8) tongue(p, C, x + (x < 0 ? 3 : -3), y, h * 0.55 * (1.2 - fl * 0.4), 1, -sw);
  });
  for (let i = 0; i < 5; i++) {
    const k = cyc(ph, i / 5 + 0.08 * rand(o.seed, i)), x = -10 + 20 * rand(o.seed, i, 2) + Math.sin(k * TAU + i) * 2, y = -8 - k * 40;
    p.px(x, y, k < 0.4 ? C[5] : k < 0.75 ? C[3] : C[2]);
  }
}

function shocked(p, C, ph, o) {
  // short arcs jumping across the body, re-struck three times a loop, a white spark where each lands
  const step = Math.floor(ph * 6), rr = rng(o.seed, step);
  const A = [[-10, -40, 9, -30], [9, -34, -8, -20], [-9, -24, 8, -12], [6, -10, -8, -3]];
  A.forEach(([x0, y0, x1, y1], i) => {
    if ((step + i) % 3 === 2) return;
    const pts = bolt(rr, x0, y0, x1, y1, { jag: 0.28, depth: 3 }).map(([x, y]) => [Math.round(x), Math.round(y)]);
    for (let j = 0; j < pts.length - 1; j++) {
      p.line(pts[j][0], pts[j][1], pts[j + 1][0], pts[j + 1][1], (step + i) % 3 === 0 ? WHITE : C[5]);
      if (j % 2 === 0) p.px(pts[j][0], pts[j][1] + 1, C[3]);
    }
    p.px(x1, y1, WHITE); p.px(x1 + 1, y1, C[4]); p.px(x1 - 1, y1, C[4]);
  });
  for (let i = 0; i < 4; i++) {
    const k = cyc(ph, i / 4), x = -11 + 22 * rand(o.seed, i, step % 2), y = -4 - 40 * rand(o.seed, i, 7 + (step % 2));
    if (k < 0.5) p.px(x, y, k < 0.25 ? WHITE : C[4]);
  }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = (t / meta.duration) % 1;
  if (o.kind === "burning") burning(p, C, ph, o);
  else if (o.kind === "shocked") shocked(p, C, ph, o);
  else bleeding(p, C, ph);
}
