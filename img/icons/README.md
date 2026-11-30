# Custom icons

Drop a PNG here named `<name>.png` and the game uses it instead of the built-in 8x8 icon.
Names are lowercase, spaces become underscores. Any size works (scaled to `Icons.SIZE`, 8 by default;
relics to `Icons.RELIC_SIZE`, 16). In any text you can also write `:name:` to show an icon.

Run `godot --headless -s tools/export_icon_templates.gd` to write every built-in icon here as a PNG you can paint over.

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
- `shield.png` — Gain shield, which absorbs damage; also marks defensive statuses and effects.
- `tutor.png` — Find a domino in your stack and add it to your hand.
- `uptick.png` — Improve dominoes: raise pip values or upgrade cards.
- `water.png` — Element for a 3 pip (also called water/ice).

Element icons identify pip values: 1 light, 2 earth, 3 water, 4 fire, 5 lightning, 6 darkness.

Kind -> name (what the code uses inside): `dmg`=`damage`, `hit`=`multi_hit`, `shield`=`shield`, `maxs`=`max_shield`, `draw`=`draw`, `discR`=`discard_random`, `discP`=`discard`, `tutor`=`tutor`, `power`=`power`, `boost`=`boost`, `heal`=`heal`, `rerollA`=`reroll_all`, `rerollP`=`reroll`, `fury`=`fury`, `impS`=`impair`, `impE`=`impair`, `selfdmg`=`self_damage`, `gen`=`generate`, `life`=`life`, `paylife`=`lose_life`, `atk`=`attack`, `lifeatk`=`attack_life`, `blk`=`block`, `discH`=`discard`, `junk`=`garbage`

## Artifact icons

- `overcharged_core.png` (Overcharged Core)
- `starter_spark.png` (Starter Spark)
- `reserve_tank.png` (Reserve Tank)
- `quiet_mind.png` (Quiet Mind)
- `deep_well.png` (Deep Well)
- `open_palm.png` (Open Palm)
- `banked_charge.png` (Banked Charge)
- `iron_cloak.png` (Iron Cloak)
- `safety_net.png` (Safety Net)
- `brimming_cup.png` (Brimming Cup)
- `bulwark_seed.png` (Bulwark Seed)
- `seedling_plate.png` (Seedling Plate)
- `overflow_valve.png` (Overflow Valve)
- `ember_heart.png` (Ember Heart)
- `war_drum.png` (War Drum)
- `venom_fang.png` (Venom Fang)
- `gamblers_purse.png` (Gambler's Purse)
- `heartwood.png` (Heartwood)
- `whetstone.png` (Whetstone)
- `phoenix_feather.png` (Phoenix Feather)
- `tile_armor.png` (Tile Armor)
- `dawn_lantern.png` (Dawn Lantern)
- `pebble_sling.png` (Pebble Sling)
- `frost_shard.png` (Frost Shard)
- `kindling.png` (Kindling)
- `storm_charm.png` (Storm Charm)
- `midnight_vial.png` (Midnight Vial)
- `double_vision.png` (Double Vision)
- `hollow_bone.png` (Hollow Bone)
- `bandage_roll.png` (Bandage Roll)
- `time_pendant.png` (Time Pendant)
- `spare_heart.png` (Spare Heart)
- `warm_hearth.png` (Warm Hearth)
- `bottomless_satchel.png` (Bottomless Satchel)
- `jewelers_loupe.png` (Jeweler's Loupe)
- `hagglers_tongue.png` (Haggler's Tongue)

## Weapon icons

- `short_sword.png` (Short Sword)
- `long_sword.png` (Long Sword)
- `rapier.png` (Rapier)
- `sawtooth_blade.png` (Sawtooth Blade)
- `shining_blade.png` (Shining Blade)
