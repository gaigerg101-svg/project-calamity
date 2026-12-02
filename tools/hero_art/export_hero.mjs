// Exports Morcant (pixelfx fighter, hero_rig.js) as two game sheets: legs and upper body, plus their JSON.
//   node tools/hero_art/export_hero.mjs [--preview] -> assets/approved/hero_rig/{legs,upper}.png + .json (--preview: a layer check PNG in proofs/d2/rig/)
//   node tools/hero_art/export_hero.mjs --check    -> numbers only (palette, alpha, foot slide, layer seam), writes nothing
// Node only; Godot imports the PNGs later. Layers: the legs follow movement every tick; the upper body is drawn from the same
// pose for locomotion (so legs + upper = the whole figure), and later from attack poses at 16 aim angles. The upper layer is
// placed by the hip offset: upper.hip(drawing) is moved onto legs.hip(drawing), so any upper drawing sits on any legs drawing.
// Full-body drawings (dash, later specials) live in the upper sheet with "full": true; the legs layer hides for them.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const PFX = `${ROOT}/tools/pixelfx`;
const imp = (p) => import(pathToFileURL(p).href);
const rig = await imp(`${PFX}/src/fx/calamity/hero_rig.js`);
const H = await imp(`${PFX}/src/fx/calamity/hero_poses.js`);
const { encodePNG } = await imp(`${PFX}/tools/lib/png.mjs`);
const CHECK = process.argv.includes("--check");
const OUT_DIR = `${ROOT}/assets/approved/hero_rig`;
import { loadHero } from "./hero_anims.mjs";
import { loadParries } from "./parry_anims.mjs";
import { loadAimed } from "./aim_anims.mjs";
import { awakenMask } from "./awaken_mask.mjs";
const PREVIEW = `${ROOT}/proofs/d2/rig/rig_layers_preview.png`;
rig.setScale(H.SCALE);

// ---- what gets exported: name, drawings (poses), 60 Hz tick table, loop, full body. Night 02: the locomotion comes from the pose
// table data/anim/hero_locomotion.json (tools/hero_art/hero_anims.mjs); anims marked upper_only (holster) have no legs twin.
const ALL = (await loadHero()).ANIMS;
const ANIMS = ALL.filter((a) => !a.upperOnly), EXTRA = ALL.filter((a) => a.upperOnly);
// ---- upper-body only: the stance that always points at the mouse (Day 02 A): "aim@07" on the ground, "aima@07" in the air
const STANCES = [];
H.AIM_ANGLES.forEach((deg, i) => {
  const ii = String(i).padStart(2, "0");
  STANCES.push({ name: `aim@${ii}`, poses: [H.aimStance(deg)], t2f: [0], loop: true, aim: i });
  STANCES.push({ name: `aima@${ii}`, poses: [H.aimStance(deg, true)], t2f: [0], loop: true, aim: i });
  STANCES.push({ name: `aimra@${ii}`, poses: [H.runStance(deg, 0)], t2f: [0], loop: true, aim: i });
  STANCES.push({ name: `aimrb@${ii}`, poses: [H.runStance(deg, 1)], t2f: [0], loop: true, aim: i });
  // Night 02: magic = empty hands (no sword), hand out to the mouse: "aimm@07" on the ground / running, "aimma@07" in the air
  STANCES.push({ name: `aimm@${ii}`, poses: [H.magicStance(deg)], t2f: [0], loop: true, aim: i });
  STANCES.push({ name: `aimma@${ii}`, poses: [H.magicStance(deg, true)], t2f: [0], loop: true, aim: i });
});
// ---- upper-body only: the Arcanum casts at the 16 aims (Day 02 D): "bolt_r@07" near hand, "bolt_l@07" far hand
const CASTS = [];
for (const [move, near] of [["bolt_r", true], ["bolt_l", false]]) {
  H.AIM_ANGLES.forEach((deg, i) => {
    CASTS.push({ name: `${move}@${String(i).padStart(2, "0")}`, poses: H.castPoses(deg, near), t2f: H.CAST_T2F, loop: false, move, aim: i,
      contact: H.CAST_RELEASE, fx: { angle_deg: 0, offset: [0, 0] }, proj_angle_deg: -deg });
  });
}
// ---- upper-body only: the parry of each weapon (Night 02 A3): "parry_ferrum" = 6 drawings, not aimed (data/anim/hero_parry_<weapon>.json)
const PARRY = (await loadParries()).PARRIES;
// ---- Night 02 A4: the bow, the daggers and the Arcanum beam at the 16 aims (data/anim/hero_{sagitta,umbra,arcanum_beam}.json), their weapon-out
// stances, and the natural pose with each weapon put away: "idle~bow" is idle with the bow on his back, "~dag" the daggers at the belt, "~none"
// empty hands (the sword on his back is the plain "idle"). Upper body only: the legs layer is the same for all of them.
const { AIMED, STANCES: AIM_STANCES, PLAIN } = await loadAimed();
const VARIANTS = [];
for (const [k, stow] of [["bow", "bow"], ["dag", "daggers"], ["none", null]]) {
  for (const a of (await loadHero({ stow })).ANIMS) VARIANTS.push({ ...a, name: `${a.name}~${k}` });
}
// ---- upper-body only: the sword hits at the 16 aim angles. "slash_1@07" = hit 1 at aim index 7; "slash_1" (no @) names the
// move for HeroCombat (has_anim, tick_to_frame) and points at the forward aim. Aim index i = -90 + 12 i degrees (0 down, 15 up).
const UPPER_ONLY = [];
for (const [name, hit] of Object.entries(H.SWORD_HITS)) {
  H.AIM_ANGLES.forEach((deg, i) => {
    const sw = H.swordHit(name, deg); // sampled from the pixelfx act with its own blending, eased back into the aim stance
    UPPER_ONLY.push({ name: `${name}@${String(i).padStart(2, "0")}`, poses: sw.poses, t2f: sw.t2f, loop: false, move: name, aim: i, contact: sw.t2f[4] });
  });
}

