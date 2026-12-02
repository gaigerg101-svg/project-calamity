// Exports the Ichor Golem "The Castoff" as game sheets (Night 02, lane B). Same exporter style as tools/hero_art/export_hero.mjs
// (which is lane A's: this file is a copy of its shape, not an edit of it).
//   node tools/boss_art/export_golem.mjs            -> assets/approved/bosses/golem/{golem,golem_glow,golem_glow2,golem_rocks}.png + .json
//   node tools/boss_art/export_golem.mjs --check    -> numbers only (palette, alpha, attack frames vs the pose tables), writes nothing
//   node tools/boss_art/export_golem.mjs --preview  -> also proofs/n2/b2/golem_<move>.png contact strips (x2) and golem_all.png
// Input: data/anim/boss_golem_<move>.json (pose tables, see tools/boss_art/make_golem_tables.py) and data/bosses/golem.json
// (attack frame data: each attack's startup + active + recovery must equal its pose table's timeline).
// Output sheets: golem.png = the body, golem_glow.png = only the emissive pixels (gold cracks, eyes, the core) at the pose's own
// levels, golem_glow2.png = the same drawings at phase 2 levels (eyes at least 2, cracks at least 2). The game draws a glow layer
// above the body with a colour above 1.0, so only those pixels glow. A white flash is made in the game from the body's alpha.
import { readFileSync, writeFileSync, mkdirSync, readdirSync, existsSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import * as R from "./golem_rig.mjs";
import { SHELL, SKIN, abgrHex } from "./golem_pal.mjs";
import { boulders, waves, waveTall } from "./golem_rocks.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const CHECK = process.argv.includes("--check"), PREVIEW = process.argv.includes("--preview");
const NEWSKIN = SKIN === "new";
// --skin new (default, Run 03 B3) -> assets/approved/bosses/golem_v3 and proofs/r3/b3; --skin old -> the Night 02 folders. --out <dir> / --proof <dir> override.
const argOf = (n) => (process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : undefined);
const OUT_DIR = argOf("--out") ? resolve(argOf("--out")) : `${ROOT}/assets/approved/bosses/${NEWSKIN ? "golem_v3" : "golem"}`;
const PROOF = argOf("--proof") ? resolve(argOf("--proof")) : `${ROOT}/${NEWSKIN ? "proofs/r3/b3" : "proofs/n2/b2"}`;

// ---- the pose tables
const files = readdirSync(`${ROOT}/data/anim`).filter((f) => /^boss_golem_.*\.json$/.test(f)).sort();
const ORDER = ["idle", "walk", "slam", "fist", "lob", "claw", "meteor", "crack", "stun", "hurt", "kneel", "cradle", "swat", "spare", "kill"];
const tables = Object.fromEntries(files.map((f) => { const d = JSON.parse(readFileSync(`${ROOT}/data/anim/${f}`, "utf8")); return [d.move, d]; }));
const moves = [...ORDER.filter((m) => tables[m]), ...Object.keys(tables).filter((m) => !ORDER.includes(m))];
const boss = existsSync(`${ROOT}/data/bosses/golem.json`) ? JSON.parse(readFileSync(`${ROOT}/data/bosses/golem.json`, "utf8")) : null;

const resolvePose = (t, name, seen = new Set()) => {
  const p = t.poses[name];
  if (!p) throw new Error(`${t.move}: no pose ${name}`);
  if (p.from) { if (seen.has(name)) throw new Error("pose cycle"); seen.add(name); const { from, ...rest } = p; return { ...resolvePose(t, from, seen), ...rest }; }
  return p;
};

const drawings = []; // {name, move, pose, resolved}
const anims = {};
const problems = [];
for (const move of moves) {
  const t = tables[move], index = {}, t2f = [];
  for (const [pname, hold] of t.timeline) {
    if (!(pname in index)) { index[pname] = drawings.length; drawings.push({ name: `${move}_${pname}`, move, pname, pose: resolvePose(t, pname) }); }
    for (let i = 0; i < hold; i++) t2f.push(index[pname]);
  }
  anims[move] = { first: Math.min(...Object.values(index)), count: Object.keys(index).length, tick_to_frame: t2f, loop: !!t.loop, ticks: t2f.length, source: t.source };
  if (t.attack && boss) {
    const a = boss.attacks[t.attack];
    if (!a) problems.push(`${move}: data/bosses/golem.json has no attack '${t.attack}'`);
    else if (a.startup_f + a.active_f + a.recovery_f !== t2f.length) problems.push(`${move}: attack frames ${a.startup_f}+${a.active_f}+${a.recovery_f} = ${a.startup_f + a.active_f + a.recovery_f} but the pose table is ${t2f.length} ticks`);
  }
}

// ---- render
const pal = JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8"));
const allowed = new Set(pal.master.map((c) => c.hex.toLowerCase()));
const phase2 = (pose) => ({ ...pose, eye: Math.max(pose.eye ?? R.REST.eye, 2), crack: Math.max(pose.crack ?? 0, 2) });
const rendered = drawings.map((d, i) => ({
  d, body: R.renderPose(d.pose, i + 1), g2: R.renderPose(phase2(d.pose), i + 1), sockets: R.socketsOf(d.pose),
}));

const report = { drawings: drawings.length, ticks: Object.fromEntries(moves.map((m) => [m, anims[m].ticks])), off_palette: [], alpha: [], problems };
{
  const cols = new Set();
  for (const r of rendered) for (const L of [r.body, r.g2]) for (let i = 0; i < L.px.length; i++) { if (L.px[i]) cols.add(abgrHex(L.px[i])); if (L.glow[i]) cols.add(abgrHex(L.glow[i])); }
  report.colours = cols.size;
  report.skin = SKIN;
  if (NEWSKIN) {  // the new skin has no wine/pink, no lavender plane and no tan plane: count them (must be 0)
    const bad = new Set([SHELL.rust, SHELL.rust_hi, SHELL.lav, SHELL.bone].map(abgrHex));
    let n = 0, ivory = 0, opaque = 0;
    for (const r of rendered) for (let i = 0; i < r.body.px.length; i++) { const c = r.body.px[i]; if (!c) continue; opaque++; const h = abgrHex(c); if (bad.has(h)) n++; if (h === abgrHex(SHELL.ivory) || h === abgrHex(SHELL.white)) ivory++; }
    report.forbidden_px = n; report.ivory_pct = Math.round((ivory / opaque) * 1000) / 10;
    if (n) report.problems.push(`new skin has ${n} wine/pink/lavender/tan pixels`);
  }
  report.off_palette = [...cols].filter((h) => !allowed.has(h));
  // the tallest drawing, in px, and the standing height
  let top = 1e9;
  const stand = rendered.find((r) => r.d.name === "idle_a");
  for (let i = 0; i < stand.body.px.length; i++) if (stand.body.px[i]) top = Math.min(top, Math.floor(i / R.CW));
  report.standing_height_px = R.AY - top + 1;
}

// ---- rocks and the shockwave crest: the Scree Lob boulder (4 tumbling drawings), rubble chunks (3 sizes), the slam's crest (3 drawings)
const rockDrawings = []; // {name, w, h, px: Uint32Array(w*h)}
{
  const mk = (w, h, seed, rx, ry, chip) => {
    const px = new Uint32Array(w * h), m = new Uint8Array(w * h);
    const cx = (w - 1) / 2, cy = (h - 1) / 2;
    const rnd = (a, b) => { let x = (a * 374761393 + b * 668265263 + seed * 2147483647) | 0; x = (x ^ (x >>> 13)) * 1274126177; return ((x ^ (x >>> 16)) >>> 0) / 4294967295; };
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const ang = Math.atan2(y - cy, x - cx), wob = 1 + chip * (rnd(Math.round((ang + 3.2) * 2), 1) - 0.5);
      const dx = (x - cx) / (rx * wob), dy = (y - cy) / (ry * wob);
      if (dx * dx + dy * dy <= 1) m[y * w + x] = 1;
    }
    const has = (x, y) => x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] === 1;
    for (let y = -1; y <= h; y++) for (let x = -1; x <= w; x++) if (!has(x, y) && (has(x - 1, y) || has(x + 1, y) || has(x, y - 1) || has(x, y + 1)) && x >= 0 && y >= 0 && x < w && y < h) px[y * w + x] = SHELL.ink;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      if (!has(x, y)) continue;
      const up = !has(x - 1, y - 1) || !has(x - 1, y) || !has(x, y - 1), dn = !has(x + 1, y + 1) || !has(x + 1, y) || !has(x, y + 1);
      let c = SHELL.slate;
      if (up) c = SHELL.lav; else if (dn) c = SHELL.char;
      const hsh = rnd(x, y);
      if (c === SHELL.slate && hsh < 0.07) c = SHELL.char; else if (c === SHELL.slate && hsh > 0.95) c = SHELL.lav;
      // a crack across, in charcoal, a facet line in lavender
      if (Math.abs((x - cx) - (y - cy) * (0.6 + seed * 0.15)) < 0.6 && c === SHELL.slate) c = SHELL.char;
      px[y * w + x] = c;
    }
    return { w, h, px };
  };
  // the Scree Lob boulder and the slam's crest: golem_rocks.mjs (pixelfx nature/boulder + impacts/ground-slam, polish pass)
  rockDrawings.push(...boulders(8));
  for (let i = 0; i < 3; i++) rockDrawings.push(...boulders(1, 14 + i * 2, 10 + i, `rubble`).map((d) => ({ ...d, name: `rubble_${i}` })));
  rockDrawings.push(...waves(4));
  if (NEWSKIN) rockDrawings.push(...waveTall(4));  // the phase-2 shockwave: 32 x 96
}

