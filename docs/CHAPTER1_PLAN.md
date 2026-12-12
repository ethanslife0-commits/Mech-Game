# Chapter 1, Scenes 8-22: build plan and contracts

This is the agreement between the systems built for the rest of Chapter 1.
Read `docs/SYSTEMS.md` first (rules, coordinates, layers). Story lines in
`scripts/story/` are copied **word for word** from the design doc. Never reword them.

## Who owns what

Each part owns its own folder. Don't edit another part's files. If you need
something from another part, use the API below. If the API is missing something,
write it down in your report instead of hacking around it.

| Part | Owns | Must not touch |
|---|---|---|
| Core (lead) | `scripts/autoload/*`, `scripts/game/*`, `scripts/story/*`, `scenes/main.tscn`, `project.godot`, `docs/*` | |
| Mini-games | `scripts/minigames/*` (except `minigame.gd`, `minigames.gd`), `scenes/minigames/*`, `tests/minigame_*` | everything else |
| Night missions | `scripts/night/*`, `scenes/levels/junkyard.tscn`, `scenes/levels/vega_garage.tscn`, `tests/night_*` | everything else |
| Business | `scripts/business/*`, `scenes/business/*`, `tests/business_*` | everything else |
| Art | `tools/make_maps.py`, `tools/make_props2.py`, `assets/maps/junkyard*`, `assets/maps/luckys*`, `assets/maps/vega*`, `assets/props2/*`, `assets/cars/*` | everything else |

## Shared rules

- Godot 4.8, GDScript with static types (`var x: int`, `:=` only when the type is clear).
- Mobile, tap only: tap targets at least 84 px tall, text 24 px or bigger, use `UIStyle`.
- Every sound: `Audio.play("name")`. Missing sounds just warn, so name new ones and list them in your report.
- Data changes go through `GameState` functions so they save and emit signals.
- Never `get_tree().paused` for your own UI. Lock world taps with `GameState.lock_input("<reason>")` and unlock it again.
- Comments explain *why* in plain words, like the rest of the code. No filler.

## Core APIs (already built)

