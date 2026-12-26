extends RefCounted
## Adds or removes one category of a domino in dominoes.gd. Only that entry's "categories" line is rewritten, so the rest of the
## file (comments, layout) stays as it is. Like the domino editor, saving only works when the game runs from the Godot editor.

const DominoSchema = preload("res://scripts/domino_schema.gd")

## Categories saved since the game started, by name. The script constant in memory is still the old one, so the domino editor
## takes these (or its next Save would undo the change).
static var saved := {}


## The categories after the change: {"categories": [...]} or {"error": "..."}. An attack is always exactly one of contact /
## non-contact, so taking one away gives it the other; a skill is neither.
static func change(categories: Array, category: String, on: bool, attack: bool) -> Dictionary:
	var out := categories.duplicate()
	var pair := ["contact", "non-contact"]
	if pair.has(category):
		if not attack:
			return {"error": "Only attacks are contact or non-contact."}
		var other: String = pair[1 - pair.find(category)]
		out.erase(category)
		out.erase(other)
		out.push_front(category if on else other)
	elif on and not out.has(category):
		for parent in DominoSchema.SUB_CATEGORIES:      # a sword domino is already melee: never both
			if parent == category:
				for c in DominoSchema.SUB_CATEGORIES[parent]:
					out.erase(c)
			elif DominoSchema.SUB_CATEGORIES[parent].has(category):
				out.erase(parent)
		out.append(category)
	elif not on:
		out.erase(category)
	return {"categories": out}


## Write the change into the file. {"categories": [...]} (what the entry has now) or {"error": "..."}.
static func save(name: String, category: String, on: bool, attack: bool, path: String = DominoSchema.CATALOGUE_FILE) -> Dictionary:
	if not OS.has_feature("editor"):
		return {"error": "Saving into dominoes.gd only works when the game runs from the Godot editor."}
	var source := FileAccess.get_file_as_string(path)
	var at := source.find("\t{\n\t\t\"name\": %s,\n" % DominoSchema.literal(name))
	var end := source.find("\n\t},", at) if at >= 0 else -1
	if end < 0:
		return {"error": "Could not find \"%s\" in dominoes.gd. Edit it by hand." % name}
	var entry := source.substr(at, end - at)
	var re := RegEx.new()
	re.compile("\\n\\t\\t\"categories\": (\\[[^\\]]*\\]),")
	var found := re.search(entry)
	var before: Array = []
	if found != null:
		before = JSON.parse_string(found.get_string(1).replace(", ]", "]"))
	elif attack:
		# no list yet: the attack is contact unless the row says otherwise
		before = ["non-contact" if entry.contains("\"contact\": false") else "contact"]
	var result := change(before, category, on, attack)
	if result.has("error"):
		return result
	var line: String = "\n\t\t\"categories\": %s," % DominoSchema.literal(result.categories)
	if found != null:
		entry = entry.substr(0, found.get_start()) + line + entry.substr(found.get_end())
	else:
		var name_end := entry.find("\n", entry.find("\"name\""))
		entry = entry.substr(0, name_end) + line + entry.substr(name_end)
	var out := source.substr(0, at) + entry + source.substr(end)
	var check := GDScript.new()
	check.source_code = out
	if check.reload() != OK:
		return {"error": "The change would break dominoes.gd, so nothing was written."}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"error": "Could not write " + path}
	f.store_string(out)
	f.close()
	if path == DominoSchema.CATALOGUE_FILE:
		saved[name] = result.categories
	return result
