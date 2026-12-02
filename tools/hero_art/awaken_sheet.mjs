// Contact sheet of the awakened look, rendered in Node with the same rules as the shader (tools/hero_art/awaken_mask.mjs): the hero at
// awakening 0..6 (columns) in a few drawings (rows). Hair turns white by rank, the eyes are gold at stage 6, faint gold lines on the hands
// from stage 4. A check picture for the report; the real look is the shader (game/actors/hero_awaken_rig.gdshader).
//   node tools/hero_art/awaken_sheet.mjs [--out proofs/r3/a1/awaken_stages.png] [--k 3]
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { loadHero } from "./hero_anims.mjs";
import { awakenMask, STAGE_LIMIT } from "./awaken_mask.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
const { encodePNG } = await imp(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`);
const { rasterText } = await imp(`${ROOT}/tools/pixelfx/src/core/font.js`);
const args = process.argv.slice(2);
const oi = args.indexOf("--out"), OUT = oi >= 0 ? args[oi + 1] : `${ROOT}/proofs/r3/a1/awaken_stages.png`;
const ki = args.indexOf("--k"), K = ki >= 0 ? Number(args[ki + 1]) : args.includes("--head") ? 7 : 3;
const { rig, ANIMS } = await loadHero();
const ROWS = [["idle", 0], ["run", 2], ["a_fall", 1], ["a_rise", 2], ["dash_n", 1], ["a_dj", 3]];
const STAGE_NAMES = ["0 BLACK", "1 TEMPLE STREAK", "2 STRANDS", "3 A THIRD", "4 MOSTLY", "5 WHITE", "6 GOLD EYES"];
const WHITE = [[248, 242, 224], [181, 180, 208], [118, 108, 152]], GOLD = [255, 201, 52], GOLD_HI = [255, 240, 138], VEIN = [224, 138, 20];
const HEAD = args.includes("--head"); // zoom on the head: 28 x 26 px around it
const CW = HEAD ? 28 : 60, CH = HEAD ? 26 : 64, FX = 28, FY = 56;
const W = 7 * (CW * K + 6) + 12, H = ROWS.length * (CH * K + 6) + 30;
const data = new Uint8ClampedArray(W * H * 4);
const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const X = x + i, Y = y + j; if (X < 0 || Y < 0 || X >= W || Y >= H) continue; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); } };
rect(0, 0, W, H, [27, 24, 40]);
const text = (s, x, y, k, c) => rasterText(s, "mini", (a, b) => rect(x + a * k, y + b * k, k, k, c));
const col = (c) => [c & 255, (c >>> 8) & 255, (c >>> 16) & 255];
// the rim set of the exporter (a hair pixel with an empty 4-neighbour)
const rimOf = (r) => {
  const occ = new Map();
  for (let i = 0; i < r.n; i++) occ.set(r.xs[i] + "," + r.ys[i], i);
  const set = new Set();
  for (let i = 0; i < r.nbody; i++) {
    if (r.part[i] !== 5 || r.ink[i]) continue;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const j = occ.get(`${r.xs[i] + dx},${r.ys[i] + dy}`); if (j === undefined || j >= r.nbody) { set.add(i); break; } }
  }
  return set;
};
let y = 24;
for (const [name, k] of ROWS) {
  const a = ANIMS.find((x) => x.name === name);
  const L = a.legs[k], U = a.upper[k];
  const dx = a.full || !L.r ? 0 : Math.round(L.hip[0] - U.hip[0]), dy = a.full || !L.r ? 0 : Math.round(L.hip[1] - U.hip[1]);
  const head = rig.skeleton(a.poses[k]).joints.head;
  const mask = awakenMask(U.r, [head[0], head[1]], rimOf(U.r));
  for (let s = 0; s <= 6; s++) {
    const x = 6 + s * (CW * K + 6);
    rect(x, y, CW * K, CH * K, [36, 32, 52]);
    if (!HEAD) rect(x, y + (FY + 1) * K, CW * K, K, [74, 65, 102]);
    if (y === 24) text(STAGE_NAMES[s], x + 4, 6, 2, [255, 201, 52]);
    const put = (r, ox, oy, upper) => {
      if (!r) return;
      for (let i = 0; i < r.n; i++) {
        let c = col(r.color[i]);
        const m = upper ? mask.get(i) : null;
        if (m) {
          if (m[2] === 255) { if (s >= 6) c = GOLD; }
          else if (m[2] === 130) { if (s >= 4) c = VEIN; }
          else if (m[0] > 0 && m[0] / 2 <= STAGE_LIMIT[s]) { c = WHITE[Math.min(2, m[1] / 60)]; if (s >= 6 && m[2] === 64) c = GOLD_HI; }
        }
        rect(x + (FX + r.xs[i] + ox) * K, y + (FY + r.ys[i] + oy) * K, K, K, c);
      }
    };
    const hox = HEAD ? 14 - Math.round(head[0] + dx) - FX : 0, hoy = HEAD ? 13 - Math.round(head[1] + dy) - FY : 0;
    const clip = (r, ox, oy, upper) => put(r, ox + hox, oy + hoy, upper);
    clip(L.r, 0, 0, false);
    clip(U.r, dx, dy, true);
  }
  y += CH * K + 6;
}
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, encodePNG(W, y, data.slice(0, W * y * 4)));
console.log("wrote", OUT, `${W}x${y}`);
