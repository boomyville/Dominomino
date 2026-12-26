# Domino rules

What decides where a domino turns up, and how hard it is. The code is the authority: `scripts/domino_schema.gd`
(category groups, complexity), `Dominoes.can_offer` in `scripts/dominoes.gd`, and `scripts/classes/`.
The full list per domino is in `domino_categories.md`.

## Categories

A domino, artifact or weapon has one list, `categories`. The group a category is in says what it does.

| Group | Categories | Rule |
|---|---|---|
| Source | `starter`, `event` | starter: only the starting stack. event: only from an event |
| Class | `swordmaster`, `ranger` | the class must have it |
| Gear | `melee`, `sword`, `spear`, `axe`, `bow` | the class must have every one listed |
| Theme | `magic`, `fire`, `ice`, `lightning`, `terrain`, `light`, `dark` | the class needs at least one of those listed |
| Trait | `contact`, `non-contact`, `arrow`, `shoot`, `buff`, `debuff` | never restricts |

No categories means every class can have it.

**Sub-categories.** `melee` holds `sword`, `spear`, `axe`. `magic` holds the six elements. A class with `sword` can have
`melee` dominoes, and a class with `fire` can have `magic` ones. List the parent or the sub-category, never both.

**Effects are not categories.** Draw, discard, Fury, Thorns and so on come from what the domino does (`effect_tags.gd`).

## Rarity

`common`, `uncommon`, `rare` and `legendary` are the player's dominoes. A random reward rolls 60% common,
30% uncommon, 10% rare. `weapon` (added by equipment), `token` (made by another domino) and `junk` are never rolled.
A weapon domino lists the type of the weapon that adds it (Slash is `sword`), and the Library shows it under that type.
Tokens are not a category: the rarity already says it. The Library lists them under their own heading.

## Classes

| Class | Categories | Weapons |
|---|---|---|
| Swordmaster | `swordmaster`, `sword` | sword |
| Ranger | `ranger`, `bow` | bow |

A new class is a script in `scripts/classes/` with its own list, added to `characters.gd`. A new category must be put in
one group in `domino_schema.gd`.

## Complexity (for difficulty settings and unlocks later)

Worked out from all levels of a domino; the highest counts. A row can set `"complexity"` itself, which wins.

| Level | Meaning |
|---|---|
| 1 | plain effects (the pips added up count as plain) |
| 2 | depends on the highest, lowest, difference or product of the pips, or on a count |
| 3 | has a play condition |
| 4 | has a play condition with several parts |

Unstable or volatile pips add 1, up to 4. A row's own `"complexity"` is used as it is.

## Exclusive (Library)

With a class picked, a domino, artifact or weapon that no other class can have is **exclusive**: its name is green.
Domino sections are split into exclusive, non-exclusive and (with "Show locked") locked. This is worked out, not tagged.
