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
##   "retired": true         out of the game: never rolled, never in the starting deck (keep the row: saved games use the positions)
##   "ephemeral": true       discarded at the end of the turn if you do not play it
##   "starts_on_top": true   starts on top of the stack
##   "levels": {"2": {...}}  spell out an upgrade level by replacing keys of the domino (see upgrades.gd). Without
##                           it, upgrades are generated. Level 1 is the domino itself.
##   "animation" / "animation_fast": steps like [["move_to_enemy", 24], "slash", ["fx", "strike", {"wait": 8}],
##                           "damage_enemy", "return_to_base"]. All the steps are in scripts/anim/actions.gd.
##   "short_text" / "long_text": templates like "{0}{damage}", see desc_text.gd.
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
			{"type": "damage", "scaling": "fixed", "amount": 7},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 10},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 15},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 20},
				],
			},
		},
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
			{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 1, "hits": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 5, "hits": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 8, "hits": 2},
				],
			},
			"4": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 12, "hits": 2},
				],
			},
		},
	},
	{
		"name": "Triple Attack",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 2, "hits": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 4, "hits": 3},
				],
			},
			"3": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 6, "hits": 3},
				],
			},
		},
	},
	{
		"name": "Guard",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": 2, "plus": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 3, "plus": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 4, "plus": 0},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 6, "plus": 0},
				],
			},
		},
	},
	{
		"name": "Fortify",
		"rarity": "uncommon",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "max_shield", "scaling": "fixed", "amount": 6},
			{"type": "shield", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "max_shield", "scaling": "fixed", "amount": 3},
					{"type": "shield", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "max_shield", "scaling": "fixed", "amount": 8},
					{"type": "shield", "scaling": "fixed", "amount": 8},
				],
			},
			"3": {
				"effects": [
					{"type": "max_shield", "scaling": "fixed", "amount": 10},
					{"type": "shield", "scaling": "fixed", "amount": 12},
				],
			},
		},
	},
	{
		"name": "Brace",
		"rarity": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["melee", "defensive", "discard", "chain"],
		"effects": [
			{"type": "discard", "pick": "up_to", "count": 3},
			{"type": "shield", "scaling": "fixed", "amount": 4, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "up_to", "count": 2},
					{"type": "shield", "scaling": "fixed", "amount": 3, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "discard", "pick": "up_to", "count": 4},
					{"type": "shield", "scaling": "fixed", "amount": 5, "from": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "discard", "pick": "any"},
					{"type": "shield", "scaling": "fixed", "amount": 6, "from": 0},
				],
			},
			"4": {
				"effects": [
					{"type": "discard", "pick": "any"},
					{"type": "shield", "scaling": "fixed", "amount": 8, "from": 0},
				],
			},
		},
	},
	{
		"name": "Surveillance",
		"rarity": "common",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw", "scaling": "fixed", "amount": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 3},
				],
			},
			"3": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 4},
				],
			},
			"4": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 5},
				],
			},
		},
	},
	{
		"name": "Reckless Strike",
		"rarity": "common",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 15},
			{"type": "discard", "pick": "random", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 10},
					{"type": "discard", "pick": "random", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 19},
					{"type": "discard", "pick": "random", "count": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 20},
					{"type": "discard", "pick": "choose", "count": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 26},
					{"type": "discard", "pick": "choose", "count": 1},
				],
			},
		},
	},
	{
		"name": "Gambit",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["gambler", "draw", "self-harm", "fury"],
		"effects": [
			{"type": "draw", "scaling": "fixed", "amount": 1},
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
			{"type": "self_damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 1},
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "self_damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 1},
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0},
					{"type": "self_damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
				],
			},
			"3": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 1},
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0},
				],
			},
		},
	},
	{
		"name": "War Cry",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["aggressive"],
		"effects": [
			{"type": "power", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "power", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "power", "scaling": "fixed", "amount": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "power", "scaling": "fixed", "amount": 6},
				],
			},
		},
	},
	{
		"name": "Sharpen",
		"rarity": "common",
		"pips": [1, 5],
		"condition": "always",
		"categories": ["melee", "blade", "aggressive"],
		"effects": [
			{"type": "boost_next_attack", "scaling": "fixed", "amount": 6},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 8},
				],
			},
			"3": {
				"effects": [
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 11},
				],
			},
			"4": {
				"effects": [
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 16},
				],
			},
		},
	},
	{
		"name": "Chaotic Force",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "uptick", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest", "pick": "all", "count": 1},
			{"type": "gain_energy", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "uptick", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest", "pick": "all", "count": 1},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "uptick", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest", "pick": "all", "count": 1},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"effects": [
					{"type": "uptick", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest", "pick": "random", "count": 1},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "Reroll",
		"rarity": "common",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "reroll", "pick": "choose", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "reroll", "pick": "random", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "reroll", "pick": "up_to", "count": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "reroll", "pick": "any"},
				],
			},
			"4": {
				"effects": [
					{"type": "reroll", "pick": "any"},
					{"type": "add_to_hand", "scaling": "fixed", "amount": 1, "domino": "Reroll", "level": 4, "temporary_ephemeral": true},
				],
			},
		},
	},
	{
		"name": "Regenerate",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "heal", "scaling": "fixed", "amount": 4},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "heal", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "heal", "scaling": "fixed", "amount": 7},
				],
			},
		},
	},
	{
		"name": "Battle Trance",
		"rarity": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_attacks", "scaling": "fixed", "amount": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw_attacks", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "draw_attacks", "scaling": "fixed", "amount": 3},
				],
			},
			"3": {
				"effects": [
					{"type": "draw_attacks", "scaling": "fixed", "amount": 5},
				],
			},
		},
	},
	{
		"name": "Barge",
		"rarity": "common",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
					{"type": "lose_all_shield"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
				],
			},
			"4": {
				"effects": [
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "shield"},
				],
			},
		},
	},
	{
		"name": "Enrage",
		"rarity": "common",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["aggressive", "fury"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 5},
				],
			},
			"4": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 7},
				],
			},
		},
	},
	{
		"name": "Cripple",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": 4},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 6},
				],
			},
			"3": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 8},
				],
			},
		},
	},
	{
		"name": "Ward",
		"rarity": "common",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 2, "plus": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 3, "plus": 0},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 5, "plus": 0},
				],
			},
		},
	},
	{
		"name": "Vengeance",
		"rarity": "common",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["melee", "aggressive", "fury", "chain"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": 1, "per": "hp_lost"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 1, "per": "hp_lost_turn"},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 1, "per": "attacked_or_lost"},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 2, "per": "attacked_or_lost"},
				],
			},
			"4": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 3, "per": "attacked_or_lost"},
				],
			},
		},
	},
	{
		"name": "Opening Guard",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 5},
			{"type": "shield_if_first_play", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 3},
					{"type": "shield_if_first_play", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 7},
					{"type": "shield_if_first_play", "scaling": "fixed", "amount": 7},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 10},
					{"type": "shield_if_first_play", "scaling": "fixed", "amount": 10},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 15},
					{"type": "shield_if_first_play", "scaling": "fixed", "amount": 15},
				],
			},
		},
	},
	{
		"name": "Desperate Attack",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_less_per_hand", "scaling": "fixed", "amount": 13},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage_less_per_hand", "scaling": "fixed", "amount": 9},
				],
			},
			"2": {
				"effects": [
					{"type": "damage_less_per_hand", "scaling": "fixed", "amount": 16},
				],
			},
			"3": {
				"effects": [
					{"type": "damage_less_per_hand", "scaling": "fixed", "amount": 19},
				],
			},
			"4": {
				"effects": [
					{"type": "damage_less_per_hand", "scaling": "fixed", "amount": 25},
				],
			},
		},
	},
	{
		"name": "Toughness",
		"rarity": "uncommon",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["melee", "defensive"],
		"effects": [
			{"type": "gain_shield_percent", "scaling": "fixed", "amount": 100},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_shield_percent", "scaling": "fixed", "amount": 50},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_shield_percent", "scaling": "fixed", "amount": 150},
				],
			},
			"3": {
				"effects": [
					{"type": "gain_shield_percent", "scaling": "fixed", "amount": 200},
				],
			},
		},
	},
	{
		"name": "Scramble",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_until", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw_until", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "draw_until", "scaling": "fixed", "amount": 7},
				],
			},
			"3": {
				"effects": [
					{"type": "draw_until", "scaling": "fixed", "amount": 9},
				],
			},
		},
	},
	{
		"name": "Clean Hands",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["draw", "discard", "chain"],
		"effects": [
			{"type": "discard", "pick": "any"},
			{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "any"},
				],
			},
			"2": {
				"effects": [
					{"type": "discard", "pick": "any"},
					{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "gain_energy", "scaling": "fixed", "amount": 1, "from": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "discard", "pick": "any"},
					{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "gain_energy", "scaling": "fixed", "amount": 2, "from": 0},
				],
			},
		},
	},
	{
		"name": "Finishing Blow",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 40},
			{"type": "damage_unless_fatal_lose_lives", "scaling": "fixed", "amount": 99},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 20},
					{"type": "damage_unless_fatal_lose_lives", "scaling": "fixed", "amount": 99},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 46},
					{"type": "damage_unless_fatal_lose_lives", "scaling": "fixed", "amount": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 53},
					{"type": "damage_unless_fatal_lose_lives", "scaling": "fixed", "amount": 2},
				],
			},
		},
	},
	{
		"name": "Intimidate",
		"rarity": "common",
		"pips": [2, 6],
		"condition": "always",
		"categories": ["melee", "defensive", "debuff"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 4},
			{"type": "impair_enemy", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 2},
					{"type": "impair_enemy", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 6},
					{"type": "impair_enemy", "scaling": "fixed", "amount": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 7},
					{"type": "impair_enemy", "scaling": "fixed", "amount": 5},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 11},
					{"type": "impair_enemy", "scaling": "fixed", "amount": 6},
				],
			},
		},
	},
	{
		"name": "Glow Up",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "always",
		"categories": ["aggressive", "fury", "light"],
		"effects": [
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
			{"type": "gain_energy", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
					{"type": "gain_energy", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "All Out Attack",
		"rarity": "common",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 11},
			{"type": "impair_self", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 11},
					{"type": "impair_self", "scaling": "fixed", "amount": 5},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 12},
					{"type": "impair_self", "scaling": "fixed", "amount": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 14},
					{"type": "impair_self", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 19},
					{"type": "impair_self", "scaling": "fixed", "amount": 1},
				],
			},
		},
	},
	{
		"name": "Rummage",
		"rarity": "common",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "look_pick", "scaling": "fixed", "amount": 3, "count": 2, "pick": "choose"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "look_pick", "scaling": "fixed", "amount": 4, "count": 2, "pick": "choose"},
				],
			},
			"2": {
				"effects": [
					{"type": "look_pick", "scaling": "fixed", "amount": 5, "count": 3, "pick": "choose"},
				],
			},
			"3": {
				"effects": [
					{"type": "look_pick", "scaling": "fixed", "amount": 5, "count": 3, "pick": "any"},
				],
			},
		},
	},
	{
		"name": "Cover Drive",
		"rarity": "common",
		"pips": [4, 4],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "defensive"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 10},
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 13},
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 18},
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 24},
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "Reset",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["draw", "chain"],
		"effects": [
			{"type": "shuffle_hand_into_draw_pile"},
			{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shuffle_hand_into_draw_pile"},
					{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "end_turn"},
				],
			},
			"2": {
				"effects": [
					{"type": "shuffle_hand_into_draw_pile"},
					{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "draw", "scaling": "fixed", "amount": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "shuffle_hand_into_draw_pile", "where": "hand+discard"},
					{"type": "draw", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "draw", "scaling": "fixed", "amount": 2},
				],
			},
		},
	},
	{
		"name": "Seething Rage",
		"rarity": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["aggressive", "draw", "fury"],
		"effects": [
			{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
					{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"effects": [
					{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
					{"type": "fury", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "Sharp Eyes",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "always",
		"categories": ["aggressive", "debuff"],
		"effects": [
			{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
					{"type": "end_turn"},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
					{"type": "gain_doubled", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
					{"type": "gain_doubled", "scaling": "fixed", "amount": 2},
				],
			},
		},
	},
	{
		"name": "Barrage",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["contact", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "hand", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 2, "plus": 0},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "hand", "count": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 3, "plus": 0},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "hand", "count": 2},
				],
			},
		},
	},
	{
		"name": "Rampage",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0},
			{"type": "copy_self", "scaling": "fixed", "amount": 1, "pick": "hand_ephemeral"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "copy_self", "scaling": "fixed", "amount": 1, "pick": "hand_ephemeral"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
					{"type": "copy_self", "scaling": "fixed", "amount": 1, "pick": "hand_ephemeral"},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
					{"type": "fury", "scaling": "fixed", "amount": 2},
					{"type": "copy_self", "scaling": "fixed", "amount": 1, "pick": "hand_ephemeral"},
				],
			},
		},
	},
	{
		"name": "Debilitate",
		"rarity": "uncommon",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 7},
				],
			},
			"3": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 9},
				],
			},
		},
	},
	{
		"name": "Iron Will",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "gain_fortitude", "scaling": "fixed", "amount": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_fortitude", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_fortitude", "scaling": "fixed", "amount": 3},
				],
			},
			"3": {
				"effects": [
					{"type": "gain_fortitude", "scaling": "fixed", "amount": 5},
				],
			},
		},
	},
	{
		"name": "Last Stand",
		"rarity": "uncommon",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["aggressive", "self-harm", "fury"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": 7},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 99},
		],
		"levels": {
			"0": {
				"ephemeral": true,
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 5},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 99},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 9},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 99},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 13},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 99},
				],
			},
		},
	},
	{
		"name": "Levelheaded",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["defensive", "fury", "chain"],
		"effects": [
			{"type": "lose_fury", "pick": "lose"},
			{"type": "max_shield", "scaling": "fixed", "amount": 1, "from": 0},
			{"type": "shield", "scaling": "fixed", "amount": 1, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "lose_fury", "pick": "lose_impair"},
					{"type": "max_shield", "scaling": "fixed", "amount": 1, "from": 0},
					{"type": "shield", "scaling": "fixed", "amount": 1, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "max_shield", "scaling": "fixed", "amount": 1, "per": "fury"},
					{"type": "shield", "scaling": "fixed", "amount": 1, "per": "fury"},
				],
			},
			"3": {
				"effects": [
					{"type": "max_shield", "scaling": "fixed", "amount": 1, "per": "fury"},
					{"type": "shield", "scaling": "fixed", "amount": 2, "per": "fury"},
				],
			},
		},
	},
	{
		"name": "Spare Parts",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["defensive"],
		"effects": [
			{"type": "generate_dominoes", "scaling": "rounded", "per_pip": 0, "plus": 1},
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Mulligan",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"ephemeral": true,
		"starts_on_top": true,
		"effects": [
			{"type": "shuffle_hand_into_draw_pile"},
			{"type": "draw", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "all"},
					{"type": "draw", "scaling": "fixed", "amount": 5},
				],
			},
			"2": {
				"ephemeral": false,
				"effects": [
					{"type": "shuffle_hand_into_draw_pile"},
					{"type": "draw", "scaling": "fixed", "amount": 5},
				],
			},
			"3": {
				"ephemeral": false,
				"effects": [
					{"type": "shuffle_hand_into_draw_pile"},
					{"type": "draw", "scaling": "fixed", "amount": 7},
				],
			},
		},
	},
	{
		"name": "Shatter",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 4},
			{"type": "discard", "pick": "all"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 1, "hits": 4},
					{"type": "discard", "pick": "all"},
				],
			},
			"2": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 5},
					{"type": "discard", "pick": "all"},
				],
			},
			"3": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 6, "hits": 6},
					{"type": "discard", "pick": "all"},
				],
			},
		},
	},
	{
		"name": "Patient Strike",
		"rarity": "uncommon",
		"pips": [4, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_grows_while_held", "scaling": "fixed", "amount": 3, "times": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage_grows_while_held", "scaling": "fixed", "amount": 3, "times": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "damage_grows_while_held", "scaling": "fixed", "amount": 3, "times": 3},
				],
			},
			"3": {
				"effects": [
					{"type": "damage_grows_while_held", "scaling": "fixed", "amount": 3, "times": 5},
				],
			},
		},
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
		],
	},
	{
		"name": "Annihilate",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["contact", "aggressive", "discard"],
		"effects": [
			{"type": "damage_percent_of_enemy_hp", "scaling": "fixed", "amount": 25},
			{"type": "discard_draw_pile", "pick": "same"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage_percent_of_enemy_hp", "scaling": "fixed", "amount": 20},
					{"type": "discard_draw_pile", "pick": "same"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage_percent_of_enemy_hp", "scaling": "fixed", "amount": 30},
				],
			},
		},
	},
	{
		"name": "Patience",
		"rarity": "uncommon",
		"pips": [2, 6],
		"condition": "always",
		"categories": ["defensive", "chain"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 2, "per": "turn"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 1, "per": "turn"},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 3, "per": "turn"},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 5, "per": "turn"},
				],
			},
		},
	},
	{
		"name": "Rekindle",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["fire", "chain"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": 1, "per": "discard_pile"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 1, "per": "discard_pair"},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 2, "per": "discard_pile"},
				],
			},
		},
	},
	{
		"name": "Frenzy",
		"rarity": "rare",
		"pips": [1, 6],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": 10},
			{"type": "reroll", "pick": "all"},
			{"type": "uptick", "scaling": "fixed", "amount": 2, "pick": "all"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 7},
					{"type": "reroll", "pick": "all"},
					{"type": "uptick", "scaling": "fixed", "amount": 3, "pick": "all"},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 14},
					{"type": "reroll", "pick": "all"},
					{"type": "uptick", "scaling": "fixed", "amount": 2, "pick": "all"},
				],
			},
		},
	},
	{
		"name": "Revelation",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["light"],
		"effects": [
			{"type": "play_from_pile", "where": "stack", "pick": "choose", "count": 1, "times": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "play_from_pile", "where": "discard", "pick": "choose", "count": 1, "times": 2},
				],
			},
			"2": {
				"starts_on_top": true,
				"effects": [
					{"type": "play_from_pile", "where": "stack", "pick": "choose", "count": 1, "times": 2},
				],
			},
		},
	},
	{
		"name": "Outrage",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["discard", "fury", "chain"],
		"effects": [
			{"type": "discard", "pick": "all"},
			{"type": "fury", "scaling": "fixed", "amount": 1, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "all", "domino_type": "attack"},
					{"type": "fury", "scaling": "fixed", "amount": 1, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "discard", "pick": "all"},
					{"type": "fury", "scaling": "fixed", "amount": 2, "from": 0},
				],
			},
		},
	},
	{
		"name": "Strategem",
		"rarity": "rare",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["defensive", "draw"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 12},
			{"type": "draw", "scaling": "fixed", "amount": 2},
			{"type": "return_from_discard", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 12},
					{"type": "draw", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 17},
					{"type": "draw", "scaling": "fixed", "amount": 3},
					{"type": "return_from_discard", "count": 1},
				],
			},
		},
	},
	{
		"name": "Obliterate",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["contact", "aggressive", "discard", "chain"],
		"effects": [
			{"type": "discard_draw_pile", "pick": "all"},
			{"type": "damage", "scaling": "fixed", "amount": 2, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard_draw_pile", "pick": "all"},
					{"type": "damage", "scaling": "fixed", "amount": 1, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "discard_draw_pile", "pick": "all"},
					{"type": "damage", "scaling": "fixed", "amount": 3, "from": 0},
				],
			},
		},
	},
	{
		"name": "Ravage",
		"rarity": "uncommon",
		"pips": [6, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"ephemeral": true,
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 20},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 16},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 25},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 32},
				],
			},
		},
	},
	{
		"name": "Resolution",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "play_from_pile", "where": "stack", "pick": "top", "count": 3},
			{"type": "end_turn"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "play_from_pile", "where": "stack", "pick": "top", "count": 2},
					{"type": "end_turn"},
				],
			},
			"2": {
				"effects": [
					{"type": "play_from_pile", "where": "stack", "pick": "top", "count": 5},
					{"type": "end_turn"},
				],
			},
		},
	},
	{
		"name": "Multi Strike",
		"rarity": "uncommon",
		"pips": [4, 1],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 4, "per": "energy"},
			{"type": "lose_energy", "scaling": "fixed", "amount": 99},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 2, "per": "energy"},
					{"type": "lose_energy", "scaling": "fixed", "amount": 99},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 6, "per": "energy"},
					{"type": "lose_energy", "scaling": "fixed", "amount": 99},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 6, "per": "energy"},
				],
			},
		},
	},
	{
		"name": "Overwhelm",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": 3},
			{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 2},
			{"type": "gain_enhance", "scaling": "fixed", "amount": 1},
			{"type": "boost_next_attack", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 2},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 5},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 3},
					{"type": "gain_enhance", "scaling": "fixed", "amount": 2},
					{"type": "boost_next_attack", "scaling": "fixed", "amount": 5},
				],
			},
		},
	},
	{
		"name": "Shining Light",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "light", "chain"],
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {light} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 2, "per": "pips", "pip_number": 1, "where": "board"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "pips", "pip_number": 1, "where": "board"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3, "per": "pips", "pip_number": 1, "where": "board"},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5, "per": "pips", "pip_number": 1, "where": "board"},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 8, "per": "pips", "pip_number": 1, "where": "board"},
				],
			},
		},
	},
	{
		"name": "Landslide",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "discard", "terrain", "chain"],
		"effects": [
			{"type": "discard", "pick": "any", "has_pip": 3},
			{"type": "damage", "scaling": "fixed", "amount": 5, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "all", "has_pip": 3},
					{"type": "damage", "scaling": "fixed", "amount": 3, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "discard", "pick": "any", "has_pip": 3},
					{"type": "damage", "scaling": "fixed", "amount": 7, "from": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "discard", "pick": "any", "has_pip": 3},
					{"type": "damage", "scaling": "fixed", "amount": 10, "from": 0},
				],
			},
			"4": {
				"effects": [
					{"type": "shuffle_into_draw_pile", "pick": "any", "has_pip": 3},
					{"type": "damage", "scaling": "fixed", "amount": 10, "from": 0},
				],
			},
		},
	},
	{
		"name": "Snowball",
		"rarity": "common",
		"pips": [3, 3],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "draw", "ice", "chain"],
		"effects": [
			{"type": "draw_matching_pip", "count": 3, "pip_number": 3},
			{"type": "damage", "scaling": "fixed", "amount": 3, "from": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw_matching_pip", "count": 2, "pip_number": 3},
					{"type": "damage", "scaling": "fixed", "amount": 3, "from": 0},
				],
			},
			"2": {
				"effects": [
					{"type": "draw_matching_pip", "count": 3, "pip_number": 3},
					{"type": "damage", "scaling": "fixed", "amount": 5, "from": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "draw_matching_pip", "count": 3, "pip_number": 3},
					{"type": "damage", "scaling": "fixed", "amount": 8, "from": 0},
				],
			},
			"4": {
				"effects": [
					{"type": "draw_matching_pip", "count": 3, "pip_number": 3},
					{"type": "damage", "scaling": "fixed", "amount": 12, "from": 0},
				],
			},
		},
	},
	{
		"name": "Fireball",
		"rarity": "common",
		"pips": [4, 2],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "fire", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 1, "per": "pip_dominoes", "pip_number": 4, "where": "stack"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1, "per": "pip_dominoes", "pip_number": 4, "where": "hand"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 2, "per": "pip_dominoes", "pip_number": 4, "where": "stack"},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3, "per": "pip_dominoes", "pip_number": 4, "where": "stack"},
				],
			},
			"4": {
				"starts_on_top": true,
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3, "per": "pip_dominoes", "pip_number": 4, "where": "stack"},
				],
			},
		},
	},
	{
		"name": "Ball Lightning",
		"rarity": "common",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "lightning", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 5, "per": "pip_dominoes", "pip_number": 5, "where": "hand"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5, "per": "pip_dominoes", "pip_number": 5, "where": "hand", "domino_type": "attack"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 7, "per": "pip_dominoes", "pip_number": 5, "where": "hand"},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 9, "per": "pip_dominoes", "pip_number": 5, "where": "hand"},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 12, "per": "pip_dominoes", "pip_number": 5, "where": "hand"},
				],
			},
		},
	},
	{
		"name": "Eclipse",
		"rarity": "common",
		"pips": [6, 1],
		"condition": "always",
		"categories": ["non-contact", "aggressive", "discard", "dark", "chain"],
		"effects": [
			{"type": "discard", "pick": "choose", "count": 1},
			{"type": "damage", "scaling": "fixed", "amount": 6, "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 6, "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
				],
			},
			"2": {
				"effects": [
					{"type": "discard", "pick": "up_to", "count": 2},
					{"type": "damage", "scaling": "fixed", "amount": 6, "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
				],
			},
			"3": {
				"effects": [
					{"type": "discard", "pick": "up_to", "count": 3},
					{"type": "damage", "scaling": "fixed", "amount": 9, "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
				],
			},
			"4": {
				"effects": [
					{"type": "discard", "pick": "up_to", "count": 4},
					{"type": "damage", "scaling": "fixed", "amount": 12, "per": "pip_dominoes", "pip_number": 6, "where": "discard"},
				],
			},
		},
	},
	{
		"name": "Strategise",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw", "discard"],
		"effects": [
			{"type": "draw", "scaling": "fixed", "amount": 3},
			{"type": "discard", "pick": "choose", "count": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "discard", "pick": "choose", "count": 2},
					{"type": "draw", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 3},
					{"type": "discard", "pick": "choose", "count": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 4},
					{"type": "discard", "pick": "choose", "count": 1},
				],
			},
		},
	},
	{
		"name": "Enfeeble",
		"rarity": "uncommon",
		"pips": [6, 3],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "impair_enemy", "scaling": "fixed", "amount": 5},
			{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 3},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 7},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "impair_enemy", "scaling": "fixed", "amount": 10},
					{"type": "apply_vulnerable_enemy", "scaling": "fixed", "amount": 6},
				],
			},
		},
	},
	{
		"name": "Seek",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": 6},
			{"type": "find_in_stack", "pick": "hand", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 3},
					{"type": "find_in_stack", "pick": "top", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 10},
					{"type": "find_in_stack", "pick": "hand", "count": 2},
				],
			},
		},
	},
	{
		"name": "Shining Blade",
		"rarity": "rare",
		"pips": [5, 5],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "light"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": 5, "hits": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 5},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 3},
					{"type": "multi_hit", "scaling": "fixed", "amount": 5, "hits": 5},
				],
			},
		},
	},

	# ---- ephemeral: stronger than the normal kind, but discarded at the end of the turn if you do not play them
	{
		"name": "Lunge",
		"rarity": "common",
		"pips": [5, 4],
		"condition": "always",
		"categories": ["contact", "melee", "lance", "aggressive", "self-harm"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 14},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 11},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 19},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 25},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 30},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
				],
			},
		},
	},
	{
		"name": "Quick Guard",
		"rarity": "common",
		"pips": [3, 3],
		"condition": "played_0_or_fewer_this_turn",
		"categories": ["defensive"],
		"ephemeral": true,
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 10},
		],
		"levels": {
			"0": {
				"ephemeral": true,
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 5},
				],
			},
			"2": {
				"ephemeral": true,
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 14},
				],
			},
			"3": {
				"ephemeral": false,
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 17},
				],
			},
			"4": {
				"condition": "played_1_or_fewer_this_turn",
				"ephemeral": false,
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 20},
				],
			},
		},
	},
	{
		"name": "Indignation",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["aggressive", "self-harm", "fury"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": 7},
			{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 5},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 9},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 14},
					{"type": "apply_vulnerable_self", "scaling": "fixed", "amount": 1},
				],
			},
		},
	},
	{
		"name": "Quick Draw",
		"rarity": "uncommon",
		"pips": [2, 3],
		"condition": "played_0_or_fewer_this_turn",
		"categories": ["draw"],
		"ephemeral": true,
		"effects": [
			{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
				],
			},
			"2": {
				"ephemeral": false,
				"effects": [
					{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"ephemeral": false,
				"starts_on_top": true,
				"effects": [
					{"type": "draw", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "Overpower",
		"rarity": "rare",
		"pips": [6, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "discard"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 60},
			{"type": "discard_draw_pile", "pick": "top", "count": 7},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 40},
					{"type": "discard_draw_pile", "pick": "top", "count": 9},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 90},
					{"type": "discard_draw_pile", "pick": "top", "count": 5},
				],
			},
		},
	},

	# ---- weapon dominoes (rarity w): only a weapon adds them, they are never offered as rewards
	{
		"name": "Quick Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [1, 1],
		"condition": "played_0_or_fewer_this_turn",
		"categories": ["contact", "melee", "aggressive"],
		"ephemeral": true,
		"short_text": "{0}{damage} {first}",
		"long_text": "Deal {0} damage.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 9},
				],
			},
			"3": {
				"ephemeral": false,
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 13},
				],
			},
			"4": {
				"ephemeral": false,
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 19},
				],
			},
		},
	},
	{
		"name": "Heavy Blade",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [4, 5],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive"],
		"starts_on_bottom": true,
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 18},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 15},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 21},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 25},
				],
			},
			"4": {
				"starts_on_bottom": false,
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 30},
				],
			},
		},
	},
	{
		"name": "Rip and Shred",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive"],
		"effects": [
			{"type": "damage_from_played_pips", "scaling": "fixed", "amount": 1},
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
			{"type": "draw_gamble", "scaling": "fixed", "amount": 18, "else_damage": 9, "else_vulnerable": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw_gamble", "scaling": "fixed", "amount": 13, "else_damage": 6, "else_vulnerable": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "draw_gamble", "scaling": "fixed", "amount": 18, "else_damage": 9, "else_vulnerable": 2, "equal_damage": 60},
				],
			},
		},
	},
	{
		"name": "Uptick",
		"rarity": "common",
		"pips": [1, 1],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "uptick", "pick": "choose", "scaling": "fixed", "amount": 1, "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "uptick", "pick": "random", "scaling": "fixed", "amount": 1, "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "uptick", "pick": "up_to", "scaling": "fixed", "amount": 1, "count": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "uptick", "pick": "any", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "uptick", "pick": "any", "scaling": "fixed", "amount": 1},
					{"type": "gain_energy", "scaling": "fixed", "amount": 2, "from": 0},
				],
			},
		},
	},
	{
		"name": "Wild Swing",
		"rarity": "common",
		"pips": [{"unstable": [1, 5]}, {"unstable": [1, 3]}],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "gambler"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 2, "plus": 0},
			{"type": "reroll", "pick": "random", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0},
					{"type": "reroll", "pick": "random", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 2, "plus": 0},
					{"type": "reroll", "pick": "choose", "count": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 3, "plus": 0},
					{"type": "reroll", "pick": "choose", "count": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 4, "plus": 0},
					{"type": "reroll", "pick": "choose", "count": 1},
				],
			},
		},
	},

	# ---- volatile pips (extremely rare): rolled again at the start of every turn, even in the stack and the discard pile
	{
		"name": "Risky Manoeuvre",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": ["gambler", "draw"],
		"effects": [
			{"type": "risky_draw", "pick": "lowest", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "risky_draw", "pick": "highest", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "risky_draw", "pick": "lowest", "count": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "risky_draw", "pick": "lowest", "count": 3},
				],
			},
		},
	},
	{
		"name": "Unstable Shields",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": ["defensive", "gambler"],
		"effects": [
			{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "difference"},
			{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "difference"},
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "difference"},
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
				],
			},
			"3": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0},
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
				],
			},
		},
	},
	{
		"name": "Product Smash",
		"rarity": "uncommon",
		"pips": [{"volatile": [4, 6]}, {"volatile": [3, 6]}],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "gambler"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
		],
		"levels": {
			"0": {
				"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
			},
			"2": {
				"pips": [{"volatile": [4, 6]}, {"volatile": [5, 6]}],
			},
			"3": {
				"pips": [{"volatile": [5, 6]}, {"volatile": [5, 6]}],
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product", "double_if_doubles": true},
				],
			},
		},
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
			{"type": "damage", "scaling": "fixed", "amount": 4},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 7},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 11},
				],
			},
		},
	},
	{
		"name": "Hidden Blades",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"categories": ["blade"],
		"effects": [
			{"type": "add_to_hand", "scaling": "fixed", "amount": 2, "domino": "Throwing Knife", "where": "stack"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "add_to_hand", "scaling": "fixed", "amount": 1, "domino": "Throwing Knife", "where": "stack"},
				],
			},
			"2": {
				"effects": [
					{"type": "add_to_hand", "scaling": "fixed", "amount": 2, "domino": "Throwing Knife", "where": "hand", "level": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "add_to_hand", "scaling": "fixed", "amount": 3, "domino": "Throwing Knife", "where": "hand", "level": 3},
				],
			},
		},
	},
	{
		"name": "Dual Wield",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["gambler"],
		"effects": [
			{"type": "replay_from_hand", "pick": "random", "count": 1, "times": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "replay_from_hand", "pick": "random", "count": 1, "times": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "replay_from_hand", "pick": "choose", "count": 1, "times": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "replay_from_hand", "pick": "choose", "count": 1, "times": 2, "upgrade_first": true},
				],
			},
		},
	},
	{
		"name": "Berserk",
		"rarity": "uncommon",
		"pips": [6, 3],
		"condition": "always",
		"categories": ["aggressive", "fury"],
		"effects": [
			{"type": "berserk", "scaling": "fixed", "amount": 2},
			{"type": "fury", "scaling": "fixed", "amount": 6},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "berserk", "scaling": "fixed", "amount": 3},
					{"type": "fury", "scaling": "fixed", "amount": 4},
				],
			},
			"2": {
				"effects": [
					{"type": "berserk", "scaling": "fixed", "amount": 2},
					{"type": "fury", "scaling": "fixed", "amount": 8},
				],
			},
			"3": {
				"effects": [
					{"type": "berserk", "scaling": "fixed", "amount": 2},
					{"type": "fury", "scaling": "fixed", "amount": 12},
				],
			},
		},
	},
	{
		"name": "Tactical Strike",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 4, "per": "hand_skill"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3, "per": "hand_skill"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5, "per": "hand_skill"},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 7, "per": "hand_skill"},
				],
			},
		},
	},
	{
		"name": "Momentum Strike",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive", "chain"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 3, "per": "played_attack"},
		],
	},
	{
		"name": "Scrap Shield",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["defensive", "discard", "chain"],
		"effects": [
			{"type": "discard", "pick": "type", "domino_type": "attack"},
			{"type": "shield", "scaling": "fixed", "amount": 7, "from": 0},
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
			{"type": "break_shield", "scaling": "fixed", "amount": 10},
			{"type": "damage", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "break_shield", "scaling": "fixed", "amount": 5},
					{"type": "damage", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "break_shield", "scaling": "fixed", "amount": 20},
					{"type": "damage", "scaling": "fixed", "amount": 7},
				],
			},
			"3": {
				"effects": [
					{"type": "break_shield", "scaling": "fixed", "amount": 30},
					{"type": "damage", "scaling": "fixed", "amount": 10},
				],
			},
			"4": {
				"effects": [
					{"type": "break_shield"},
					{"type": "damage", "scaling": "fixed", "amount": 15},
				],
			},
		},
	},
	{
		"name": "Chop Chop",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["contact", "melee", "axe", "aggressive"],
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 2, "double_if_no_shield": true},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 3, "hits": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 4, "hits": 2, "double_if_no_shield": true},
				],
			},
			"3": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 6, "hits": 2, "double_if_no_shield": true},
				],
			},
			"4": {
				"effects": [
					{"type": "multi_hit", "scaling": "fixed", "amount": 9, "hits": 2, "double_if_no_shield": true},
				],
			},
		},
	},
	{
		"name": "Swift Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage_less_per_played", "scaling": "fixed", "amount": 14, "count": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage_less_per_played", "scaling": "fixed", "amount": 11, "count": 5},
				],
			},
			"2": {
				"effects": [
					{"type": "damage_less_per_played", "scaling": "fixed", "amount": 17, "count": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "damage_less_per_played", "scaling": "fixed", "amount": 20, "count": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage_less_per_played", "scaling": "fixed", "amount": 25, "count": 1},
				],
			},
		},
	},
	{
		"name": "Beginner's Luck",
		"rarity": "legendary",
		"pips": [0, 0],
		"condition": "always",
		"categories": ["gambler", "event"],
		"ephemeral": true,
		"effects": [
			{"type": "gain_energy", "scaling": "fixed", "amount": 6},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "gain_energy", "scaling": "fixed", "amount": 3},
				],
			},
		},
	},
	{
		"name": "Self Improvement",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "upgrade", "pick": "all", "where": "hand"},
		],
		"levels": {
			"2": {
				"starts_on_top": true,
			},
			"3": {
				"starts_on_top": true,
				"effects": [
					{"type": "upgrade", "pick": "all", "where": "hand+stack"},
				],
			},
		},
	},
	{
		"name": "Garbage",
		"rarity": "junk",
		"pips": [0, 0],
		"condition": "cannot_be_played",
		"effects": [],
	},
	{
		"name": "Ascendency",
		"rarity": "uncommon",
		"pips": [1, 3],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "upgrade", "pick": "up_to", "count": 2},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "upgrade", "pick": "random", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "upgrade", "pick": "up_to", "count": 4},
				],
			},
			"3": {
				"effects": [
					{"type": "upgrade", "pick": "any"},
				],
			},
		},
	},
	{
		"name": "Sabotage",
		"rarity": "common",
		"pips": [2, 4],
		"condition": "always",
		"categories": ["debuff"],
		"effects": [
			{"type": "discard_enemy", "pick": "planned", "count": 1},
		],
		"levels": {
			"2": {
				"effects": [
					{"type": "discard_enemy", "pick": "planned", "count": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "discard_enemy", "pick": "planned", "count": 2},
					{"type": "draw", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "discard_enemy", "pick": "planned", "count": 3},
					{"type": "draw", "scaling": "fixed", "amount": 1},
				],
			},
		},
	},
	{
		"name": "Sudden Raid",
		"rarity": "rare",
		"pips": [6, 6],
		"condition": "always",
		"categories": ["draw"],
		"effects": [
			{"type": "draw_attacks_downtick", "scaling": "fixed", "amount": 3, "count": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "draw_attacks_downtick", "scaling": "fixed", "amount": 2, "count": 2},
				],
			},
			"2": {
				"effects": [
					{"type": "draw_attacks_downtick", "scaling": "fixed", "amount": 4, "count": 4},
				],
			},
		},
	},
	{
		"name": "Death Blow",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [2, 5],
		"condition": "enemy_hp_below_yours",
		"categories": ["aggressive"],
		"starts_on_bottom": true,
		"effects": [
			{"type": "kill_enemy", "scaling": "fixed", "amount": 99},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "kill_enemy", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"condition": "enemy_hp_below_your_max_hp",
			},
			"3": {
				"condition": "enemy_hp_below_your_max_hp",
				"starts_on_bottom": false,
			},
		},
	},
	{
		"name": "Thorn Armour",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["defensive", "thorn"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 3},
			{"type": "gain_thorns", "scaling": "fixed", "amount": 3},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 1},
					{"type": "gain_thorns", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 5},
					{"type": "gain_thorns", "scaling": "fixed", "amount": 5},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 8},
					{"type": "gain_thorns", "scaling": "fixed", "amount": 8},
				],
			},
		},
	},
	{
		"name": "Defend",
		"rarity": "common",
		"pips": [0, 1],
		"condition": "always",
		"categories": ["blade", "defensive", "starter"],
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": 2, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 3, "plus": 0, "pips_used": "highest"},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 4, "plus": 0, "pips_used": "highest"},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "linear", "per_pip": 6, "plus": 0, "pips_used": "highest"},
				],
			},
		},
	},
	{
		"name": "Block",
		"rarity": "common",
		"pips": [0, 3],
		"condition": "always",
		"categories": ["blade", "defensive", "starter"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 5},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 8},
				],
			},
			"3": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 11},
				],
			},
			"4": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 15},
				],
			},
		},
	},
	{
		"name": "Accumulate",
		"rarity": "common",
		"pips": [0, 5],
		"condition": "always",
		"categories": ["blade", "defensive", "draw", "chain", "starter"],
		"effects": [
			{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
			{"type": "draw", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
				],
			},
			"2": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 1},
					{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
				],
			},
			"3": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 2},
					{"type": "shield", "scaling": "fixed", "amount": 1, "per": "hand"},
				],
			},
			"4": {
				"effects": [
					{"type": "draw", "scaling": "fixed", "amount": 2},
					{"type": "shield", "scaling": "fixed", "amount": 2, "per": "hand"},
				],
			},
		},
	},
	{
		"name": "Razor Edge",
		"rarity": "common",
		"pips": [0, 2],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "fury", "starter"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 3},
			{"type": "fury", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 1},
					{"type": "fury", "scaling": "fixed", "amount": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5},
					{"type": "fury", "scaling": "fixed", "amount": 2},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 7},
					{"type": "fury", "scaling": "fixed", "amount": 3},
				],
			},
			"4": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 5},
					{"type": "damage", "scaling": "fixed", "amount": 10},
				],
			},
		},
	},
	{
		"name": "Strike",
		"rarity": "common",
		"pips": [0, 4],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "starter"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 6},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 4},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 9},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 12},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 16},
				],
			},
		},
	},
	{
		"name": "Advancing Strike",
		"rarity": "common",
		"pips": [0, 6],
		"condition": "always",
		"categories": ["contact", "melee", "blade", "aggressive", "draw", "starter"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 8},
			{"type": "draw_attacks", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 12},
					{"type": "draw_attacks", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 16},
					{"type": "draw_attacks", "scaling": "fixed", "amount": 1},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 22},
					{"type": "draw_attacks", "scaling": "fixed", "amount": 1},
				],
			},
		},
	},
	# ==== NEW DOMINOES GO ABOVE THIS LINE (the "Create a domino" window inserts them here) ====,
	{
		"name": "Bloodthirsty",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": ["contact", "melee", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 9},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "discard", "count": 1},
			{"type": "return_on", "pick": "vulnerable"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 5},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "discard", "count": 1},
					{"type": "return_on", "pick": "vulnerable"},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 15},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "discard", "count": 1},
					{"type": "return_on", "pick": "vulnerable"},
				],
			},
		},
	},
	{
		"name": "Multifaceted Strike",
		"rarity": "uncommon",
		"pips": [1, 6],
		"condition": "6_different_pips_from_1_in_hand",
		"categories": ["contact", "aggressive"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 18},
		],
		"levels": {
			"0": {
				"condition": "7_different_pips_from_0_in_hand",
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 13},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 23},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 30},
				],
			},
		},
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
## only for that fight). owned: the character's categories.
static func can_offer(categories: Array, owned: Array, source: String = "reward") -> bool:
	if categories.has("starter") and source != "battle":
		return false
	if categories.has("event") and source != "event":
		return false
	for c in DominoSchema.CLASS_CATEGORIES:
		if categories.has(c) and not owned.has(c):
			return false
	return true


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
