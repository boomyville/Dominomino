extends RefCounted
## ONE way to ask the player to choose: dominoes, weapons, artifacts, reward cards, in a battle, in an event, at the start of a run.
## Everything builds a SPEC and calls ui.choose(spec), which answers with an Array of the indexes chosen ([] = none / Skip):
##   title, sub   the words of the window
##   items        what to choose from (dominoes, weapons, artifacts, or the cards of a reward: {"text": ...})
##   min, max     how many may be chosen. max 1: the click is the choice (no Choose button). max 2 or more: a click ticks a
##                card (or row), and the Choose button confirms. min 0 adds a Skip button (take none).
##   skip         the Skip button's text (max 1: the button shows only when this is not empty; more: "Skip" by default)
##   change       "upgrade" / "downgrade" / "uptick": a domino about to change shows the card now and after
##   verb         the Choose button's word when several are ticked ("Discard (1/3)")
##   window       "pick" (default) or "reward" (the window of the reward cards)
##   kind         what the choice is for, the kind of the reward slot that asked ("domino", "upgrade_pick", "remove_pick" ...), or ""
##                (the simulator, scripts/sim/, needs it: a human reads the title, a program should not have to)
## The real UI is hud.choose, the headless one null_ui.choose (tests queue answers in ui.picks), the solver's silent_ui.choose.
## ui.pick / pick_many / pick_change / reward still exist and call this.


static func spec(title: String, sub: String, items: Array, min_n: int = 1, max_n: int = 1, skip: String = "", change: String = "", verb: String = "", window: String = "pick", kind: String = "") -> Dictionary:
	return {"title": title, "sub": sub, "items": items, "min": min_n, "max": max_n, "skip": skip, "change": change, "verb": verb, "window": window, "kind": kind}


## Choose one. Returns its index, or -1 for Skip (a Skip button only when skip is not empty).
static func single(ui, title: String, sub: String, items: Array, skip: String = "", change: String = "", window: String = "pick", kind: String = "") -> int:
	var r: Array = await ui.choose(spec(title, sub, items, 0 if skip != "" else 1, 1, skip, change, "", window, kind))
	return first(r)


## Choose between min_n and max_n. Returns the indexes in the order they were ticked ([] = none).
static func many(ui, title: String, sub: String, items: Array, min_n: int, max_n: int, change: String = "", verb: String = "", skip: String = "", kind: String = "") -> Array:
	var r: Array = await ui.choose(spec(title, sub, items, min_n, max_n, skip, change, verb, "pick", kind))
	return r


## The index of a one-choice answer, -1 for none.
static func first(r: Array) -> int:
	return int(r[0]) if not r.is_empty() else -1


## The items an answer chose, in order (an index that is not in items, or ticked twice, is left out).
static func items_at(items: Array, picks: Array) -> Array:
	var out := []
	var seen := []
	for i in picks:
		var k := int(i)
		if k >= 0 and k < items.size() and not seen.has(k):
			seen.append(k)
			out.append(items[k])
	return out