// ---- render every drawing of both layers
const pal = JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8"));
const allowed = new Set(pal.master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");
const J = (pose) => rig.skeleton(pose).joints;
const pt = (v) => [Math.round(v[0] * 10) / 10, Math.round(v[1] * 10) / 10];
const BLADE_END = 20; // stock units from the fist to the sword's tip (hero_rig.js WEAPONS.sword: blade from 3.0, 17 long)
const socketsOf = (pose) => {
  const j = J(pose);
  const s = { feet: [0, 0], hip: pt(j.pelvis), chest: pt(j.chest), head: pt(j.head), hand_r: pt(j.handN), hand_l: pt(j.handF), foot_r: pt(j.ankleN), foot_l: pt(j.ankleF) };
  s.cast_r = s.hand_r; // the palms: Arcanum bolts leave from here (near / far hand)
  s.cast_l = s.hand_l;
  if (pose.ward) s.ward = pt([j.handN[0] + 6, j.handN[1]]); // the rune ward of the magic parry: a few px ahead of the palm
  if (pose.weapon === "sword") {
    const L = BLADE_END * H.SCALE, sa = pose.sa ?? 0;
    s.weapon_tip = pt([j.handN[0] + Math.cos(sa) * L, j.handN[1] + Math.sin(sa) * L]);
  }
  // Night 02 A4: the arrow leaves a few px ahead of the bow hand along the aim; the dagger tips are where the stabs land
  if (pose.weapon === "bow") {
    const L = 6 * H.SCALE, sa = pose.sa ?? 0;
    s.bow_string = pt([j.handN[0] + Math.cos(sa) * L, j.handN[1] + Math.sin(sa) * L]);
  }
  if (pose.weapon === "dagger") {
    const L = 15 * H.SCALE, sa = pose.sa ?? 0;
    s.dagger_r = s.weapon_tip = pt([j.handN[0] + Math.cos(sa) * L, j.handN[1] + Math.sin(sa) * L]);
    const sb = pose.sb ?? Math.PI;
    if (pose.offWeapon) s.dagger_l = pt([j.handF[0] + Math.cos(sb) * L, j.handF[1] + Math.sin(sb) * L]);
  }
  return s;
};
const legs = [], upper = [];
for (const a of ANIMS) {
  a.poses.forEach((pose, i) => {
    const name = `${a.name}_${i}`, sockets = socketsOf(pose);
    legs.push({ name, anim: a.name, r: a.legs[i].r, hip: sockets.hip });
    upper.push({ name, anim: a.name, r: a.upper[i].r, hip: sockets.hip, sockets, full: !!a.full, pose });
  });
}
const upperLoco = upper.length; // the drawings before this have a legs twin (seam check, preview)
for (const a of EXTRA) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: a.upper[i].r, hip: sockets.hip, sockets, full: false, pose }); });
for (const a of VARIANTS) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: a.upper[i].r, hip: sockets.hip, sockets, full: !!a.full, pose }); });
for (const a of [...AIMED, ...AIM_STANCES, ...PLAIN]) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: rig.posedLayer(pose, rig.UPPER), hip: sockets.hip, sockets, full: false, pose }); });
for (const a of CASTS) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: rig.posedLayer(pose, rig.UPPER), hip: sockets.hip, sockets, full: false, pose }); });
for (const a of PARRY) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: rig.posedLayer(pose, rig.UPPER), hip: sockets.hip, sockets, full: false, pose }); });
for (const a of STANCES) a.poses.forEach((pose, i) => { const sockets = socketsOf(pose); upper.push({ name: `${a.name}_${i}`, anim: a.name, r: rig.posedLayer(pose, rig.UPPER), hip: sockets.hip, sockets, full: false, pose }); });
// frame data of each move, read from its AttackData (data/attacks/ferrum_<move>.tres): which ticks are active
const frameData = (move) => {
  const t = readFileSync(`${ROOT}/data/attacks/ferrum_${move}.tres`, "utf8"), num = (k) => Number((t.match(new RegExp(`^${k} = (\\d+)`, "m")) ?? [])[1]);
  return { startup: num("startup_f"), active: num("active_f") };
};
const deg2 = (v) => Math.round(v * 10) / 10;
const SWING_PIVOT = [-1 * H.SCALE, -28.5 * H.SCALE]; // aimed() turns the hands round the shoulder (stock (-1, -28.5)), in px
for (const a of UPPER_ONLY) {
  const blades = [];
  a.poses.forEach((pose, i) => {
    const sockets = socketsOf(pose), r = rig.posedLayer(pose, rig.UPPER);
    upper.push({ name: `${a.name}_${i}`, anim: a.name, r, hip: sockets.hip, sockets, full: false, pose });
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (let k = 0; k < r.n; k++) if (r.part[k] === 23) { x0 = Math.min(x0, r.xs[k]); y0 = Math.min(y0, r.ys[k]); x1 = Math.max(x1, r.xs[k]); y1 = Math.max(y1, r.ys[k]); }
    blades.push(x0 <= x1 ? [x0, y0, x1, y1] : null);
  });
  // hit rects, one per active tick (feet origin, facing right): the blade on screen that tick, swept from the tick before
  const fd = frameData(a.move), rects = [];
  for (let t = fd.startup; t < fd.startup + fd.active; t++) {
    const b = blades[a.t2f[Math.min(t, a.t2f.length - 1)]], p = blades[a.t2f[Math.max(0, Math.min(t - 1, a.t2f.length - 1))]] ?? b;
    const u = b && p ? [Math.min(b[0], p[0]), Math.min(b[1], p[1]), Math.max(b[2], p[2]), Math.max(b[3], p[3])] : b ?? p;
    rects.push(u ? [u[0], u[1], u[2] - u[0] + 1, u[3] - u[1] + 1] : [0, -40, 1, 1]);
  }
  a.hit_rects = rects;
  // the slash arc for this aim: the forward arc turned by the aim (FxSpawner angle, clockwise on screen) and moved so it turns
  // round the shoulder like the drawings do (the arc's own pivot is the chest socket)
  const th = (H.AIM_ANGLES[a.aim] * Math.PI) / 180, c0 = upper[upper.length - a.poses.length].sockets.chest;
  const dx = SWING_PIVOT[0] - c0[0], dy = SWING_PIVOT[1] - c0[1], c = Math.cos(th), s = Math.sin(th);
  const rx = dx * c + dy * s, ry = -dx * s + dy * c; // the pivot offset turned up by th (screen y down)
  a.fx = { angle_deg: deg2(-H.AIM_ANGLES[a.aim]), offset: [deg2(dx - rx), deg2(dy - ry)] };
}
// Night 02 A4: the dagger stabs: hit rects from the blades the drawings show (the near dagger is part 23, the far one part 24), one rect per active tick
// swept from the tick before, frame data from data/attacks/<move>.tres; the cut arc turned round the shoulder like the sword's.
const HIT_PARTS = { stab_l: [23], stab_r: [24], finish: [23, 24] };
const tresFrames = (move) => {
  const t = readFileSync(`${ROOT}/data/attacks/${move}.tres`, "utf8"), num = (k) => Number((t.match(new RegExp(`^${k} = (\d+)`, "m")) ?? [])[1]);
  return { startup: num("startup_f"), active: num("active_f") };
};
for (const a of AIMED.filter((x) => x.table === "hero_umbra.json" && HIT_PARTS[x.key])) {
  const blades = a.poses.map((pose) => {
    const r = rig.posedLayer(pose, rig.UPPER);
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (let k = 0; k < r.n; k++) if (HIT_PARTS[a.key].includes(r.part[k])) { x0 = Math.min(x0, r.xs[k]); y0 = Math.min(y0, r.ys[k]); x1 = Math.max(x1, r.xs[k]); y1 = Math.max(y1, r.ys[k]); }
    return x0 <= x1 ? [x0, y0, x1, y1] : null;
  });
  const fd = tresFrames(a.move), rects = [];
  for (let t = fd.startup; t < fd.startup + fd.active; t++) {
    const b = blades[a.t2f[Math.min(t, a.t2f.length - 1)]], pv = blades[a.t2f[Math.max(0, Math.min(t - 1, a.t2f.length - 1))]] ?? b;
    const u = b && pv ? [Math.min(b[0], pv[0]), Math.min(b[1], pv[1]), Math.max(b[2], pv[2]), Math.max(b[3], pv[3])] : b ?? pv;
    rects.push(u ? [u[0], u[1], u[2] - u[0] + 1, u[3] - u[1] + 1] : [0, -40, 1, 1]);
  }
  a.hit_rects = rects;
  const th = (a.deg * Math.PI) / 180, c0 = socketsOf(a.poses[0]).chest;
  const dx = SWING_PIVOT[0] - c0[0], dy = SWING_PIVOT[1] - c0[1], c = Math.cos(th), sn = Math.sin(th);
  const rx = dx * c + dy * sn, ry = -dx * sn + dy * c;
  a.fx = { angle_deg: deg2(-a.deg), offset: [deg2(dx - rx), deg2(dy - ry)] };
}
// the arc fit per move, from the forward drawings: the tip's path round the chest from the first drawing to drawing 2
const ARC_FIT = {};
for (const name of Object.keys(H.SWORD_HITS)) {
  const ps = H.SWORD_HITS[name].poses.map((p) => H.aimed(p, 0)).map(socketsOf);
  const ang = (s) => (Math.atan2(s.weapon_tip[1] - s.chest[1], s.weapon_tip[0] - s.chest[0]) * 180) / Math.PI;
  const rad = ps.slice(0, 3).map((s) => Math.hypot(s.weapon_tip[0] - s.chest[0], s.weapon_tip[1] - s.chest[1]));
  ARC_FIT[name] = { a0: deg2(ang(ps[0])), a1: deg2(ang(ps[2])), radius: deg2(rad.reduce((x, y) => x + y, 0) / rad.length) };
}

