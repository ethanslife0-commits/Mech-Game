class_name MiniGame
extends Control
## Base for every repair / night-job mini-game. A mini-game is a full-screen overlay
## (Control) that the MiniGames runner adds to the UI layer. It plays, then calls
## finish() once. Subclasses override start(params).
##
## The result every mini-game gives back:
##   ok: bool          - the job step got done (false = the player gave up)
##   score: 0.0..1.0   - how clean the work was (payouts, customer happiness, loot value)
##   noise: 0.0..1.0   - how loud it was (night missions alert guards with this)

signal finished(result: Dictionary)

## Set by the runner from params.title, shown by subclasses that want a heading.
var title: String = ""
var _done := false


## Called once after the node is in the tree and sized. params come from the caller.
func start(_params: Dictionary) -> void:
	pass


## Tests only: play the mini-game by itself at this quality (0..1), going through the same
## steps a player would (so bugs in the steps still show up), then finish().
## Subclasses should override this; the default just finishes.
func auto_solve(quality: float = 1.0) -> void:
	finish(true, quality, 0.0)


## End the mini-game. Safe to call more than once (only the first call counts).
func finish(ok: bool, score: float = 1.0, noise: float = 0.0) -> void:
	if _done:
		return
	_done = true
	finished.emit({"ok": ok, "score": clampf(score, 0.0, 1.0), "noise": clampf(noise, 0.0, 1.0)})
