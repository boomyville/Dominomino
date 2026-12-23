extends CanvasLayer
## The window after a turn of "you against the AI" (versus.gd): your moves, the AI's moves, what each changed and the scores.

signal dismissed

var cover: ColorRect
var panel: PanelContainer
var text: RichTextLabel
var ok_b: Button


func _init() -> void:
	layer = 40
	visible = false
	cover = ColorRect.new()
	cover.color = Color(0, 0, 0, 0.55)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(center)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.custom_minimum_size = Vector2(700, 430)
	box.add_child(text)
	ok_b = Button.new()
	ok_b.text = "Continue"
	ok_b.custom_minimum_size = Vector2(160, 32)
	ok_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_b.pressed.connect(func():
		visible = false
		dismissed.emit())
	box.add_child(ok_b)


## The window wears the game's theme (a CanvasLayer does not pass it on).
func _ready() -> void:
	var hud = get_parent().main.hud if get_parent() != null and get_parent().get("main") != null else null
	if hud != null:
		cover.theme = hud.theme
		panel.theme_type_variation = &"WindowPanel"


func thinking() -> void:
	text.text = "\n\n[center]The AI is playing your turn ...[/center]"
	ok_b.disabled = true
	visible = true


func show_message(msg: String) -> void:
	text.text = "\n\n[center]%s[/center]" % msg
	await _wait()


func show_turn(data: Dictionary) -> void:
	text.text = describe(data)
	await _wait()


func _wait() -> void:
	ok_b.disabled = false
	visible = true
	await dismissed


static func _verdict(diff: float) -> String:
	if absf(diff) < 0.5:
		return "Even"
	return "%s better by %.1f" % ["You" if diff > 0.0 else "AI", absf(diff)]


static func _rows(rows: Array) -> String:
	var out := "[table=3]"
	for r in rows:
		for c in r:
			out += "[cell expand=1]%s    [/cell]" % c
	return out + "[/table]"


static func describe(d: Dictionary) -> String:
	var you: Dictionary = d.you
	var ai: Dictionary = d.ai
	var out: String = "[b]TURN %d, from the same start[/b]\n" % d.turn
	out += "You played: %s\n" % (", ".join(d.you_moves) if not d.you_moves.is_empty() else "nothing")
	out += "AI would play: %s\n\n" % (", ".join(d.ai_moves) if not d.ai_moves.is_empty() else "nothing")
	var rows := [["", "[b]You[/b]", "[b]AI[/b]"]]
	for item in [["Damage to enemy", "dealt"], ["HP lost", "taken"], ["Lives lost", "lost"], ["HP healed", "healed"], ["Shield left", "shield"], ["Set up for later", "setup"], ["Enemy block and tricks (cost)", "harm"]]:
		rows.append([item[0], "%d" % you[item[1]], "%d" % ai[item[1]]])
	rows.append(["Enemy HP after", "won!" if you.won else str(you.foe_hp), "won!" if ai.won else str(ai.foe_hp)])
	rows.append(["Your HP after", "died" if you.dead else str(you.hp), "died" if ai.dead else str(ai.hp)])
	rows.append(["[b]Turn score[/b]", "[b]%.1f[/b]" % you.score, "[b]%.1f[/b]" % ai.score])
	out += _rows(rows) + "\n[b]%s[/b]\n\n" % _verdict(you.score - ai.score)
	var yb: Dictionary = d.you_battle
	var ab: Dictionary = d.ai_battle
	out += "[b]SINCE THE BATTLE STARTED[/b] (the AI playing it alone)%s\n" % (
			", the AI's battle ended on turn %d" % d.ai_battle_over if d.ai_battle_over > 0 else "")
	rows = [["", "[b]You[/b]", "[b]AI[/b]"],
			["Enemy HP (start %d)" % yb.start_foe_hp, str(yb.foe_hp), str(ab.foe_hp)],
			["Your HP (start %d)" % yb.start_hp, str(yb.hp), str(ab.hp)],
			["Lives (start %d)" % yb.start_lives, str(yb.lives), str(ab.lives)],
			["[b]Battle score[/b]", "[b]%.1f[/b]" % yb.score, "[b]%.1f[/b]" % ab.score]]
	out += _rows(rows) + "\n[b]%s[/b]   (turns won this battle: you %d, AI %d, even %d)\n" % [_verdict(yb.score - ab.score), d.wins.you, d.wins.ai, d.wins.even]
	out += "\n[i]Score: damage - 1.5 x HP lost - 30 x life lost + 1.5 x heal + 0.2 x shield + set up - enemy block and tricks, +50 win, -100 death.[/i]"
	return out
