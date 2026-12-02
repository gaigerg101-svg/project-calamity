// Night 02 A3 proof sheet: every parry drawing at x6 (1 square = 1 game pixel), from the rig in Node, on three legs layers (standing, the run,
// the fall) so the "works standing, running, in the air" claim can be looked at. One row per weapon x legs.
//   node tools/hero_art/parry_sheet.mjs [--out proofs/n2/a3/parry_sheet.png] [--only parry_ferrum]
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { loadHero } from "./hero_anims.mjs";
import { loadParries } from "./parry_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
const { encodePNG } = await imp(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`);
const { rasterText } = await imp(`${ROOT}/tools/pixelfx/src/core/font.js`);
const arg = (k, d) => { const i = process.argv.indexOf(k); return i >= 0 ? process.argv[i + 1] : d; };
const OUT = arg("--out", `${ROOT}/proofs/n2/a3/parry_sheet.png`), ONLY = arg("--only", null);
const { ANIMS } = await loadHero();
const { rig, PARRIES } = await loadParries();
const A = (n) => ANIMS.find((a) => a.name === n);
const LEGS = [["STANDING", A("idle").legs[0]], ["RUNNING", A("run").legs[2]], ["FALLING", A("fall").legs[0]]];
const J = (p) => rig.skeleton(p).joints;
const K = 6, CW = 56, CH = 60, FX = 24, FY = 52, GAP = 6;
const list = PARRIES.filter((p) => !ONLY || p.name === ONLY);
const rows = [];
for (const P of list) for (const [ln, legs] of LEGS) rows.push({ P, ln, legs });
const COLS = 7, W = COLS * (CW * K + GAP) + GAP, ROWH = CH * K + 34, Hh = rows.length * ROWH + GAP;
const data = new Uint8ClampedArray(W * Hh * 4);
const px = (X, Y, c) => { if (X < 0 || Y < 0 || X >= W || Y >= Hh) return; data.set([c[0], c[1], c[2], 255], (Y * W + X) * 4); };
const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
const text = (s, x, y, k, c) => rasterText(s, "mini", (a, b) => rect(x + a * k, y + b * k, k, k, c));
const rgb = (c) => [c & 255, (c >>> 8) & 255, (c >>> 16) & 255];
rect(0, 0, W, Hh, [27, 24, 40]);
const NAMES = ["1 GUARD UP", "2 GUARD UP", "3 HOLD", "4 CATCH", "5 RIPOSTE READY", "6 LOWER A", "7 LOWER B"];
rows.forEach(({ P, ln, legs }, ri) => {
  const y0 = GAP + ri * ROWH;
  P.poses.forEach((pose, i) => {
    const x0 = GAP + i * (CW * K + GAP);
    rect(x0, y0, CW * K, CH * K, [36, 32, 52]);
    rect(x0, y0 + (FY + 1) * K, CW * K, K, [74, 65, 102]);
    const L = legs.r, U = rig.posedLayer(pose, rig.UPPER), hip = J(pose).pelvis;
    const dx = Math.round(legs.hip[0] - hip[0]), dy = Math.round(legs.hip[1] - hip[1]);
    for (let n = 0; n < L.n; n++) rect(x0 + (FX + L.xs[n]) * K, y0 + (FY + L.ys[n]) * K, K, K, rgb(L.color[n]));
    for (let n = 0; n < U.n; n++) rect(x0 + (FX + U.xs[n] + dx) * K, y0 + (FY + U.ys[n] + dy) * K, K, K, rgb(U.color[n]));
    text(`${P.name.replace("parry_", "").toUpperCase()} ${ln} ${NAMES[i]}`, x0 + 4, y0 + CH * K + 6, 2, [216, 210, 236]);
  });
});
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, encodePNG(W, Hh, data));
console.log("wrote", OUT, W, Hh);
