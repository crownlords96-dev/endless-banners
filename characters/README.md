# Character files

One folder per new character, named by its game id. It holds everything the character needs until
its art and 3D model arrive. The game itself does not load this folder (`.gdignore`).

- Stickers of the other commanders: `STICKER_PROMPTS.md`. They open with the player's level (all but Saladin's).
- `character.json`: name, civilization, class, look, weapon, skills, move and sticker plan.
- `GEMINI_PROMPTS.md`: the picture prompts, in order, with the file name of each picture.

Every body prompt includes one block of `BODY_BUILD.md` (broad chest, big arms).

Where each finished piece goes in the game:

| Piece | Place |
|---|---|
| Civilization, class, name, title, story | `scripts/rig_tweaks.gd` `"_game"` |
| 3 passive skills | `scripts/passives.gd` `PAS`, icons `assets/art/commanders/pas_<id>_0..2.png` |
| Voice lines | `scripts/voice_edits.gd`, sounds `assets/voice/chars/<id>/` |
| 3D body and weapon | `assets/3d/chars/<short>.glb`, `<short>_sword.glb`, `Char3D.BUILTIN` |
| Ultimate | `battle3d.gd` `ULTS` |
| Stickers | `assets/art/b3d/emoji/<short>/`, `battle3d.gd` `EMOJI` |
| Card, portrait, bust | `assets/art/display/<id>_card.png`, `assets/portraits/custom/c_<short>.png`, `assets/art/tavern/head_<short>.png` |

`python3 tools/char_status.py` reads the game and prints what every commander has and still lacks (JSON).
This repository is public: never commit another game's pictures or texts here.