// ---- checks
const report = { colours: 0, off_palette: [], alpha: [], seam_px: {}, foot_slide_px: [] };
{
  const cols = new Set(), alpha = new Set();
  for (const d of [...legs, ...upper]) if (d.r) for (let i = 0; i < d.r.n; i++) { cols.add(hexOf(d.r.color[i])); alpha.add(d.r.color[i] >>> 24); }
  report.colours = cols.size;
  report.off_palette = [...cols].filter((h) => !allowed.has(h));
  report.alpha = [...alpha];
}
// layer seam: legs + upper (same pose) against the one-pass figure, pixels that differ
const toMap = (r, m = new Map()) => { if (r) for (let i = 0; i < r.n; i++) m.set(r.xs[i] + "," + r.ys[i], r.color[i]); return m; };
for (let k = 0; k < upperLoco; k++) {
  if (upper[k].full) continue;
  const comp = toMap(upper[k].r, toMap(legs[k].r)), one = toMap(rig.posed(upper[k].pose));
  let diff = 0;
  for (const [p, c] of one) if (comp.get(p) !== c) diff++;
  for (const p of comp.keys()) if (!one.has(p)) diff++;
  report.seam_px[legs[k].name] = diff;
}
// foot slide on the run's legs layer: the planted heel must move back exactly RUN_PX_PER_FRAME a drawing
{
  const run = legs.filter((d) => d.anim === "run");
  const heel = (r, part) => { let m = 1e9; for (let i = 0; i < r.n; i++) if (r.part[i] === part) m = Math.min(m, r.xs[i]); return m; };
  for (const [part, ks] of [[18, [0, 1, 2]], [22, [4, 5, 6]]]) {
    const xs = ks.map((k) => heel(run[k].r, part));
    for (let i = 1; i < xs.length; i++) report.foot_slide_px.push(xs[i] - xs[i - 1] + H.RUN_PX_PER_FRAME);
  }
}

