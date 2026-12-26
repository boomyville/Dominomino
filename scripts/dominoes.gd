extends RefCounted
## THE DOMINO CATALOGUE. To add or rebalance a domino, edit CATALOGUE below, or use the in-game editor: "Create a domino (dev)"
## on the title screen and in Settings, or "Edit this domino (dev)" in the Library. It has drop-downs, a card preview, a Help
## button with a long guide to dominoes with several effects, and (when the game runs from the Godot editor) it writes the entry
## into this file for you.
##
## ---------------------------------------------------------------------------------------------------------
## A DOMINO (copy this, delete what you do not need; only name, rarity and pips are required)
##
##   {
##       "name": "Slash",
##       "rarity": "common",                    <- see RARITY
##       "pips": [1, 4],                        <- left and right pip. Also the energy cost.
##       "condition": "always",                 <- when it can be played, see CONDITION
##       "short_text": "{0}{damage}",           <- small text under the domino in your hand (optional)
##       "long_text": "Deal {0} damage.",       <- the sentence on the domino card (optional)
##       "effects": [                           <- what it does, in order
##           {"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2},
##       ],
##       "animation": [...], "animation_fast": [...],   <- what the character does on screen (optional)
##   },
##
## PIPS: a number from 0 to 6, always that number (stable, nearly every domino). Or a range:
##   {"unstable": [1, 5]}   rolled at the start of every battle and kept for that battle
##   {"volatile": [0, 6]}   rolled again every turn until the domino is played (extremely rare)
##   The pips are also the energy cost, so a stronger domino should have higher pips.
##
## RARITY:    common  uncommon  rare  legendary (starts a run)
##            weapon (only a weapon adds it, add "weapon_tier": common/uncommon/rare for its strength)
##            token (only another domino makes it, such as Phantom Shiv)   junk (Garbage)
##
## CONDITION: always  cannot_be_played, or a name with a number in it (X any whole number, Y a pip 0-6):
##   this turn   played_X_or_fewer_this_turn (0: the first play)  played_X_or_more_this_turn
##               attacks_played_X_or_fewer_this_turn (0: only skills played)  attacks_played_X_or_more_this_turn
##               skills_played_X_or_fewer_this_turn (0: only attacks played)  skills_played_X_or_more_this_turn
##               last_X_played_were_attacks  last_X_played_were_skills
##   battle      played_X_or_fewer_this_battle  played_X_or_more_this_battle  turn_X_or_earlier (1: the first turn)
##               turn_X_or_later (2: not the first turn)  hp_lost_X_or_more_times_this_battle
##               hp_lost_X_or_fewer_times_this_battle (0: no HP lost)
##   hand        hand_has_X_or_fewer  hand_has_X_or_more  X_or_fewer_attacks_in_hand (0: no attack)
##               X_or_more_attacks_in_hand  X_or_fewer_skills_in_hand  X_or_more_skills_in_hand  no_Y_pips_in_hand
##               X_or_more_Y_pips_in_hand
##   piles       stack_has_X_or_fewer  discard_has_X_or_more
##   you         shield_below_X (1: no shield)  shield_X_or_more  shield_over_max_by_more_than_X  hp_below_X
##               hp_above_X  hp_X_percent_or_less (50: half or less)  hp_X_percent_or_more  more_than_X_lives
##               energy_X_or_more
##   enemy       enemy_hp_below_X  enemy_hp_X_percent_or_less  enemy_hp_X_percent_or_more  enemy_shield_X_or_more
##               (1: has shield)  enemy_shield_below_X  enemy_intends_X_or_more_damage (1: it attacks)
##               enemy_intends_X_or_less_damage (0: it does not attack)
##   statuses    have_at_least_X_condition_S  have_less_than_X_condition_S  enemy_has_at_least_X_condition_S
##               enemy_has_less_than_X_condition_S, S a status: fury, power, boost, berserk, stalwart, regenerative,
##               impair (Fury below 0) or any status added to combatant.gd. A status that is only on or off ignores X.
##               e.g. "have_at_least_3_condition_fury". Not in the "Create a domino" drop-down: type these.
##
## EFFECT: {"type": ..., "scaling": ..., plus the numbers that scaling needs, plus optional extras}
##   "scaling" decides the number the effect uses. s = the two pips added up (0 to 12):
##       linear         per_pip * s + plus          {"scaling": "linear", "per_pip": 1, "plus": 2}
##       rounded        the same, rounded, at least 1
##       divided_up     ceil(s / pips_per_point) + plus
##       divided_down   floor(s / pips_per_point) + plus
##       fixed          amount (the pips do not matter)   {"scaling": "fixed", "amount": 1}
##       (no scaling at all = the effect has no number, such as reroll)
##   "pips_used": sum (the default) | highest | lowest | difference | product, the number s is made from
##
##   TYPE                          WHAT IT DOES
##   damage                        deal damage
##   multi_hit                     damage, "hits": how many times
##   damage_double_vs_no_shield    damage, doubled when the enemy has no shield
##   damage_from_played_pips       damage = the pips of every domino you played this turn
##   shield / max_shield           gain shield / raise the shield cap
##   break_shield                  remove all of the enemy's shield
##   heal / gain_lives / pay_life  heal HP / gain a life / lose a life (pair pay_life with more_than_1_lives)
##   self_damage                   lose HP
##   draw / draw_attacks           draw dominoes / draw attack dominoes from the stack
##   find_in_stack                 look through the stack and take one
##   power / boost_next_attack / fury  strength: permanent / next attack only / this battle
##   gain_energy / lose_energy     energy
##   end_turn                      playing it ends your turn
##   impair_self / impair_enemy    a status on you / on the enemy
##   generate_dominoes             add random dominoes to the stack
##   add_to_hand                   "domino": a name from this file, "amount": how many
##   replay_from_hand              play dominoes from your hand again: "pick": equipment or random, "count", "times"
##   discard / reroll / uptick / upgrade / mark   do something TO dominoes. "pick" says which ones:
##        all (your hand; "where": "hand+stack" adds your stack) | type ("domino_type": every attack or skill) | random ("count")
##        choose (you pick exactly "count") | up_to (you pick at most "count") | any (you pick as many as you like)
##        discard: gone    reroll: roll the pips again    uptick: both pips +amount for the battle (max 6), "amount" via "scaling"
##        upgrade: one level for the battle    mark: "mark_kind" burned / electrified / frostbite / petrified, "amount" its number
##        {"type": "uptick", "pick": "random", "count": 3, "scaling": "fixed", "amount": 1}   uptick 3 random dominoes
##   lose_fury                     lose all your Fury ("pick": lose or lose_impair); it produces the Fury lost
##   discard_enemy                 "pick": planned or random, "count": the enemy (a custom one, enemies.gd) discards dominoes from its hand
##   berserk                       only attacks can be played this turn
##
##   CHAINING (effects/link.gd): any effect with a number can be done once for every point of something.
##     "per": what to count now: shield, fury, hand, hand_skill, hand_attack, played_attack, played_skill, hp_lost, hp_lost_turn,
##            attacked_or_lost, or pips (with "pip_number" 1-6 and "where": board or hand)
##            {"type": "damage", "scaling": "fixed", "amount": 2, "per": "hand_skill"}   2 damage for every skill in your hand
##     "from": the number of an EARLIER effect of the domino (0 is the first) that produces something: discard, reroll, uptick, upgrade or mark
##            (the dominoes it did it to) and lose_fury (the Fury lost)
##            {"type": "discard", "pick": "up_to", "count": 3}, {"type": "shield", "scaling": "fixed", "amount": 4, "from": 0}
##   An ATTACK is a domino with an attack effect, a SKILL has none (DominoData.type).
##
## OTHER KEYS
##   "categories": ["contact", "melee"]   what kind of domino it is and where it can turn up, see CATEGORIES in
##                           domino_schema.gd. An attack is "contact" (Thorns hurt the attacker) or "non-contact"; with
##                           neither, a row that has "categories" is non-contact, a row without them is contact.
##   "complexity": 3         only to overrule the automatic level 1-4 (DominoSchema.complexity)
##   "retired": true         out of the game: never rolled, never in the starting deck (keep the row: saved games use the positions)
##   "ephemeral": true       discarded at the end of the turn if you do not play it
##   "starts_on_top": true   starts on top of the stack
##   "animation" / "animation_fast": steps like [["move_to_enemy", 24], "slash", ["fx", "strike", {"wait": 8}],
##                           "damage_enemy", "return_to_base"]. All the steps are in scripts/anim/actions.gd.
##   "short_text" / "long_text": templates like "{0}{damage}", see desc_text.gd.
##
## LEVELS: a domino is written ONCE. A value that changes with the level is a list with one entry per level, entry 0 first:
##   common 0-4 (five entries), uncommon 0-3, rare 0-2, legendary 0-1. Level 1 is the normal domino, 0 the downgrade.
##   A weapon or token uses its "weapon_tier". A domino with one level (junk) has no lists.
##       {"type": "damage", "scaling": "fixed", "amount": [5, 7, 10, 15, 20]},     a plain value is the same on every level
##       {"type": "end_turn", ...}  ->  {"type": ["end_turn", null, null]},         "type": null = not on that level
##       {"type": "reroll", "pick": ["random", "choose", "up_to"], "count": [1, 1, 2]},    a null key is left out
##   "pips", "condition", "ephemeral", "contact", "starts_on_top", "starts_on_bottom", "short_text" and "long_text" work
##   the same way:  "ephemeral": [true, false, false],  "pips": [[1, 1], [1, 1], [0, 0]]
##   If the ORDER of the effects changes between levels, give "effects" a whole list for each level:
##       "effects": [ [level 0 effects], [level 1 effects], [level 2 effects] ],
##   "from": the position is counted among the effects that level has.
##   Every level must be there: tests/test_schema.gd fails if a domino has levels and one is missing.
##
## NOTES
##   * To take a domino out of the game, give it "retired": true (do not delete the row: it would move the others)
##   * Add new dominoes at the END (above the marker line). Garbage must stay at index 93 (the const GARBAGE at the end of this file): saved games
##     remember dominoes by their position in this list.
##   * Tables of every key and value are in scripts/domino_schema.gd, which turns this file into the short
##     rows the engine uses (Dominoes.TY). A typo is reported in the Godot output with the domino's name.
## ---------------------------------------------------------------------------------------------------------

