class_name HangoutSpots
extends RefCounted
## Places where people hang out at Lucky's: around the picnic tables, at the open hoods,
## in line at the food truck, by the jukebox. Each spot has a point to look at, and a group
## (people in the same group talk to each other). One person per spot.

## [position, look at, group]
var spots: Array = []
var _taken: Dictionary = {}   ## spot index -> who


func add(at: Vector2, look_at: Vector2, group: String) -> void:
	spots.append([at, look_at, group])


## A free spot for someone (a random one; prefers busy groups so people gather).
func claim(who: Object, rng: RandomNumberGenerator) -> int:
	var free: Array[int] = []
	for i in spots.size():
		if not _taken.has(i):
			free.append(i)
	if free.is_empty():
		return -1
	var i: int = free[rng.randi_range(0, free.size() - 1)]
	_taken[i] = who
	return i


func release(i: int) -> void:
	_taken.erase(i)


func position_of(i: int) -> Vector2:
	return spots[i][0]


func look_at_of(i: int) -> Vector2:
	return spots[i][1]


## Someone else standing in the same group as spot i, to talk to (or null).
func neighbor(i: int, rng: RandomNumberGenerator) -> Object:
	var near: Array = []
	for j in _taken:
		if j != i and spots[j][2] == spots[i][2] and is_instance_valid(_taken[j]):
			near.append(_taken[j])
	return near[rng.randi_range(0, near.size() - 1)] if not near.is_empty() else null
