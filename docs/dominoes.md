# Dominoes (data/dominoes.json)

The file is plain JSON: no comments, no comma after the last item. In the examples below "<-" starts an explanation.

```text
THE DOMINO CATALOGUE is data/dominoes.json. To add or rebalance a domino, edit that file, or use the in-game editor: "Create a domino (dev)"
on the title screen and in Settings, or "Edit this domino (dev)" in the Library. It has drop-downs, a card preview, a Help
button with a long guide to dominoes with several effects, and (when the game runs from the Godot editor) it writes the entry
into the file for you.

---------------------------------------------------------------------------------------------------------
A DOMINO (copy this, delete what you do not need; only name, rarity and pips are required)

  {
      "name": "Slash",
      "rarity": "common",                    <- see RARITY
      "pips": [1, 4],                        <- left and right pip. Also the energy cost.
      "condition": "always",                 <- when it can be played, see CONDITION
      "short_text": "{0}{damage}",           <- small text under the domino in your hand (optional)
      "long_text": "Deal {0} damage.",       <- the sentence on the domino card (optional)
      "effects": [                           <- what it does, in order
          {"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2},
      ],
      "animation": [...], "animation_fast": [...],   <- what the character does on screen (optional)
  },

PIPS: a number from 0 to 6, always that number (stable, nearly every domino). Or a range:
  {"unstable": [1, 5]}   rolled at the start of every battle and kept for that battle
  {"volatile": [0, 6]}   rolled again every turn until the domino is played (extremely rare)
  The pips are also the energy cost, so a stronger domino should have higher pips.

RARITY:    common  uncommon  rare  legendary (starts a run)
           weapon (only a weapon adds it, add "weapon_tier": common/uncommon/rare for its strength)
           token (only another domino makes it, such as Phantom Shiv)   junk (Garbage)

CONDITION: always  cannot_be_played, or a name with a number in it (X any whole number, Y a pip 0-6):
  this turn   played_X_or_fewer_this_turn (0: the first play)  played_X_or_more_this_turn
              attacks_played_X_or_fewer_this_turn (0: only skills played)  attacks_played_X_or_more_this_turn
              skills_played_X_or_fewer_this_turn (0: only attacks played)  skills_played_X_or_more_this_turn
              last_X_played_were_attacks  last_X_played_were_skills
  battle      played_X_or_fewer_this_battle  played_X_or_more_this_battle  turn_X_or_earlier (1: the first turn)
              turn_X_or_later (2: not the first turn)  hp_lost_X_or_more_times_this_battle
              hp_lost_X_or_fewer_times_this_battle (0: no HP lost)
  hand        hand_has_X_or_fewer  hand_has_X_or_more  X_or_fewer_attacks_in_hand (0: no attack)
              X_or_more_attacks_in_hand  X_or_fewer_skills_in_hand  X_or_more_skills_in_hand  no_Y_pips_in_hand
              X_or_more_Y_pips_in_hand
  piles       stack_has_X_or_fewer  discard_has_X_or_more
  you         shield_below_X (1: no shield)  shield_X_or_more  shield_over_max_by_more_than_X  hp_below_X
              hp_above_X  hp_X_percent_or_less (50: half or less)  hp_X_percent_or_more  more_than_X_lives
              energy_X_or_more
  enemy       enemy_hp_below_X  enemy_hp_X_percent_or_less  enemy_hp_X_percent_or_more  enemy_shield_X_or_more
              (1: has shield)  enemy_shield_below_X  enemy_intends_X_or_more_damage (1: it attacks)
              enemy_intends_X_or_less_damage (0: it does not attack)
  statuses    have_at_least_X_condition_S  have_less_than_X_condition_S  enemy_has_at_least_X_condition_S
              enemy_has_less_than_X_condition_S, S a status: fury, power, boost, berserk, stalwart, regenerative,
              impair (Fury below 0) or any status added to combatant.gd. A status that is only on or off ignores X.
              e.g. "have_at_least_3_condition_fury". Not in the "Create a domino" drop-down: type these.

EFFECT: {"type": ..., "scaling": ..., plus the numbers that scaling needs, plus optional extras}
  "scaling" decides the number the effect uses. s = the two pips added up (0 to 12):
      linear         per_pip * s + plus          {"scaling": "linear", "per_pip": 1, "plus": 2}
      rounded        the same, rounded, at least 1
      divided_up     ceil(s / pips_per_point) + plus
      divided_down   floor(s / pips_per_point) + plus
      fixed          amount (the pips do not matter)   {"scaling": "fixed", "amount": 1}
      (no scaling at all = the effect has no number, such as reroll)
  "pips_used": sum (the default) | highest | lowest | difference | product, the number s is made from

  TYPE                          WHAT IT DOES
  damage                        deal damage
  multi_hit                     damage, "hits": how many times
  damage_double_vs_no_shield    damage, doubled when the enemy has no shield
  damage_from_played_pips       damage = the pips of every domino you played this turn
  shield / max_shield           gain shield / raise the shield cap
  break_shield                  remove all of the enemy's shield
  heal / gain_lives / pay_life  heal HP / gain a life / lose a life (pair pay_life with more_than_1_lives)
  self_damage                   lose HP
  draw / draw_attacks           draw dominoes / draw attack dominoes from the stack
  find_in_stack                 look through the stack and take one
  power / boost_next_attack / fury  strength: permanent / next attack only / this battle
  gain_energy / lose_energy     energy
  end_turn                      playing it ends your turn
  impair_self / impair_enemy    a status on you / on the enemy
  generate_dominoes             add random dominoes to the stack
  add_to_hand                   "domino": a name from this file, "amount": how many
  replay_from_hand              play dominoes from your hand again: "pick": equipment or random, "count", "times"
  discard / reroll / uptick / upgrade / mark   do something TO dominoes. "pick" says which ones:
       all (your hand; "where": "hand+stack" adds your stack) | type ("domino_type": every attack or skill) | random ("count")
       choose (you pick exactly "count") | up_to (you pick at most "count") | any (you pick as many as you like)
       discard: gone    reroll: roll the pips again    uptick: both pips +amount for the battle (max 6), "amount" via "scaling"
       upgrade: one level for the battle    mark: "mark_kind" burned / electrified / frostbite / petrified, "amount" its number
       {"type": "uptick", "pick": "random", "count": 3, "scaling": "fixed", "amount": 1}   uptick 3 random dominoes
  lose_fury                     lose all your Fury ("pick": lose or lose_impair); it produces the Fury lost
  discard_enemy                 "pick": planned or random, "count": the enemy (a custom one, enemies.gd) discards dominoes from its hand
  berserk                       only attacks can be played this turn

  CHAINING (effects/link.gd): any effect with a number can be done once for every point of something.
    "per": what to count now: shield, fury, hand, hand_skill, hand_attack, played_attack, played_skill, hp_lost, hp_lost_turn,
           attacked_or_lost, or pips (with "pip_number" 1-6 and "where": board or hand)
           {"type": "damage", "scaling": "fixed", "amount": 2, "per": "hand_skill"}   2 damage for every skill in your hand
    Missing HP: "missing_X_hp" (once for every X HP you are missing) or "missing_X_percent_hp" (every X% of max HP), rounded down.
    "from": the number of an EARLIER effect of the domino (0 is the first) that produces something: discard, reroll, uptick, upgrade or mark
           (the dominoes it did it to) and lose_fury (the Fury lost)
           {"type": "discard", "pick": "up_to", "count": 3}, {"type": "shield", "scaling": "fixed", "amount": 4, "from": 0}
  An ATTACK is a domino with an attack effect, a SKILL has none (DominoData.type).

OTHER KEYS
  "categories": ["contact", "melee"]   what kind of domino it is and where it can turn up, see CATEGORIES in
                          domino_schema.gd. An attack is "contact" (Thorns hurt the attacker) or "non-contact"; with
                          neither, a row that has "categories" is non-contact, a row without them is contact.
  "complexity": 3         only to overrule the automatic level 1-4 (DominoSchema.complexity)
  "retired": true         out of the game: never rolled, never in the starting deck (keep the row: saved games use the positions)
  "ephemeral": true       discarded at the end of the turn if you do not play it
  "starts_on_top": true   starts on top of the stack
  "animation": a template with its blanks filled in, {"template": "melee", "hit": "Slash1", "tint": "#ff0000"},
                          or steps of its own like [["move_to_enemy", 24], "slash", ["fx", "Strike1", {"wait": 8}],
                          "damage_enemy", "return_to_base"]. All the steps are in scripts/anim/actions.gd.
  "animation_fast":       steps for animation speed Fast (not needed with a template, it has its own)

---------------------------------------------------------------------------------------------------------
ANIMATION TEMPLATES (data/animation_templates.json; the animation studio has a "Template" list)

  template          what happens                                                     blanks (all optional)
  melee             runs to the enemy, pose, effect on it, damage, back              pose, hit, tint
  melee_knockback   the same, and the enemy is pushed back                           pose, hit, tint, distance
  spell             stays, pose, effect, then the domino's effects                   pose, fx, on (user/target), tint
  spell_jump        the same while jumping                                           pose, fx, on, tint, height
  mega_spell        pose, board fades out, camera to the enemy, effect, damage,      pose, hit, tint, scale
                    board and camera come back

  An empty effect blank plays no effect. A template changes once and every domino that names it follows. New templates:
  add them to the file; "$name" in the steps is the value of the blank "name".
  "short_text" / "long_text": templates like "{0}{damage}", see desc_text.gd.

LEVELS: a domino is written ONCE. A value that changes with the level is a list with one entry per level, entry 0 first:
  common 0-4 (five entries), uncommon 0-3, rare 0-2, legendary 0-1. Level 1 is the normal domino, 0 the downgrade.
  A weapon or token uses its "weapon_tier". A domino with one level (junk) has no lists.
      {"type": "damage", "scaling": "fixed", "amount": [5, 7, 10, 15, 20]},     a plain value is the same on every level
      {"type": "end_turn", ...}  ->  {"type": ["end_turn", null, null]},         "type": null = not on that level
      {"type": "reroll", "pick": ["random", "choose", "up_to"], "count": [1, 1, 2]},    a null key is left out
  "pips", "condition", "ephemeral", "contact", "starts_on_top", "starts_on_bottom", "short_text" and "long_text" work
  the same way:  "ephemeral": [true, false, false],  "pips": [[1, 1], [1, 1], [0, 0]]
  If the ORDER of the effects changes between levels, give "effects" a whole list for each level:
      "effects": [ [level 0 effects], [level 1 effects], [level 2 effects] ],
  "from": the position is counted among the effects that level has.
  Every level must be there: tests/test_schema.gd fails if a domino has levels and one is missing.

NOTES
  * To take a domino out of the game, give it "retired": true (do not delete the row: it would move the others)
  * Add new dominoes at the END of the list. Garbage must stay at index 93 (the const GARBAGE in scripts/dominoes.gd): saved games
    remember dominoes by their position in this list.
  * Tables of every key and value are in scripts/domino_schema.gd, which turns the file into the short
    rows the engine uses (Dominoes.TY). A typo is reported in the Godot output with the domino's name.
---------------------------------------------------------------------------------------------------------
```

## Groups in the file
The list is not sorted, and must not be: saved games use the positions. Roughly in order: the normal dominoes; ephemeral ones
(stronger, discarded at the end of the turn if not played); weapon dominoes (rarity "weapon", never offered as rewards); volatile
pips (rolled again every turn); equipment and dominoes that care about types; more weapons and the legendary dominoes; newer ones.
