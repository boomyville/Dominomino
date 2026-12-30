extends RefCounted
## The text of the Help window in "Create a domino" (domino_creator.gd): how a domino is put together and how to build one with
## several effects. BBCode for a RichTextLabel. Keep the examples in step with dominoes.json.

const TEXT := """[b][font_size=22]How to make a domino[/font_size][/b]

[b]1. What a domino is[/b]
A domino has two pips (0 to 6 each), a rarity, a play condition and a list of effects. When you play it, the effects happen in the order of the list. The two pips added up are [b]s[/b] (0 to 12). They are also the energy it costs, so a stronger domino needs bigger pips. Most numbers in the effects are worked out from s.

[b]2. How an effect gets its number ("scaling")[/b]
Say the pips are 3 and 2, so s = 5.
[table=3]
[cell][b]scaling[/b]  [/cell][cell][b]formula[/b]  [/cell][cell][b]example (s = 5)[/b][/cell]
[cell]linear  [/cell][cell]per pip x s + plus  [/cell][cell]per pip 2, plus 1 = 11[/cell]
[cell]rounded  [/cell][cell]the same, rounded, never below 1  [/cell][cell]per pip 0.5, plus 1 = 4[/cell]
[cell]divided_up  [/cell][cell]ceil(s / pips per point) + plus  [/cell][cell]pips per point 2, plus 1 = 4[/cell]
[cell]divided_down  [/cell][cell]floor(s / pips per point) + plus  [/cell][cell]pips per point 2, plus 1 = 3[/cell]
[cell]fixed  [/cell][cell]amount, the pips do not matter  [/cell][cell]amount 3 = 3[/cell]
[cell](no number)  [/cell][cell]the effect has no number  [/cell][cell]reroll, break_shield, end_turn[/cell]
[/table]
"number comes from" changes which number s is: sum (both pips, the default), highest, lowest, difference or product. A domino with pips 5 and 1 and "highest" uses 5.

[b]3. Several effects in one domino[/b]
Pick up to four effects in the effect drop-downs (there is a button for a fifth). They run top to bottom. The [b]Amount[/b] box says how the number is worked out: 7, p, p+2, 2p, p/3 (rounded up), p//3 (rounded down), ~1.5p (rounded). [b]Upgrades[/b] takes one value per level, separated by commas, lowest level first (downgrade, base, +, ++, +++), with - for a level without the effect. Click a number on the card to change it. [b]Undo[/b] takes back a change, a Random roll or a switch of domino. [b]Duplicate[/b] starts a new domino from this one. [b]All levels side by side[/b] shows every level. [b]Similar[/b] (under the name) lists dominoes much like this one.
[code]Parry:          shield (linear, per pip 1, plus 1), then draw (fixed, amount 1)
Reckless Strike: damage (linear, per pip 1, plus 4), then discard (pick random, count 1)
Fortify:        max_shield (divided_down, 4 pips per point, plus 1), then shield (divided_up, 2 pips per point, plus 1)[/code]
Pair a strong effect with a cost (a discard, losing a life, ending your turn) or a condition, and keep the pips honest. tests/test_balance.gd fails when a domino is far stronger or weaker than its energy cost allows, so a new domino may need its numbers adjusted.

[b]4. Effects that need extras[/b]
Type extras into the "extras" box of that effect (its [b]...[/b] button) as key=value, separated by commas:
[table=2]
[cell][b]effect type[/b]  [/cell][cell][b]extras[/b][/cell]
[cell]any effect with a number  [/cell][cell]per=what to count (shield, fury, hand_skill, hand_attack, played_attack, played_skill, hp_lost, hp_lost_turn, attacked_or_lost, missing_X_hp, missing_X_percent_hp, pips with pip_number and where): the effect is done for every one. Or from=the number of an earlier effect (0 = the first) that produces something (a discard, lose_fury): done for every point of it[/cell]
[cell]multi_hit  [/cell][cell]hits (the "hits" box): how many times it hits[/cell]
[cell]add_to_hand  [/cell][cell]domino=Name of an existing domino, and the amount (fixed) for how many[/cell]
[cell]replay_from_hand  [/cell][cell]pick=equipment or random, count=how many dominoes, times=how many times each is played[/cell]
[cell]discard, reroll, uptick, upgrade, mark  [/cell][cell]pick=all, type, random, choose, up_to or any (which dominoes), count=how many, domino_type (for type), where=hand or hand+stack (for all), mark_kind (for mark)[/cell]
[cell]lose_fury  [/cell][cell]pick=lose or lose_impair: it produces the Fury lost, for "from"[/cell]
[cell]discard_enemy  [/cell][cell]pick=planned (the dominoes the enemy was going to play) or random, count=how many; the enemy does nothing in their place[/cell]
[/table]
Examples from the catalogue (a plain "type": ... line in dominoes.json):
[code]{"type": "damage", "scaling": "fixed", "amount": 2, "per": "pips", "pip_number": 1, "where": "board"}
{"type": "add_to_hand", "scaling": "fixed", "amount": 3, "domino": "Throwing Knife"}
{"type": "replay_from_hand", "pick": "equipment", "count": 1, "times": 2}[/code]

[b]5. Play conditions[/b]
"Can be played" limits when it works: always, played_X_or_fewer_this_turn (X = 0: the first play), played_X_or_more_this_turn, turn_X_or_earlier, turn_X_or_later, hand_has_X_or_more, hand_has_X_or_fewer, shield_below_X, more_than_X_lives and more (the full list is in docs/dominoes.md). A name with X (or a pip Y) gets a box for the number next to the drop-down. A domino whose condition is not met is greyed out in the hand. Berserk, for example, can only be played when you have played nothing but attacks this turn, and it makes the rest of the turn attacks only.

[b]6. Pips that change[/b]
Fixed is a number. Unstable (a range) is rolled at the start of every battle and kept. Volatile is rolled again every turn until the domino is played (extremely rare). The window shows "to" for the top of the range. The pips of the range also decide the cost, so unstable dominoes are balanced by their average.

[b]7. Text on the domino[/b]
"Short text" is the little line under the domino in your hand, "long text" is the sentence on its card. Both are templates:
[code]{0}        the number of effect 0 (the first one) right now, with Fury, Power and Impair included
{v0}       the base number of effect 0 (damage per hit, per pip...)
{damage}   an icon: {damage} {shield} {draw} {heal} {fire} {light} ... (images/effect_icons/README.md)[/code]
Number the effects from 0 in the order of the list: "{0}{damage} {1}{shield}" for a damage effect and a shield effect. Leave both empty and the game writes them itself from the effects. An effect the text does not mention is added to the text automatically.

[b]8. Upgrade levels and the downgrade[/b]
Every domino has levels: 1 is the domino itself, 2 and up are upgrades (a common one goes up to 4, an uncommon one to 3, a rare one to 2) and 0 is the downgrade. Without anything extra the game works them out by itself (upgrades.gd: numbers rise by about a third per level, level 3 adds a small bonus, the downgrade lowers a number or adds a drawback or a restriction).
To decide a level yourself, use the [b]Level[/b] drop-down above the card, pick the level and tick [b]Write this level by hand[/b]. The form then shows that level, starting as what the game makes: change what should be different (the effects, the condition, the texts, the pips, ephemeral, starts on top or bottom).
Saving writes the domino ONCE, with every level in it. A value that changes is a list with one entry per level, starting at level 0:
[code]{"type": "damage", "scaling": "fixed", "amount": [5, 7, 10, 15, 20]},    a plain value is the same on every level
{"type": ["end_turn", null, null]},                                    "type": null = no such effect on that level
"ephemeral": [true, false, false],[/code]
null leaves a key out on that level. When the ORDER of the effects changes between levels, "effects" holds a whole list for each level: "effects": [ [level 0], [level 1], [level 2] ].
Name, rarity and animation are the same on every level. Once a domino is saved all its levels are written, so changing the base domino in the form does not change them: check each level (or untick it to have the game work it out again).

[b]9. Animation[/b]
Leave "Automatic" and the character moves and casts according to what the effects do. "Melee attack with a sprite effect" plays a sprite from scenes/fx (Strike1, explosion...) on the target. "Keep what dominoes.json has" leaves a hand-written sequence alone. Longer sequences (push, lift, move, wait...) are written in dominoes.json by hand: every step is listed in scripts/anim/actions.gd.

[b]10. A worked example: a domino with three effects[/b]
1. Name "Ember Volley", rarity uncommon, pips 3 and 2, can be played "turn_2_or_later".
2. Effect 1: multi_hit, divided_down, pips per point 3, plus 1, hits 2 (it hits twice).
3. Effect 2: shield, divided_up, pips per point 2, plus 1.
4. Effect 3: draw, fixed, amount 1.
5. Long text: "Hit twice for {0}. Gain {1}{shield}. Draw {2}{draw}." Short text: "{0}{damage}{1}{shield}".
6. Check the red messages on the right, then look at the card preview. Save, restart the game, and find it in the Library.
It is written into dominoes.json like this:
[code]{
	"name": "Ember Volley",
	"rarity": "uncommon",
	"pips": [3, 2],
	"condition": "turn_2_or_later",
	"short_text": "{0}{damage}{1}{shield}",
	"long_text": "Hit twice for {0}. Gain {1}{shield}. Draw {2}{draw}.",
	"effects": [
		{"type": "multi_hit", "scaling": "divided_down", "pips_per_point": 3, "plus": 1, "hits": 2},
		{"type": "shield", "scaling": "divided_up", "pips_per_point": 2, "plus": 1},
		{"type": "draw", "scaling": "fixed", "amount": 1}
	]
},[/code]

[b]11. Saving, editing and the Copy button[/b]
Save writes into data/dominoes.json, but only when the game runs from the Godot editor. A new domino goes at the end, after Garbage (saved games remember dominoes by position), and an edited domino is replaced where it stands. A web or exported build cannot write files: use [b]Copy entry[/b] and paste it into dominoes.json, at the end of the list for a new one (with a comma after the entry before it), or over the entry of the same name for an edit. JSON allows no comments and no comma after the last item. Restart the game to play with the change.
The name is locked when you edit a domino, because weapons and other dominoes refer to it by name. To rename one, change it in dominoes.json and in everything that names it.

[b]12. If something is wrong[/b]
Red messages under the preview say what is wrong. The Godot output names a domino with a typo in dominoes.json. To check a change: godot --headless -s tests/test_schema.gd, then tests/test_balance.gd and tests/run_all.sh.
"""
