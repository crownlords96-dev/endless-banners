# Endless Banners

A 2D pixel-art strategy duel RPG built with **Godot 4.5**. Name a hero, pick one of five classes
(Knight, Infantry, Spears, Shooters, Armored), walk around the village, and duel through endless stages.

## Open the project
1. Install Godot 4.5 (standard build) from godotengine.org.
2. In Godot, choose **Import** and pick `project.godot` in this folder.
3. Press **F5** to play.

## Project layout
- `scripts/data.gd` – classes, items, formulas, save file (autoload `Data`)
- `scripts/main.gd` – the user interface and game flow
- `scripts/hub.gd` – the village map, walking and NPCs
- `scripts/battle.gd` – the duel scene and turn logic
- `scripts/sfx.gd` – generated chiptune sounds (autoload `Sfx`)
- `assets/` – pixel sprites, icons, portraits and fonts

## Automatic builds
Every push to `main` runs GitHub Actions: it imports the project, plays 6 duels automatically,
takes screenshots, and exports an Android debug APK and a Web build. Version tags (`v0.1.0`) also build the signed Google Play bundle (download them from the run's
**Artifacts**). Logs and screenshots are pushed to the `ci-results` branch.

See `STORE_GUIDE.md` for publishing to Google Play and the App Store.