// the launched fists (gold = parryable, ivory = after it is reflected or hanging), cropped to their pixels
for (const [name, tell] of [["fist_gold", true], ["fist_ivory", false]]) {
  const L = R.renderFist(tell);
  let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
  for (let y = 0; y < R.CH; y++) for (let x = 0; x < R.CW; x++) if (L.px[y * R.CW + x]) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  const w = x1 - x0 + 1, h = y1 - y0 + 1, px = new Uint32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) px[y * w + x] = L.px[(y0 + y) * R.CW + x0 + x];
  rockDrawings.push({ name, w, h, px });
}
if (report.off_palette.length || report.problems.length) {
  console.error(JSON.stringify(report));
  console.error("export_golem: checks failed");
  process.exit(1);
}
console.log(JSON.stringify(report));
if (CHECK) process.exit(0);

// ---- pack: one cell for every drawing, feet at the anchor, 13 columns
const n = rendered.length, cols = Math.floor(2560 / R.CW), rows = Math.ceil(n / cols), W = cols * R.CW, H = rows * R.CH;
function pack(pick, glowOnly = false) {
  const rgba = new Uint8ClampedArray(W * H * 4);
  rendered.forEach((r, i) => {
    const L = pick(r), ox = (i % cols) * R.CW, oy = Math.floor(i / cols) * R.CH, buf = glowOnly ? L.glow : L.px;
    for (let y = 0; y < R.CH; y++) for (let x = 0; x < R.CW; x++) {
      const c = buf[y * R.CW + x]; if (!c) continue;
      const o = ((oy + y) * W + ox + x) * 4;
      rgba[o] = c & 255; rgba[o + 1] = (c >>> 8) & 255; rgba[o + 2] = (c >>> 16) & 255; rgba[o + 3] = 255;
    }
  });
  return rgba;
}
const body = pack((r) => r.body), glow = pack((r) => r.body, true), glow2 = pack((r) => r.g2, true);
// the rocks sheet: boulders (30 px) then rubble (14, 16, 18 px), one row
const RW = rockDrawings.reduce((s, r) => s + r.w, 0), RH = Math.max(...rockDrawings.map((r) => r.h));
const rocks = new Uint8ClampedArray(RW * RH * 4), rockRects = {};
{
  let x0 = 0;
  for (const r of rockDrawings) {
    rockRects[r.name] = [x0, 0, r.w, r.h];
    for (let y = 0; y < r.h; y++) for (let x = 0; x < r.w; x++) { const c = r.px[y * r.w + x]; if (!c) continue; const o = (y * RW + x0 + x) * 4; rocks[o] = c & 255; rocks[o + 1] = (c >>> 8) & 255; rocks[o + 2] = (c >>> 16) & 255; rocks[o + 3] = 255; }
    x0 += r.w;
  }
}

