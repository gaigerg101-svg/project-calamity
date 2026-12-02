class_name R49Utility
extends RefCounted
## Run 49 lane F: utility scoring for the den brain: every move scored at once by how much what the boss perceives favours it, the answers multiplied (one 0
## vetoes the move; the others grade it), plus the moveset check that refuses a move whose tell is under the floor.
##
## Ported from boscocp/game-ai-kit (https://github.com/boscocp/game-ai-kit): `godot/addons/ai_utility/action_choice.gd` (ActionChoice: Consideration / Action /
## Choice, `answer`, `answers_of`, `choose`) and, for the floor check, `godot/game3d/bossfight/boss_table.gd` (a table that refuses an attack shown for less than a
## minimum telegraph) and `boss_brain.gd` (a move used three times in a row scores zero; "since last used" is a consideration).
## Copyright 2026 Adalberto Pereira. Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the
## License. You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0 (also docs/LICENSES.md). Unless required by applicable law or agreed
## to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
## The upstream NOTICE file asks for the credit "AI routines: game-ai-kit by Adalberto Pereira" (docs/LICENSES.md, CREDITS.md). Only code was read, none of its art.
##
## CHANGED by Project Calamity (Run 49, 25 Nov 2026): the three nested classes keep upstream's names and fields; `choose` takes ONE percepts Dictionary PER ACTION
## (an array of the same length: each of Rimefang's moves has its own distance-to-its-band, its own cooldown, its own terrain) instead of one shared dictionary,
## and keeps the answers per action in `Choice`; `pick_weighted` (a seeded weighted draw over the scores, so the same spot does not give the same move twice: the
## highest score alone would be a pattern a person learns in two tries) is new, as are `refused_moves` (the tell-floor check, in ticks) and the data check
## `why_not_actions` is dropped (the considerations are written in code, not read from a JSON file).

const LINEAR: String = "linear"
const STEP: String = "step"


class Consideration:
	extends RefCounted
	var percept: String = ""
	var curve: String = LINEAR
	## LINEAR: slope times the percept, plus intercept, clamped to [0, 1].
	var slope: float = 1.0
	var intercept: float = 0.0
	## STEP: `above` from `at` up, `below` under it.
	var at: float = 0.5
	var below: float = 0.0
	var above: float = 1.0


class Action:
	extends RefCounted
	var name: String = ""
	var weight: float = 1.0
	var considerations: Array[Consideration] = []


class Choice:
	extends RefCounted
	var scores: PackedFloat64Array = PackedFloat64Array()
	var answers: Array[PackedFloat64Array] = []
	var chosen: int = -1  ## the highest score, the first of equals; -1 when none scored above zero


static func step(percept: String, at: float = 0.5, below: float = 0.0, above: float = 1.0) -> Consideration:
	var c: Consideration = Consideration.new()
	c.percept = percept
	c.curve = STEP
	c.at = at
	c.below = below
	c.above = above
	return c


static func linear(percept: String, slope: float, intercept: float) -> Consideration:
	var c: Consideration = Consideration.new()
	c.percept = percept
	c.curve = LINEAR
	c.slope = slope
	c.intercept = intercept
	return c


## How much `consideration` favours its action, given `percepts` (name -> number); a percept not given is 0.
static func answer(consideration: Consideration, percepts: Dictionary) -> float:
	var value: float = float(percepts.get(consideration.percept, 0.0))
	if consideration.curve == STEP:
		return consideration.above if value >= consideration.at else consideration.below
	return clampf(consideration.slope * value + consideration.intercept, 0.0, 1.0)


static func answers_of(action: Action, percepts: Dictionary) -> PackedFloat64Array:
	var found: PackedFloat64Array = PackedFloat64Array()
	for consideration: Consideration in action.considerations:
		found.append(answer(consideration, percepts))
	return found


## Every action scored (its weight times its answers; `percepts[i]` is action i's) and the highest taken, the first of equal scores; none above zero = nothing.
static func choose(actions: Array[Action], percepts: Array[Dictionary]) -> Choice:
	var choice: Choice = Choice.new()
	var best: float = 0.0
	for index: int in actions.size():
		var answers: PackedFloat64Array = answers_of(actions[index], percepts[index] if index < percepts.size() else {})
		var score: float = actions[index].weight
		for value: float in answers:
			score *= value
		choice.answers.append(answers)
		choice.scores.append(score)
		if score > best:
			best = score
			choice.chosen = index
	return choice


## A draw over the scores (index), weighted by score; -1 when none scored above zero.
static func pick_weighted(choice: Choice, rng: RandomNumberGenerator) -> int:
	var total: float = 0.0
	for s: float in choice.scores:
		total += maxf(0.0, s)
	if total <= 0.0:
		return -1
	var r: float = rng.randf() * total
	var last: int = -1
	for i: int in choice.scores.size():
		var s2: float = maxf(0.0, choice.scores[i])
		if s2 <= 0.0:
			continue
		last = i
		r -= s2
		if r <= 0.0:
			return i
	return last


## The moveset check (upstream's table refuses an attack shown for less than the minimum): ids of the attacks whose tell is under the floors, in ticks.
## `tell` is [first meeting, learned]; floors = {tell_first, tell_learned}.
static func refused_moves(moves: Dictionary, floors: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	var first_min: int = int(floors.get("tell_first", 30))
	var learned_min: int = int(floors.get("tell_learned", 14))
	for k: Variant in moves.keys():
		var m: Dictionary = moves[k] as Dictionary
		if not bool(m.get("attack", true)):
			continue
		var t: Array = m.get("tell", [30, 14]) as Array
		var a: int = int(t[0])
		var b: int = int(t[1]) if t.size() > 1 else a
		if a < first_min or b < learned_min:
			out.append(StringName(String(k)))
	return out
