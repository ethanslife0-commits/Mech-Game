# Systems Plan

This is the map of every system in the game, how they connect, and the rules that keep them from fighting each other. Read this before adding a new system.

Engine: Godot 4.8. Platform: mobile first (phones, iPads), landscape. Tap-only controls.

---

## 1. Build order

Main systems first, smaller ones after. Each one only depends on systems above it.

| # | System | Status | Depends on |
|---|---|---|---|
| 1 | Movement and tapping (walk areas, tap to move, tap objects) | **Built** | none |
| 2 | Game camera (follows the player, cutscenes can take control) | **Built** | 1 |
| 3 | Character look (layered sprites, 4 directions) | **Built** (generated cartoon art, 180+ parts) | none |
| 4 | Input locks (who's allowed to take taps right now) | **Built** | none |
| 5 | Game state and saving | **Built** (one autosaved slot) | none |
| 6 | Clock (days, hours, night) | Next | 5 |
| 7 | UI framework (HUD, phone, menus, dialogue box) | **Started** (theme, screens, menus, dialogue box, phone call) | 4, 5 |
| 8 | Character creator (first start) | **Built** | 3, 5, 7 |
| 9 | Objects with states (doors, sign, lights, trash) | **Started** (junk, drop-offs, workbench, wall spots, sign) | 1, 5 |
| 10 | Dialogue and cutscenes | **Built** (Director) | 2, 4, 7 |
| 11 | Money | | 5 |
| 12 | Inventory (parts, tires, shelves) | **Started** (story items list) | 5, 11 |
| 13 | Customers, quoting and jobs | | 1, 7, 11, 12 |
| 14 | Respect and heat | | 5 |
| 15 | Shop upgrades and decorating | | 1, 9, 11 |
| 16 | Employees and managers | | 6, 13 |
| 17 | Story progression (milestones unlock scenes) | **Started** (Chapter 1, Scenes 1-7) | 5, 10, everything it checks |
| 18 | Night missions (junkyard, stealth, guards) | | 1, 6, 14 |
| 19 | Phone (texts, calls, real estate app) | | 7, 17 |
| 20 | Locations and travel | | 5, 16 |
| 21 | Audio | | none |

---

## 2. Rules that prevent conflicts

**One owner per piece of data.**
- `GameState` (autoload) holds all saved data: money, respect, heat, day, the player's look, unlocks, story flags.
- Other systems change it only through `GameState` functions, never by editing another system's variables.

**Systems talk through `EventBus` signals.**
- A system announces what happened (`EventBus.job_finished.emit(...)`), and any system that cares listens.
- Systems don't hold references to each other. That way, removing or rewriting one system doesn't break the others.

**Input has a fixed order.**
1. UI gets taps first. Any Control with `mouse_filter = STOP` eats the tap.
2. Only taps the UI didn't use reach the world, through `TapController._unhandled_input`. It's the ONLY place world taps are read.
3. If anything holds an input lock, world taps are ignored.

**Input locks are counted by reason, not on/off.**
- Call `GameState.lock_input("dialogue")` and later `GameState.unlock_input("dialogue")`.
- If a cutscene and a menu both lock input, closing the menu doesn't unlock the cutscene. A plain true/false flag would break that.

**One camera.**
- `GameCamera` follows a target (the player by default).
- Cutscenes call `push_target()`/`pop_target()` instead of making their own cameras, so control always returns to the player.

**One source of truth for where you can walk.**
- Walkable space comes only from the `WalkZone` polygons in each level, which you can edit in the Godot editor.
- There are no invisible wall colliders to keep in sync.
- Later, furniture and shelves you place will cut holes in the walk area, and it gets rebuilt when they move.

**Time is shared.** Anything timed (customers, jobs, night) reads the Clock, so pausing pauses everything together.

**Saving.** Every system that has data stores it inside `GameState`, so one save file holds everything. The save file has a version number so old saves can be upgraded.

**Content is data.** Parts, jobs, customer types and characters will be Resource files in `data/`, not hard-coded. You add content without touching code.

---

## 3. World coordinates

- 1 pixel of map art = 1 world unit. Each level's map image starts at (0, 0) in the top-left corner.
- Positions are at the **feet**. A character's position is where their feet touch the floor, and that's what gets sorted for drawing order.
- Actors (player, NPCs, cars, props) go under the level's `Actors` node, which has Y-sort on. Lower on screen draws in front.

## 4. Collision layers

| Layer | Name | Used by |
|---|---|---|
| 1 | world | (reserved) |
| 2 | player | Player |
| 3 | npcs | Customers, employees, guards |
| 4 | vehicles | Cars |
| 5 | interactables | Anything you can tap to use |

---

## 5. Movement and tapping (built)

**Files:** `scripts/world/tap_controller.gd`, `scripts/world/walk_area.gd`, `scripts/world/interactable.gd`, `scripts/characters/player.gd`

- **Tap the ground:** the player walks to the closest walkable point and goes around walls on their own (Godot navigation).
- **Tap an object:** the player walks to that object's interact spot, turns to face it, then the object's `interact()` runs and `EventBus.interacted` fires.
- **Tap marker:** a small ring shows where you tapped.
- **Walk speed** is one exported number on the Player.

**How a level's walk area works:**
- Each `WalkZone` (a hidden Polygon2D under `WalkArea`) is a walkable shape.
- On start they're merged into one navigation map. Overlapping shapes join, which is how doorways connect rooms.
- To change where you can walk, edit the polygons in the editor.

## 6. Character look (built)

**Style:** chibi proportions to match the map: a big head (about 1/3 of the height), thick dark outlines and soft shading. About 62 px tall in world units.

**Art is generated** by `tools/make_character_parts.py` (drawing code in `tools/charart/`). It writes every part sheet into `assets/characters/parts/<category>/` plus `catalog.json`. The game reads `catalog.json`, so a part added to the tool shows up in the creator with no code changes. Run `python tools/make_character_parts.py preview` to rebuild everything and write a preview sheet. When real hand-drawn art arrives, it replaces these sheets using the same layout.

**What you can change (16 categories):** head shape, eyes, brows, nose, mouth, face marks (freckles, scars, grease...), facial hair, hairstyle (21), hat (12), glasses, earrings, top (18), bottom (10), shoes (8), gloves. Colors: skin, eyes, lips, hair, hair tips, beard, and a main + second color for each clothing item, from palettes or a custom color picker.

**4 directions:**
- Walking down shows the front.
- Walking up shows the back.
- Walking left or right shows the side. One side drawing is flipped for the other direction.

**Sheets:**
- Frame 96 x 160, drawn at 2x detail and shown at half size (sharp on phones). Feet 3 px above the bottom.
- 5 columns: idle, walk 1-4. 3 rows: front, back, side (facing right).
- A part can have up to 4 sheets, drawn in this order: `_b` (fixed colors, under), main (tinted with the part's main color), `_a` (tinted with its second color), `_f` (fixed colors on top, like eye whites, teeth, buttons, laces).
- Tinted sheets are drawn in white and greys with dark outlines, so one drawing works for every color.

**Drawing order (slots, bottom to top):** back hair, body, head, face marks, eyes, brows, nose, mouth, shoes, bottom, top, arms, sleeves, gloves, facial hair, earrings, glasses, front hair, hat. Arms draw over the shirt and sleeves over the arms, so a side-view arm swings in front of the body. This list lives in `CharacterCatalog.SLOTS`.

**Data:**
- `CharacterCatalog`: the parts list, palettes, defaults, slots and the creator's tabs. Pure data.
- `CharacterAppearance` (Resource): `parts` (category -> id) and `colors` (key -> Color). Anything missing falls back to the catalog default, so saves keep working when new categories are added. Has `to_dict()`/`from_dict()` for saving and `random()` for NPCs.
- `CharacterRig`: one sprite per slot sheet, all on the same frame. NPCs use the same rig with their own appearance.

## 6b. Screens, saving and UI (built)

**Screen flow:** Title ("Press To Start") -> tap -> the camera pushes in on the car and the menu appears (New Game / Load Game) -> New Game plays Scene 1 (the flashback) -> character creator -> the story carries on from Scene 2. Load Game goes straight to where you left off.
- `Screens` (autoload) switches screens with a fade: `Screens.go_to(Screens.GAME, {"new_game": true})`. Only this changes scenes.
- Phone back button: closes popups, goes back a screen, or opens the pause menu in game.
- Title art comes from `tools/make_title_art.py` (`assets/ui/title_bg.png`).

**Saving:** `GameState` holds all saved data and writes one save slot to `user://save.json` (JSON, versioned, written to a temp file first so a crash can't corrupt it).
- Autosaves: after the character creator, when something changes in the world (like trash picked up), every 60 seconds, when the app goes to the background, and on quit.
- New Game asks before replacing an existing save. Load Game is greyed out when there's no save.
- World objects remember changes through flags, like `trash:lot_1`.

**Mobile UI rules (`UIStyle`):**
- Every screen uses `UIStyle.theme()`: chunky cartoon buttons with dark outlines, matching the map.
- Tap targets are at least 84 px tall (about 9 mm on phones), and text is 24 px or bigger.
- `UIStyle.safe_margins()` keeps UI out of notches and rounded corners.
- Landscape only. Layouts stretch for wide phones (the 1280x720 base expands sideways).

**Front walls and see-through walls (built):**
- Walls that face the camera are cut out of the map into their own sprite by `tools/make_wall_overlays.py`, with the doorways left see-through.
- That sprite is a `WallOccluder` under `Actors`, positioned at the wall's bottom edge. Characters north of the wall draw behind it, and characters south of it draw in front.
- Pieces share a `fade_group`, one per room (garage, office). When the player is behind any piece of a group, that whole group fades. Other rooms stay solid.
- Plain walls fade almost all the way (12%). Door frames fade partway (30%).
- The map underneath has the floor rebuilt where the walls were, so faded walls show floor. You can walk behind the front walls.
- The short wall under the side office door is its own piece, so it fades when you cross it.
- Other side walls (running north-south) don't need this.
- When you make new map art, add each new front wall to the tool's list and place a `WallOccluder` for it.

**Final art:** draw new sheets in the same layout, drop them in `assets/characters/`, and nothing in code changes.

---

## 7. Story and cutscenes (built)

**Story order:** `Story` (autoload) holds the list of steps in `FLOW` and saves the current one as `GameState.story_step`.
- Each step is one of: `stage` (a side-view cutscene on its own screen), `creator`, `world` (a cutscene in the shop map), or `goal` (gameplay with a goal, like the cleanup).
- Each scene's script lives at `scripts/story/<chapter>/<id>.gd`, for example `scripts/story/ch1/ch1_s4.gd`. It extends `StoryScene` and has one `play(d)` function.
- When a scene ends, `Story.complete(id)` saves and starts the next one. Load Game picks up at the saved step.

**Director** (`scripts/story/director.gd`): every cutscene command is a line you `await`.
- `d.spawn`, `d.walk`, `d.face`, `d.say(who, text)`, `d.cam(at, zoom, secs)`, `d.fade_out`/`fade_in`, `d.caption`, `d.phone_ring`, `d.bark` (Rob's side comments during gameplay), `d.show_hint`, `d.toast`.
- The Skip button (tap twice) races through to the end of the scene. `d.interactive()` turns Skip off for parts the player has to do.
- Dialogue text is copied word for word from the story doc. A line that's only "(...)" shows as an action in italics.
- Names and looks for story characters are in `scripts/story/cast.gd`. `[PLAYER]` is replaced with the player's name.

**Stage scenes** (`scenes/story/stage.tscn`): a side-view backdrop, characters at 6x size, rain, color tint and the "drain" effect for the flashback. Backdrops and props come from `python tools/make_story_art.py`.

**Shop props** (`scripts/world/props/`): `Junk` (trash, tires, cobwebs), `Dropoff` (dumpster, tire stack), `Workbench`, `WallSpot` (hang items like the certificate), `ShopSign` (missing letters until fixed). Each one saves through a flag such as `clean:g_bag1`. `ShopDressing` places them all. Prop art comes from `python tools/make_props.py`.
