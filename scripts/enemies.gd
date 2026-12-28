extends RefCounted
## The custom enemies, read from data/enemies.json. To add one, copy an entry there and give it a new id: every battle
## picks one of the enemies whose "acts" include the current act (an act with none uses the plain random Hare of foe.gd).
##
## An enemy plays real dominoes (dominoes.json): "opening" are drawn when the battle starts, "draw" more every turn (up to
## "hand"), and it plans at most "plays" of them that fit in its "energy", matching the board like you do. They are
## played in this order: defence, then buffs, then attacks, then those that draw or pick.
## "acts": [first, last]. "hp" (starting) and "max_hp": used as written, then varied a little each fight (Foe.HP_SPREAD).
## "player_lives": its "lives" work like yours: a turn in which it plays nothing costs one, and at 0 HP or 0 lives it is
## dead. "pool": [domino name, upgrade level, copies]. "relics": artifact and weapon ids of relics/relics.gd.
## "primary" and "secondary" (may be left out): see enemy_behaviours.gd. "death": the death animation. "sprite" (may be
## left out): see SpriteDefs.enemy_art_names. "rating": written by the difficulty button (sim/enemy_rating.gd). The Enemy creator (Developer menu) edits all of this.
##
## errors() are mistakes that would crash a battle: such an enemy is left out. warnings() are things that load but will
## not do what they say for an enemy; the Library shows them.

const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Behaviours = preload("res://scripts/enemy_behaviours.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")

const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")
const DeathFx = preload("res://scripts/anim/death_fx.gd")

const PATH := "res://data/enemies.json"
const NUMBERS := ["hp", "max_hp", "lives", "energy", "plays", "opening", "draw", "hand"]
## Effects with an act() (effect.gd), besides the statuses: what an enemy can really do.
const USABLE := ["dmg", "lifedmg", "shield", "heal", "maxs", "draw", "drawattack", "drawUntil", "tutor", "lookPick",
		"gain", "discH", "mill", "junk"]

static var LIST: Dictionary = load_file(PATH)


static func load_file(path: String) -> Dictionary:
	var out := {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("%s cannot be read (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return out
	for id in json.data:
		var def = _whole(json.data[id])
		var wrong := errors(def)
		if wrong.is_empty():
			out[id] = def
		else:
			push_error("enemy '%s' left out: %s" % [id, ", ".join(wrong)])
	return out


## Write enemies to the file. A running game cannot write into res://, so only from the Godot editor.
static func save(list: Dictionary, path := PATH) -> Error:
	if path.begins_with("res://") and not OS.has_feature("editor"):
		return ERR_UNAVAILABLE
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(list, "\t", false) + "\n")
	return OK


## JSON has only decimals: whole numbers become ints again.
static func _whole(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(_whole)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _whole(v[k])
		return out
	return v


static func errors(def) -> Array:
	if not def is Dictionary:
		return ["not an object"]
	var out := []
	if not def.get("name") is String:
		out.append("no name")
	for key in NUMBERS:
		if not def.get(key) is int:
			out.append('"%s" must be a whole number' % key)
	var acts = def.get("acts")
	if not (acts is Array and acts.size() == 2 and acts[0] is int and acts[1] is int):
		out.append('"acts" must be [first, last]')
	var pool = def.get("pool")
	if not pool is Array or pool.is_empty():
		out.append('"pool" is empty')
	else:
		for row in pool:
			if not (row is Array and row.size() >= 3 and row[0] is String and row[1] is int and row[2] is int):
				out.append("a pool row must be [name, level, copies]")
			elif not Dominoes.has_name(row[0]):
				out.append("no domino called '%s'" % row[0])
	var relics = def.get("relics", [])
	if not relics is Array:
		out.append('"relics" must be a list')
	else:
		for rid in relics:
			if Relics.by_id(str(rid)) == null:
				out.append("no artifact or weapon '%s'" % rid)
	return out


## game is only used to read dominoes. def must have no errors().
static func warnings(game, def: Dictionary) -> Array:
	var out := []
	if def.hp <= 0 or def.hp > def.max_hp:
		out.append("HP must be above 0 and no more than max HP")
	if def.plays > def.hand or def.opening > def.hand:
		out.append("it plays or opens with more than its hand holds")
	if def.acts[0] > def.acts[1]:
		out.append("the first act is after the last, so it never appears")
	for key in ["primary", "secondary"]:
		if def.get(key, "") != "" and not Behaviours.LIST.has(def[key]):
			out.append("unknown behaviour '%s'" % def[key])
	var art := str(def.get("sprite", ""))
	if art != "" and not ResourceLoader.exists(SpriteDefs.enemy_art_path(art)):
		out.append("no sprite '%s'" % art)
	if def.has("death") and not DeathFx.TYPES.has(def.death):
		out.append("unknown death '%s'" % def.death)
	var rows: Array = def.pool.duplicate()
	for rid in def.get("relics", []):
		var relic = Relics.by_id(rid)
		for add in relic.adds:
			if add.when == "turn":
				rows.append([add.t, relic.level, 1])
			else:
				out.append("%s: an enemy only gets dominoes a weapon adds every turn" % relic.title)
		if relic.adds.is_empty():
			var acts := [relic.act] if relic.also_act == "" else [relic.act, relic.also_act]
			if relic.hook != "battle" or acts.any(func(a): return a != "shield" and not StatusEffect.knows(a)):
				out.append("%s does nothing for an enemy" % relic.title)
	for row in rows:
		var d = game.foe_domino(row[0], row[1])
		if row[1] < 0 or row[1] > d.data.max_level():
			out.append("%s has no level %d" % [row[0], row[1]])
		if d.data.condition != null:
			out.append("%s: an enemy ignores its play condition" % row[0])
		for e in d.data.effects:
			if e.link >= 0 or e.per != "" or not (e.kind in USABLE or StatusEffect.knows(e.kind)):
				out.append("%s: an enemy cannot do '%s' yet" % [row[0], e.kind])
	return out


static func by_id(id: String) -> Dictionary:
	return LIST.get(id, {})


## Intent kinds whose effect (effect_factory.gd) has another name. Any other kind, e.g. a status such as "poisonE",
## is the effect of that name. "E" means the other side, so for an enemy it lands on you.
const EFFECTS := {"atk": "dmg", "blk": "shield", "lifeatk": "lifedmg"}


static func effect_kind(k: String) -> String:
	return str(EFFECTS.get(k, k))


## The other way round: the intent kind of a real domino's effect.
static func intent_kind(effect: String) -> String:
	for k in EFFECTS:
		if EFFECTS[k] == effect:
			return k
	return effect


## The ids of the enemies that can appear in this act.
static func for_act(act: int) -> Array:
	var out := []
	for id in LIST:
		var r: Array = LIST[id].acts
		if act >= int(r[0]) and act <= int(r[1]):
			out.append(id)
	return out
