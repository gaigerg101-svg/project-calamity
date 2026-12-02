// The Day 02 look sheet for GG: Morcant on pixelfx's fighter at 48 px. Standing, the 8-drawing run, the sword at 16 angles.
// node tools/hero_art/look_sheet.mjs [out.png]     (Node only, no Godot)
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const PFX = `${ROOT}/tools/pixelfx`;
const imp = (p) => import(pathToFileURL(p).href);
const rig = await imp(`${PFX}/src/fx/calamity/hero_rig.js`);
const H = await imp(`${PFX}/src/fx/calamity/hero_poses.js`);
const { encodePNG } = await imp(`${PFX}/tools/lib/png.mjs`);
const { rasterText, textWidth } = await imp(`${PFX}/src/core/font.js`);
const OUT = process.argv.slice(2).find((a) => !a.startsWith("--")) ?? `${ROOT}/proofs/d2/look/hero_look_sheet.png`;

rig.setScale(H.SCALE);

// ---- checks: height, palette, alpha
const pal = JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8"));
const allowed = new Set(pal.master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");
const idle = rig.posed(H.IDLE), idleSword = rig.posed({ ...H.IDLE, weapon: "sword", fx: 9, fy: -15, sa: 1.05, bx: 4.5, by: -15.5 });
const runs = Array.from({ length: H.RUN_FRAMES }, (_, k) => rig.posed(H.run(k)));
const aims = H.AIM_ANGLES.map((d) => rig.posed(H.swordAim(d)));
const all = [idle, idleSword, ...runs, ...aims];
const cols = new Set(), alpha = new Set();
for (const r of all) for (let i = 0; i < r.n; i++) { cols.add(hexOf(r.color[i])); alpha.add(r.color[i] >>> 24); }
const off = [...cols].filter((h) => !allowed.has(h));
const hOf = (r) => r.y1 - r.y0 + 1, wOf = (r) => r.x1 - r.x0 + 1;
// foot lock: the planted foot's heel (leftmost foot pixel) must move back exactly 8 px a drawing
const heel = (r, part) => { let m = 1e9; for (let i = 0; i < r.n; i++) if (r.part[i] === part) m = Math.min(m, r.xs[i]); return m; };
const lock = [];
for (const [part, frames] of [[18, [0, 1, 2]], [22, [4, 5, 6]]]) {
  const xs = frames.map((k) => heel(runs[k], part));
  for (let i = 1; i < xs.length; i++) lock.push(xs[i] - xs[i - 1] + H.RUN_PX_PER_FRAME);
}
const stats = {
  scale: H.SCALE, stand_h: hOf(idle), stand_w: wOf(idle), colours: cols.size, off_palette: off, alpha: [...alpha],
  run_h: runs.map(hOf), foot_slide_px: lock, aim_cells: aims.map((r) => [r.x0, r.y0, r.x1, r.y1]),
};
console.log(JSON.stringify(stats));

// ---- the sheet
const K_BIG = 6, K_RUN = 4, K_AIM = 3;
const BG = [27, 24, 40], PANEL = [36, 32, 52], FLOOR = [74, 65, 102], TEXT = [216, 210, 236], DIM = [130, 122, 160], GOLD = [255, 201, 52];
const W = 2720, Hh = 1960;
const data = new Uint8ClampedArray(W * Hh * 4);
const px = (X, Y, c) => { if (X < 0 || Y < 0 || X >= W || Y >= Hh) return; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); };
const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
rect(0, 0, W, Hh, BG);
const text = (s, x, y, k = 3, c = TEXT, font = "mini") => rasterText(s, font, (a, b) => rect(x + a * k, y + b * k, k, k, c));
const sprite = (r, x, y, k, flip = false) => {
  for (let i = 0; i < r.n; i++) {
    const c = r.color[i], X = flip ? -r.xs[i] : r.xs[i];
    rect(x + X * k, y + r.ys[i] * k, k, k, [c & 255, (c >>> 8) & 255, (c >>> 16) & 255]);
  }
};
// a cell: panel, floor line, the figure with its feet at (fx, fy) in cell pixels
const cell = (r, x, y, cw, ch, fx, fy, k, label, floor = true) => {
  rect(x, y, cw * k, ch * k, PANEL);
  if (floor) rect(x, y + fy * k + k, cw * k, k, FLOOR);
  sprite(r, x + fx * k, y + fy * k, k);
  if (label) text(label, x + 2 * k, y + 2 * k, Math.max(2, k - 1), DIM);
};

let y = 24;
text("MORCANT ON THE PIXELFX FIGHTER - 48 PX - LOOK SHEET (DAY 02)", 24, y, 4, TEXT, "big");
y += 50;
text(`STANDING ${stats.stand_w}X${stats.stand_h} PX, ${stats.colours} COLOURS, ALL FROM ART/PALETTE.JSON, ALPHA 0/255. ZOOMED, 1 SQUARE = 1 GAME PIXEL.`, 24, y, 3, DIM);
y += 34;

