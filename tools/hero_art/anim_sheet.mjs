// A contact sheet of the hero's locomotion animations, rendered from the rig in Node (no Godot). One row per animation, one cell
// per drawing, legs + upper body composited by the hip offset (exactly as the game does), 1 square = 1 game pixel, x4.
//   node tools/hero_art/anim_sheet.mjs [--aim] [--out proofs/n2/a1/loco.png] [name ...]
// With names: only those animations. Each cell is labelled with its drawing number and how many 60 Hz ticks it is up.
// The planted-foot ticks on the floor line move 8 px a drawing for the run (a planted foot must sit still against them).
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { loadHero } from "./hero_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
const { encodePNG } = await imp(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`);
const { rasterText } = await imp(`${ROOT}/tools/pixelfx/src/core/font.js`);
const args = process.argv.slice(2);
const outI = args.indexOf("--out");
const OUT = outI >= 0 ? args[outI + 1] : `${ROOT}/proofs/n2/a1/loco.png`;
const kI = args.indexOf("--k"), K_ARG = kI >= 0 ? Number(args[kI + 1]) : 4;
const fI = args.indexOf("--frames"), FRAMES = fI >= 0 ? args[fI + 1].split(",").map(Number) : null;
const names = args.filter((a, i) => !a.startsWith("--") && (outI < 0 || i !== outI + 1) && (kI < 0 || i !== kI + 1) && (fI < 0 || i !== fI + 1));
const { rig, ANIMS } = await loadHero();

const K = K_ARG, CW = 60, CH = 66, FX = 28, FY = 58;
const list = ANIMS.filter((a) => names.length === 0 || names.includes(a.name));
const cols = FRAMES ? FRAMES.length : Math.max(...list.map((a) => a.poses.length));
const W = cols * (CW * K + 6) + 12, H = list.length * (CH * K + 26) + 12;
const data = new Uint8ClampedArray(W * H * 4);
const px = (X, Y, c) => { if (X < 0 || Y < 0 || X >= W || Y >= H) return; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); };
const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
const BG = [27, 24, 40], PANEL = [36, 32, 52], FLOOR = [74, 65, 102], TEXT = [216, 210, 236], GOLD = [255, 201, 52], SKY = [58, 50, 84];
rect(0, 0, W, H, BG);
const text = (s, x, y, k, c) => rasterText(s, "mini", (a, b) => rect(x + a * k, y + b * k, k, k, c));
const sprite = (r, x, y, dx = 0, dy = 0) => {
  if (!r) return;
  for (let i = 0; i < r.n; i++) {
    const c = r.color[i];
    rect(x + (r.xs[i] + dx) * K, y + (r.ys[i] + dy) * K, K, K, [c & 255, (c >>> 8) & 255, (c >>> 16) & 255]);
  }
};
let y = 6;
for (const a of list) {
  text(`${a.name.toUpperCase()}  ${a.poses.length} DRAWINGS, TICKS ${a.holds.join("/")}${a.loop ? " LOOP" : ""}${a.full ? " FULL BODY" : ""}`, 10, y + 2, 3, GOLD);
  y += 18;
  a.poses.forEach((pose, k) => {
    if (FRAMES && !FRAMES.includes(k)) return;
    const x = 6 + (FRAMES ? FRAMES.indexOf(k) : k) * (CW * K + 6);
    rect(x, y, CW * K, CH * K, PANEL);
    rect(x, y + (FY + 1) * K, CW * K, K, FLOOR);
    if (a.name.startsWith("run")) for (let m = -32; m <= 32; m += 8) {
      const gx = FX + m - ((k * 8) % 16) + 8;
      if (gx >= 0 && gx < CW) rect(x + gx * K, y + (FY + 2) * K, K, K * 2, SKY);
    }
    const L = a.legs[k], U = a.upper[k];
    const dx = a.full ? 0 : Math.round(L.hip[0] - U.hip[0]), dy = a.full ? 0 : Math.round(L.hip[1] - U.hip[1]);
    sprite(L.r, x + FX * K, y + FY * K);
    sprite(U.r, x + FX * K, y + FY * K, dx, dy);
    text(`${k + 1}  ${a.holds[k]}T`, x + 4, y + 4, 2, TEXT);
  });
  y += CH * K + 8;
}
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, encodePNG(W, y + 4, data.slice(0, W * (y + 4) * 4)));
console.log("wrote", OUT, `${W}x${y + 4}`);
