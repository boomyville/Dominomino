extends HBoxContainer
## The Library's Enemies tab: every enemy of enemies.gd, its numbers, gear, dominoes, behaviour and your record with it.

const Enemies = preload("res://scripts/enemies.gd")
const Behaviours = preload("res://scripts/enemy_behaviours.gd")
const Foe = preload("res://scripts/foe.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Library = preload("res://scripts/library.gd")
const STILL := "res://images/battler_sprites/enemy_still.png"

var names: VBoxContainer
var picture: TextureRect
var details: Label
var shown_id := ""
var _game = null


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	names = VBoxContainer.new()
	names.custom_minimum_size = Vector2(250, 0)
	add_child(names)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	picture = TextureRect.new()
	picture.custom_minimum_size = Vector2(0, 120)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(picture)
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(details)


func open(game) -> void:
	_game = game
	for c in names.get_children():
		names.remove_child(c)
		c.queue_free()
	for id in Enemies.LIST:
		var b := Button.new()
		b.text = str(Enemies.LIST[id].name)
		b.clip_text = true
		b.pressed.connect(show_enemy.bind(id))
		names.add_child(b)
	show_enemy(Enemies.LIST.keys()[0])


func show_enemy(id: String) -> void:
	shown_id = id
	picture.texture = load(STILL) if ResourceLoader.exists(STILL) else null
	details.text = describe(_game, id)


static func describe(game, id: String) -> String:
	var def: Dictionary = Enemies.by_id(id)
	var real: bool = def.has("energy")
	var out := PackedStringArray([str(def.name), "Acts %d to %d" % [def.acts[0], def.acts[1]], ""])
	var spread := Foe.HP_SPREAD
	out.append("HP: starts at %d, max %d (each fight up to %d%% more or less)" % [def.hp, def.max_hp, roundi(spread * 100)])
	out.append("Lives: %d" % def.get("lives", 1))
	if real:
		out.append("Energy: %d    Plays per turn: %d" % [def.energy, def.plays])
	else:
		out.append("Plays per turn: %d" % def.plays)
	out.append("Opening draw: %d    Draw per turn: %d    Hand size: %d" % [def.opening, def.draw, def.hand])
	var record := Library.enemy_record(id)
	out.append("")
	out.append("You killed it: %d    It killed you: %d" % [record.killed, record.killed_by])

	out.append("")
	out.append("EQUIPMENT")
	var added := []
	for rid in def.get("relics", []):
		var r = Relics.by_id(rid)
		out.append("%s: %s" % [r.title, r.plain_text()])
		for row in r.adds:
			added.append([row.t, r.level, 1, "from " + r.title])
	for g in def.get("gear", []):
		out.append("%s: +%d attack, +%d block" % [g.name, g.get("atk", 0), g.get("blk", 0)])
	if not def.has("relics") and not def.has("gear"):
		out.append("None")

	out.append("")
	out.append("DOMINOES")
	for row in def.pool + added:
		var note: String = "  (%s)" % row[3] if row.size() > 3 else ""
		out.append("%dx %s%s" % [row[2], _domino_line(game, str(row[0]), int(row[1]), real), note])

	out.append("")
	out.append("BEHAVIOUR")
	if real:
		for pair in [["primary", "First"], ["secondary", "Then"]]:
			if def.has(pair[0]):
				var row: Dictionary = Behaviours.LIST[def[pair[0]]]
				out.append("%s: %s (%s)" % [pair[1], row.text, row.name])
		out.append("Otherwise: picks at random.")
		out.append("Plays defence first, then buffs, then attacks. Matches the board to save energy.")
	else:
		out.append("Plays the first dominoes in its hand.")
	if def.get("player_lives", false):
		out.append("A turn in which it plays nothing costs it a life.")
	return "\n".join(out)


static func _domino_line(game, dname: String, level: int, real: bool) -> String:
	if not real:
		var what: String = {"atk": "attack", "blk": "block", "lifeatk": "life attack", "discH": "discards your domino",
				"mill": "Garbage on your stack", "junk": "Garbage shuffled in", "poisonE": "Poison on you"}.get(Enemies.DOMINOES[dname].k, "")
		var v := Enemies.value_of(dname, level)
		return "%s: %s%s" % [dname, what, " %d" % v if v > 0 else ""]
	var uid_was: int = game.uid
	var d = game.make_domino(Dominoes.index_of(dname))
	game.uid = uid_was
	d.set_level(level)
	var parts := PackedStringArray()
	for e in d.data.effects:
		if e.value(e.size_for(d)) > 0:
			parts.append(e.text(game, e.size_for(d)))
	if d.data.ephemeral:
		parts.append("Ephemeral")
	return "%s (%s|%s): %s" % [d.display_name(), d.a, d.b, ", ".join(parts)]
