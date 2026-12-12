extends Node
## Global signals. Systems announce what happened here instead of calling each other.
## Add new signals as systems are built. Keep them past-tense ("x_happened").

## The world was tapped at a spot the UI didn't use (world coordinates).
signal world_tapped(world_position: Vector2)

## The player started walking to a target.
signal player_move_started(target: Vector2)

## The player reached where they were walking.
signal player_arrived(position: Vector2)

## The player used an interactable object.
signal interacted(interactable: Node, by: Node)

## The input lock state changed (true = world taps are ignored).
signal input_lock_changed(locked: bool)

## Money went up or down. delta is the change (negative = spent).
signal money_changed(total: int, delta: int)

signal respect_changed(total: int)

signal heat_changed(total: int)

## Shop stock of a part changed.
signal stock_changed(id: String, count: int)

## A repair job was finished and paid for. quality is 0..1 from the mini-games.
signal job_finished(job_id: String, paid: int, quality: float)

## A shop upgrade was bought (id as in Economy.UPGRADES).
signal upgrade_bought(id: String)

## A guard (or camera) saw the player on a night mission.
signal player_spotted(by: Node)

## A night mission ended. result: "done", "caught" or "quit".
signal mission_finished(mission_id: String, result: String)
