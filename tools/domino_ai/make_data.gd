extends SceneTree
## Writes training examples for train_lora.py: made-up requests in plain English with the answer the model should give.
## Every answer is checked with the same code the game uses.
##   godot --headless --path . -s tools/domino_ai/make_data.gd -- [how many] [output file]

const DominoAI = preload("res://scripts/ai/domino_ai.gd")
const Dominoes = preload("res://scripts/dominoes.gd")

## type: [lowest, highest, ways of saying it (%d is the number)]
const EFFECTS := {
	"damage": [3, 30, ["deals %d damage", "%d dmg", "hits for %d", "attack for %d"]],
	"shield": [3, 25, ["gain %d shield", "%d block", "shields me for %d"]],
	"draw": [1, 4, ["draw %d", "draws %d dominoes", "pull %d more"]],
	"heal": [2, 15, ["heal %d", "restores %d hp", "gives back %d health"]],
	"fury": [1, 5, ["gain %d fury", "+%d fury"]],
	"power": [1, 5, ["gain %d power", "+%d power"]],
	"gain_energy": [1, 3, ["gain %d energy", "gives %d energy"]],
	"self_damage": [1, 8, ["lose %d hp", "hurts me for %d"]],
	"max_shield": [2, 10, ["raise max shield by %d", "+%d max shield"]],
	"apply_vulnerable_enemy": [1, 3, ["apply %d vulnerable", "make the enemy vulnerable %d"]],
	"apply_poison_enemy": [1, 8, ["apply %d poison", "poison them for %d"]],
	"apply_burn_enemy": [1, 8, ["apply %d burn", "burn them for %d"]],
}
const NO_NUMBER := {"break_shield": ["break their shield", "strip enemy shield"], "end_turn": ["ends my turn", "then end turn"]}
const CONDITIONS := {
	"played_0_or_fewer_this_turn": ["only as the first play", "must be played first this turn"],
	"hp_50_percent_or_less": ["only below half hp", "when I'm at half health or less"],
	"shield_below_1": ["only with no shield", "when I have no block"],
	"enemy_intends_1_or_more_damage": ["only if the enemy is attacking"],
	"stack_has_0_or_fewer": ["only if my draw pile is empty", "when there is nothing left to draw"],
}
const UNSUPPORTED := ["add a fishing minigame", "let me ride a horse", "change the music", "swap decks with the enemy",
		"rewind time by a turn", "add multiplayer", "make the enemy tell a joke", "delete my save file",
		"recolour the board", "mind control the enemy", "open a shop mid battle", "summon a pet that follows me"]
const A := ["Iron", "Ember", "Frost", "Quick", "Grim", "Gold", "Storm", "Hollow", "Silent", "Wild", "Blood", "Stone"]
const B := ["Fang", "Wall", "Breath", "Step", "Oath", "Spike", "Veil", "Roar", "Coil", "Spark", "Root", "Tide"]
const STARTS := ["make a %s called %s that %s", "new %s %s: %s", "add %s domino %s, %s", "i want a %s one named %s. %s",
		"%s %s - %s", "%s skill called %s, %s", "%s %s, %s", "I want %s %s. %s"]
const CHANGES := ["%s should %s", "make %s %s", "change %s so it %s", "update %s: %s"]

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var want := int(args[0]) if args.size() > 0 else 3000
	var path: String = args[1] if args.size() > 1 else "user://domino_train.jsonl"
	rng.seed = 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("Cannot write ", path)
		quit(1)
		return
	var written := 0
	while written < want:
		var roll := rng.randf()
		var ex: Array = unsupported() if roll < 0.05 else (modify() if roll < 0.4 else create())
		var request: String = ex[0]
		var current: Dictionary = ex[1]
		if ex[2].action != "unsupported" and not DominoAI.apply(ex[2], current).has("row"):
			continue
		var messages := DominoAI.messages(request, current)
		messages.append({"role": "assistant", "content": DominoAI.answer_text(ex[2])})
		file.store_line(JSON.stringify({"messages": messages}))
		written += 1
	print("Wrote %d examples to %s" % [written, ProjectSettings.globalize_path(path)])
	quit()


func pick(list: Array):
	return list[rng.randi() % list.size()]


