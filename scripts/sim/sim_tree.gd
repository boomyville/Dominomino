extends Tree
## The table of the simulator report. A row whose first cell has the tooltip "card:<domino key>" shows the domino card (the same
## card the library shows) when the pointer rests on it; `card_maker` (a Callable key -> Control, or null) makes it.

var card_maker := Callable()


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.begins_with("card:") and card_maker.is_valid():
		return card_maker.call(for_text.substr(5))
	return null
