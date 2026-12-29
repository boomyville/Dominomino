extends "res://tests/harness.gd"
## Every domino name written anywhere else (enemy pools, weapons and artifacts, starter decks, boons, events) must be a domino
## in data/dominoes.json. A misspelt or renamed domino fails here instead of in the middle of a run.
##   godot --headless -s tests/test_names.gd
## The test dominoes of the harness are NOT installed: only the real catalogue counts.

const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Characters = preload("res://scripts/characters.gd")
const Boons = preload("res://scripts/boons.gd")
const FxGallery = preload("res://scripts/fx_gallery.gd")

## Names written in the code itself. Each pattern's first group is the name.
const IN_CODE := [
	"make_named\\(\"([^\"]+)\"",
	"index_of\\(\"([^\"]+)\"",
	"_gift\\(g, \"([^\"]+)\"",
	"_can_use\\(g, \"([^\"]+)\"",
	"\"give_domino\", \"what\": \"([^\"]+)\"",
]


func _initialize() -> void:
	test_enemies()
	test_gear()
	test_heroes()
	test_boons()
	test_events()
	test_catalogue()
	test_code()
	test_effect_animations()
	finish()


func known(title: String, where: String) -> void:
	expect(Dominoes.has_name(title), "%s: there is a domino called \"%s\"" % [where, title])


## The file itself: the game leaves a broken enemy out, so its list would hide the mistake.
func test_enemies() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	for id in file:
		for row in file[id].get("pool", []):
			known(str(row[0]), "enemies.json " + id)


func test_gear() -> void:
	for row in Relics.TABLE + Relics.WEAPONS:
		for add in row.get("adds", []):
			known(str(add.t), str(row.n))


func test_heroes() -> void:
	for id in Characters.LIST:
		for title in Characters.hero(id).deck_names():
			known(str(title), "starter deck of " + id)


## The file itself, as for the enemies: the slots of every option, variants included.
func test_events() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/events.json"))
	for id in file:
		for o in file[id].options.values():
			for v in o.get("variants", [o]):
				for slot in v.slots:
					if slot.k in ["gift", "give_domino"]:
						known(str(slot.what), "events.json " + id)


func test_boons() -> void:
	for b in Boons.LIST:
		var slot: Dictionary = b.get("slot", {})
		if slot.get("k", "") == "give_domino":
			known(str(slot.what), "boon " + str(b.id))


## Dominoes that hand out another domino ("add_to_hand"), on every level.
func test_catalogue() -> void:
	for row in Dominoes.TY:
		var levels: Array = [row.fx]
		for patch in row.get("levels", {}).values():
			levels.append(patch.get("fx", []))
		for fx in levels:
			for e in fx:
				if e.has("d"):
					known(str(e.d), "effect of " + str(row.n))


## The effect animations the sequences play must be files of scenes/fx, with the same capitals (Windows forgives, exports do not).
func test_effect_animations() -> void:
	var files := FxGallery.effects()
	var used := FxGallery.usage_of(Dominoes.CATALOGUE)
	for fx in used:
		expect(files.has(fx), "%s plays an effect there is a file for: scenes/fx/%s.tres" % [", ".join(PackedStringArray(used[fx])), fx])


func test_code() -> void:
	var found := 0
	for pattern in IN_CODE:
		var re := RegEx.create_from_string(pattern)
		for path in scripts("res://scripts"):
			for m in re.search_all(FileAccess.get_file_as_string(path)):
				found += 1
				known(m.get_string(1), path.get_file())
	expect(found >= 2, "the search of the code still finds the names written there (%d)" % found)


func scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(scripts(dir + "/" + sub))
	return out