// ---- pack a layer into a sheet: one cell size for the layer, big enough for every drawing, feet at the anchor
function pack(list, layer, recolour = null) {
  let x0 = 0, y0 = 0, x1 = 0, y1 = 0;
  for (const d of list) if (d.r) { x0 = Math.min(x0, d.r.x0); y0 = Math.min(y0, d.r.y0); x1 = Math.max(x1, d.r.x1); y1 = Math.max(y1, d.r.y1); }
  const m = 2, up8 = (v) => Math.ceil(v / 8) * 8;
  const cw = up8(x1 - x0 + 1 + 2 * m), ch = up8(y1 - y0 + 1 + 2 * m), ax = -x0 + m, ay = -y0 + m;
  const cols = Math.min(list.length, Math.floor(2048 / cw)), perPage = cols * Math.floor(2048 / ch), nPages = Math.ceil(list.length / perPage);
  const rowsOf = (pg) => Math.ceil(Math.min(perPage, list.length - pg * perPage) / cols);
  const W = cols * cw, Hh = rowsOf(0) * ch;
  const pages = Array.from({ length: nPages }, (_, pg) => new Uint8ClampedArray(W * rowsOf(pg) * ch * 4));
  list.forEach((d, n) => {
    if (!d.r) return;
    const pg = Math.floor(n / perPage), m = n % perPage, rgba = pages[pg];
    const ox = (m % cols) * cw + ax, oy = Math.floor(m / cols) * ch + ay;
    for (let i = 0; i < d.r.n; i++) {
      let c = d.r.color[i];
      if (recolour) { c = recolour(d.r, i); if (c === null) continue; }
      const j = ((oy + d.r.ys[i]) * W + ox + d.r.xs[i]) * 4;
      rgba[j] = c & 255; rgba[j + 1] = (c >>> 8) & 255; rgba[j + 2] = (c >>> 16) & 255; rgba[j + 3] = 255;
    }
  });
  const cellPt = (p) => [Math.round((p[0] + ax) * 10) / 10, Math.round((p[1] + ay) * 10) / 10];
  const animations = {};
  for (const a of layer === "upper" ? [...ANIMS, ...EXTRA, ...VARIANTS, ...STANCES, ...CASTS, ...PARRY, ...UPPER_ONLY, ...AIMED, ...AIM_STANCES, ...PLAIN] : ANIMS) {
    const first = list.findIndex((d) => d.anim === a.name);
    animations[a.name] = { first, count: a.poses.length, tick_to_frame: a.t2f, loop: a.loop, ...(a.full ? { full: true } : {}),
      ...(a.move ? { move: a.move, aim: a.aim, contact: a.contact, fx: a.fx, ...(a.hit_rects ? { hit_rects: a.hit_rects } : {}),
        ...(a.proj_angle_deg !== undefined ? { proj_angle_deg: a.proj_angle_deg } : {}) } : {}) };
  }
  // the move names HeroCombat asks for (has_anim, tick_to_frame): the drawing set nearest straight ahead (aim index 7, -6 deg)
  if (layer === "upper") for (const name of [...Object.keys(H.SWORD_HITS), "bolt_r", "bolt_l"]) animations[name] = { ...animations[`${name}@07`], aims: H.AIM_ANGLES.length };
  // Night 02 A4: the aimed moves of the bow, the daggers and the beam: the base name ("bow_draw") is the drawing set nearest straight ahead
  if (layer === "upper") for (const name of new Set(AIMED.map((a) => a.base))) animations[name] = { ...animations[`${name}@07`], aims: H.AIM_ANGLES.length };
  // the air casts (arcanum_air_l / _r, which keep their hover) are the same cast drawings
  if (layer === "upper") for (const [air, gnd] of [["air_bolt_l", "bolt_l"], ["air_bolt_r", "bolt_r"]]) {
    for (let i = 0; i < H.AIM_ANGLES.length; i++) { const ii = String(i).padStart(2, "0"); animations[`${air}@${ii}`] = { ...animations[`${gnd}@${ii}`], move: air }; }
    animations[air] = { ...animations[`${air}@07`], aims: H.AIM_ANGLES.length };
  }
  const meta = {
    schema: "rig-1", layer, source: "tools/hero_art/export_hero.mjs (pixelfx fighter, hero_rig.js)", scale: H.SCALE, hero_px: H.HERO_PX,
    run_px_per_drawing: H.RUN_PX_PER_FRAME, cell: [cw, ch], anchor: [ax, ay], atlas_cols: cols, per_page: perPage,
    pages: pages.map((_, pg) => (pg === 0 ? `${layer}.png` : `${layer}_${pg}.png`)),
    frame_names: list.map((d) => d.name), animations,
    hip: Object.fromEntries(list.map((d) => [d.name, cellPt(d.hip)])),
    ...(layer === "upper" ? { sockets: Object.fromEntries(list.map((d) => [d.name, Object.fromEntries(Object.entries(d.sockets).map(([k, v]) => [k, cellPt(v)]))])) } : {}),
  };
  return { pngs: pages.map((rgba, pg) => encodePNG(W, rowsOf(pg) * ch, rgba)), meta, W, H: Hh, cw, ch, ax, ay };
}
const L = pack(legs, "legs"), U = pack(upper, "upper");
// the casting glow (Night 02, GG: the dot grid read badly): a thin 1 px gold rim on the hair's outer edge, no dot pattern. Solid pixels:
// Godot lifts them above 1.0. A hair pixel is on the rim when a 4-neighbour is empty or the silhouette's outline.
const GLOW_C = 0xff34c9ff; // #ffc934 (ichor_3) as ABGR
const rimCache = new WeakMap();
function hairRim(r) {
  let set = rimCache.get(r);
  if (set) return set;
  const occ = new Map();
  for (let i = 0; i < r.n; i++) occ.set(r.xs[i] + "," + r.ys[i], i);
  set = new Set();
  for (let i = 0; i < r.nbody; i++) {
    if (r.part[i] !== 5 || r.ink[i]) continue;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const j = occ.get(`${r.xs[i] + dx},${r.ys[i] + dy}`);
      if (j === undefined || j >= r.nbody) { set.add(i); break; }
    }
  }
  rimCache.set(r, set);
  return set;
}
const G = pack(upper, "upper_glow", (r, i) => (hairRim(r).has(i) ? GLOW_C : null));
// Run 03 A1: the awakening mask (tools/hero_art/awaken_mask.mjs): the same cells and pages as the upper sheet, data for hero_awaken_rig.gdshader
const headOf = new Map(upper.map((d) => [d.r, d.sockets.head]));
const maskCache = new WeakMap();
const AW = pack(upper, "upper_awaken", (r, i) => {
  let m = maskCache.get(r);
  if (!m) { m = awakenMask(r, headOf.get(r) ?? [0, -40], hairRim(r)); maskCache.set(r, m); }
  const v = m.get(i);
  return v ? (0xff000000 | (v[2] << 16) | (v[1] << 8) | v[0]) >>> 0 : null;
});
// Run 03 A4: the WEAPON MASKS (data/weapon_tiers.json, game/actors/hero_weapon_tier.gdshader). Two sheets with the same cells and pages as
// the upper sheet: upper_wpn = the weapon pixels of every drawing, upper_wpn4 = the same drawings with the BIG tier-4 weapon (rig.setWeaponTier4)
// united with the tier-1 pixels (so the overlay always hides every pixel of the small weapon). A mask pixel says which colour CLASS the weapon
// pixel is; the shader paints the tier's palette for that class. R = class * 16 + 8, G = B = 0.
const WCLASS = { f8f2e0: 0, b5b4d0: 1, "766c98": 2, "4a4166": 3, ffc934: 4, e08a14: 5, "6b4230": 6, "3b221f": 7, e0314a: 8, "9c6a42": 9, "0b0912": 10, "3a3448": 11 };
const classOf = (c) => WCLASS[hexOf(c).slice(1)];
const isWpn = (r, i) => r.part[i] === 23 || r.part[i] === 24;
const wpnPixels = (r) => { const m = new Map(); for (let i = 0; i < r.n; i++) if (isWpn(r, i)) { const k = classOf(r.color[i]); if (k !== undefined) m.set(r.xs[i] + "," + r.ys[i], k); else wpnUnknown.add(hexOf(r.color[i])); } return m; };
const wpnUnknown = new Set();
let wpnClipped = 0;
const GB = { x0: 0, y0: 0, x1: 0, y1: 0 }; // the upper sheet's cell bounds (what pack() uses): the masks must not leave them
for (const d of upper) if (d.r) { GB.x0 = Math.min(GB.x0, d.r.x0); GB.y0 = Math.min(GB.y0, d.r.y0); GB.x1 = Math.max(GB.x1, d.r.x1); GB.y1 = Math.max(GB.y1, d.r.y1); }
const CELL = { x0: GB.x0 - 2, y0: GB.y0 - 2 }; // pack(): margin 2, cell sizes rounded up to 8: the usable room of a cell
CELL.x1 = CELL.x0 + Math.ceil((GB.x1 - GB.x0 + 1 + 4) / 8) * 8 - 1;
CELL.y1 = CELL.y0 + Math.ceil((GB.y1 - GB.y0 + 1 + 4) / 8) * 8 - 1;
const synth = (_src, m) => {
  const src = CELL, xs = [], ys = [], color = [];
  for (const [key, k] of m) { const [x, y] = key.split(",").map(Number); if (x < src.x0 || x > src.x1 || y < src.y0 || y > src.y1) { wpnClipped++; continue; } xs.push(x); ys.push(y); color.push((0xff000000 | (k * 16 + 8)) >>> 0); }
  return { n: xs.length, xs, ys, color, x0: GB.x0, y0: GB.y0, x1: GB.x1, y1: GB.y1 };
};
const wBase = upper.map((d) => ({ ...d, r: d.r ? synth(d.r, wpnPixels(d.r)) : null }));
wpnClipped = 0;
rig.setWeaponTier4(true);
const w4Raw = upper.map((d) => (d.r ? rig.posedLayer(d.pose, rig.UPPER) : null));
rig.setWeaponTier4(false);
const w4 = upper.map((d, n) => {
  if (!d.r) return { ...d, r: null };
  const m = wpnPixels(d.r);
  for (const [key, k] of wpnPixels(w4Raw[n])) m.set(key, k); // the big weapon wins where both have a pixel
  return { ...d, r: synth(d.r, m) };
});
report.weapon_mask = { drawings: upper.length, base_px: wBase.reduce((a, d) => a + (d.r ? d.r.n : 0), 0), tier4_px: w4.reduce((a, d) => a + (d.r ? d.r.n : 0), 0), tier4_clipped_px: wpnClipped, unknown_colours: [...wpnUnknown] };
const WB = pack(wBase, "upper_wpn", (r, i) => r.color[i]), W4 = pack(w4, "upper_wpn4", (r, i) => r.color[i]);
report.legs = { sheet: [L.W, L.H], cell: [L.cw, L.ch], anchor: [L.ax, L.ay] };
report.upper = { sheet: [U.W, U.H], cell: [U.cw, U.ch], anchor: [U.ax, U.ay] };
report.arc_fit = ARC_FIT;
U.meta.arc_fit = ARC_FIT;
console.log(JSON.stringify(report));
if (report.off_palette.length || report.alpha.some((a) => a !== 255) || report.foot_slide_px.some((v) => Math.abs(v) > 1)) {
  console.error("export_hero: checks failed");
  process.exit(1);
}
if (CHECK) process.exit(0);

