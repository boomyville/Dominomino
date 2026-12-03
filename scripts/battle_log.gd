extends RefCounted
## The battle log: what happened in a run, turn by turn, in words. Game.say() adds an entry
## {b: battle number, t: turn, who: "p" (you) / "c" (the enemy) / "" (the game), text}. The newest line shows at the top of
## the screen for a moment (hud.gd), the Settings window opens the whole list (battle_log_window.gd), and a save keeps it.

const MAX := 3000                  # the oldest entries are dropped past this
const PLAYER_COLOR := "#8fd3ff"
const ENEMY_COLOR := "#ff9a8f"
const GAME_COLOR := "#c8c8d0"


## One entry as a line of bbcode: the turn, then the text in the colour of who did it.
static func line(e: Dictionary) -> String:
	var col := PLAYER_COLOR if e.who == "p" else (ENEMY_COLOR if e.who == "c" else GAME_COLOR)
	return "[color=#808894]T%d[/color]  [color=%s]%s[/color]" % [e.t, col, e.text.replace("[", "[lb]")]


## The entries of one battle (battle 0 = all of them), oldest first.
static func entries(log: Array, battle: int) -> Array:
	return log.filter(func(e): return battle == 0 or e.b == battle)


## The log as bbcode. With every battle a heading starts each one.
static func bbcode(log: Array, battle: int) -> String:
	var out := ""
	var last := -1
	for e in entries(log, battle):
		if battle == 0 and e.b != last:
			out += "%s[b]Battle %d[/b]\n" % ["" if last == -1 else "\n", e.b]
			last = e.b
		out += line(e) + "\n"
	return out


## Entries read from a save: only well-formed ones are kept (the log never stops a save from loading).
static func clean(raw) -> Array:
	var out := []
	if not (raw is Array):
		return out
	for e in raw:
		if e is Dictionary and e.has_all(["b", "t", "who", "text"]) and typeof(e.b) == TYPE_INT and typeof(e.t) == TYPE_INT \
				and e.who is String and e.text is String:
			out.append({"b": e.b, "t": e.t, "who": e.who, "text": e.text})
	return out.slice(maxi(0, out.size() - MAX))
