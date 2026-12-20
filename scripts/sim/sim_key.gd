extends RefCounted
## What the simulator calls a domino: its kind AND its level, "Slash|1", "Slash|2", "Slash|0" (downgraded). The levels of a kind
## are different dominoes with different effects, so they are measured one by one. The text shown to people is "Slash", "Slash+",
## "Slash++", "Slash-" (the same tags as Domino.level_tag()).


static func of(d) -> String:
	return "%s|%d" % [d.data.title, d.level()]


static func title(key: String) -> String:
	var i := key.rfind("|")
	return key.substr(0, i) if i >= 0 else key


static func level(key: String) -> int:
	var i := key.rfind("|")
	return int(key.substr(i + 1)) if i >= 0 else 1


## "Slash+" for the key "Slash|2".
static func label(key: String) -> String:
	var lv := level(key)
	if lv == 0:
		return title(key) + "-"
	return title(key) + "+".repeat(maxi(0, lv - 1))
