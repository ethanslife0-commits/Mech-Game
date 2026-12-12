# Reggie's Retail and Repair (working title)

2D mechanic and shop-running game for mobile, made in Godot 4.8.

- **Open it:** run Godot, choose Import, and pick `project.godot` in this folder. Press F5 to play: tap Press To Start, then New Game. Chapter 1 plays from the flashback through the shop cleanup (Scenes 1-7). Click to walk and to pick things up.
- **Systems plan:** `docs/SYSTEMS.md`. Read this before adding a system.
- **Movement test:** runs the player through the shop automatically and prints PASS or FAIL:
  `Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/walk_test.tscn`
- **Full playthrough test:** plays title -> Chapter 1 Scenes 1-7 -> save -> load and saves screenshots to `tests/output/` (opens a window):
  `Godot_v4.8-stable_win64_console.exe --path . --resolution 1280x720 res://tests/ui_flow_test.tscn`
- **Cleanup test:** plays just the Scene 7 cleanup: `--headless --path . res://tests/cleanup_test.tscn`. **Reach check:** every pickup can be walked to: `res://tests/reach_check.tscn`. **Compile check:** `res://tests/compile_check.tscn`.
- **Character art:** made by `python tools/make_character_parts.py` (add `preview` for a sample sheet). Title art: `python tools/make_title_art.py`. Story art: `python tools/make_story_art.py`. Shop props: `python tools/make_props.py`. Both need Pillow.

## Folders

| Folder | What's in it |
|---|---|
| `assets/` | Art: maps, character part sheets, UI backgrounds |
| `scenes/` | Godot scenes: `ui/` (title, character creator), `main.tscn` (the game), levels, characters, world objects |
| `scripts/` | Code, split by system: `autoload/`, `characters/`, `ui/`, `game/`, `world/`, `camera/`, `story/` (cutscenes, one folder per chapter) |
| `docs/` | Design and system notes |
| `tests/` | Automated checks |
| `tools/` | Helper scripts (not part of the game) |