const meta = {
  schema: "boss-1", boss: "ichor_golem", ...(NEWSKIN ? { skin: "new" } : {}), source: "tools/boss_art/export_golem.mjs (golem_rig.mjs, data/anim/boss_golem_*.json)",
  cell: [R.CW, R.CH], anchor: [R.AX, R.AY], atlas_cols: cols, sheet: [W, H],
  glow_sheets: ["golem_glow.png", "golem_glow2.png"], standing_height_px: report.standing_height_px,
  frame_names: drawings.map((d) => d.name),
  // tools/pixel_lint.py reads "frames" (rects) and the animations that have from/to: only the strips whose feet stay planted get
  // the baseline check (idle, walk, cradle). The attacks put fists below the feet and the plea folds the legs, so they are not feet strips.
  frames: drawings.map((d, i) => ({ filename: d.name, frame: { x: (i % cols) * R.CW, y: Math.floor(i / cols) * R.CH, w: R.CW, h: R.CH } })),
  animations: Object.fromEntries(Object.entries(anims).map(([k, a]) => [k, ["idle", "walk", "cradle"].includes(k) ? { ...a, from: a.first, to: a.first + a.count - 1 } : a])),
  sockets: Object.fromEntries(rendered.map((r) => [r.d.name, Object.fromEntries(Object.entries(r.sockets).map(([k, v]) => [k, v]))])),
  fist_gone: drawings.map((d, i) => ((d.pose.fist_r === "gone") ? i : -1)).filter((i) => i >= 0),
  rocks: { sheet: "golem_rocks.png", rects: rockRects },
};
mkdirSync(OUT_DIR, { recursive: true });
const save = (name, w, h, data) => writeFileSync(`${OUT_DIR}/${name}`, encodePNG(w, h, data));
save("golem.png", W, H, body);
save("golem_glow.png", W, H, glow);
save("golem_glow2.png", W, H, glow2);
save("golem_rocks.png", RW, RH, rocks);
writeFileSync(`${OUT_DIR}/golem.json`, JSON.stringify(meta, null, 1));
// sidecars for the overlay and rock sheets (frame rects for the lint; no animation to check)
const sideFrames = meta.frames;
for (const n of ["golem_glow", "golem_glow2"]) writeFileSync(`${OUT_DIR}/${n}.json`, JSON.stringify({ frames: sideFrames, animations: { glow: [] }, note: "emissive pixels only, same layout as golem.png" }, null, 1));
writeFileSync(`${OUT_DIR}/golem_rocks.json`, JSON.stringify({ frames: Object.entries(rockRects).map(([k, r]) => ({ filename: k, frame: { x: r[0], y: r[1], w: r[2], h: r[3] } })), animations: { rocks: [] }, rects: rockRects }, null, 1));
console.log("wrote", OUT_DIR);

