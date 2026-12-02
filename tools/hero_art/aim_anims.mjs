// Night 02 A4: the aimed drawings of the bow, the daggers and the Arcanum beam, from the pose tables data/anim/hero_{sagitta,umbra,arcanum_beam}.json. Node only.
//   import { loadAimed } from "./aim_anims.mjs";  const { AIMED, STANCES } = await loadAimed();
// Every table anim becomes 16 upper-body animations "<prefix><key>@00..15" (aim i = -90 + 12 i degrees, + up): each key pose is turned to the aim
// with hero_poses.aimed (both hands go round the near shoulder, the weapon axes turn with them), the head looks that way. `stance` is also made
// in the air ("aimba", hair lifted). Upper body only: the legs layer follows movement. Timing (ticks per drawing) comes from `hold` in the table;
// the AttackData lays the real frames over them.
import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
export const TABLES = [
  // file, name prefix of its moves, stance names (ground, air)
  { file: "hero_sagitta.json", prefix: "bow_", stance: ["aimb", "aimba"] },
  { file: "hero_umbra.json", prefix: "dag_", stance: ["aimd", "aimda"] },
  { file: "hero_arcanum_beam.json", prefix: "", stance: null },
  { file: "hero_ferrum_dash.json", prefix: "", stance: null, plain: true }, // not aimed: "dash_slash" (the sword's right click)
  { file: "hero_umbra_moves.json", prefix: "", stance: null, plain: true }, // Night 02 A5, not aimed: "dive_stab" and "dash_through" (the daggers' dive and dash-through)
];
const FIELDS = ["lean", "fx", "fy", "bx", "by", "hy", "hx", "hair", "coat", "hairX", "coatX", "sa", "sb", "two", "twist", "turn", "nocked", "pull", "armsFront"];

export async function loadAimed() {
  const PFX = `${ROOT}/tools/pixelfx`;
  const rig = await imp(`${PFX}/src/fx/calamity/hero_rig.js`);
  const H = await imp(`${PFX}/src/fx/calamity/hero_poses.js`);
  rig.setScale(H.SCALE);
  const AIMED = [], STANCES = [], PLAIN = [];
  /** A table row at aim 0 as a rig pose. */
  const base = (t, p) => {
    const q = { ...H.IDLE, lean: 0 };
    for (const k of FIELDS) if (p[k] !== undefined) q[k] = p[k];
    if (t.weapon) q.weapon = t.weapon;
    if (t.offWeapon) q.offWeapon = t.offWeapon;
    return q;
  };
  /** The pose turned to aim `deg` (+ up). */
  const turn = (q, deg, air) => {
    const a = (deg * Math.PI) / 180, o = H.aimed(q, deg);
    if (q.sb !== undefined) o.sb = q.sb - a;
    o.hy = (q.hy ?? 0) + Math.max(-3, Math.min(3, -deg / 25));
    if (air) { o.y = -1; o.hair = Math.max(o.hair ?? 0, 0.8); }
    return o;
  };
  for (const T of TABLES) {
    const t = JSON.parse(readFileSync(`${ROOT}/data/anim/${T.file}`, "utf8"));
    for (const [key, spec] of Object.entries(t.anims)) {
      const t2f = spec.hold.flatMap((n, i) => Array(n).fill(i));
      if (T.plain) {
        PLAIN.push({ name: key, poses: spec.poses.map((p) => base(t, p)), t2f, loop: false, labels: spec.poses.map((p) => p.label), table: T.file });
        continue;
      }
      if (key === "stance") {
        T.stance.forEach((nm, ai) => H.AIM_ANGLES.forEach((deg, i) => {
          STANCES.push({ name: `${nm}@${String(i).padStart(2, "0")}`, poses: spec.poses.map((p) => turn(base(t, p), deg, ai === 1)), t2f, loop: true, aim: i, table: T.file });
        }));
        continue;
      }
      const name = T.prefix + key;
      H.AIM_ANGLES.forEach((deg, i) => {
        const poses = spec.poses.map((p) => turn(base(t, p), deg, false));
        const contact = spec.poses.findIndex((p) => p.role === "contact");
        AIMED.push({ name: `${name}@${String(i).padStart(2, "0")}`, base: name, poses, t2f, loop: false, move: spec.move, key, aim: i, deg, table: T.file, labels: spec.poses.map((p) => p.label),
          contact: contact >= 0 ? t2f.indexOf(contact) : 0, fx: { angle_deg: -deg, offset: [0, 0] }, proj_angle_deg: -deg });
      });
    }
  }
  return { rig, H, AIMED, STANCES, PLAIN };
}
