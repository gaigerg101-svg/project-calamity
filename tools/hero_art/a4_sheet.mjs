// Night 02 A4 proof sheets, from the rig in Node (a contact sheet to LOOK at; 1 square = 1 game pixel at x4):
//   node tools/hero_art/a4_sheet.mjs stow                  -> proofs/n2/a4/stow_sheet.png   (the weapon put away: sword, bow, daggers, none; idle, run, fall, dash)
//   node tools/hero_art/a4_sheet.mjs aimed <prefix> [aims] -> proofs/n2/a4/<prefix>_sheet.png (every drawing of the aimed anims whose name starts with prefix, at the aims, on idle / run / fall legs)
//   node tools/hero_art/a4_sheet.mjs parry                 -> proofs/n2/a4/parry_sheet.png  (the bow and dagger parries)
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { loadHero } from "./hero_anims.mjs";
import { loadAimed } from "./aim_anims.mjs";
import { loadParries } from "./parry_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
const { encodePNG } = await imp(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`);
const { rasterText } = await imp(`${ROOT}/tools/pixelfx/src/core/font.js`);
const mode = process.argv[2] ?? "stow";
const K = 4, CW = 64, CH = 62, FX = 28, FY = 54, GAP = 4;
const rgb = (c) => [c & 255, (c >>> 8) & 255, (c >>> 16) & 255];
const base = await loadHero();
const A = (L, n) => L.ANIMS.find((a) => a.name === n);
const J = (rig, p) => rig.skeleton(p).joints;

/** cells: [{label, legs: {r, hip}|null, upper: {r, hip}}], laid out in `cols` columns. */
function sheet(cells, cols, out, rig) {
  const rows = Math.ceil(cells.length / cols), W = cols * (CW * K + GAP) + GAP, Hh = rows * (CH * K + 26) + GAP;
  const data = new Uint8ClampedArray(W * Hh * 4);
  const px = (X, Y, c) => { if (X < 0 || Y < 0 || X >= W || Y >= Hh) return; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); };
  const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
  rect(0, 0, W, Hh, [27, 24, 40]);
  cells.forEach((cell, n) => {
    const x0 = GAP + (n % cols) * (CW * K + GAP), y0 = GAP + Math.floor(n / cols) * (CH * K + 26);
    rect(x0, y0, CW * K, CH * K, [36, 32, 52]);
    rect(x0, y0 + (FY + 1) * K, CW * K, K, [74, 65, 102]);
    const L = cell.legs?.r, U = cell.upper.r;
    const dx = cell.legs ? Math.round(cell.legs.hip[0] - cell.upper.hip[0]) : 0, dy = cell.legs ? Math.round(cell.legs.hip[1] - cell.upper.hip[1]) : 0;
    const put = (r, ox, oy) => { if (r) for (let i = 0; i < r.n; i++) rect(x0 + (FX + r.xs[i] + ox) * K, y0 + (FY + r.ys[i] + oy) * K, K, K, rgb(r.color[i])); };
    put(L, 0, 0);
    put(U, dx, dy);
    rasterText(cell.label, "mini", (a, b) => rect(x0 + 4 + a * 2, y0 + CH * K + 6 + b * 2, 2, 2, [216, 210, 236]));
  });
  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, encodePNG(W, Hh, data));
  console.log("wrote", out, W, Hh);
}

if (mode === "stow") {
  const variants = [["sword", undefined], ["bow", "bow"], ["daggers", "daggers"], ["none", null]];
  const loaded = {};
  for (const [nm, st] of variants) loaded[nm] = await loadHero(st === undefined ? {} : { stow: st });
  const picks = process.argv[3] === "holster" ? [["holster", 0], ["holster", 1], ["idle", 0], ["run", 2]] : [["idle", 0], ["run", 2], ["fall", 0], ["dash", 1]];
  const cells = [];
  for (const [nm] of variants) for (const [an, k] of picks) {
    const a = A(loaded[nm], an);
    const idleLegs = A(loaded[nm], "idle").legs[0];
    cells.push({ label: `${nm.toUpperCase()} ${an.toUpperCase()} ${k}`, legs: a.legs[k]?.r ? a.legs[k] : a.upperOnly ? idleLegs : null, upper: a.upper[k] });
  }
  sheet(cells, 4, `${ROOT}/proofs/n2/a4/${process.argv[3] === "holster" ? "holster_sheet" : "stow_sheet"}.png`, base.rig);
} else if (mode === "aimed") {
  const prefix = process.argv[3] ?? "bow_", aims = (process.argv[4] ?? "3,7,8,12").split(",").map(Number);
  const { AIMED, STANCES, rig } = await loadAimed();
  const all = [...AIMED, ...STANCES].filter((a) => a.name.startsWith(prefix));
  const LEGS = [["IDLE", A(base, "idle").legs[0]], ["RUN", A(base, "run").legs[2]]];
  const cells = [];
  for (const [ln, legs] of LEGS) for (const aim of aims) for (const a of all.filter((x) => x.aim === aim)) {
    a.poses.forEach((pose, i) => cells.push({ label: `${a.name.split("@")[0].toUpperCase()} ${i + 1} A${aim} ${ln}`, legs, upper: { r: rig.posedLayer(pose, rig.UPPER), hip: J(rig, pose).pelvis } }));
  }
  sheet(cells, 6, `${ROOT}/proofs/n2/a4/${prefix.replace(/_$/, "")}_sheet.png`, rig);
} else if (mode === "plain") {
  // Night 02 A5: the unaimed moves (dive_stab, dash_through, dash_slash): every drawing on the legs it is shown over -> proofs/n2/a5/plain_sheet.png
  const { PLAIN, rig } = await loadAimed();
  const names = process.argv.slice(3);
  const legsFor = { dive_stab: ["AIR TUCK", A(base, "air_swing").legs[0]], dash_through: ["RUN", A(base, "run").legs[2]], dash_slash: ["RUN", A(base, "run").legs[2]] };
  const cells = [];
  for (const a of PLAIN.filter((x) => names.length === 0 || names.includes(x.name))) {
    const [ln, legs] = legsFor[a.name] ?? ["IDLE", A(base, "idle").legs[0]];
    a.poses.forEach((pose, i) => cells.push({ label: `${a.name.toUpperCase()} ${i + 1} ${a.t2f.filter((t) => t === i).length}T ${ln}`, legs, upper: { r: rig.posedLayer(pose, rig.UPPER), hip: J(rig, pose).pelvis } }));
  }
  sheet(cells, 4, `${ROOT}/proofs/n2/a5/plain_sheet.png`, rig);
} else if (mode === "parry") {
  const { rig, PARRIES } = await loadParries();
  const cells = [];
  for (const P of PARRIES.filter((p) => /sagitta|umbra/.test(p.name))) for (const [ln, legs] of [["IDLE", A(base, "idle").legs[0]]]) P.poses.forEach((pose, i) => cells.push({ label: `${P.name.replace("parry_", "").toUpperCase()} ${i + 1} ${ln}`, legs, upper: { r: rig.posedLayer(pose, rig.UPPER), hip: J(rig, pose).pelvis } }));
  sheet(cells, 7, `${ROOT}/proofs/n2/a4/parry_sheet.png`, rig);
}
