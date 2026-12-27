extends "res://scripts/effects/effect.gd"
## Find a domino in your stack and add it to your hand. "n" is how many you find (1 if left out). "pick": "top" puts it on top of your
## draw pile instead of into your hand (Seek).
const Options = preload("res://scripts/options.gd")

var count := 1:
	get:
		return boosted(count)
var to_top := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	count = maxi(1, int(row.get("n", 1)))
	to_top = str(row.get("pick", "hand")) == "top"


func text(_game, _s: int) -> String:
	var one := "a domino" if count == 1 else "%d dominoes" % count
	if to_top:
		return "Search your draw pile for %s and put %s on top of your draw pile" % [one, "it" if count == 1 else "them"]
	return "Find %s in your stack and add %s to your hand" % [one, "it" if count == 1 else "them"]


func draws_or_picks() -> bool:
	return true


func enemy_number(_s: int) -> int:
	return count


func act(game, user, _target, n: int) -> void:
	user.find_in_stack(game, n, to_top)


func apply(game, _domino, _s: int) -> void:
	for i in count:
		if game.stack.is_empty():
			game.ui.toast("Your stack is empty", "warn")
			return
		if not to_top and game.hand.size() >= game.MAXH:
			game.ui.hand_full()
			return
		var order: Array = game.stack_order_by_title()
		var list: Array = []
		for k in order:
			list.append(game.stack[k])
		var c: int = await Options.single(game.ui, "Find a domino", "Choose a domino from your stack to %s." % ("put on top of your draw pile" if to_top else "add to your hand"), list)
		if to_top:
			game.tutor_to_top(order, c)
		else:
			await game.tutor_take(order, c)
