// Night 02 A1 proof sheet: the same moment in each upper-body mode, at x8 (1 square = 1 game pixel), from the rig in Node.
//   node tools/hero_art/stance_sheet.mjs [--out proofs/n2/a1/stances.png]
// Row 1: natural idle (sword stowed) | holster 1 | holster 2 | sword aim stance | magic stance (empty hands) | cast with the hair rim glow
// Row 2: skin close-up at x16 (face + neck + hands) next to the master palette's three skin colours.
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { loadHero } from "./hero_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
const { encodePNG } = await imp(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`);
const { rasterText } = await imp(`${ROOT}/tools/pixelfx/src/core/font.js`);
const oi = process.argv.indexOf("--out");
const OUT = oi >= 0 ? process.argv[oi + 1] : `${ROOT}/proofs/n2/a1/stances.png`;
const { rig, H, ANIMS } = await loadHero();
const A = (n) => ANIMS.find((a) => a.name === n);
const idle = A("idle"), holster = A("holster");
const J = (p) => rig.skeleton(p).joints;

// every drawing is placed by its hip, so layers and stances line up like in the game
const layered = (pose, parts) => rig.posedLayer(pose, parts);
const upperOf = (pose) => ({ r: layered(pose, rig.UPPER), hip: J(pose).pelvis });
const legs0 = idle.legs[0];
const idleHip = legs0.hip;
const cells = [
  { label: "NATURAL: SWORD STOWED", up: idle.upper[0] },
  { label: "HOLSTER 1", up: holster.upper[0] },
  { label: "HOLSTER 2", up: holster.upper[1] },
  { label: "AIM: SWORD OUT", up: upperOf(H.aimStance(0)) },
  { label: "AIM: MAGIC, EMPTY HANDS", up: upperOf(H.magicStance(0)) },
  { label: "CAST + HAIR RIM (GOLD)", up: upperOf(H.castPoses(0, true)[1]), rim: true },
];
const K = 8, CW = 56, CH = 64, FX = 26, FY = 56;
const W = cells.length * (CW * K + 8) + 8, Hh = CH * K + 60 + 24 * 16 + 40;
const data = new Uint8ClampedArray(W * Hh * 4);
const px = (X, Y, c) => { if (X < 0 || Y < 0 || X >= W || Y >= Hh) return; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); };
const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
rect(0, 0, W, Hh, [27, 24, 40]);
const text = (s, x, y, k, c) => rasterText(s, "mini", (a, b) => rect(x + a * k, y + b * k, k, k, c));
const rgb = (c) => [c & 255, (c >>> 8) & 255, (c >>> 16) & 255];
const rimSet = (r) => {
  const occ = new Map();
  for (let i = 0; i < r.n; i++) occ.set(`${r.xs[i]},${r.ys[i]}`, i);
  const set = new Set();
  for (let i = 0; i < r.nbody; i++) {
    if (r.part[i] !== 5 || r.ink[i]) continue;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const j = occ.get(`${r.xs[i] + dx},${r.ys[i] + dy}`); if (j === undefined || j >= r.nbody) { set.add(i); break; } }
  }
  return set;
};
cells.forEach((c, n) => {
  const x = 8 + n * (CW * K + 8);
  rect(x, 8, CW * K, CH * K, [36, 32, 52]);
  rect(x, 8 + (FY + 1) * K, CW * K, K, [74, 65, 102]);
  // the idle legs under every upper body
  const L = legs0.r, dx = Math.round(idleHip[0] - c.up.hip[0]), dy = Math.round(idleHip[1] - c.up.hip[1]);
  for (let i = 0; i < L.n; i++) rect(x + (FX + L.xs[i]) * K, 8 + (FY + L.ys[i]) * K, K, K, rgb(L.color[i]));
  const r = c.up.r, rim = c.rim ? rimSet(r) : null;
  for (let i = 0; i < r.n; i++) rect(x + (FX + r.xs[i] + dx) * K, 8 + (FY + r.ys[i] + dy) * K, K, K, rim && rim.has(i) ? [255, 201, 52] : rgb(r.color[i]));
  text(c.label, x + 6, 8 + CH * K + 8, 3, [216, 210, 236]);
});
// row 2: the skin colours and a x16 close-up of the idle head, next to the master palette's skin swatches
const y2 = 8 + CH * K + 40;
const K2 = 16, HX = 20, HY = 14; // head close-up window (game px) around the idle face
const head = idle.upper[0].r;
rect(8, y2, 36 * K2, 26 * K2, [36, 32, 52]);
for (let i = 0; i < head.n; i++) { const X = head.xs[i] + 18, Y = head.ys[i] + 52; if (X >= 0 && X < 36 && Y >= 0 && Y < 26) rect(8 + X * K2, y2 + Y * K2, K2, K2, rgb(head.color[i])); }
void HX; void HY;
[["#f8f2e0", "WHITE (HIGHLIGHT)"], ["#efb893", "SKIN LIGHT (BODY OF THE SKIN)"], ["#c07a62", "SKIN MID (DEEPEST SHADE ONLY)"], ["#7a3f48", "SKIN SHADE (NOT USED ON SKIN NOW)"]].forEach(([hex, label], i) => {
  const v = parseInt(hex.slice(1), 16);
  rect(8 + 36 * K2 + 30, y2 + i * 60, 48, 48, [v >> 16, (v >> 8) & 255, v & 255]);
  text(`${hex} ${label}`, 8 + 36 * K2 + 90, y2 + i * 60 + 16, 3, [216, 210, 236]);
});
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, encodePNG(W, y2 + 26 * K2 + 12, data.slice(0, W * (y2 + 26 * K2 + 12) * 4)));
console.log("wrote", OUT);