const CATALOGUE := [
	{
		"name": "Slash",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive"],
		"short_text": "{0}{damage}",
		"long_text": "Deal {0} damage.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [5, 7, 10, 15, 20]},
		],
		"animation": [["move_to_enemy", 24], "slash", ["fx", "strike", {"wait": 8, "tint": "#ff9090"}], "damage_enemy", "return_to_base"],
		"animation_fast": ["slash"],
	},
	{
		"name": "Twin Strike",
		"rarity": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": [1, 3, 5, 8, 12], "hits": 2},
		],
	},
	{
		"name": "Triple Attack",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": [2, 3, 4, 6], "hits": 3},
		],
	},
	{
		"name": "Guard",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": [1, 2, 3, 4, 6], "plus": 0},
		],
	},
	{
		"name": "Fortify",
		"rarity": "uncommon",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "max_shield", "scaling": "fixed", "amount": [3, 6, 8, 10]},
			{"type": "shield", "scaling": "fixed", "amount": [2, 5, 8, 12]},
		],
	},
	{
		"name": "Brace",
		"rarity": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["melee", "defensive", "discard", "chain"],
		"effects": [
			{"type": "discard", "pick": ["up_to", "up_to", "up_to", "any", "any"], "count": [2, 3, 4, null, null]},
			{"type": "shield", "scaling": "fixed", "amount": [3, 4, 5, 6, 8], "from": 0},
		],
	},
	{
		"name": "Surveillance",
		"rarity": "common",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw", "scaling": "fixed", "amount": [1, 2, 3, 4, 5]},
		],
	},
	{
		"name": "Reckless Strike",
		"rarity": "common",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [10, 15, 19, 20, 26]},
			{"type": "discard", "pick": ["random", "random", "random", "choose", "choose"], "count": 1},
		],
	},
	{
		"name": "Gambit",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["gambler", "draw", "self-harm", "fury"],
		"effects": [
			{"type": "draw", "scaling": "fixed", "amount": 1},
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["lowest", "highest", null, null]},
			{"type": ["self_damage", "self_damage", "self_damage", null], "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["highest", "lowest", "lowest", null]},
		],
	},
	{
		"name": "War Cry",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["aggressive"],
		"effects": [
			{"type": "power", "scaling": "fixed", "amount": [2, 3, 4, 6]},
		],
	},
	{
		"name": "Sharpen",
		"rarity": "common",
		"pips": [1, 5],
		"condition": "always",
		"categories": ["melee", "blade", "aggressive"],
		"effects": [
			{"type": "boost_next_attack", "scaling": "fixed", "amount": [3, 6, 8, 11, 16]},
		],
	},
	{
		"name": "Chaotic Force",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "uptick", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["highest", "lowest", "lowest", "lowest"], "pick": ["all", "all", "all", "random"], "count": 1},
			{"type": "gain_energy", "scaling": "linear", "per_pip": [1, 1, 2, 2], "plus": 0, "pips_used": "highest"},
		],
	},
	{
		"name": "Reroll",
		"rarity": "common",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "reroll", "pick": ["random", "choose", "up_to", "any", "any"], "count": [1, 1, 2, null, null]},
			{"type": [null, null, null, null, "add_to_hand"], "scaling": "fixed", "amount": 1, "domino": "Reroll", "level": 4, "temporary_ephemeral": true},
		],
	},
	{
		"name": "Regenerate",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "heal", "scaling": "fixed", "amount": [2, 4, 7]},
		],
	},
	{
		"name": "Battle Trance",
		"rarity": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_attacks", "scaling": "fixed", "amount": [1, 2, 3, 5]},
		],
	},
	{
		"name": "Barge",
		"rarity": "common",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			[   # level 0
				{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
				{"type": "lose_all_shield"},
			],
			[   # level 1
				{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
			],
			[   # level 2
				{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
			],
			[   # level 3
				{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
			],
			[   # level 4
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
				{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
			],
		],
	},
	{
		"name": "Enrage",
		"rarity": "common",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["aggressive", "fury"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": [1, 3, 4, 5, 7]},
		],
	},
	{
		"name": "Cripple",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": [2, 4, 6, 8]},
		],
	},
	{
		"name": "Ward",
		"rarity": "common",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": [1, 2, 2, 3, 5], "plus": 0, "pips_used": ["highest", "highest", null, null, null]},
		],
	},
	{
		"name": "Vengeance",
		"rarity": "common",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["melee", "aggressive", "fury", "chain"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": [1, 1, 1, 2, 3], "per": ["hp_lost_turn", "hp_lost", "attacked_or_lost", "attacked_or_lost", "attacked_or_lost"]},
		],
	},
	{
		"name": "Opening Guard",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [3, 5, 7, 10, 15]},
			{"type": "shield_if_first_play", "scaling": "fixed", "amount": [3, 5, 7, 10, 15]},
		],
	},
	{
		"name": "Desperate Attack",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_less_per_hand", "scaling": "fixed", "amount": [9, 13, 16, 19, 25]},
		],
	},
	{
		"name": "Toughness",
		"rarity": "uncommon",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "gain_shield_percent", "scaling": "fixed", "amount": [50, 100, 150, 200]},
		],
	},
	{
		"name": "Scramble",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_until", "scaling": "fixed", "amount": [3, 5, 7, 9, 5]},
			{"type": [null, null, null, null, "heal"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, null, "draw"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, null, "max_shield"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Clean Hands",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["draw", "discard", "chain"],
		"effects": [
			{"type": "discard", "pick": "any"},
			{"type": [null, "draw", "draw", "draw"], "scaling": "fixed", "amount": 1, "from": 0},
			{"type": [null, null, "gain_energy", "gain_energy"], "scaling": "fixed", "amount": [null, null, 1, 2], "from": 0},
		],
	},
	{
		"name": "Finishing Blow",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [20, 40, 46, 53]},
			{"type": "damage_unless_fatal_lose_lives", "scaling": "fixed", "amount": [99, 99, 4, 2]},
		],
	},
	{
		"name": "Intimidate",
		"rarity": "common",
		"pips": [2, 6],
		"condition": "always",
		"categories": ["melee", "defensive", "debuff"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [2, 4, 6, 7, 11]},
			{"type": "impair_enemy", "scaling": "fixed", "amount": [2, 3, 4, 5, 6]},
		],
	},
	{
		"name": "Glow Up",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "always",
		"categories": ["aggressive", "fury", "light"],
		"effects": [
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["lowest", "lowest", "highest", "highest"]},
			{"type": "gain_energy", "scaling": "linear", "per_pip": [1, 1, 1, 2], "plus": 0, "pips_used": ["lowest", "highest", "highest", "highest"]},
		],
	},
	{
		"name": "All Out Attack",
		"rarity": "common",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [11, 11, 12, 14, 19]},
			{"type": "impair_self", "scaling": "fixed", "amount": [5, 3, 2, 1, 1]},
		],
	},
	{
		"name": "Rummage",
		"rarity": "common",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "look_pick", "scaling": "fixed", "amount": [4, 3, 5, 5, 3], "count": [2, 2, 3, 3, 2], "pick": ["choose", "choose", "choose", "any", "choose"]},
			{"type": [null, null, null, null, "max_shield"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, null, "heal"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, null, "draw"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Cover Drive",
		"rarity": "common",
		"pips": [4, 4],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "defensive"],
		"effects": [
			{"type": "shield", "scaling": ["linear", "fixed", "fixed", "fixed", "fixed"], "per_pip": [1, null, null, null, null], "plus": [0, null, null, null, null], "pips_used": ["lowest", null, null, null, null], "amount": [null, 10, 13, 18, 24]},
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["lowest", "lowest", "highest", "highest", "highest"]},
		],
	},
	{
		"name": "Reset",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["draw", "chain"],
		"effects": [
			{"type": "shuffle_hand_into_draw_pile", "where": [null, null, null, "hand+discard"]},
			{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
			{"type": [null, null, "draw", "draw"], "scaling": "fixed", "amount": 2},
			{"type": ["end_turn", null, null, null]},
		],
	},
	{
		"name": "Seething Rage",
		"rarity": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["aggressive", "draw", "fury"],
		"effects": [
			{"type": [null, "draw", "draw", "draw"], "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": [null, "lowest", "highest", "highest"]},
			{"type": "fury", "scaling": "linear", "per_pip": [1, 1, 1, 2], "plus": 0, "pips_used": "highest"},
		],
	},
	{
		"name": "Sharp Eyes",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "always",
		"categories": ["aggressive", "debuff"],
		"effects": [
			[   # level 0
				{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
				{"type": "end_turn"},
			],
			[   # level 1
				{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
			],
			[   # level 2
				{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
			],
			[   # level 3
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
				{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
			],
			[   # level 4
				{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
				{"type": "gain_doubled", "scaling": "fixed", "amount": 2},
			],
		],
	},
	{
		"name": "Barrage",
		"rarity": "uncommon",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["contact", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": [1, 1, 2, 3], "plus": 0, "pips_used": ["lowest", null, null, null]},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": ["stack", "hand", "hand", "hand"], "count": [1, 1, 1, 2]},
		],
	},
	{
		"name": "Rampage",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["lowest", null, "product", "product"]},
			{"type": [null, null, null, "fury"], "scaling": "fixed", "amount": 2},
			{"type": "copy_self", "scaling": "fixed", "amount": 1, "pick": "hand_ephemeral"},
		],
	},
	{
		"name": "Debilitate",
		"rarity": "uncommon",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": [3, 5, 7, 9]},
		],
	},
	{
		"name": "Iron Will",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "gain_fortitude", "scaling": "fixed", "amount": [1, 2, 3, 5]},
		],
	},
	{
		"name": "Last Stand",
		"rarity": "uncommon",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["aggressive", "self-harm", "fury"],
		"ephemeral": [true, false, false, false],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": [5, 7, 9, 13]},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 99},
		],
	},
	{
		"name": "Levelheaded",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["defensive", "fury", "chain"],
		"effects": [
			{"type": ["lose_fury", "lose_fury", null, null], "pick": ["lose_impair", "lose", null, null]},
			{"type": "max_shield", "scaling": "fixed", "amount": 1, "from": [0, 0, null, null], "per": [null, null, "fury", "fury"]},
			{"type": "shield", "scaling": "fixed", "amount": [1, 1, 1, 2], "from": [0, 0, null, null], "per": [null, null, "fury", "fury"]},
		],
	},
	{
		"name": "Spare Parts",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "generate_dominoes", "scaling": "rounded", "per_pip": 0, "plus": 1},
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": [3, 3, 5, 7]},
			{"type": [null, null, null, "draw"], "scaling": "fixed", "amount": 1},
			{"type": ["end_turn", null, null, null]},
		],
	},
	{
		"name": "Mulligan",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"ephemeral": [true, true, false, false],
		"starts_on_top": true,
		"effects": [
			{"type": [null, "shuffle_hand_into_draw_pile", "shuffle_hand_into_draw_pile", "shuffle_hand_into_draw_pile"]},
			{"type": ["discard", null, null, null], "pick": "all"},
			{"type": "draw", "scaling": "fixed", "amount": [5, 5, 5, 7]},
		],
	},
	{
		"name": "Shatter",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": [1, 3, 3, 6], "hits": [4, 4, 5, 6]},
			{"type": "discard", "pick": "all"},
		],
	},
	{
		"name": "Patient Strike",
		"rarity": "uncommon",
		"pips": [4, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_grows_while_held", "scaling": "fixed", "amount": 3, "times": [1, 2, 3, 5]},
		],
	},
	{
		"name": "Second Chance",
		"rarity": "rare",
		"pips": [6, 2],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "gain_lives", "scaling": "rounded", "per_pip": 0, "plus": 2},
			{"type": "generate_dominoes", "scaling": "rounded", "per_pip": 0, "plus": 2},
			{"type": [null, null, "max_shield"], "scaling": "fixed", "amount": 1},
			{"type": ["impair_self", null, null], "scaling": "fixed", "amount": 2},
		],
	},
	{
		"name": "Annihilate",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["contact", "aggressive", "discard"],
		"effects": [
			{"type": "damage_percent_of_enemy_hp", "scaling": "fixed", "amount": [20, 25, 30]},
			{"type": ["discard_draw_pile", "discard_draw_pile", null], "pick": "same"},
		],
	},
	{
		"name": "Patience",
		"rarity": "uncommon",
		"pips": [2, 6],
		"condition": "always",
		"categories": ["defensive", "chain"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [1, 2, 3, 5], "per": "turn"},
		],
	},
	{
		"name": "Rekindle",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["fire", "chain"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": [1, 1, 2], "per": ["discard_pair", "discard_pile", "discard_pile"]},
		],
	},
	{
		"name": "Frenzy",
		"rarity": "rare",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": [7, 10, 14]},
			{"type": "reroll", "pick": "all"},
			{"type": "uptick", "scaling": "fixed", "amount": [3, 2, 2], "pick": "all"},
		],
	},
	{
		"name": "Revelation",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["light"],
		"starts_on_top": [false, false, true],
		"effects": [
			{"type": "play_from_pile", "where": ["discard", "stack", "stack"], "pick": "choose", "count": 1, "times": 2},
		],
	},
	{
		"name": "Outrage",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["discard", "fury", "chain"],
		"effects": [
			{"type": "discard", "pick": "all", "domino_type": ["attack", null, null]},
			{"type": "fury", "scaling": "fixed", "amount": [1, 1, 2], "from": 0},
		],
	},
	{
		"name": "Strategem",
		"rarity": "rare",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["defensive", "draw"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [12, 12, 17]},
			{"type": "draw", "scaling": "fixed", "amount": [1, 2, 3]},
			{"type": [null, "return_from_discard", "return_from_discard"], "count": 1},
		],
	},
	{
		"name": "Obliterate",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["contact", "aggressive", "discard", "chain"],
		"effects": [
			{"type": "discard_draw_pile", "pick": "all"},
			{"type": "damage", "scaling": "fixed", "amount": [1, 2, 3], "from": 0},
		],
	},
	{
		"name": "Ravage",
		"rarity": "uncommon",
		"pips": [6, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"ephemeral": true,
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [16, 20, 25, 32]},
		],
	},
	{
		"name": "Resolution",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "play_from_pile", "where": "stack", "pick": "top", "count": [2, 3, 5]},
			{"type": "end_turn"},
		],
	},
	{
		"name": "Multi Strike",
		"rarity": "uncommon",
		"pips": [4, 1],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [2, 4, 6, 6], "per": "energy"},
			{"type": ["lose_energy", "lose_energy", "lose_energy", null], "scaling": "fixed", "amount": 99},
		],
	},
	{
		"name": "Overwhelm",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": [2, 3, 5]},
			{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": [1, 2, 3]},
			{"type": [null, "gain_enhance", "gain_enhance"], "scaling": "fixed", "amount": [null, 1, 2]},
			{"type": "boost_next_attack", "scaling": "fixed", "amount": [2, 3, 5]},
		],
	},
	{
		"name": "Shining Light",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["non-contact", "light", "chain"],
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {light} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [1, 2, 3, 5, 8], "per": "pips", "pip_number": 1, "where": "board"},
		],
	},
	{
		"name": "Landslide",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["non-contact", "terrain", "chain"],
		"effects": [
			{"type": [null, null, null, null, "shuffle_into_draw_pile"], "pick": "any", "has_pip": 3},
			{"type": ["discard", "discard", "discard", "discard", null], "pick": ["all", "any", "any", "any", null], "has_pip": 3},
			{"type": "damage", "scaling": "fixed", "amount": [3, 5, 7, 10, 10], "from": 0},
		],
	},
	{
		"name": "Snowball",
		"rarity": "common",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["non-contact", "ice", "chain"],
		"effects": [
			{"type": "draw_matching_pip", "count": [2, 3, 3, 3, 3], "pip_number": 3},
			{"type": "damage", "scaling": "fixed", "amount": [3, 3, 5, 8, 12], "from": 0},
		],
	},
	{
		"name": "Fireball",
		"rarity": "common",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["non-contact", "fire", "chain"],
		"starts_on_top": [false, false, false, false, true],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [1, 1, 2, 3, 3], "per": "pip_dominoes", "pip_number": 4, "where": ["hand", "stack", "stack", "stack", "stack"]},
		],
	},
	{
		"name": "Ball Lightning",
		"rarity": "common",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["non-contact", "lightning", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [5, 5, 7, 9, 12], "per": "pip_dominoes", "pip_number": 5, "where": "hand", "domino_type": ["attack", null, null, null, null]},
		],
	},
	{
		"name": "Eclipse",
		"rarity": "common",
		"pips": [6, 1],
		"condition": "always",
		"categories": ["non-contact", "dark", "chain"],
		"effects": [
			{"type": [null, "discard", "discard", "discard", "discard"], "pick": [null, "choose", "up_to", "up_to", "up_to"], "count": [null, 1, 2, 3, 4]},
			{"type": "damage", "scaling": "fixed", "amount": [6, 6, 6, 9, 12], "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
		],
	},
	{
		"name": "Strategise",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw", "discard"],
		"effects": [
			[   # level 0
				{"type": "discard", "pick": "choose", "count": 2},
				{"type": "draw", "scaling": "fixed", "amount": 2},
			],
			[   # level 1
				{"type": "draw", "scaling": "fixed", "amount": 3},
				{"type": "discard", "pick": "choose", "count": 2},
			],
			[   # level 2
				{"type": "draw", "scaling": "fixed", "amount": 3},
				{"type": "discard", "pick": "choose", "count": 1},
			],
			[   # level 3
				{"type": "draw", "scaling": "fixed", "amount": 4},
				{"type": "discard", "pick": "choose", "count": 1},
			],
		],
	},
	{
		"name": "Enfeeble",
		"rarity": "uncommon",
		"pips": [6, 3],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": [3, 5, 7, 10]},
			{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": [1, 3, 4, 6]},
		],
	},
	{
		"name": "Seek",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": [3, 6, 10]},
			{"type": "find_in_stack", "pick": ["top", "hand", "hand"], "count": [1, 1, 2]},
		],
	},
	{
		"name": "Shining Blade",
		"rarity": "rare",
		"pips": [5, 5],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "light"],
		"effects": [
			{"type": [null, null, "fury"], "scaling": "fixed", "amount": 3},
			{"type": "multi_hit", "scaling": "fixed", "amount": [3, 5, 5], "hits": 5},
		],
	},

	# ---- ephemeral: stronger than the normal kind, but discarded at the end of the turn if you do not play them
	{
		"name": "Lunge",
		"rarity": "common",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["contact", "melee", "lance", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [11, 14, 19, 25, 30]},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": [2, 1, 1, 1, 1]},
		],
	},
	{
		"name": "Quick Guard",
		"rarity": "common",
		"pips": [3, 3],
		"condition": ["played_0_or_fewer_this_turn", "played_0_or_fewer_this_turn", "played_0_or_fewer_this_turn", "played_0_or_fewer_this_turn", "played_1_or_fewer_this_turn"],
		"categories": ["defensive"],
		"ephemeral": [true, true, true, false, false],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [5, 10, 14, 17, 20]},
		],
	},
	{
		"name": "Indignation",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["aggressive", "self-harm", "fury"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": [5, 7, 9, 14]},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": [3, 2, 1, 1]},
		],
	},
	{
		"name": "Quick Draw",
		"rarity": "uncommon",
		"pips": [2, 3],
		"condition": "played_0_or_fewer_this_turn",
		"categories": ["draw"],
		"ephemeral": [true, true, false, false],
		"starts_on_top": [false, false, false, true],
		"effects": [
			{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["lowest", "highest", "highest", "highest"]},
		],
	},
	{
		"name": "Overpower",
		"rarity": "rare",
		"pips": [6, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [40, 60, 90]},
			{"type": "discard_draw_pile", "pick": "top", "count": [9, 7, 5]},
		],
	},

	# ---- weapon dominoes (rarity w): only a weapon adds them, they are never offered as rewards
	{
		"name": "Quick Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [1, 1],
		"condition": "played_0_or_fewer_this_turn",
		"categories": ["contact", "melee", "aggressive"],
		"ephemeral": [true, true, true, false, false],
		"short_text": "{0}{damage} {first}",
		"long_text": "Deal {0} damage.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [3, 5, 9, 13, 19]},
		],
	},
	{
		"name": "Heavy Blade",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive"],
		"starts_on_bottom": [true, true, true, true, false],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [15, 18, 21, 25, 30]},
		],
	},
	{
		"name": "Rip and Shred",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive"],
		"ephemeral": [true, false, false, false],
		"effects": [
			{"type": "damage_from_played_pips", "scaling": "fixed", "amount": 1},
			{"type": [null, null, "heal", "heal"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, "draw"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Cutting Edge",
		"rarity": "weapon",
		"weapon_tier": "rare",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "gambler"],
		"effects": [
			{"type": "draw_gamble", "scaling": "fixed", "amount": [13, 18, 18], "else_damage": [6, 9, 9], "else_vulnerable": [1, 2, 2], "equal_damage": [null, null, 60]},
		],
	},
	{
		"name": "Uptick",
		"rarity": "common",
		"pips": [1, 1],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "uptick", "pick": ["random", "choose", "up_to", "any", "any"], "scaling": "fixed", "amount": 1, "count": [1, 1, 2, null, null]},
			{"type": [null, null, null, null, "gain_energy"], "scaling": "fixed", "amount": 2, "from": 0},
		],
	},
	{
		"name": "Wild Swing",
		"rarity": "common",
		"pips": ["?", {"unstable": [1, 5]}],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "gambler"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": [1, 2, 2, 3, 4], "plus": 0},
			{"type": "reroll", "pick": ["random", "random", "choose", "choose", "choose"], "count": 1},
		],
	},

	# ---- volatile pips (extremely rare): rolled again at the start of every turn, even in the stack and the discard pile
	{
		"name": "Risky Manoeuvre",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["gambler", "draw"],
		"effects": [
			{"type": "risky_draw", "pick": ["highest", "lowest", "lowest", "lowest"], "count": [1, 1, 2, 3]},
		],
	},
	{
		"name": "Unstable Shields",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["defensive", "gambler"],
		"effects": [
			{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["difference", "difference", "difference", null]},
			{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": ["highest", null, "product", "product"]},
		],
	},
	{
		"name": "Product Smash",
		"rarity": "uncommon",
		"pips": [[{"volatile": [1, 6]}, {"volatile": [1, 6]}], [{"volatile": [4, 6]}, {"volatile": [3, 6]}], [{"volatile": [4, 6]}, {"volatile": [5, 6]}], [{"volatile": [5, 6]}, {"volatile": [5, 6]}]],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "gambler"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product", "double_if_doubles": [null, null, null, true]},
		],
	},

	# ---- equipment, skills and attacks: the weapon domino that replaces Slash, and dominoes that care about types
	{
		"name": "Throwing Knife",
		"rarity": "token",
		"weapon_tier": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["non-contact", "blade", "aggressive"],
		"ephemeral": true,
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [2, 4, 7, 11]},
		],
	},
	{
		"name": "Hidden Blades",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["blade"],
		"effects": [
			{"type": "add_to_hand", "scaling": "fixed", "amount": [1, 2, 2, 3], "domino": "Throwing Knife", "where": ["stack", "stack", "hand", "hand"], "level": [null, null, 2, 3]},
		],
	},
	{
		"name": "Dual Wield",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "replay_from_hand", "pick": ["random", "random", "choose", "choose"], "count": 1, "times": [1, 2, 2, 2], "upgrade_first": [null, null, null, true]},
		],
	},
	{
		"name": "Berserk",
		"rarity": "uncommon",
		"pips": [6, 3],
		"condition": "always",
		"categories": ["aggressive", "fury"],
		"effects": [
			{"type": "berserk", "scaling": "fixed", "amount": [3, 2, 2, 2]},
			{"type": "fury", "scaling": "fixed", "amount": [4, 6, 8, 12]},
		],
	},
	{
		"name": "Tactical Strike",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [3, 4, 5, 7], "per": "hand_skill"},
		],
	},
	{
		"name": "Momentum Strike",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [2, 3, 4, 5, 6], "per": "played_attack"},
			{"type": [null, null, null, "heal", "heal"], "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, null, "draw"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Scrap Shield",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["defensive", "discard", "chain"],
		"effects": [
			{"type": "discard", "domino_type": "attack", "pick": "type"},
			{"type": "shield", "scaling": "fixed", "amount": [5, 7, 9, 12], "from": 0},
			{"type": [null, null, null, "max_shield"], "scaling": "fixed", "amount": 1},
		],
	},

	# ---- more weapons, and the legendary domino that starts a run
	{
		"name": "Piercing Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["contact", "melee", "lance", "aggressive"],
		"effects": [
			{"type": "break_shield", "scaling": ["fixed", "fixed", "fixed", "fixed", null], "amount": [5, 10, 20, 30, null]},
			{"type": "damage", "scaling": "fixed", "amount": [3, 5, 7, 10, 15]},
		],
	},
	{
		"name": "Chop Chop",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["contact", "melee", "axe", "aggressive"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": [3, 3, 4, 6, 9], "hits": 2, "double_if_no_shield": [null, true, true, true, true]},
		],
	},
	{
		"name": "Swift Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_less_per_played", "scaling": "fixed", "amount": [11, 14, 17, 20, 25], "count": [5, 3, 2, 1, 1]},
		],
	},
	{
		"name": "Beginner's Luck",
		"rarity": "legendary",
		"pips": [0, 0],
		"condition": "always",
		"categories": ["gambler", "event"],
		"ephemeral": true,
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": [3, 6]},
		],
	},
	{
		"name": "Self Improvement",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"categories": [],
		"starts_on_top": [false, false, true, true],
		"effects": [
			{"type": "upgrade", "pick": "all", "where": ["hand", "hand", "hand", "hand+stack"]},
			{"type": ["self_damage", null, null, null], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Garbage",
		"rarity": "junk",
		"pips": ["X", "X"],
		"condition": "always",
		"effects": [],
	},
	{
		"name": "Ascendency",
		"rarity": "uncommon",
		"pips": [1, 3],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "upgrade", "pick": ["random", "up_to", "up_to", "any"], "count": [1, 2, 4, null]},
		],
	},
	{
		"name": "Sabotage",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": ["hp_lost_0_or_fewer_times_this_battle", "always", "always", "always"],
		"categories": ["debuff"],
		"effects": [
			{"type": "discard_enemy", "pick": "planned", "count": [1, 1, 2, 2]},
			{"type": [null, null, null, "draw"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Sudden Raid",
		"rarity": "rare",
		"pips": [6, 6],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_attacks_downtick", "scaling": "fixed", "amount": [2, 3, 4], "count": [2, 3, 4]},
		],
	},
	{
		"name": "Death Blow",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [2, 5],
		"condition": ["enemy_hp_below_yours", "enemy_hp_below_yours", "enemy_hp_below_your_max_hp", "enemy_hp_below_your_max_hp"],
		"categories": ["aggressive"],
		"starts_on_bottom": [true, true, true, false],
		"effects": [
			{"type": "kill_enemy", "scaling": "fixed", "amount": [1, 99, 99, 99]},
		],
	},
	{
		"name": "Thorn Armour",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["defensive", "thorn"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [4, 6, 8, 12]},
			{"type": "gain_thorns", "scaling": "fixed", "amount": [1, 2, 3, 4]},
		],
	},
	{
		"name": "Defend",
		"rarity": "common",
		"pips": [0, 1],
		"condition": "always",
		"categories": ["defensive", "starter"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": [1, 2, 3, 4, 6], "plus": 0, "pips_used": "highest"},
		],
	},
	{
		"name": "Block",
		"rarity": "common",
		"pips": [0, 3],
		"condition": "always",
		"categories": ["defensive", "starter"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [3, 5, 8, 11, 15]},
		],
	},
	{
		"name": "Accumulate",
		"rarity": "common",
		"pips": [0, 5],
		"condition": "always",
		"categories": ["defensive", "draw", "chain", "starter"],
		"effects": [
			[   # level 0
				{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
			],
			[   # level 1
				{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
				{"type": "draw", "scaling": "fixed", "amount": 1},
			],
			[   # level 2
				{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
				{"type": "draw", "scaling": "fixed", "amount": 2},
			],
			[   # level 3
				{"type": "draw", "scaling": "fixed", "amount": 2},
				{"type": "shield", "scaling": "fixed", "amount": 2, "per": "hand"},
			],
			[   # level 4
				{"type": "shield", "scaling": "fixed", "amount": 2, "per": "hand"},
				{"type": "draw", "scaling": "fixed", "amount": 3},
			],
		],
	},
	{
		"name": "Razor Edge",
		"rarity": "common",
		"pips": [0, 2],
		"condition": "always",
		"categories": ["contact", "swordmaster", "melee", "blade", "aggressive", "fury", "starter"],
		"effects": [
			[   # level 0
				{"type": "damage", "scaling": "fixed", "amount": 1},
				{"type": "fury", "scaling": "fixed", "amount": 1},
			],
			[   # level 1
				{"type": "damage", "scaling": "fixed", "amount": 3},
				{"type": "fury", "scaling": "fixed", "amount": 1},
			],
			[   # level 2
				{"type": "damage", "scaling": "fixed", "amount": 5},
				{"type": "fury", "scaling": "fixed", "amount": 2},
			],
			[   # level 3
				{"type": "damage", "scaling": "fixed", "amount": 7},
				{"type": "fury", "scaling": "fixed", "amount": 3},
			],
			[   # level 4
				{"type": "fury", "scaling": "fixed", "amount": 5},
				{"type": "damage", "scaling": "fixed", "amount": 10},
			],
		],
	},
	{
		"name": "Strike",
		"rarity": "common",
		"pips": [0, 4],
		"condition": "always",
		"categories": ["contact", "swordmaster", "melee", "blade", "aggressive", "starter"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [4, 6, 9, 12, 16]},
		],
	},
	{
		"name": "Advancing Strike",
		"rarity": "common",
		"pips": [0, 6],
		"condition": "always",
		"categories": ["contact", "swordmaster", "melee", "blade", "aggressive", "draw", "starter"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [5, 8, 12, 16, 22]},
			{"type": [null, "draw_attacks", "draw_attacks", "draw_attacks", "draw_attacks"], "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Shoot",
		"rarity": "common",
		"pips": ["?", 1],
		"condition": "1_or_more_arrows_in_hand",
		"categories": ["non-contact", "archer", "shoot", "starter"],
		"effects": [
			{"type": "shoot_arrows", "scaling": "fixed", "amount": [5, 7, 9, 12, 16], "pick": "choose", "count": 1},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack", "count": 1},
		],
	},
	{
		"name": "Multi Shot",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "1_or_more_arrows_in_hand",
		"categories": ["non-contact", "archer", "shoot"],
		"effects": [
			{"type": "shoot_arrows", "scaling": "fixed", "amount": [2, 4, 6, 9], "pick": ["up_to", "up_to", "any", "any"], "count": [2, 3, null, null]},
		],
	},
	{
		"name": "Wooden Arrow",
		"rarity": "common",
		"pips": ["X", "X"],
		"condition": "always",
		"categories": ["archer", "arrow", "starter"],
		"effects": [
			{"type": "arrow_bonus", "scaling": "fixed", "amount": [3, 5, 7, 10, 15]},
		],
	},
	{
		"name": "Phantom Arrow",
		"rarity": "token",
		"weapon_tier": "uncommon",
		"ephemeral": true,
		"pips": ["X", "X"],
		"condition": "always",
		"categories": ["archer", "arrow"],
		"effects": [
			{"type": "arrow_bonus", "scaling": "fixed", "amount": [1, 3, 5, 9]},
		],
	},
	{
		"name": "Magic Quiver",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["archer"],
		"ephemeral": [true, false, false, false],
		"starts_on_top": [false, false, true, true],
		"effects": [
			{"type": "gain_quiver", "scaling": "fixed", "amount": 1},
			{"type": [null, null, null, "add_to_hand"], "scaling": "fixed", "amount": 2, "domino": "Phantom Arrow", "where": "hand"},
		],
	},
	{
		"name": "Sacrifice",
		"rarity": "rare",
		"pips": ["?", "?"],
		"condition": "always",
		"categories": ["draw", "self-harm", "event"],
		"effects": [
			{"type": "self_damage", "scaling": "fixed", "amount": [4, 3, 2]},
			{"type": "draw", "scaling": "fixed", "amount": [2, 3, 4]},
			{"type": "gain_energy", "scaling": "fixed", "amount": [3, 6, 9]},
		],
	},
	# ==== NEW DOMINOES GO ABOVE THIS LINE (the "Create a domino" window inserts them here) ====,
	{
		"name": "Bloodthirsty",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [5, 9, 15]},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "discard", "count": 1},
			{"type": "return_on", "pick": "vulnerable"},
		],
	},
	{
		"name": "Multifaceted Strike",
		"rarity": "uncommon",
		"pips": [1, 6],
		"condition": ["7_different_pips_from_0_in_hand", "6_different_pips_from_1_in_hand", "6_different_pips_from_1_in_hand", "6_different_pips_from_1_in_hand"],
		"categories": ["contact", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [13, 18, 23, 30]},
		],
	},
	{
		"name": "Lash Out",
		"rarity": "common",
		"pips": ["?", 4],
		"condition": "always",
		"categories": ["contact", "aggressive", "fury"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [0, 1, 2, 3, 5], "per": [null, "fury", "fury", "fury", "fury"]},
		],
	},
	{
		"name": "Bulwark",
		"rarity": "uncommon",
		"pips": ["?", 6],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": [4, 7, 10, 13]},
			{"type": [null, "gain_fortitude", "gain_fortitude", "gain_fortitude"], "scaling": "fixed", "amount": [null, 1, 2, 3]},
		],
	},
	{
		"name": "Final Cut",
		"rarity": "uncommon",
		"pips": ["?", 1],
		"condition": "always",
		"categories": ["contact", "blade", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": [7, 11, 15, 19]},
			{"type": "end_turn"},
		],
	},

]

