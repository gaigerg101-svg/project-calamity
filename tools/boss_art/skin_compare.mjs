// node tools/boss_art/skin_compare.mjs <oldDir> <newDir> <outDir>
// Writes <outDir>/old_vs_new.png (OLD left, NEW right, x2 on the same ground colour: idle, slam raised, fist back, crack roar, kneel) and
// <outDir>/rocks_new.png (the new rocks sheet at x2: boulders, rubble, wave, wave_tall, fists) for a look. Proof only: the x2 scaling is in the PNG, never in the game.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { resolve, dirname } from "node:path";
const ROOT = resolve(import.meta.dirname, "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const [oldDir, newDir, outDir] = process.argv.slice(2).map((p) => resolve(p));
mkdirSync(outDir, { recursive: true });

// a tiny PNG reader through python-free means: use pngjs if present, else fall back to node's zlib on RGBA8 non-interlaced PNGs
import { inflateSync } from "node:zlib";
function readPNG(path) {
  const b = readFileSync(path);
  let o = 8, w = 0, h = 0, ct = 0; const idat = [];
  while (o < b.length) {
    const len = b.readUInt32BE(o), type = b.toString("ascii", o + 4, o + 8);
    if (type === "IHDR") { w = b.readUInt32BE(o + 8); h = b.readUInt32BE(o + 12); ct = b[o + 17]; }
    else if (type === "IDAT") idat.push(b.subarray(o + 8, o + 8 + len));
    o += 12 + len;
  }
  const bpp = ct === 6 ? 4 : ct === 2 ? 3 : 0; if (!bpp) throw new Error("unsupported png color type " + ct);
  const raw = inflateSync(Buffer.concat(idat)), stride = w * bpp, out = new Uint8ClampedArray(w * h * 4), prev = Buffer.alloc(stride);
  let cur = Buffer.alloc(stride), p = 0;
  for (let y = 0; y < h; y++) {
    const f = raw[p++]; cur = Buffer.from(raw.subarray(p, p + stride)); p += stride;
    for (let i = 0; i < stride; i++) {
      const a = i >= bpp ? cur[i - bpp] : 0, up = y ? prev[i] : 0, ul = i >= bpp && y ? prev[i - bpp] : 0;
      let v = cur[i];
      if (f === 1) v += a; else if (f === 2) v += up; else if (f === 3) v += (a + up) >> 1;
      else if (f === 4) { const pa = Math.abs(up - ul), pb = Math.abs(a - ul), pc = Math.abs(a + up - 2 * ul); v += pa <= pb && pa <= pc ? a : pb <= pc ? up : ul; }
      cur[i] = v & 255;
    }
    for (let x = 0; x < w; x++) { const q = (y * w + x) * 4; out[q] = cur[x * bpp]; out[q + 1] = cur[x * bpp + 1]; out[q + 2] = cur[x * bpp + 2]; out[q + 3] = bpp === 4 ? cur[x * bpp + 3] : 255; }
    cur.copy(prev);
  }
  return { w, h, d: out };
}

const load = (dir) => ({ meta: JSON.parse(readFileSync(`${dir}/golem.json`, "utf8")), body: readPNG(`${dir}/golem.png`), glow: readPNG(`${dir}/golem_glow2.png`), glow1: readPNG(`${dir}/golem_glow.png`), rocks: readPNG(`${dir}/golem_rocks.png`) });
const O = load(oldDir), N = load(newDir);
const K = 2, BG = [40, 36, 60, 255];
const names = ["idle_a", "slam_raised", "fist_back", "crack_roar", "kneel_cradle"];
const CW = N.meta.cell[0], CH = N.meta.cell[1], cols = N.meta.atlas_cols;
const W = names.length * CW * K, H = 2 * CH * K, out = new Uint8ClampedArray(W * H * 4);
for (let i = 0; i < W * H; i++) out.set(BG, i * 4);
function blit(S, idx, q, row, glowKey) {
  const sx = (idx % cols) * CW, sy = Math.floor(idx / cols) * CH;
  for (const src of [S.body, S[glowKey]]) for (let y = 0; y < CH; y++) for (let x = 0; x < CW; x++) {
    const o = ((sy + y) * src.w + sx + x) * 4; if (!src.d[o + 3]) continue;
    for (let b = 0; b < K; b++) for (let a = 0; a < K; a++) out.set(src.d.subarray(o, o + 4), (((row * CH + y) * K + b) * W + (q * CW + x) * K + a) * 4);
  }
}
names.forEach((n, q) => {
  blit(O, O.meta.frame_names.indexOf(n), q, 0, n === "crack_roar" ? "glow" : "glow1");
  blit(N, N.meta.frame_names.indexOf(n), q, 1, n === "crack_roar" ? "glow" : "glow1");
});
writeFileSync(`${outDir}/old_vs_new.png`, encodePNG(W, H, out));

// the new rocks at x2: one row of boulders, one of rubble + fists + wave, wave_tall at its own height
const R = N.rocks, rects = N.meta.rocks.rects;
const order = Object.keys(rects);
const RW = (order.reduce((s, n) => s + rects[n][2] + 4, 0)) * K, RH = (96 + 8) * K;
const ro = new Uint8ClampedArray(RW * RH * 4); for (let i = 0; i < RW * RH; i++) ro.set(BG, i * 4);
let ox = 0;
for (const n of order) {
  const [rx, ry, rw, rh] = rects[n];
  for (let y = 0; y < rh; y++) for (let x = 0; x < rw; x++) {
    const o = ((ry + y) * R.w + rx + x) * 4; if (!R.d[o + 3]) continue;
    for (let b = 0; b < K; b++) for (let a = 0; a < K; a++) ro.set(R.d.subarray(o, o + 4), (((96 + 4 - rh + y) * K + b) * RW + (ox + x) * K + a) * 4);
  }
  ox += rw + 4;
}
writeFileSync(`${outDir}/rocks_new.png`, encodePNG(RW, RH, ro));
console.log("wrote", outDir);
