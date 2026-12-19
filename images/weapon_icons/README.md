# Weapon icons

One picture per weapon, drawn **32x32** (`Icons.RELIC_SIZE`; any size is scaled to fit).
The file is named after the weapon: lowercase, spaces become underscores (`Short Sword` -> `short_sword.png`).
Without a file a small sword is drawn. Artifact pictures are in `images/artifact_icons/`.

`godot --headless -s tools/export_icon_templates.gd` writes a 32x32 template for every weapon that has no picture yet.

- `short_sword.png` (Short Sword)
- `long_sword.png` (Long Sword)
- `rapier.png` (Rapier)
- `machete.png` (Machete)
- `swift_sword.png` (Swift Sword)
- `duelists_blade.png` (Duelist's Blade)
- `sawtooth_blade.png` (Sawtooth Blade)
- `shining_blade.png` (Shining Blade)
