// CALAMITY ADDITION (Night 02 B4): the second half of arcane/time-stop for the moment time runs again (see _time_stop_part.js).
import { metaFor, make } from "./_time_stop_part.js";
export const meta = metaFor("out");
export function create(o) { return make(o, "out"); }
