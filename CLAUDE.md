# Reggie's Retail and Repair

A 2D mechanic and shop-running game for mobile, made in Godot 4.8 (GDScript, static typing).
Two people work on it together. They aren't programmers, so explain things in plain words,
keep replies short, and don't assume they know Godot or git terms.

The design doc is the Google Doc "2d Mechanic Game" (story, characters, mechanics, extra
voice lines). Docs in this repo: `README.md` (how to run), `docs/SYSTEMS.md` (how systems fit
together; read before adding a system), `docs/CHAPTER1_PLAN.md` (Chapter 1 contracts,
map coordinates, prices), `docs/WEB_BUILD.md` (browser build for itch.io).

## Rules

- **Never reword the story.** The story, lore and dialogue in the design doc were written by
  the team's writer exactly how he wants them. Dialogue in the game is copied word for word
  from the doc's Story Dialogue tab. You may add new material and fill gaps, but don't change
  existing lines or lore unless the writer himself asks for that change.
- **Show before adding to the design doc.** Draft any addition to the Google Doc in chat and get
  an OK before writing it into the doc.
- **Don't recreate existing games.** Original game, original art.
- **Ask before pushing** to GitHub. Commit locally as needed; push only when asked.
- New equipment in the shop is placed by the player (grid build mode, `scripts/build/`),
  never pre-placed. Bay machines (the lift) face their garage door.

## How the code is organized

- `scripts/autoload/`: global singletons, in order: EventBus, GameState (save data, money,
  flags, stock), Screens, Story (the chapter's step list, side scenes, phone calls), Audio
  (sounds, TTS voices), Clock (in-game time).
- `scripts/story/`: cutscene system (`director.gd` runs scenes: say, walk, cam, fade, phone...)
  and one folder per chapter (`ch1/ch1_s8.gd` = Chapter 1 Scene 8).
- `scripts/game/`: the game screen, HUD, economy tables (`economy.gd`), places and travel.
- `scripts/business/`: customers, quotes, jobs. `scripts/office/`: the office desk menus and
  upgrades. `scripts/night/`: stealth night missions. `scripts/hangout/`: Lucky's.
  `scripts/minigames/`: the repair mini-games. `scripts/build/`: placing equipment.
- `scripts/debug/`: the admin panel (F1, or the ADMIN button; F2 = output) for testing. Not in exported
  games. When a scene gives the player something new, add it to `AFTER` in `story_jump.gd`.
- `tools/`: Python scripts that generate art and sounds (need Pillow). `tests/`: automated checks.

## Testing

Godot's console exe is at
`C:\Users\Rober\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`
on the owner's PC; on another PC, find where Godot was unzipped (ask if unsure).

- After adding a new `class_name` or asset, run an import first (takes a few minutes):
  `<godot> --headless --path . --import`
- Compile check (every script parses): `<godot> --headless --path . res://tests/compile_check.tscn`
- Tests print `RESULT: PASS/FAIL`. Headless: walk_test, cleanup_test, reach_check,
  story_scenes_test, chapter_test, business_test, night_test, office_test, minigame_test, admin_test.
  Add `--path . --resolution 1280x720` instead of `--headless` to get screenshots in
  `tests/output/`; look at them to check that things look right.
- Run tests one or two at a time; several at once slows them enough to cause false failures.
- Browser build: `python tools/build_web.py` makes `build/reggies_web.zip` to upload to itch.io.

## GDScript gotchas in this project

- "Cannot infer the type" errors: give the variable an explicit type (`var p: String = ...`)
  when the value comes from a Dictionary, Array or untyped call.
- Use `set_anchors_and_offsets_preset`, not `set_anchors_preset`, for full-screen UI.
- Avoid multi-line lambdas inside call arguments.
- Screenshots (`RenderingServer.frame_post_draw`) never fire in headless mode; skip them there.
