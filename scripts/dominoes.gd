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
##     "per": what to count now: shield, fury, hand_skill, hand_attack, played_attack, played_skill, hp_lost, hp_lost_turn,
##            attacked_or_lost, or pips (with "pip_number" 1-6 and "where": board or hand)
##            {"type": "damage", "scaling": "fixed", "amount": 2, "per": "hand_skill"}   2 damage for every skill in your hand
##     "from": the number of an EARLIER effect of the domino (0 is the first) that produces something: discard, reroll, uptick, upgrade or mark
##            (the dominoes it did it to) and lose_fury (the Fury lost)
##            {"type": "discard", "pick": "up_to", "count": 3}, {"type": "shield", "scaling": "fixed", "amount": 4, "from": 0}
##   An ATTACK is a domino with an attack effect, a SKILL has none (DominoData.type).
##
## OTHER KEYS
##   "categories": ["contact", "melee"]   what kind of domino it is: "contact" = an attack that touches its target, so Thorns hurt the
##                           attacker (an attack WITHOUT it does not trigger Thorns); "melee" = close combat. A row without "categories"
##                           is "contact" if it is an attack, unless it says "contact": false (the old way, a ranged attack)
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
##   * Add new dominoes at the END (above the marker line). Garbage must stay at index 126: saved games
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
		"categories": ["contact"],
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
		"categories": ["contact", "melee"],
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
		"categories": ["contact"],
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
		"categories": [],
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
		"pips": [2, 4],
		"condition": "always",
		"categories": [],
		"effects": [
			{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
			{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
				],
			},
			"2": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0},
				],
			},
			"3": {
				"effects": [
					{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"},
					{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0},
				],
			},
		},
	},
	{
		"name": "Brace",
		"rarity": "common",
		"pips": [2, 2],
		"condition": "always",
		"categories": ["melee"],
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
		"categories": [],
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
		"categories": ["melee"],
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
		"pips": [2, 3],
		"condition": "always",
		"categories": [],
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
		"name": "Scout",
		"retired": true,
		"rarity": "uncommon",
		"pips": [2, 0],
		"condition": "always",
		"effects": [
			{"type": "find_in_stack", "scaling": "fixed", "amount": 1},
			{"type": "shield", "scaling": "divided_down", "pips_per_point": 3, "plus": 1},
		],
	},
	{
		"name": "War Cry",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": [],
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
		"categories": ["melee"],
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
		"name": "Mend",
		"retired": true,
		"rarity": "common",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "heal", "scaling": "linear", "per_pip": 1, "plus": 2},
		],
	},
	{
		"name": "Chaotic Force",
		"rarity": "uncommon",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"categories": [],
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
		"name": "Loaded Dice",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"effects": [
			{"type": "reroll", "pick": "choose", "count": 1},
			{"type": "draw", "scaling": "fixed", "amount": 2},
		],
	},
	{
		"name": "Regenerate",
		"rarity": "rare",
		"pips": [1, 2],
		"condition": "always",
		"categories": [],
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
		"categories": [],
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
		"categories": ["melee"],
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
		"name": "Precision",
		"retired": true,
		"rarity": "uncommon",
		"pips": [3, 1],
		"condition": "always",
		"effects": [
			{"type": "boost_next_attack", "scaling": "divided_up", "pips_per_point": 2, "plus": 3},
			{"type": "draw", "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Lifesteal",
		"retired": true,
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "divided_up", "pips_per_point": 2, "plus": 2},
			{"type": "heal", "scaling": "divided_down", "pips_per_point": 3, "plus": 1},
		],
	},
	{
		"name": "Enrage",
		"rarity": "common",
		"pips": [2, 4],
		"condition": "always",
		"categories": [],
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
		"categories": [],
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
		"categories": ["melee"],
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
		"categories": ["melee"],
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
		"name": "Cheap Shot",
		"retired": true,
		"rarity": "common",
		"pips": [2, 4],
		"condition": "played_0_or_fewer_this_turn",
		"short_text": "{0}{damage} {first}",
		"long_text": "Deal {0} damage.",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.2, "plus": 4},
		],
	},
	{
		"name": "Opening Guard",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"categories": ["melee"],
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
		"categories": ["melee"],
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
		"categories": ["melee"],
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
		"name": "Light Hands",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "hand_has_3_or_fewer",
		"effects": [
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 3},
		],
	},
	{
		"name": "Clean Hands",
		"rarity": "uncommon",
		"pips": [1, 1],
		"condition": "always",
		"categories": [],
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
		"name": "En Garde",
		"rarity": "common",
		"pips": [3, 4],
		"condition": "always",
		"categories": ["melee"],
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 6},
			{"type": "shield", "scaling": "fixed", "amount": 6},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 3},
					{"type": "shield", "scaling": "fixed", "amount": 3},
				],
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 8},
					{"type": "shield", "scaling": "fixed", "amount": 8},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 10},
					{"type": "shield", "scaling": "fixed", "amount": 10},
				],
			},
			"4": {
				"effects": [
					{"type": "damage", "scaling": "fixed", "amount": 13},
					{"type": "shield", "scaling": "fixed", "amount": 13},
				],
			},
		},
	},
	{
		"name": "Steady Guard",
		"retired": true,
		"rarity": "common",
		"pips": [2, 4],
		"condition": "0_or_fewer_attacks_in_hand",
		"effects": [
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 3},
			{"type": "heal", "scaling": "rounded", "per_pip": 0.25, "plus": 1},
		],
	},
	{
		"name": "Finishing Blow",
		"rarity": "uncommon",
		"pips": [5, 6],
		"condition": "always",
		"categories": ["melee"],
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
		"categories": ["melee"],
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
		"name": "Spite",
		"retired": true,
		"rarity": "common",
		"pips": [1, 5],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 0.25, "plus": 1},
		],
	},
	{
		"name": "Glow Up",
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "always",
		"categories": [],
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
		"categories": [],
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
		"name": "Quick Patch",
		"retired": true,
		"rarity": "common",
		"pips": [4, 1],
		"condition": "hp_50_percent_or_less",
		"effects": [
			{"type": "heal", "scaling": "rounded", "per_pip": 1.2, "plus": 4},
		],
	},
	{
		"name": "Rummage",
		"rarity": "common",
		"pips": [3, 1],
		"condition": "always",
		"effects": [
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 3},
			{"type": "discard", "pick": "choose", "count": 1},
		],
	},
	{
		"name": "Cover Drive",
		"rarity": "common",
		"pips": [4, 4],
		"condition": "always",
		"categories": ["melee"],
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
		"rarity": "common",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "reroll", "pick": "all"},
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 2},
		],
	},
	{
		"name": "Seething Rage",
		"rarity": "uncommon",
		"pips": [3, 2],
		"condition": "always",
		"categories": [],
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
		"categories": [],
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
		"categories": ["contact"],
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
		"pips": [3, 4],
		"condition": "always",
		"categories": ["contact"],
		"effects": [
			{"type": "fury", "scaling": "fixed", "amount": 2},
			{"type": "damage", "scaling": "fixed", "amount": 3},
			{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack_ephemeral", "count": 1},
		],
		"levels": {
			"0": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 1},
					{"type": "damage", "scaling": "fixed", "amount": 1},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack_ephemeral", "count": 1},
				],
			},
			"2": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 3},
					{"type": "damage", "scaling": "fixed", "amount": 4},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack_ephemeral", "count": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "fury", "scaling": "fixed", "amount": 4},
					{"type": "damage", "scaling": "fixed", "amount": 7},
					{"type": "copy_self", "scaling": "fixed", "amount": 0, "pick": "stack", "count": 1},
				],
			},
		},
	},
	{
		"name": "Crippling Blow",
		"retired": true,
		"rarity": "uncommon",
		"pips": [4, 3],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 0.75, "plus": 2},
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
		],
	},
	{
		"name": "Debilitate",
		"rarity": "uncommon",
		"pips": [4, 5],
		"condition": "always",
		"categories": [],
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
		"name": "Battle Lust",
		"retired": true,
		"rarity": "uncommon",
		"pips": [6, 2],
		"condition": "always",
		"effects": [
			{"type": "fury", "scaling": "rounded", "per_pip": 0.8, "plus": 3},
			{"type": "self_damage", "scaling": "rounded", "per_pip": 0, "plus": 2},
		],
	},
	{
		"name": "Iron Will",
		"rarity": "uncommon",
		"pips": [2, 4],
		"condition": "always",
		"categories": [],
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
		"name": "Hard Bargain",
		"retired": true,
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.8, "plus": 5},
			{"type": "impair_self", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
		],
	},
	{
		"name": "Veteran's Edge",
		"retired": true,
		"rarity": "uncommon",
		"pips": [4, 3],
		"condition": "played_9_or_more_this_battle",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.7, "plus": 5},
		],
	},
	{
		"name": "Last Stand",
		"rarity": "uncommon",
		"pips": [1, 6],
		"condition": "always",
		"categories": [],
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
		"name": "Bare Knuckle",
		"retired": true,
		"rarity": "uncommon",
		"pips": [6, 2],
		"condition": "hand_has_3_or_fewer",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 2, "plus": 5},
		],
	},
	{
		"name": "Meditate",
		"retired": true,
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "0_or_fewer_attacks_in_hand",
		"effects": [
			{"type": "heal", "scaling": "rounded", "per_pip": 0.8, "plus": 3},
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 1},
		],
	},
	{
		"name": "Levelheaded",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"categories": [],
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
		"name": "Whirlwind",
		"retired": true,
		"rarity": "uncommon",
		"pips": [4, 1],
		"condition": "shield_below_1",
		"effects": [
			{"type": "multi_hit", "scaling": "rounded", "per_pip": 0.5, "plus": 1, "hits": 3},
		],
	},
	{
		"name": "Spare Parts",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "generate_dominoes", "scaling": "rounded", "per_pip": 0, "plus": 1},
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Calm Mind",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "hand_has_3_or_fewer",
		"effects": [
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 5},
		],
	},
	{
		"name": "Overclock",
		"retired": true,
		"rarity": "uncommon",
		"pips": [5, 1],
		"condition": "always",
		"effects": [
			{"type": "power", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
			{"type": "self_damage", "scaling": "rounded", "per_pip": 0, "plus": 2},
		],
	},
	{
		"name": "Mulligan",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "hand_has_6_or_more",
		"effects": [
			{"type": "reroll", "pick": "all"},
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 3},
		],
	},
	{
		"name": "Shatter",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"categories": ["contact"],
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
		"categories": ["contact"],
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
		"effects": [
			{"type": "gain_lives", "scaling": "rounded", "per_pip": 0, "plus": 2},
			{"type": "generate_dominoes", "scaling": "rounded", "per_pip": 0, "plus": 2},
		],
	},
	{
		"name": "Stampede",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"effects": [
			{"type": "multi_hit", "scaling": "rounded", "per_pip": 0.6, "plus": 2, "hits": 3},
			{"type": "fury", "scaling": "rounded", "per_pip": 0.6, "plus": 2},
		],
	},
	{
		"name": "Annihilate",
		"rarity": "rare",
		"pips": [4, 5],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.5, "plus": 4},
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
		],
	},
	{
		"name": "Bulwark of Ages",
		"rarity": "rare",
		"pips": [6, 1],
		"condition": "always",
		"effects": [
			{"type": "shield", "scaling": "rounded", "per_pip": 1.5, "plus": 5},
			{"type": "max_shield", "scaling": "rounded", "per_pip": 0.5, "plus": 2},
		],
	},
	{
		"name": "Phoenix Draught",
		"rarity": "rare",
		"pips": [5, 4],
		"condition": "always",
		"effects": [
			{"type": "heal", "scaling": "rounded", "per_pip": 2, "plus": 6},
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 2},
			{"type": "shield", "scaling": "rounded", "per_pip": 0.5, "plus": 2},
		],
	},
	{
		"name": "Blood Frenzy",
		"rarity": "rare",
		"pips": [1, 6],
		"condition": "always",
		"effects": [
			{"type": "fury", "scaling": "rounded", "per_pip": 1, "plus": 3},
			{"type": "damage", "scaling": "rounded", "per_pip": 1, "plus": 2},
			{"type": "self_damage", "scaling": "rounded", "per_pip": 0, "plus": 3},
		],
	},
	{
		"name": "Time Warp",
		"rarity": "rare",
		"pips": [3, 2],
		"condition": "always",
		"effects": [
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 3},
			{"type": "boost_next_attack", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Warlord",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"effects": [
			{"type": "power", "scaling": "rounded", "per_pip": 0.25, "plus": 1},
			{"type": "fury", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
		],
	},
	{
		"name": "Grand Design",
		"rarity": "rare",
		"pips": [2, 2],
		"condition": "always",
		"effects": [
			{"type": "find_in_stack"},
			{"type": "find_in_stack"},
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Soul Rend",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1, "plus": 4},
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 0.5, "plus": 1},
			{"type": "heal", "scaling": "rounded", "per_pip": 0.25, "plus": 1},
		],
	},
	{
		"name": "Fortress",
		"rarity": "rare",
		"pips": [4, 1],
		"condition": "shield_below_1",
		"effects": [
			{"type": "shield", "scaling": "rounded", "per_pip": 2.5, "plus": 8},
		],
	},
	{
		"name": "Pure Heart",
		"rarity": "rare",
		"pips": [5, 1],
		"condition": "hp_lost_0_or_fewer_times_this_battle",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 3, "plus": 7},
		],
	},
	{
		"name": "Fortune's Wheel",
		"rarity": "rare",
		"pips": [1, 5],
		"condition": "always",
		"effects": [
			{"type": "reroll", "pick": "all"},
			{"type": "draw", "scaling": "rounded", "per_pip": 0, "plus": 3},
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Hundred Cuts",
		"rarity": "rare",
		"pips": [4, 1],
		"condition": "no_6_pips_in_hand",
		"effects": [
			{"type": "multi_hit", "scaling": "rounded", "per_pip": 1, "plus": 2, "hits": 3},
		],
	},
	{
		"name": "Dominion",
		"rarity": "rare",
		"pips": [5, 3],
		"condition": "hand_has_6_or_more",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.5, "plus": 5},
			{"type": "shield", "scaling": "rounded", "per_pip": 1.25, "plus": 3},
		],
	},
	{
		"name": "Last Gasp",
		"rarity": "rare",
		"pips": [4, 2],
		"condition": "hp_50_percent_or_less",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 3.5, "plus": 8},
			{"type": "self_damage", "scaling": "rounded", "per_pip": 0, "plus": 4},
		],
	},
	{
		"name": "Overwhelm",
		"rarity": "rare",
		"pips": [3, 4],
		"condition": "always",
		"effects": [
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 1, "plus": 2},
			{"type": "boost_next_attack", "scaling": "rounded", "per_pip": 0.75, "plus": 3},
		],
	},
	{
		"name": "Ascension",
		"rarity": "rare",
		"pips": [3, 3],
		"condition": "always",
		"effects": [
			{"type": "fury", "scaling": "rounded", "per_pip": 0.5, "plus": 2},
			{"type": "power", "scaling": "rounded", "per_pip": 0.25, "plus": 0},
			{"type": "max_shield", "scaling": "rounded", "per_pip": 0, "plus": 0},
		],
	},

	# ---- elements: damage for every pip of one number (1 light, 2 earth, 3 water, 4 fire, 5 lightning, 6 darkness)
	{
		"name": "Sunburst",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {light} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 2, "per": "pips", "pip_number": 1, "where": "board"},
		],
	},
	{
		"name": "Landslide",
		"rarity": "common",
		"pips": [2, 3],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {earth} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 2, "per": "pips", "pip_number": 2, "where": "board"},
		],
	},
	{
		"name": "Tidal Crash",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {water} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 3, "per": "pips", "pip_number": 3, "where": "board"},
		],
	},
	{
		"name": "Inferno",
		"rarity": "uncommon",
		"pips": [4, 2],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {fire} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 3, "per": "pips", "pip_number": 4, "where": "board"},
		],
	},
	{
		"name": "Fireball",
		"contact": false,
		"rarity": "rare",
		"pips": [4, 4],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {fire} pip on the board: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 6, "per": "pips", "pip_number": 4, "where": "board"},
		],
	},
	{
		"name": "Thunderclap",
		"rarity": "uncommon",
		"pips": [5, 1],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {lightning} pip in your hand: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 4, "per": "pips", "pip_number": 5, "where": "hand"},
		],
	},
	{
		"name": "Eclipse",
		"rarity": "uncommon",
		"pips": [6, 1],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {v0} damage for each {darkness} pip in your hand: {0} now.",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 4, "per": "pips", "pip_number": 6, "where": "hand"},
		],
	},

	# ---- paid for with a life (cannot be played when you have only 1 life)
	{
		"name": "Blood Pact",
		"retired": true,
		"rarity": "uncommon",
		"pips": [3, 5],
		"condition": "more_than_1_lives",
		"effects": [
			{"type": "pay_life", "scaling": "fixed", "amount": 1},
			{"type": "damage", "scaling": "rounded", "per_pip": 2.4, "plus": 7},
		],
	},
	{
		"name": "Strategise",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"categories": [],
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
		"name": "Hex of Ruin",
		"rarity": "uncommon",
		"pips": [6, 2],
		"condition": "more_than_1_lives",
		"effects": [
			{"type": "pay_life", "scaling": "fixed", "amount": 1},
			{"type": "impair_enemy", "scaling": "rounded", "per_pip": 1.75, "plus": 6},
		],
	},
	{
		"name": "Crimson Ritual",
		"rarity": "rare",
		"pips": [4, 3],
		"condition": "more_than_1_lives",
		"effects": [
			{"type": "pay_life", "scaling": "fixed", "amount": 1},
			{"type": "fury", "scaling": "rounded", "per_pip": 1.2, "plus": 5},
			{"type": "power", "scaling": "rounded", "per_pip": 0.3, "plus": 1},
		],
	},
	{
		"name": "Sacrificial Blade",
		"rarity": "rare",
		"pips": [6, 2],
		"condition": "more_than_1_lives",
		"effects": [
			{"type": "pay_life", "scaling": "fixed", "amount": 1},
			{"type": "multi_hit", "scaling": "rounded", "per_pip": 1.2, "plus": 3, "hits": 3},
		],
	},

	# ---- ephemeral: stronger than the normal kind, but discarded at the end of the turn if you do not play them
	{
		"name": "Lunge",
		"rarity": "common",
		"pips": [5, 4],
		"condition": "always",
		"categories": [],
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
		"ephemeral": true,
		"categories": [],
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
		"name": "Focus",
		"rarity": "uncommon",
		"pips": [5, 3],
		"condition": "always",
		"ephemeral": true,
		"effects": [
			{"type": "fury", "scaling": "rounded", "per_pip": 1, "plus": 3},
		],
	},
	{
		"name": "Quick Draw",
		"rarity": "uncommon",
		"pips": [3, 3],
		"condition": "always",
		"ephemeral": true,
		"effects": [
			{"type": "draw", "scaling": "rounded", "per_pip": 0.5, "plus": 5},
		],
	},
	{
		"name": "Overpower",
		"rarity": "rare",
		"pips": [3, 2],
		"condition": "always",
		"ephemeral": true,
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 3, "plus": 9},
		],
	},

	# ---- weapon dominoes (rarity w): only a weapon adds them, they are never offered as rewards
	{
		"name": "Quick Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [1, 1],
		"condition": "played_0_or_fewer_this_turn",
		"ephemeral": true,
		"short_text": "{0}{damage} {first}",
		"long_text": "Deal {0} damage.",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 2, "plus": 1},
		],
	},
	{
		"name": "Heavy Blade",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [4, 3],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 2, "plus": 5},
		],
	},
	{
		"name": "Guard Stance",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"ephemeral": true,
		"effects": [
			{"type": "shield", "scaling": "rounded", "per_pip": 1, "plus": 4},
			{"type": "damage", "scaling": "rounded", "per_pip": 1.2, "plus": 3},
		],
	},
	{
		"name": "Rip and Shred",
		"rarity": "weapon",
		"weapon_tier": "uncommon",
		"pips": [3, 2],
		"condition": "always",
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
		"effects": [
			{"type": "multi_hit", "scaling": "fixed", "amount": 4, "hits": 3},
		],
	},

	# ---- unstable pips: a range, rolled at the start of each battle and kept for the whole battle
	{
		"name": "Uptick",
		"rarity": "common",
		"pips": [1, 1],
		"condition": "always",
		"effects": [
			{"type": "uptick", "pick": "choose", "count": 1, "scaling": "fixed", "amount": 1},
		],
	},
	{
		"name": "Wild Swing",
		"rarity": "common",
		"pips": [{"unstable": [1, 5]}, {"unstable": [1, 3]}],
		"condition": "always",
		"categories": ["contact"],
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
	{
		"name": "Lucky Guard",
		"retired": true,
		"rarity": "common",
		"pips": [{"unstable": [2, 6]}, {"unstable": [1, 4]}],
		"condition": "always",
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": 3, "plus": 2, "pips_used": "lowest"},
		],
	},
	{
		"name": "Skew Strike",
		"rarity": "uncommon",
		"pips": [{"unstable": [0, 6]}, {"unstable": [0, 6]}],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 3, "plus": 3, "pips_used": "difference"},
		],
	},
	{
		"name": "Rolling Thunder",
		"rarity": "uncommon",
		"pips": [{"unstable": [2, 5]}, {"unstable": [2, 5]}],
		"condition": "always",
		"effects": [
			{"type": "multi_hit", "scaling": "linear", "per_pip": 2, "plus": 2, "hits": 2, "pips_used": "lowest"},
		],
	},
	{
		"name": "Chaos Force",
		"rarity": "rare",
		"pips": [{"unstable": [1, 6]}, 6],
		"condition": "always",
		"effects": [
			{"type": "power", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
		],
	},

	# ---- volatile pips (extremely rare): rolled again at the start of every turn, even in the stack and the discard pile
	{
		"name": "Risky Manoeuvre",
		"rarity": "rare",
		"pips": [{"volatile": [3, 6]}, {"volatile": [3, 6]}],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
		],
	},
	{
		"name": "Flakey Shield",
		"rarity": "rare",
		"pips": [{"volatile": [1, 6]}, {"volatile": [1, 6]}],
		"condition": "always",
		"effects": [
			{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 4, "pips_used": "difference"},
			{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 1, "pips_used": "lowest"},
			{"type": "draw", "scaling": "fixed", "amount": 2},
		],
	},
	{
		"name": "Product Smash",
		"rarity": "rare",
		"pips": [{"volatile": [4, 6]}, {"volatile": [3, 6]}],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "product"},
		],
	},
	{
		"name": "Fickle Fury",
		"rarity": "rare",
		"pips": [{"volatile": [1, 5]}, {"volatile": [1, 5]}],
		"condition": "always",
		"effects": [
			{"type": "fury", "scaling": "linear", "per_pip": 1, "plus": 2, "pips_used": "highest"},
			{"type": "draw", "scaling": "fixed", "amount": 1},
		],
	},

	# ---- equipment, skills and attacks: the weapon domino that replaces Slash, and dominoes that care about types
	{
		"name": "Sword Slash",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [1, 4],
		"condition": "always",
		"short_text": "{0}{damage}",
		"long_text": "Deal {0} damage.",
		"animation": [["move_to_enemy", 24], "slash", ["fx", "strike", {"wait": 8, "tint": "#ff9090"}], "damage_enemy", "return_to_base"],
		"animation_fast": ["slash"],
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2},
		],
	},
	{
		"name": "Phantom Shiv",
		"rarity": "token",
		"pips": [1, 1],
		"condition": "always",
		"ephemeral": true,
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2},
		],
	},
	{
		"name": "Phantom Blades",
		"rarity": "uncommon",
		"pips": [2, 1],
		"condition": "always",
		"effects": [
			{"type": "add_to_hand", "scaling": "fixed", "amount": 3, "domino": "Phantom Shiv"},
		],
	},
	{
		"name": "Dual Wield",
		"rarity": "uncommon",
		"pips": [1, 2],
		"condition": "always",
		"effects": [
			{"type": "replay_from_hand", "pick": "equipment", "count": 1, "times": 2},
		],
	},
	{
		"name": "Salvo",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"effects": [
			{"type": "replay_from_hand", "pick": "random", "count": 2, "times": 1},
		],
	},
	{
		"name": "Berserk",
		"rarity": "uncommon",
		"pips": [2, 3],
		"condition": "skills_played_0_or_fewer_this_turn",
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 1},
			{"type": "fury", "scaling": "fixed", "amount": 5},
			{"type": "berserk", "scaling": "fixed", "amount": 1},
		],
		"levels": {
			"0": {
				"condition": "played_0_or_fewer_this_turn",
			},
			"2": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 1},
					{"type": "fury", "scaling": "fixed", "amount": 7},
					{"type": "berserk", "scaling": "fixed", "amount": 1},
				],
			},
			"3": {
				"effects": [
					{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 1},
					{"type": "fury", "scaling": "fixed", "amount": 7},
					{"type": "berserk", "scaling": "fixed", "amount": 1},
					{"type": "draw_attacks", "scaling": "fixed", "amount": 2},
				],
			},
		},
	},
	{
		"name": "Tactician's Strike",
		"rarity": "common",
		"pips": [1, 2],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 2, "per": "hand_skill"},
		],
	},
	{
		"name": "Momentum Strike",
		"rarity": "common",
		"pips": [1, 3],
		"condition": "always",
		"effects": [
			{"type": "damage", "scaling": "fixed", "amount": 3, "per": "played_attack"},
		],
	},
	{
		"name": "Scrap Shield",
		"rarity": "uncommon",
		"pips": [2, 2],
		"condition": "always",
		"effects": [
			{"type": "discard", "pick": "type", "domino_type": "attack"},
			{"type": "shield", "scaling": "fixed", "amount": 7, "from": 0},
		],
	},

	# ---- more weapons, and the legendary domino that starts a run
	{
		"name": "Rapier Thrust",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 3],
		"condition": "always",
		"effects": [
			{"type": "break_shield"},
			{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2},
		],
	},
	{
		"name": "Machete Chop",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 2],
		"condition": "always",
		"effects": [
			{"type": "damage_double_vs_no_shield", "scaling": "linear", "per_pip": 1, "plus": 1},
		],
	},
	{
		"name": "Swift Strike",
		"rarity": "weapon",
		"weapon_tier": "common",
		"pips": [2, 2],
		"condition": "turn_1_or_earlier",
		"effects": [
			{"type": "damage", "scaling": "linear", "per_pip": 2, "plus": 2},
			{"type": "draw", "scaling": "fixed", "amount": 3},
			{"type": "discard", "pick": "random", "count": 3},
		],
	},
	{
		"name": "Beginner's Luck",
		"rarity": "legendary",
		"pips": [0, 0],
		"condition": "always",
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
	# ==== NEW DOMINOES GO ABOVE THIS LINE (the "Create a domino" window inserts them here) ====
]

