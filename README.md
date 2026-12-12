# Reggie's Retail and Repair (working title)

2D mechanic and shop-running game for mobile, made in Godot 4.8.

- **Open it:** run Godot, choose Import, and pick `project.godot` in this folder. Press F5 to play. Click to walk; click the dark trash pile in the lot to pick it up.
- **Systems plan:** `docs/SYSTEMS.md`. Read this before adding a system.
- **Movement test:** runs the player through the shop automatically and prints PASS or FAIL:
  `Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/walk_test.tscn`
- **Placeholder character art:** made by `tools/make_placeholder_character.py`. Replace it with real art in the same sheet layout.

## Folders

| Folder | What's in it |
|---|---|
| `assets/` | Art: maps, character sheets |
| `scenes/` | Godot scenes: `main.tscn`, levels, characters, world objects |
| `scripts/` | Code, split by system: `autoload/`, `characters/`, `world/`, `camera/` |
| `docs/` | Design and system notes |
| `tests/` | Automated checks |
| `tools/` | Helper scripts (not part of the game) |