mkdirSync(OUT_DIR, { recursive: true });
const writePages = (P, name, sidecar) => P.pngs.forEach((png, pg) => {
  const file = pg === 0 ? name : `${name}_${pg}`;
  writeFileSync(`${OUT_DIR}/${file}.png`, png);
  if (pg > 0 || sidecar) writeFileSync(`${OUT_DIR}/${file}.json`, JSON.stringify({ schema: "rig-1", page_of: `${name}.json`, page: pg, cell: P.meta.cell, anchor: P.meta.anchor, atlas_cols: P.meta.atlas_cols }, null, 1));
});
writePages(L, "legs", false);
writeFileSync(`${OUT_DIR}/legs.json`, JSON.stringify(L.meta, null, 1));
writePages(U, "upper", false);
writeFileSync(`${OUT_DIR}/upper.json`, JSON.stringify(U.meta, null, 1));
writePages(G, "upper_glow", true);
writePages(AW, "upper_awaken", true);
writePages(WB, "upper_wpn", true);
writePages(W4, "upper_wpn4", true);
// the mask is data, never drawn as it is: every page's sidecar says so for tools/pixel_lint.py (listed for GG in the A1 report)
for (const [P, nm] of [[WB, "upper_wpn"], [W4, "upper_wpn4"]]) for (let pg = 0; pg < P.pngs.length; pg++) {
  const file = `${OUT_DIR}/${pg === 0 ? nm : nm + "_" + pg}.json`;
  const side = JSON.parse(readFileSync(file, "utf8"));
  side.exempt = "pixel-ok: weapon colour-class data mask (R = class x 16 + 8), read by hero_weapon_tier.gdshader, never drawn as it is";
  writeFileSync(file, JSON.stringify(side, null, 1));
}
for (let pg = 0; pg < AW.pngs.length; pg++) {
  const file = `${OUT_DIR}/${pg === 0 ? "upper_awaken" : "upper_awaken_" + pg}.json`;
  const side = JSON.parse(readFileSync(file, "utf8"));
  side.exempt = "pixel-ok: awakening data mask (R = whitening rank, G = tone, B = eye / vein / rim flag), read by hero_awaken_rig.gdshader, never drawn as it is";
  writeFileSync(file, JSON.stringify(side, null, 1));
}