## Index of Garbage: always at this position (saved games remember dominoes by position, so new dominoes go after it).
const GARBAGE := 93

const DominoData = preload("res://scripts/domino_data.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const ConditionFactory = preload("res://scripts/conditions/condition_factory.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Characters = preload("res://scripts/characters.gd")

## The catalogue as the engine reads it: short keys (n, r, c, p, fx...), made from CATALOGUE by domino_schema.gd.
static var TY: Array = DominoSchema.convert_all(CATALOGUE)


## The automatic complexity of each row (every level of a domino has the same one).
static var AUTO_COMPLEXITY: Array = CATALOGUE.map(func(r): return DominoSchema.complexity(r))


## Build the catalogue: one DominoData per row of TY (the Garbage entry is the last).
static func build() -> Array:
	var out := []
	for i in TY.size():
		out.append(make_data(i, TY[i]))
	return out


## One DominoData from a row. upgrades.gd uses it for the other levels of a domino (the row is a changed copy).
static func make_data(i: int, row: Dictionary):
	var d = DominoData.new()
	d.id = i
	d.row = row
	d.title = row.n
	d.rarity = row.r
	d.tier = row.get("tier", row.r)
	d.complexity = int(row["cx"]) if row.has("cx") else (AUTO_COMPLEXITY[i] if i < AUTO_COMPLEXITY.size() else 1)
	d.top = row.get("top", false)
	d.bottom = row.get("bot", false)
	d.short = row.get("s", "")
	d.long = row.get("d", "")
	d.condition = ConditionFactory.make(row.c)
	d.ephemeral = row.get("e", false)
	d.retired = row.get("ret", false)
	var p: Array = row.get("p", [0, 0])
	d.pips = [PipSpec.parse(p[0]), PipSpec.parse(p[1])]
	for e in row.fx:
		d.effects.append(EffectFactory.make(e))
	if row.has("cat"):                      # the categories say it: only a domino that is "contact" triggers Thorns
		d.categories = row.cat.duplicate()
		d.contact = d.categories.has("contact")
	else:                                   # a row without categories: an attack is contact unless "contact": false
		d.contact = row.get("ct", true)
	# every attack is exactly one of contact / non-contact, and a skill is neither
	d.categories.erase("non-contact")
	d.categories.erase("contact")
	if d.has_attack():
		d.categories.push_front("contact" if d.contact else "non-contact")
	return d


## Can a domino with these categories be handed out? source: "reward", "shop", "event", or "battle" (made during a fight,
## only for that fight). owned: the character's categories. The groups are explained at CATEGORIES in domino_schema.gd.
static func can_offer(categories: Array, owned: Array, source: String = "reward") -> bool:
	if categories.has("starter") and source != "battle":
		return false
	if categories.has("event") and source != "event":
		return false
	for c in DominoSchema.CLASS_CATEGORIES + DominoSchema.GEAR_CATEGORIES:
		if categories.has(c) and not owned.has(c):
			return false
	var themes := categories.filter(func(c): return DominoSchema.THEME_CATEGORIES.has(c))
	return themes.is_empty() or themes.any(func(c): return owned.has(c))


## A random kind of domino (never Garbage or a weapon domino): 60% common, 30% uncommon, 10% rare.
## Pass the game's RandomNumberGenerator to make it repeatable from the seed.
## exclude: kinds (ids) not to pick, so a shop or a reward screen does not offer the same domino twice.
## owned, source: see can_offer.
static func rand_type(rng: RandomNumberGenerator = null, exclude: Array = [], owned: Array = Characters.DEFAULT_CATEGORIES,
		source: String = "reward") -> int:
	var x: float = rng.randf() if rng != null else randf()
	var r := "c" if x < 0.6 else ("u" if x < 0.9 else "r")
	return rand_type_of(r, rng, exclude, owned, source)


## A random kind of this rarity.
static func rand_type_of(r: String, rng: RandomNumberGenerator = null, exclude: Array = [],
		owned: Array = Characters.DEFAULT_CATEGORIES, source: String = "reward") -> int:
	var all := []
	for i in TY.size():
		if TY[i].r == r and not TY[i].get("ret", false) and can_offer(TY[i].get("cat", []), owned, source):
			all.append(i)
	var pool := all.filter(func(i): return not exclude.has(i))
	if pool.is_empty():       # everything of this rarity is excluded: allow repeats rather than fail
		pool = all
	var k: int = rng.randi() if rng != null else randi()
	return pool[k % pool.size()]


## Is there a domino with this name? (index_of answers -1 for none: take care not to use that as an index.)
static func has_name(title: String) -> bool:
	return index_of(title) >= 0


## Position of a kind in the catalogue by its name (-1 if there is none).
static func index_of(title: String) -> int:
	for i in TY.size():
		if TY[i].n == title:
			return i
	return -1
