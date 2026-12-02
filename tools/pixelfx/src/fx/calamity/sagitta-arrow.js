// CALAMITY ADDITION. The hero's arrow, drawn for a 48 px hero: a short fletched shaft and a bevelled head flying nose right, the fletching
// fluttering through three poses, a glint running down the head, short streaks of air peeling off. `len` is the shaft length (a quick shot is
// 22, a full draw is 30 and brighter). Origin = the middle of the arrow. Shape language adapted from pixelfx projectiles/arrow (same repo, same
// licence); recoloured through the `palette` option (Sagitta ramp, dark to bright, then the white heart).
import { fit, rand, sparkle, WHITE } from "../../core/index.js";
import { beat } from "../projectiles/_lib.js";

export const meta = {
  name: "Sagitta arrow",
  desc: "A short fletched arrow in flight, nose right: a lit bevelled head, a flickering fletching, a glint down the blade and streaks of air.",
  tags: ["projectile", "arrow", "bow", "directional", "loop", "calamity"],
  size: [72, 24],
  origin: [40, 12],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "sky",
  options: { palette: ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#f8f2e0"], len: 22, heavy: 0, seed: 3 },
};

const HEAD = ["..LL....", "..sLLL..", "bbsSSSSW", "..dDDD..", "..DD...."];
const FLETCH = [
  ["AAa.........", ".aAAa.......", "..aaAAa.....", "nkkkkkkkkkkk", "..cCCc......", ".cCCc.......", "CCc........."],
  [".AAa........", "..aAAa......", "..aaAAAa....", "nkkkkkkkkkkk", "..cCCCc.....", "..cCCc......", ".CCc........"],
  ["AAAa........", "aAAa........", ".aaAAa......", "nkkkkkkkkkkk", "..ccCc......", "cCCc........", "CCc........."],
];

export function draw(P, t, o) {
  const C = fit(o.palette, 5), S = o.seed, D = meta.duration, LEN = o.len, fr = Math.floor(t * 30 + 1e-6), ph = t / D;
  // the origin is the middle of the arrow (so rotated copies stay small); the tip sits SX px in front of it
  const SX = Math.round(LEN / 2);
  const p = {
    px: (x, y, c) => P.px(x + SX, y, c),
    line: (x0, y0, x1, y1, c, a) => P.line(x0 + SX, y0, x1 + SX, y1, c, a),
    sprite: (rows, pal, x, y) => P.sprite(rows, pal, x + SX, y),
  };
  // streaks of air peeling off the head and the fletching, stretching back
  beat(t, D, o.heavy ? 6 : 4, S, 0.2, (age, life, r) => {
    const k = age / life, top = r.chance(0.5) ? -1 : 1, from = r.chance(0.6) ? -3 : -LEN + 4;
    const x0 = from - age * r.range(40, 70), len = r.range(3, 6) * (0.5 + k), y = 0.5 + top * (r.range(3, 4) + k * 1.5);
    p.line(x0, y, x0 - len, y, k < 0.5 ? C[3] : C[1], 1);
  });
  // the shaft with a lit top line
  p.line(-LEN + 11, 0, -7, 0, C[2]);
  for (let x = -LEN + 14; x < -8; x += 5) p.px(x, 0, C[3]);
  // the fletching flutters through its poses, one per drawing
  const pose = FLETCH[Math.floor(rand(fr, S) * 3)];
  p.sprite(pose, { a: C[2], A: C[3], c: C[0], C: C[1], k: C[1], n: C[0] }, -LEN, -3);
  // the binding and the head: a lit upper bevel, a shaded lower one, a white point (a full draw's head is white-hot)
  p.sprite(HEAD, { L: o.heavy ? WHITE : C[4], s: C[3], S: C[2], d: C[0], D: C[1], b: C[1], W: WHITE }, -7, -2);
  const g = (ph * 2) % 1;
  if (g < 0.25) sparkle(P, SX - 5 + g * 14, -1, 1 + Math.round(2 * Math.sin((g / 0.25) * Math.PI)), WHITE, C[3], 0.25);
}
