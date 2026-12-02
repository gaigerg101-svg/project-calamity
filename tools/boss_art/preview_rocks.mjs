// Contact sheet of the Golem's boulder (8 tumble drawings) and shockwave crest (4 drawings) at x4 and x1 over a dusk ground.
//   node tools/boss_art/preview_rocks.mjs [out.png]
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { boulders, waves } from "./golem_rocks.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const out = process.argv[2] || `${ROOT}/proofs/n2/b2/golem_rocks_v2.png`;
const K = 4, bg = [40, 36, 60], floor = [66, 56, 90];
const B = boulders(), Wv = waves();
const pad = 6, cellW = 34, cellH = 34;
const w = (B.length * cellW + pad) * K, rowB = cellH * K, rowW = 30 * K, h = rowB + rowW + (pad * 3) * K;
const img = new Uint8ClampedArray(w * h * 4);
for (let i = 0; i < w * h; i++) img.set([...bg, 255], i * 4);
const put = (d, ox, oy) => {
  for (let y = 0; y < d.h; y++) for (let x = 0; x < d.w; x++) {
    const c = d.px[y * d.w + x]; if (!c) continue;
    for (let b = 0; b < K; b++) for (let a = 0; a < K; a++) img.set([c & 255, (c >>> 8) & 255, (c >>> 16) & 255, 255], (((oy + y) * K + b) * w + (ox + x) * K + a) * 4);
  }
};
B.forEach((d, i) => put(d, pad + i * cellW + 2, pad + 2));
const wy = pad * 2 + cellH;
for (let x = 0; x < w; x++) for (let b = 0; b < K; b++) img.set([...floor, 255], (((wy + 24) * K + b) * w + x) * 4);
Wv.forEach((d, i) => put(d, pad + i * 40 + 2, wy));
// x1 strip at the right of the waves row: the real size
Wv.forEach((d, i) => { for (let y = 0; y < d.h; y++) for (let x = 0; x < d.w; x++) { const c = d.px[y * d.w + x]; if (!c) continue; const X = (pad + 170 + i * 34 + x) * K / K; img.set([c & 255, (c >>> 8) & 255, (c >>> 16) & 255, 255], (((wy + y) * K) * w + (pad + 170 + i * 34 + x) * K) * 4); } });
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, encodePNG(w, h, img));
console.log("wrote", out, w, h);
