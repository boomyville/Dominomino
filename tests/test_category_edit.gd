extends "res://tests/harness.gd"
## Ticking a category in the Library. Run:
##   godot --headless -s tests/test_category_edit.gd

const Game = preload("res://scripts/game.gd")
const CategoryEdit = preload("res://scripts/category_edit.gd")
const LibraryScene = preload("res://scenes/library_window.tscn")

const COPY := "user://dominoes_copy.json"


func changed_lines(a: String, b: String) -> Array:
	var x := a.split("\n")
	var y := b.split("\n")
	var out := [x.size() - y.size()]
	for i in mini(x.size(), y.size()):
		if x[i] != y[i]:
			out.append(y[i].strip_edges())
	return out


func _initialize() -> void:
	expect(CategoryEdit.change(["sword"], "melee", true, false).categories == ["melee"] and CategoryEdit.change(["melee"], "sword", true, false).categories == ["sword"], "a parent and its sub-category are never both ticked")
	var original := FileAccess.get_file_as_string("res://data/dominoes.json")
	FileAccess.open(COPY, FileAccess.WRITE).store_string(original)
	var w = LibraryScene.instantiate()
	root.add_child(w)
	await process_frame
	w.file = COPY
	w.open(Game.new())
	w.set_columns_mode(true)
	await process_frame
	await process_frame
	var r: Dictionary = w._rows.filter(func(x): return x.name == "Accumulate")[0]

	w.ask_edit(r, "c:aggressive")
	expect(w.dialog.visible and w.dialog.dialog_text.begins_with("Add"), "asks first")
	expect(FileAccess.get_file_as_string(COPY) == original, "nothing written before Yes")
	w.dialog.hide()
	w._confirmed()
	var now := FileAccess.get_file_as_string(COPY)
	var diff := changed_lines(original, now)
	expect(diff.size() == 2 and diff[0] == 0 and diff[1].contains("\"aggressive\""), "one line changed: %s" % str(diff))
	expect(w.has_column(r, "c:aggressive"), "ticked at once")

	w.ask_edit(r, "c:aggressive")
	w.dialog.hide()
	w._confirmed()
	expect(FileAccess.get_file_as_string(COPY) == original, "removing it gives the old file back")

	expect(CategoryEdit.change(["contact"], "contact", false, true).categories == ["non-contact"], "attack keeps one of the pair")
	expect(CategoryEdit.change([], "contact", true, false).has("error"), "a skill is neither")

	# a box click in the real window opens the question
	w.sort_by_column("")
	var cells = r.cells
	var at: Vector2 = cells.get_global_transform() * Vector2(w.COLUMN / 2.0, cells.size.y / 2.0)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	expect(w.dialog.visible, "clicking a box asks")
	w.dialog.hide()

	DirAccess.remove_absolute(COPY)
	finish()
