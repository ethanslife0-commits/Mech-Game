# Reggie's Retail and Repair (working title)

2D mechanic and shop-running game for mobile, made in Godot 4.8.

- **Open it:** run Godot, choose Import, and pick `project.godot` in this folder. Press F5 to play: tap Press To Start, then New Game, make your character, and you start in the shop. Click to walk; click the dark trash pile in the lot to pick it up.
- **Systems plan:** `docs/SYSTEMS.md`. Read this before adding a system.
- **Movement test:** runs the player through the shop automatically and prints PASS or FAIL:
  `Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/walk_test.tscn`
- **Menu and save test:** plays title -> menu -> character creator -> game -> save -> load and saves screenshots to `tests/output/` (opens a window):
  `Godot_v4.8-stable_win64_console.exe --path . res://tests/ui_flow_test.tscn`
- **Character art:** made by `python tools/make_character_parts.py` (add `preview` for a sample sheet). Title art: `python tools/make_title_art.py`. Both need Pillow.

## Folders

| Folder | What's in it |
|---|---|
| `assets/` | Art: maps, character part sheets, UI backgrounds |
| `scenes/` | Godot scenes: `ui/` (title, character creator), `main.tscn` (the game), levels, characters, world objects |
| `scripts/` | Code, split by system: `autoload/`, `characters/`, `ui/`, `game/`, `world/`, `camera/` |
| `docs/` | Design and system notes |
| `tests/` | Automated checks |
| `tools/` | Helper scripts (not part of the game) |