## Index of Garbage: always at this position (saved games remember dominoes by position, so new dominoes go after it).
const GARBAGE := 126

const DominoData = preload("res://scripts/domino_data.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const ConditionFactory = preload("res://scripts/conditions/condition_factory.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")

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
		if d.contact and d.has_attack():
			d.categories = ["contact"]
	return d


## A random kind of domino (never Garbage or a weapon domino): 60% common, 30% uncommon, 10% rare.
## Pass the game's RandomNumberGenerator to make it repeatable from the seed.
## exclude: kinds (ids) not to pick, so a shop or a reward screen does not offer the same domino twice.
static func rand_type(rng: RandomNumberGenerator = null, exclude: Array = []) -> int:
	var x: float = rng.randf() if rng != null else randf()
	var r := "c" if x < 0.6 else ("u" if x < 0.9 else "r")
	return rand_type_of(r, rng, exclude)


## A random kind of this rarity.
static func rand_type_of(r: String, rng: RandomNumberGenerator = null, exclude: Array = []) -> int:
	var pool := []
	for i in TY.size():
		if TY[i].r == r and not exclude.has(i) and not TY[i].get("ret", false):
			pool.append(i)
	if pool.is_empty():       # everything of this rarity is excluded: allow repeats rather than fail
		for i in TY.size():
			if TY[i].r == r and not TY[i].get("ret", false):
				pool.append(i)
	var k: int = rng.randi() if rng != null else randi()
	return pool[k % pool.size()]


## Position of a kind in the catalogue by its name (-1 if there is none).
static func index_of(title: String) -> int:
	for i in TY.size():
		if TY[i].n == title:
			return i
	return -1