// ---- --preview: each drawing as legs | upper | composite (upper placed by the hip offset), x4 (a check picture, not a proof)
if (process.argv.includes("--preview")) {
  const k = 4, cw = 56, ch = 64, fx = 26, fy = 56, n = upperLoco, W = 3 * cw * k, Hh = n * ch * k;
  const data = new Uint8ClampedArray(W * Hh * 4);
  for (let i = 0; i < W * Hh; i++) data.set([36, 32, 52, 255], i * 4);
  const put = (X, Y, c) => { for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) { const xx = X * k + a, yy = Y * k + b; if (xx >= 0 && yy >= 0 && xx < W && yy < Hh) data.set([c & 255, (c >>> 8) & 255, (c >>> 16) & 255, 255], (yy * W + xx) * 4); } };
  const draw = (r, cx, cy, dx = 0, dy = 0) => { if (r) for (let i = 0; i < r.n; i++) put(cx + fx + r.xs[i] + dx, cy + fy + r.ys[i] + dy, r.color[i]); };
  for (let q = 0; q < n; q++) {
    const cy = q * ch;
    for (let x = 0; x < 3 * cw; x++) put(x, cy + fy + 1, 0xff66414a);
    draw(legs[q].r, 0, cy);
    draw(upper[q].r, cw, cy);
    const dx = Math.round(legs[q].hip[0] - upper[q].hip[0]), dy = Math.round(legs[q].hip[1] - upper[q].hip[1]);
    draw(legs[q].r, 2 * cw, cy);
    draw(upper[q].r, 2 * cw, cy, dx, dy);
  }
  mkdirSync(dirname(PREVIEW), { recursive: true });
  writeFileSync(PREVIEW, encodePNG(W, Hh, data));
}
console.log("wrote", OUT_DIR);
