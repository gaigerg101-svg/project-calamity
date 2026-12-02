#!/usr/bin/env python3
"""Run 22 lead: adds the TRIALS title entry and `walkthrough.py --start=trials` once lane C's rooms/trials/ is in main.
Idempotent: run it once after the merge (it refuses if rooms/trials/trials.gd is missing or the patch is already in).
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def sub(p: Path, a: str, b: str) -> None:
    s = p.read_text(encoding="utf-8")
    if a not in s:
        raise SystemExit(f"anchor not found in {p.name}: {a[:70]!r}")
    p.write_text(s.replace(a, b, 1), encoding="utf-8", newline="")


def main() -> int:
    if not (ROOT / "rooms/trials/trials.gd").exists():
        print("rooms/trials/trials.gd missing: merge lane C first")
        return 1
    title = ROOT / "rooms/showcase/title.gd"
    if "TRIALS" in title.read_text(encoding="utf-8"):
        print("already patched")
        return 0
    # ---- the title: a third entry (names only); TRIALS goes straight in (no controls card: the room's own hint line names the keys)
    sub(title, 'const ENTRIES: Array[String] = ["BEGIN", "OPENING"]',
        '## Run 22 lead: TRIALS = the replayable combat run (rooms/trials/, lane C), behind F2 WORLD > THE TRIALS (Trials.enabled()).\n'
        'const ENTRIES: Array[String] = ["BEGIN", "OPENING", "TRIALS"]')
    sub(title, "const ENTRY_Y: int = 252", "const ENTRY_Y: int = 244  ## Run 22: three entries now, the last one clear of PRESS ANY KEY (y 300)")
    sub(title, "const ENTRY_GAP: int = 18", "const ENTRY_GAP: int = 16")
    sub(title, '''	if card == &"title":
		chosen = ENTRIES[clampi(entry, 0, ENTRIES.size() - 1)]
		card = &"controls"''', '''	if card == &"title":
		chosen = ENTRIES[clampi(entry, 0, ENTRIES.size() - 1)]
		if chosen == "TRIALS" and not start_handler.is_valid() and is_inside_tree():  # Run 22: straight into the first room
			card = &"go"
			card_f = 0
			started = true
			Showcase.abandon_begin()
			Trials.start(get_tree())
			return true
		card = &"controls"''')

    # ---- the walkthrough bot
    gd = ROOT / "tools/bots/walkthrough.gd"
    sub(gd, '''	elif scene != null and scene.scene_file_path.ends_with("landing.tscn"):
		_play_landing(scene)''', '''	elif scene != null and scene.scene_file_path.ends_with("landing.tscn"):
		_play_landing(scene)
	elif scene is TrialsRoom:
		_play_trials(scene as TrialsRoom)
	elif scene is TrialsResults and t - ctx_since == 150:
		(scene as TrialsResults).dismiss()  # a player reads the card for 2.5 s, then presses a key''')
    sub(gd, '''	if Showcase.runs_finished > _runs0 and not _done:''', '''	if start_at == "trials" and Trials.runs_finished > _trials0 and not _done:  # Run 22: the Trials run is back at the title
		_note("the TRIALS run is back at the title: %s" % str(Trials.stats))
		_finish()
		return
	if Showcase.runs_finished > _runs0 and not _done:''')
    sub(gd, '''	_runs0 = Showcase.runs_finished
''', '''	_runs0 = Showcase.runs_finished
	_trials0 = Trials.runs_finished
''')
    sub(gd, '''var start_at: String = "title"''', '''var _trials0: int = 0  ## Run 22: Trials.runs_finished when the walk began
var start_at: String = "title"''')
    sub(gd, '''	if scene is ShowcaseTitle:
		_key_f += 1''', '''	if scene is ShowcaseTitle and start_at == "trials" and _key_f == 0:
		(scene as ShowcaseTitle).entry = ShowcaseTitle.ENTRIES.find("TRIALS")  # Run 22: the bot picks TRIALS (up / down does this for a player)
	if scene is ShowcaseTitle:
		_key_f += 1''')
    sub(gd, '''	return scene.scene_file_path.get_file().get_basename()


func _cutscene() -> bool:''', '''	if scene is TrialsRoom:
		var tr: TrialsRoom = scene as TrialsRoom
		return "trials:room%d%s" % [tr.room_i + 1, ":open" if tr.exit_open else ""]
	if scene is TrialsResults:
		return "trials:results"
	return scene.scene_file_path.get_file().get_basename()


func _cutscene() -> bool:''')
    sub(gd, '''or ctx.ends_with(":offer") or not h.input.enabled''', '''or ctx.ends_with(":offer") or ctx == "trials:results" or (ctx.begins_with("trials:room") and t - ctx_since < 90) or not h.input.enabled''')
    sub(gd, '''func _play_finale(r: FinaleRoom) -> void:''', '''## Run 22: the Trials: fight the nearest foe like the landing room; when the way on is open, walk to it (the shrine is passed by).
func _play_trials(room: TrialsRoom) -> void:
	if room.exit_open and Trials.enemies_left() == 0:
		var h: Hero = _hero()
		if h == null:
			return
		var ex: float = float(room.rd.get("exit_x", room.room_w - 44.0)) + 12.0
		_walk(1 if ex > h.global_position.x else -1)
		if absf(h.global_position.x - _land_x) < 1.0:
			_land_stall += 1
		else:
			_land_stall = 0
		_land_x = h.global_position.x
		if _land_stall > 20 and _land_stall % 20 == 1:
			_want[&"jump"] = true
		return
	_play_landing(room)


func _play_finale(r: FinaleRoom) -> void:''')

    py = ROOT / "tools/bots/walkthrough.py"
    sub(py, '''    out = base / "opening" if args.get("start") == "opening" else base''',
        '''    out = base / "opening" if args.get("start") == "opening" else (base / "trials" if args.get("start") == "trials" else base)''')
    sub(py, '''    if out == base and args.get("opening", "1") == "1":''', '''    if out == base and args.get("opening", "1") == "1" and args.get("start", "title") == "title":''')
    print("patched title.gd, walkthrough.gd, walkthrough.py")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