### GameState (saved)
- `money: int`, `add_money(amount, reason)`, `spend(amount, reason) -> bool` (false if you can't afford it)
- `respect: int` (0-100), `add_respect(n)`. `heat: int` (0-100), `add_heat(n)`.
- `stock: Dictionary` part id -> count. `add_stock(id, n)`, `take_stock(id, n) -> bool`, `stock_of(id)`.
- `prices: Dictionary` service or part id -> the player's price. `price_of(id)` falls back to `Economy.fair_price(id)`.
- `stats: Dictionary` counters such as `jobs_done`, `engine_jobs`, `after_hours_jobs`, `night_runs`. `add_stat(id, n)`, `stat(id)`.
- `employees: Array` of dictionaries `{id, role, name, wage}`.
- flags as before. Upgrades are flags: `upgrade:lift`, `upgrade:lights`, `upgrade:door`, `upgrade:tire_machine`, `upgrade:bay2`.

### Clock (autoload)
- `day: int` (starts at 1), `minute: int` (0-1439). `hour()`, `time_text()` ("7:30 AM").
- `is_shop_hours()` 7 AM-9 PM. `is_night()` otherwise.
- `hold(reason)` / `release(reason)` stop time (menus, mini-games and cutscenes do this).
- `set_time(hour, minute)`, `sleep()` jumps to 7 AM the next day.
- Signals: `minute_changed(minute)`, `hour_changed(hour)`, `day_started(day)`, `night_started()`.
- One day is 20 real minutes: 14 minutes from 7 AM to 9 PM, 6 minutes of night.

### Economy (`scripts/game/economy.gd`, constants only)
- `PARTS` part id -> `{name, cost, sell}`. `UPGRADES` id -> `{name, cost, needs}`.
- `JOBS` job id -> `{name, parts, minigames, fair, minutes, respect, unlock}`.
- `NIGHT_LOOT` part id -> `{name, value_min, value_max, minigame}`.
- `fair_price(id)`.

### Mini-games (`scripts/minigames/minigames.gd`)
```gdscript
var result: Dictionary = await MiniGames.play(self, "socket", {"bolts": 4, "right": "9/16"})
# result = {"ok": bool, "score": 0.0..1.0, "noise": 0.0..1.0}
```
`noise` is how loud you were (dropping a bolt). Night missions use it to alert guards.
Ids: `socket` (pick the right socket, unbolt), `drain_fill` (drain old fluid, fill to the line),
`swap` (take the old part out, put the new one in), `tire_patch` (find the leak, plug it),
`pry` (wedge and pop clips: grilles, badges, panels), `wire` (match wire colors: sensors, neon, VIN plates),
`inspect` (tap the problem spots on a car: diagnosis for quotes).
Until the mini-game part lands, `play()` returns a success after a short wait so others can test.
Tests: set `MiniGames.auto = true` and every mini-game plays itself (`auto_solve(quality)`), so
automated tests can run whole jobs and missions.

### Locations (`scripts/game/locations.gd`)
`reggies_shop`, `junkyard`, `luckys`, `vega_garage`, plus `home` (sleep only).
Every level scene has: `Map` (Sprite2D), `WalkArea` (NavigationRegion2D of Polygon2D zones),
`Actors` (y-sorted, has `Player`), `TapController`, `GameCamera`. Travel:
`Locations.travel("junkyard")`. The truck on each map opens the travel menu.

### Story (autoload)
Main line in `Story.FLOW`. Side scenes play once when an event fires:
`Story.event("first_odd_job:free_repair")`, `"first_odd_job:shady_boss"`, `"first_odd_job:crazy"`,
`"first_spotted"`, `"first_visit:luckys"`. Gameplay systems call these; Story decides if a scene plays.
`Story.phone_call(id)` plays a short phone call (lines live in the story scripts).

### EventBus signals added
`money_changed(total, delta)`, `respect_changed(total)`, `heat_changed(total)`, `stock_changed(id, count)`,
`job_finished(job_id, paid, quality)`, `upgrade_bought(id)`, `player_spotted(by)`, `mission_finished(mission_id, result)`.

## Prices (medium pacing: Chapter 1 takes a few days of normal play)

Rough money per in-game day: early night runs $200-400; after opening, 5-8 customers a day
at $25-80 profit each. Targets: shop ready (lift + lights + door, about $2,350) by day 7-8;
tire machine ($1,800) about day 11; Dante at respect 25; $5,000 for Rob about day 18-20.
All numbers live in `economy.gd` so they can be tuned in one place.

## More contracts

### Loot and part requests (GameState)
- `GameState.loot` = `[{id, value}]`: parts from night runs. `add_loot(id, value)`, `has_loot(id)`, `take_loot(id) -> value or -1`.
  value = `lerp(value_min, value_max, minigame score)` from `Economy.NIGHT_LOOT`.
- Requests from phone calls: `GameState.flags["request:<loot id>"] = {from, pay_min, pay_max, extra}`.
  Delivering one (office desk) pays `lerp(pay_min, pay_max, score)` where score = loot value's place in its range;
  then clear the flag and set `delivered:<loot id>`.

### Shop systems (added by game.gd at the shop)
- `scripts/business/shop_business.gd` class `ShopBusiness`, node "Business", group `shop_business`.
  `setup(game)`, `queue_customer(job_id: String, opts := {})` (job board and story use this to send a car in),
  `set_quiet(on: bool)` (no new arrivals; Story turns this on during scenes).
- `scripts/office/office.gd` class `Office`, node "Office", group `office`.
  `setup(game)`, `run_inventory_tutorial(d: Director)` (awaitable, used by Scene 10),
  `open_menu(tab := "")`.
- `game` gives you: `game.level`, `game.ui` (CanvasLayer), `game.director`, `game.hud`, `game.level_node(path)`.
- The dressing (`ShopDressing`, node `Level/Dressing`) owns the cleanup props, bay doors (`refresh_bay1()`),
  sign, truck. Don't move those. Put your own props in `Level/Actors` (y-sorted).

### Places on Reggie's map (world pixels, map is 1402 x 1122)
- Garage room: x 212-790, y 200-650. Bay 1 opening x 275-420 at y 652, Bay 2 opening x 515-660.
  Workbench (330, 252). Back wall door at (290, 200).
- Lift spot (Bay 1): car center (345, 500). Bay 2 work spot: car center (590, 500).
- Tire machine: (720, 300). Parts shelves: along the left wall x 225, y 300-600, and back wall x 420-700, y 215.
- Office (green room): x 690-860, y 350-650. Desk (776, 455). Corkboard / job board (745, 398).
- Lot: x 880-1360, y 120-880. Dumpster (1150, 266), tire stack (1246, 262), truck (1190, 640).
- Front parking (customer cars): (340, 780) and (590, 780), facing up. Street y 1040.
- Customers wait in the lot near (960, 700); they talk to you at the office's lot door (868, 600).

### Level contract (new maps)
Same node names as `scenes/levels/reggies_shop.tscn`: `Map`, `WalkArea` (Polygon2D zones, `blocker` meta for holes),
`Dressing` (optional), `Actors` (y_sort, with an instance of `scenes/characters/player.tscn` named `Player`),
`TapController`, `GameCamera`. Put a `Truck` (`scripts/game/truck.gd`) where you arrive.
The player starts at a `Marker2D` named `Start` in the level (if the save has no position).

## Map layouts (art and level builders both follow these)

Top-down 3/4 view like Reggie's map: walls/objects show their south face, light from the top left,
thick dark outlines (#1e161a, 3-4 px), soft shading, the shop map's palette. PNG, origin top-left.

### Junkyard (`assets/maps/junkyard_base.png`, 1600 x 1200) - night
- Dirt ground (brown-grey, tire tracks, oil stains). Chain-link fence all around, 40 px in from the edges.
- Way in: a cut hole in the fence at the bottom-left, (160, 1140). Outside it, a dirt road along the bottom (y 1160-1200); the truck parks at (90, 1170).
- Guard shack: building at x 1300-1520, y 120-300 (door on its south face at (1400, 300)). Radio on a crate next to it (1280, 320).
- Floodlight pole at (1180, 420); its light pool is a circle radius 230 (drawn lighter in the night art).
- Crushed-car stacks (solid, 3 rows): row A y 380-470, row B y 640-730, row C y 880-960. Each row has stacks
  x 220-420, 540-760, 880-1100 (row C also 1220-1420). Gaps between stacks are the walkways.
- Loot cars (wrecks you can strip, not solid, drawn as separate props): (330, 560), (650, 820), (990, 560),
  (1320, 800), (520, 300), (1050, 1050). The truck from Scene 9 (Rob's exhaust) is at (1320, 800).
- Hiding spots (props): tire piles at (470, 560), (820, 820), (1160, 1020); a dumpster at (760, 300); a car shell at (240, 800).
- Dog pen (scenery, behind the shack) x 1530-1580, y 320-420.

### Lucky's Pit Stop (`assets/maps/luckys_base.png`, 1400 x 1000) - night hangout
- An old gas station: the store building (closed for business, now the jukebox room) at x 120-520, y 120-380,
  door at (320, 380). Pump island (empty, just concrete and the old canopy posts) at x 620-980, y 220-340.
- A wide cracked-asphalt lot, string lights strung overhead (draw them as props, not on the map).
- Food truck spot: (1150, 300) facing down. Picnic tables: (700, 560), (900, 600), (1100, 560).
- Street cars parked with hoods up: (300, 650), (520, 720), (1150, 760).
- Entrance from the street at the bottom (y 940-1000); the truck parks at (700, 900).

### Marco Vega's garage (`assets/maps/vega_garage_base.png`, 1400 x 1100) - finale night
- A private show garage: polished checker floor building at x 300-1100, y 160-640, with a big roll-up door
  in the south wall at x 600-800 (closed) and a side door at (300, 500) on the west wall.
- Inside: the show car on a turntable at (700, 380), trophy shelves along the back wall (y 180),
  tool chests at (380, 260) and (1020, 260). Two camera spots on the back wall at (360, 190) and (1040, 190).
- Outside: a fenced back lot x 0-1400, y 640-1100 with a gate at (1300, 1060). A guard booth at x 1150-1290, y 700-820.
  Dog run along the east fence x 1320-1390, y 660-1000. A loading dock at x 1100-1300, y 520-640.
- The truck waits outside the back fence at (160, 1060), reached through a gap at (220, 1040).
