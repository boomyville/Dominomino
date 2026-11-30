# Artifact and weapon icons

One picture per artifact and weapon, drawn **32x32** (`Icons.RELIC_SIZE`; any size is scaled to fit).
The file is named after the relic: lowercase, spaces become underscores, other characters dropped
(`Gambler's Purse` -> `gamblers_purse.png`). Without a file a small gem (or a sword for a weapon) is drawn.
Files in `img/icons/` with the same name are still found, but this folder is checked first.

`godot --headless -s tools/export_icon_templates.gd` writes a 32x32 template for every artifact and weapon here.
`godot --headless -s tools/migrate_relic_icons.gd` moves old ones over from `img/icons/`.

## Artifacts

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
