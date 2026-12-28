extends RefCounted
## Adds or removes one category of a domino in data/dominoes.json. The other entries stay as they are. Like the domino editor, saving only works when the game runs from the Godot editor.

const DominoSchema = preload("res://scripts/domino_schema.gd")

## Categories saved since the game started, by name. The catalogue in memory is still the old one, so the domino editor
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
		return {"error": "Saving into dominoes.json only works when the game runs from the Godot editor."}
	var rows := DominoSchema.load_rows(path)
	var at := DominoSchema.find_row(rows, name)
	if at < 0:
		return {"error": "Could not find \"%s\" in dominoes.json." % name}
	var row: Dictionary = rows[at]
	var before: Array = row.get("categories", [])
	if not row.has("categories") and attack:
		# no list yet: the attack is contact unless the row says otherwise
		before = ["non-contact" if row.get("contact") is bool and not row.contact else "contact"]
	var result := change(before, category, on, attack)
	if result.has("error"):
		return result
	if row.has("categories"):
		row["categories"] = result.categories
	else:
		# right after the name, where a row written by hand has it
		var out := {}
		for k in row:
			out[k] = row[k]
			if k == "name":
				out["categories"] = result.categories
		rows[at] = out
	var problem := DominoSchema.write_rows(rows, path)
	if problem != "":
		return {"error": problem}
	if path == DominoSchema.CATALOGUE_FILE:
		saved[name] = result.categories
	return result
