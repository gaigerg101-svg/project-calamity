# The wider Chamber: an unfinished head start (Run 14, lane A)
GG, 11 Nov, after playing: "the room for the Desire fight is WAY too small!" The Chamber is 368 px wide. Lane A started widening it to 592 px at 11:40 and did not finish. **None of this is in the game.**

- `wide.py`: the art and dressing changes (tiles, wall, props and floor art, dressing offsets).
- `wide2.py`: the room changes (the breach position, her bounds and start position).

Both were written to be run from the root of a lane worktree at commit `7fbf6647` (branch `r14a`; branch `r14a-wide` points at the same commit). They are patch scripts, untested here: read them before running.

**Where it stood when it stopped**
- The broken-frame bake crashed: the hole clips past the image edge.
- The one still looked at was wrong: old 368 px art sitting in the new room.
- No `r14_a`, `r13a_finale` or Chamber bot run was done on it.

**Known gaps even once it bakes**
- The ceiling is not raised.
- `near_px` and her teleport and pillar spots are not rescaled.
- The floor mirror in `finale_light.gd` still spans the old 360 px.
- Lane B's T1 and T2 read positions from the room and from her, so they should follow, but were never run in the wider room.

**Why the working copy is gone:** the lead removed the lane's worktree with `git worktree remove --force` at 11:47, believing the builder had finished. It had not, and the uncommitted work went with it. Rule for the next run: never remove a worktree until its builder's final report is in and `git status` there is clean.
