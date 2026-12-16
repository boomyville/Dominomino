extends RefCounted
## Headless stand-in for the UI. game.gd calls these hooks while it plays a turn;
## main.gd provides the real versions. In tests you can queue answers for pick().

var picks: Array = []    # queued answers for pick(); when empty, pick() answers 0 (the first option)
var log: Array = []      # every float / toast / flash is recorded here so tests can look at it
var flashes := 0
var swings: Array = []
var finished_count := 0
var entered: Array = []      # [{card, source}] every domino that went into the hand ("stack" or "top")
var discarded: Array = []    # every domino discarded from the hand
var hits: Array = []         # [{who, taken, absorbed}] every time a character was hit (the real UI plays its damage pose)


func refresh() -> void:
	pass


## The enemy was defeated: the real UI plays its death (type is one of scripts/anim/death_fx.gd) and returns true. Here there is
## nothing to show.
func foe_died(_type: String) -> bool:
	return false


## Waits for sec seconds in the real UI. Here it returns at once.
func pause(_sec: float) -> void:
	pass


const Options = preload("res://scripts/options.gd")


## Ask the player to choose (see options.gd). Here: the answer a test queued in `picks` (an int for one choice, -1 for Skip, or
## an Array of indexes for several), else the first choice (the first max ones). A reward window of one card is taken at once.
## A UI that wants to look at the screens (or to answer them) overrides _choose.
func choose(spec: Dictionary) -> Array:
	return _choose(spec)


func _choose(spec: Dictionary) -> Array:
	var items: Array = spec.items
	if str(spec.get("window", "pick")) == "reward" and items.size() <= 1:
		return [0]
	if int(spec.max) <= 1:
		log.append("pick: " + str(spec.title))
		var v = 0
		if picks.size() > 0:
			v = picks.pop_front()
		if v is Array:
			return v
		return [] if int(v) < 0 else [int(v)]
	log.append("pick_many: " + str(spec.title))
	if picks.size() > 0 and picks[0] is Array:
		return picks.pop_front()
	var out := []
	for i in mini(int(spec.max), items.size()):
		out.append(i)
	return out


## Ask the player to choose one of the dominoes in list. Returns its index, or -1 for skip.
func pick(title: String, sub: String, list: Array, skip: String = "") -> int:
	return Options.first(_choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip)))


## Choose several of the dominoes in list, from min_count to max_count. Returns the indexes chosen, [] for none.
func pick_many(title: String, sub: String, list: Array, max_count: int, change: String = "", min_count: int = 0) -> Array:
	return _choose(Options.spec(title, sub, list, min_count, max_count, "", change))


## Like pick, for choosing a domino that is about to change: change is "upgrade", "downgrade" or "uptick", and the real UI
## shows the domino as it is next to the domino as it would be.
func pick_change(title: String, sub: String, list: Array, skip: String = "", change: String = "") -> int:
	return Options.first(_choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip, change)))


## The REWARD window: list holds one card per slot (see rewards.gd). Returns the slot taken, or -1 for skip.
func reward(title: String, sub: String, list: Array, skip: String = "") -> int:
	return Options.first(_choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip, "", "", "reward")))


## The victory screen (damage dealt, HP lost, gems). Here it is skipped at once.
func victory(_game, _summary: Dictionary) -> void:
	log.append("victory")


## The screen between battles. Here it is skipped at once.
func intermission(_game) -> void:
	log.append("intermission")


var node_picks: Array = []   # queued answers for choose_node(): ids of the map. When empty, the first battle you can go to (else the first node)

## The map: choose the next node. Returns its id.
func choose_node(game) -> int:
	log.append("map")
	if node_picks.size() > 0:
		return node_picks.pop_front()
	for id in game.map.available():
		if game.map.type_of(id) == "battle":      # (a shop or an event would ask for picks of its own)
			return id
	return game.map.available()[0]


var event_picks: Array = []   # queued answers for event(): the index of the option to take. When empty, -1: you leave without taking anything

## The event (game.event): returns the index of the option taken. The screen stays until event_end().
func event(game, _first: bool = true) -> int:
	log.append("event")
	if event_picks.size() > 0:
		return event_picks.pop_front()
	return -1


## What happened (the dialogue box, with Continue). Here it is skipped at once.
func event_say(_game, text: String) -> void:
	log.append("event_say")
	event_said.append(text)


var event_said: Array = []   # the texts event_say() was given

func event_end(_game) -> void:
	log.append("event_end")


## The shop (game.shop) is open until you leave it. Here you leave at once.
func shop(_game) -> void:
	log.append("shop")


func float_text(who: String, text: String) -> void:
	log.append("%s: %s" % [who, text])


## Damage and healing numbers (kind "damage" or "heal") and gained statuses show as floats here too, so tests read them in `log`.
func float_number(who: String, text: String, _kind: String) -> void:
	float_text(who, text)


func float_status(who: String, _icon_kind: String, text: String) -> void:
	float_text(who, text)


func toast(text: String, _kind: String = "info") -> void:
	log.append("toast: " + text)


func hand_full() -> void:
	log.append("toast: Hand size is maxed")


func flash() -> void:
	flashes += 1


func swing(who: String) -> void:
	swings.append(who)


## A domino is being played. The real UI plays its action sequence (scripts/anim/actions.gd) and the cursor runs the domino's
## effects at the steps that ask for them. Here there is nothing to show, so every effect just runs, one after another.
func choreograph(_domino, cursor) -> void:
	await cursor.run_rest()


## One planned enemy action. act is a Callable that does it. The real UI plays the enemy's sequence around it.
func foe_act(_intent: Dictionary, act: Callable) -> void:
	act.call()


## A character lost HP or had damage blocked (once per hit: a triple hit tells it three times). The real UI plays the damage pose.
func hit_taken(who: String, taken: int, absorbed: int) -> void:
	hits.append({"who": who, "taken": taken, "absorbed": absorbed})


## The wait between the hits of a multi-hit domino. more is false after the last hit. The real UI plays the strike pose again.
func hit_beat(_more: bool) -> void:
	await pause(0.26)


func fresh(_index: int) -> void:
	pass


var shown_upgrades: Array = []      # every list of upgraded dominoes the game asked to show


## The upgraded dominoes of a boon or a random shop upgrade, as [{d, before}]. The real UI shows a window and waits for OK.
func show_upgrades(items: Array, _heading: String = "UPGRADED") -> void:
	shown_upgrades.append(items)


## The game is at a point worth saving (the start of a turn, or the end of the run). The real UI writes the save file.
func autosave_point() -> void:
	pass


## A domino went into the hand. source: "stack" (drawn or found in the draw pile) or "top" (made by
## an effect or a weapon). The real UI flies it in.
func card_entered(card, source: String) -> void:
	entered.append({"card": card, "source": source})


## A domino was discarded from the hand. The real UI flings it off the screen.
func card_discarded(card) -> void:
	discarded.append(card)


## A line was added to the battle log (the real UI shows it at the top of the screen for a moment).
func log_added(_entry: Dictionary) -> void:
	pass


## The game says when the camera could centre again: kind is "play" (a domino is being played) or "turn" (a turn starts).
## A new effect tile is about to appear at this cell: the real UI pans the camera to it, and back to the middle afterwards.
func spawn_special(_cell: Vector2, _kind: String) -> void:
	pass


func camera_event(_kind: String) -> void:
	pass


func note_play() -> void:
	pass


func finished() -> void:
	finished_count += 1