// ---- previews: each move as a strip of its drawings (x2) over a dark ground, plus all of them
if (PREVIEW) {
  mkdirSync(PROOF, { recursive: true });
  const k = 2, bg = [40, 36, 60];
  const strip = (list, name) => {
    const w = list.length * R.CW * k, h = R.CH * k, out = new Uint8ClampedArray(w * h * 4);
    for (let i = 0; i < w * h; i++) out.set([...bg, 255], i * 4);
    list.forEach((idx, q) => {
      const cx = (idx % cols) * R.CW, cy = Math.floor(idx / cols) * R.CH;
      for (const buf of [body, glow]) for (let y = 0; y < R.CH; y++) for (let x = 0; x < R.CW; x++) {
        const o = ((cy + y) * W + cx + x) * 4; if (!buf[o + 3]) continue;
        for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) out.set(buf.subarray(o, o + 4), ((y * k + b) * w + (q * R.CW + x) * k + a) * 4);
      }
      // a thin marker under the feet row and a tick mark per drawing
      for (let x = 0; x < R.CW * k; x++) out.set([66, 56, 90, 255], (((R.AY + 1) * k) * w + q * R.CW * k + x) * 4);
    });
    writeFileSync(`${PROOF}/${name}.png`, encodePNG(w, h, out));
  };
  const all = [];
  for (const m of moves) {
    const idx = []; for (let i = 0; i < drawings.length; i++) if (drawings[i].move === m) idx.push(i);
    strip(idx, `golem_${m}`);
    all.push(...idx);
  }
  // one tall contact sheet: the strips stacked at x1 (13 drawings across)
  const kk = 1, w1 = cols * R.CW * kk, h1 = rows * R.CH * kk, out = new Uint8ClampedArray(w1 * h1 * 4);
  for (let i = 0; i < w1 * h1; i++) out.set([...bg, 255], i * 4);
  for (const buf of [body, glow]) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const o = (y * W + x) * 4; if (buf[o + 3]) out.set(buf.subarray(o, o + 4), o); }
  writeFileSync(`${PROOF}/${NEWSKIN ? "golem_all_new" : "golem_all"}.png`, encodePNG(w1, h1, out));
  // the telegraphs in silhouette: alpha only, so the read is the shape: idle | slam crouch (both knees bend) | slam raised | slam contact ;
  // idle | fist back (lean away, fist gold) | fist coil | fist launch
  {
    const pick = (names) => names.map((n) => drawings.findIndex((d) => d.name === n));
    const list = pick(["idle_a", "slam_crouch", "slam_raised", "slam_slam", "idle_a", "fist_back", "fist_coil", "fist_launch", "claw_cock", "claw_swipe", "lob_cock", "lob_throw"]);
    const k2 = 2, cols2 = 6, rows2 = 2, w2 = cols2 * R.CW * k2, h2 = rows2 * R.CH * k2, o2 = new Uint8ClampedArray(w2 * h2 * 4);
    for (let i = 0; i < w2 * h2; i++) o2.set([232, 208, 160, 255], i * 4);
    list.forEach((idx, q) => {
      const cx = (idx % cols) * R.CW, cy = Math.floor(idx / cols) * R.CH, gx = (q % cols2) * R.CW * k2, gy = Math.floor(q / cols2) * R.CH * k2;
      for (let y = 0; y < R.CH; y++) for (let x = 0; x < R.CW; x++) {
        if (!body[((cy + y) * W + cx + x) * 4 + 3]) continue;
        for (let b = 0; b < k2; b++) for (let a = 0; a < k2; a++) o2.set([20, 18, 30, 255], ((gy + y * k2 + b) * w2 + gx + x * k2 + a) * 4);
      }
    });
    writeFileSync(`${PROOF}/golem_silhouettes.png`, encodePNG(w2, h2, o2));
  }
  console.log("wrote previews to", PROOF);
}
