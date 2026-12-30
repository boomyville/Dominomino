extends "res://tests/harness.gd"
## data/relics.json (artifacts and weapons): every row is good. Run:
##   godot --headless -s tests/test_relic_data.gd

const RelicSchema = preload("res://scripts/relics/relic_schema.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _initialize() -> void:
	var file := RelicSchema.load_file()
	expect(not file.artifacts.is_empty() and not file.weapons.is_empty(), "the file has artifacts and weapons")
	var wrong := []
	var ids := {}
	for list in ["artifacts", "weapons"]:
		for r in file[list]:
			for problem in RelicSchema.errors(r, list == "weapons"):
				wrong.append("%s: %s" % [r.get("name", "?"), problem])
			var relic = Relics.make(RelicSchema.to_row(r, list == "weapons"))
			if ids.has(relic.id):
				wrong.append("two are called %s" % relic.title)
			ids[relic.id] = true
			if Relics.by_id(relic.id) == null:
				wrong.append("%s is not found by its id" % relic.title)
	expect(wrong.is_empty(), "every artifact and weapon of relics.json is good: %s" % str(wrong))
	expect(Relics.build().size() == file.artifacts.size() and Relics.build_weapons().size() == file.weapons.size(),
			"the game has every one of them")
	var bad := {"name": "Bad", "rarity": "epic", "when": "never", "action": "nothing", "colour": 1, "text": "x"}
	expect(RelicSchema.errors(bad, false).size() == 4, "mistakes in an artifact are found: %s" % str(RelicSchema.errors(bad, false)))
	var sword := {"name": "Bad", "rarity": "rare", "text": "x", "adds": [{"domino": "No Such", "copies": 0, "when": "battle", "where": "stack"}]}
	expect(RelicSchema.errors(sword, true).size() == 2, "and in a weapon")
	finish()
