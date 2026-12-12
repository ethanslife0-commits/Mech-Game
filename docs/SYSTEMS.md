# Systems Plan

This is the map of every system in the game, how they connect, and the rules that keep them from fighting each other. Read this before adding a new system.

Engine: Godot 4.8. Platform: mobile first (phones, iPads), landscape. Tap-only controls.

---

## 1. Build order

Main systems first, smaller ones after. Each one only depends on systems above it.

| # | System | Status | Depends on |
|---|---|---|---|
| 1 | Movement and tapping (walk areas, tap to move, tap objects) | **Built** | none |
| 2 | Game camera (follows the player, cutscenes can take control) | **Built** (follow only) | 1 |
| 3 | Character look (layered sprites, 4 directions) | **Built** (placeholder art) | none |
| 4 | Input locks (who's allowed to take taps right now) | **Built** | none |
| 5 | Game state and saving | Next | none |
| 6 | Clock (days, hours, night) | Next | 5 |
| 7 | UI framework (HUD, phone, menus, dialogue box) | Next | 4, 5 |
| 8 | Character creator (first start) | After UI | 3, 5, 7 |
| 9 | Objects with states (doors, sign, lights, trash) | | 1, 5 |
| 10 | Dialogue and cutscenes | | 2, 4, 7 |
| 11 | Money | | 5 |
| 12 | Inventory (parts, tires, shelves) | | 5, 11 |
| 13 | Customers, quoting and jobs | | 1, 7, 11, 12 |
| 14 | Respect and heat | | 5 |
| 15 | Shop upgrades and decorating | | 1, 9, 11 |
| 16 | Employees and managers | | 6, 13 |
| 17 | Story progression (milestones unlock scenes) | | 5, 10, everything it checks |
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

## 6. Character look (built, placeholder art)

**Style:** chibi proportions to match the map. The head is about 1/3 of the height, with thick dark outlines, simple dot eyes and soft shading. About 64 px tall in world units (the office door is about 90).

**4 directions:**
- Walking down shows the front.
- Walking up shows the back.
- Walking left or right shows the side. One side drawing is flipped for the other direction.

**Layers (paper doll):** these are stacked in this order, and every layer uses the same frame grid so they always line up.
1. Body (skin: head, arms, hands)
2. Shoes
3. Pants
4. Shirt
5. Face (eyes)
6. Hair (style picked from several sheets)
7. Hat (none / cap)

**Colors:**
- Layers are drawn in white and greys with black outlines, then tinted in-game.
- One drawing covers every skin tone, hair color and outfit color.
- Black outlines stay black when tinted.

**Sheet layout (every layer):**
- Frame size: 48 x 72.
- 5 columns: idle, walk 1, walk 2, walk 3, walk 4.
- 3 rows: front (walking down), back (walking up), side (facing right).

**Data:** `CharacterAppearance` (a Resource) stores skin tone, hair style and color, shirt, pants, shoe and hat choices. The character creator will just edit one of these. NPCs use the same rig with their own appearance, so customers can be randomized.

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
