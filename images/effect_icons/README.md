# Helper icons

The small icons shown next to numbers: a heart for heal, a sword for damage, a shield for shield. There is a
fixed set of them (below). Paint them **16x16** (`Icons.SIZE`; any size works, it is scaled to fit).
Drop a PNG named `<name>.png` in the folder listed under "Where each icon lives" below and the game uses it instead of the built-in 8x8 icon.
Names are lowercase, spaces become underscores. In any text you can also write `:name:` to show an icon,
and in a domino's short or long text (`"s"` / `"d"` in `dominoes.json`) write `{name}`, see `scripts/desc_text.gd`.

Artifact and weapon icons are not here: they are 32x32 and live in `images/artifact_icons/` and `images/weapon_icons/`.

Run `godot --headless -s tools/export_icon_templates.gd` to write every built-in icon as a PNG you can paint over
(each lands in its own folder, see below).

## Where each icon lives

The game finds a helper icon by its name in any of these folders (`Icons.ICON_DIRS`; `Icons.folder_for()` says which one a new icon belongs in):

- `images/effect_icons/` — what a domino, status or relic does: `damage`, `shield`, `heal`, `draw`, `fury`, `garbage` ... (everything not listed below).
- `images/indicator_icons/` — enemy intents and markers: `attack`, `attack_life`, `block`, `mill`, `first`, `x`, `unstable`, `volatile`, `ephemeral`, `temporary`.
- `images/element_icons/` — the element of a pip value: `light`, `earth`, `water`, `fire`, `lightning`, `darkness`.
- `images/domino_pips/` — the pip dice in domino text: `die_0` .. `die_6` and their `_hi` / `_lo` versions.

## Effect, status, intent and element icons

- `attack.png` — Enemy attacks you for the shown damage.
- `attack_life.png` — Enemy attack; lose a life if any damage gets through.
- `block.png` — Enemy gains the shown block.
- `boost.png` — Boosts your next attack, then is consumed; also marks replay effects.
- `damage.png` — Damage dealt to the enemy.
- `darkness.png` — Element for a 6 pip.
- `discard.png` — Discard a chosen domino; also used when an enemy forces a hand discard.
- `discard_random.png` — Discard random dominoes from your hand.
- `draw.png` — Draw or add dominoes to your hand.
- `earth.png` — Element for a 2 pip.
- `end_turn.png` — Ends your turn.
- `energy.png` — Gain or lose energy.
- `fire.png` — Element for a 4 pip.
- `first.png` — Marker: this domino can only be played first in a turn.
- `unstable.png`, `volatile.png`, `ephemeral.png`, `temporary.png` — The cards under a domino that explain it: pips rolled each battle, pips rolled each turn, discarded at the end of the turn, made during the battle.
- `fury.png` — Fury increases your attack damage and decreases after attacks; also marks Berserk.
- `garbage.png` — Garbage domino added or shuffled into your stack.
- `generate.png` — Add random dominoes to your stack.
- `heal.png` — Restore HP; also marks Regenerative.
- `impair.png` — Impair lowers attack damage; can be applied to you or the enemy.
- `life.png` — Lives, which are separate from HP.
- `light.png` — Element for a 1 pip.
- `lightning.png` — Element for a 5 pip.
- `lose_life.png` — Lose one or more lives.
- `max_shield.png` — Increase your maximum carried shield.
- `mill.png` — Enemy discards the top domino from your stack and adds Garbage.
- `multi_hit.png` — Attack repeatedly for the shown damage per hit.
- `power.png` — Increases your attack damage for the rest of the battle.
- `reroll.png` — Reroll a domino of your choice.
- `reroll_all.png` — Reroll every domino in your hand.
- `self_damage.png` — Lose your own HP.
- `break_shield.png` — Remove shield from the enemy (a cracked shield).
- `shield.png` — Gain shield, which absorbs damage; also marks defensive statuses and effects.
- `tutor.png` — Find a domino in your stack and add it to your hand.
- `uptick.png` — Improve dominoes: raise pip values or upgrade cards.
- `water.png` — Element for a 3 pip (also called water/ice).

Element icons identify pip values: 1 light, 2 earth, 3 water, 4 fire, 5 lightning, 6 darkness.

Kind -> name (what the code uses inside): `dmg`=`damage`, `hit`=`multi_hit`, `shield`=`shield`, `maxs`=`max_shield`, `draw`=`draw`, `discR`=`discard_random`, `discP`=`discard`, `tutor`=`tutor`, `power`=`power`, `boost`=`boost`, `heal`=`heal`, `rerollA`=`reroll_all`, `rerollP`=`reroll`, `fury`=`fury`, `impS`=`impair`, `impE`=`impair`, `selfdmg`=`self_damage`, `gen`=`generate`, `life`=`life`, `paylife`=`lose_life`, `atk`=`attack`, `lifeatk`=`attack_life`, `blk`=`block`, `discH`=`discard`, `junk`=`garbage`
- `x.png` — The red X shown on a domino that cannot be played right now.
- `die_0.png` .. `die_6.png` — The pip dice in a domino's text ("2 x [6] (12) damage": the number comes from the pips). 13x13, drawn at that size; written `:die_3:` in a text (see `scripts/pip_formula.gd`). `die_N_hi.png` (green arrow up in the corner) is the higher pip of the two, `die_N_lo.png` (red arrow down) the lower pip. Without them the pip is written as a number.