## [effects, the words for them]
func some_effects() -> Array:
	var effects := []
	var words := []
	var used := {}
	for i in pick([1, 1, 1, 2, 2, 3]):
		var type: String = pick(EFFECTS.keys() + NO_NUMBER.keys())
		if used.has(type):
			continue
		used[type] = true
		if NO_NUMBER.has(type):
			effects.append({"type": type})
			words.append(pick(NO_NUMBER[type]))
		else:
			var spec: Array = EFFECTS[type]
			var n := rng.randi_range(spec[0], spec[1])
			effects.append({"type": type, "amount": n})
			words.append(pick(spec[2]) % n)
	return [effects, pick([" and ", ", ", ", then "]).join(PackedStringArray(words))]


## The effects the bot got wrong most: picking dominoes, and amounts that repeat.
func hard_effect() -> Array:
	if rng.randf() < 0.5:
		var type: String = pick(["discard", "reroll", "upgrade", "uptick"])
		var how: String = pick(["random", "choose", "up_to", "any"])
		var n := rng.randi_range(1, 3)
		var verb: String = pick({"discard": ["discard", "ditch", "throw away"], "reroll": ["reroll"],
				"upgrade": ["upgrade"], "uptick": ["uptick"]}[type])
		var e := {"type": type, "pick": how, "count": n}
		if type == "uptick":
			e["amount"] = 1
		var words: String = {"random": "%s %d random" % [verb, n], "choose": "%s %d I choose" % [verb, n],
				"up_to": "%s up to %d" % [verb, n], "any": "%s any number I want" % verb}[how]
		if how == "any":
			e.erase("count")
		return [[e], words]
	var per: String = pick(["shield", "fury", "hand", "hand_skill", "hand_attack", "played_attack", "played_skill", "hp_lost"])
	var what: String = {"shield": "point of shield", "fury": "fury", "hand": "domino in hand", "hand_skill": "skill in hand",
			"hand_attack": "attack in hand", "played_attack": "attack played", "played_skill": "skill played",
			"hp_lost": "time I lost hp"}[per]
	var type: String = pick(["damage", "shield", "heal"])
	var n := rng.randi_range(1, 6)
	return [[{"type": type, "amount": n, "per": per}],
			pick(["%d %s for every %s", "%d %s per %s", "does %d %s for each %s"]) % [n, type, what]]


func create() -> Array:
	var rarity: String = pick(["common", "common", "uncommon", "rare", "legendary"])
	var name_: String = pick(A) + " " + pick(B)
	var fx := some_effects() if rng.randf() < 0.65 else hard_effect()
	var total := 0
	for e in fx[0]:
		total += int(e.get("amount", 3))
	var top := clampi(total / 4 + ["common", "uncommon", "rare", "legendary"].find(rarity), 1, 6)
	var pips := [rng.randi_range(1, top), top]
	var words: String = fx[1]
	var answer := {"action": "create", "name": name_, "rarity": rarity, "pips": pips, "effects": fx[0]}
	if rng.randf() < 0.2:
		var condition: String = pick(CONDITIONS.keys())
		answer["condition"] = condition
		words += ", " + pick(CONDITIONS[condition])
	return [pick(STARTS) % [rarity, name_, words], {}, answer]


func modify() -> Array:
	var current: Dictionary = pick(Dominoes.CATALOGUE)
	var name_: String = current.name
	match rng.randi() % 4:
		3:
			var condition: String = pick(CONDITIONS.keys())
			return [pick(CHANGES) % [name_, "can be played " + pick(CONDITIONS[condition])], current,
					{"action": "modify", "condition": condition}]
		0:
			var rarity: String = pick(["common", "uncommon", "rare"])
			return [pick(CHANGES) % [name_, "is " + rarity], current, {"action": "modify", "rarity": rarity}]
		1:
			var pips := [rng.randi_range(0, 6), rng.randi_range(0, 6)]
			return [pick(CHANGES) % [name_, "costs %d|%d pips" % pips], current, {"action": "modify", "pips": pips}]
	var fx := some_effects() if rng.randf() < 0.65 else hard_effect()
	return [pick(CHANGES) % [name_, "does this instead: " + fx[1]], current, {"action": "modify", "effects": fx[0]}]


func unsupported() -> Array:
	if rng.randf() < 0.4:       # art requests that name a domino
		var current: Dictionary = pick(Dominoes.CATALOGUE)
		return [pick(["make %s look %s", "paint %s %s", "give %s %s art"]) % [current.name, pick(["red", "green", "gold", "shiny"])],
				current, {"action": "unsupported", "note": "The chat cannot change art."}]
	return [pick(["", "can you ", "please "]) + pick(UNSUPPORTED), {},
			{"action": "unsupported", "note": "The game has no effect for that."}]
