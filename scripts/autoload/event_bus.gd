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