// row 1: standing big, standing with the sword, then the in-game size (x3 = 1080p) on 16 px tiles, and 1x
const y1 = y;
cell(idle, 24, y1, 44, 60, 20, 54, K_BIG, "IDLE");
cell(idleSword, 24 + 44 * K_BIG + 24, y1, 44, 60, 18, 54, K_BIG, "SWORD IN HAND");
const tiles = (x0, yTop, w, k) => {
  for (let tx = 0; tx < w; tx++) for (let j = 0; j < 16; j++) {
    const edge = tx % 16 === 0 || j === 0;
    rect(x0 + tx * k, yTop + j * k, k, k, edge ? [58, 50, 84] : [46, 40, 68]);
  }
};
{
  const x0 = 24 + 2 * (44 * K_BIG + 24), k = 3, cw = 176, fy = 62;
  rect(x0, y1, cw * k, 60 * K_BIG, PANEL);
  text("IN-GAME SIZE (X3, 1080P) ON 16 PX TILES", x0 + 8, y1 + 8, 2, DIM);
  tiles(x0, y1 + (fy + 1) * k, cw, k);
  [idle, idleSword, runs[3], aims[10]].forEach((r, i) => sprite(r, x0 + (22 + i * 40) * k, y1 + fy * k, k));
  text("1X", x0 + 8, y1 + 268, 2, DIM);
  tiles(x0 + 40, y1 + 334, 176, 1);
  [idle, idleSword, runs[3], aims[10]].forEach((r, i) => sprite(r, x0 + 60 + i * 40, y1 + 333, 1));
}
y = y1 + 60 * K_BIG + 30;

// row 2: the run
text(`RUN: 8 DRAWINGS X 2 FRAMES = 30 FPS, FOOT-LOCKED TO CRISP 4 PX/FRAME (PLANTED FOOT MOVES BACK 8 PX A DRAWING). SLIDE: ${lock.map((v) => (v >= 0 ? "+" : "") + v).join(" ")} PX`, 24, y, 3, DIM);
y += 28;
for (let k = 0; k < H.RUN_FRAMES; k++) {
  const x = 24 + k * (60 * K_RUN + 8);
  cell(runs[k], x, y, 60, 62, 26, 56, K_RUN, String(k + 1));
  // tick marks every 8 px on the floor, moving with the ground, so a planted foot should sit still against them
  for (let m = -32; m <= 32; m += 8) {
    const gx = 26 + m - ((k * H.RUN_PX_PER_FRAME) % 16) + 8;
    if (gx >= 0 && gx < 60) rect(x + gx * K_RUN, y + 58 * K_RUN, K_RUN, K_RUN * 2, GOLD);
  }
}
y += 62 * K_RUN + 30;

// rows 3-4: the sword at 16 angles
text("SWORD: CONTACT FRAME AT 16 AIM ANGLES, FRONT HALF (-90 = STRAIGHT DOWN ... +90 = STRAIGHT UP, 12 DEG APART). THE BACK HALF IS THE SAME DRAWINGS FLIPPED.", 24, y, 3, DIM);
y += 28;
H.AIM_ANGLES.forEach((d, i) => {
  const cx = 24 + (i % 8) * (112 * K_AIM + 4), cy = y + Math.floor(i / 8) * (100 * K_AIM + 4);
  cell(aims[i], cx, cy, 112, 100, 40, 80, K_AIM, `${d > 0 ? "+" : ""}${d}`);
});
y += 2 * (100 * K_AIM + 4) + 10;

const Hcrop = Math.min(Hh, y + 10);
const crop = data.slice(0, W * Hcrop * 4);
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, encodePNG(W, Hcrop, crop));
console.log("wrote", OUT, `${W}x${Hcrop}`);
void textWidth;

// ---- --gif: idle, then the run on a floor that scrolls 4 px a game frame (camera on the hero), at x3, 30 fps
if (process.argv.includes("--gif")) {
  const { execFileSync } = await import("node:child_process");
  const { mkdtempSync, rmSync } = await import("node:fs");
  const { tmpdir } = await import("node:os");
  const k = 3, gw = 160, gh = 80, fy = 62, GW = gw * k, GH = gh * k;
  const dir = mkdtempSync(`${tmpdir()}/hero_gif_`);
  const frames = [...Array(15).fill(-1), ...Array.from({ length: 48 }, (_, i) => i)];
  frames.forEach((f, n) => {
    const img = new Uint8ClampedArray(GW * GH * 4);
    const put = (X, Y, c) => { for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) { const xx = X * k + a, yy = Y * k + b; if (xx >= 0 && yy >= 0 && xx < GW && yy < GH) img.set([c[0], c[1], c[2], 255], (yy * GW + xx) * 4); } };
    for (let Y = 0; Y < gh; Y++) for (let X = 0; X < gw; X++) put(X, Y, BG);
    const scroll = f < 0 ? 0 : f * H.RUN_PX_PER_FRAME;
    for (let X = 0; X < gw; X++) for (let j = 0; j < 16; j++) {
      const wx = ((X + scroll) % 16 + 16) % 16;
      put(X, fy + 1 + j, wx === 0 || j === 0 ? [58, 50, 84] : [46, 40, 68]);
    }
    const r = f < 0 ? idle : runs[f % H.RUN_FRAMES];
    for (let i = 0; i < r.n; i++) { const c = r.color[i]; put(70 + r.xs[i], fy + r.ys[i], [c & 255, (c >>> 8) & 255, (c >>> 16) & 255]); }
    writeFileSync(`${dir}/f${String(n).padStart(3, "0")}.png`, encodePNG(GW, GH, img));
  });
  const gif = OUT.replace(/\.png$/, "_run.gif");
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-framerate", "30", "-i", `${dir}/f%03d.png`,
    "-vf", "split[a][b];[a]palettegen=max_colors=64:reserve_transparent=0[p];[b][p]paletteuse=dither=none", "-loop", "0", gif], { timeout: 60000, stdio: ["ignore", "inherit", "inherit"] });
  rmSync(dir, { recursive: true, force: true });
  console.log("wrote", gif);
}
