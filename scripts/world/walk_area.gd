class_name WalkArea
extends NavigationRegion2D
## Builds the level's walkable area from its WalkZone children (Polygon2D nodes).
## Edit the polygons in the editor to change where characters can walk.
## Overlapping zones are joined by the navigation baker, which is how doorways connect rooms.
## Anything outside every zone (walls, the wall between the bays) is not walkable.
## Polygons with the meta "blocker" are holes cut out of the zones (solid objects).

## Emitted once the navigation map has this area and paths can be asked for.
signal became_ready

## How far characters stay from walls, in world pixels.
@export var edge_margin: float = 6.0
## Show the walk zones in-game (for debugging).
@export var show_zones: bool = false

var is_walk_ready: bool = false
var _probe: Vector2


func _ready() -> void:
	add_to_group("walk_area")
	NavigationServer2D.map_changed.connect(_on_map_changed)
	rebuild()


func rebuild() -> void:
	var nav := NavigationPolygon.new()
	nav.agent_radius = edge_margin
	var source := NavigationMeshSourceGeometryData2D.new()
	var have_probe := false
	for child in get_children():
		if child is Polygon2D:
			var poly := child as Polygon2D
			poly.visible = show_zones
			# A zone with meta "blocker" is a solid thing inside a walkable area (a stack of
			# crushed cars, a crate): it's cut out of the zones around it.
			if poly.has_meta("blocker"):
				var hole := PackedVector2Array()
				for p in poly.polygon:
					hole.append(poly.transform * p)
				source.add_obstruction_outline(hole)
				continue
			# A zone with an "open_flag" is closed off until that story flag is set
			# (like Bay 2, boarded up until you pay Rob back).
			if poly.has_meta("open_flag") and not GameState.has_flag(str(poly.get_meta("open_flag"))):
				continue
			var pts := PackedVector2Array()
			for p in poly.polygon:
				pts.append(poly.transform * p)
			if pts.size() >= 3:
				nav.add_outline(pts)
				if not have_probe:
					_probe = _centroid(pts)
					have_probe = true
	NavigationServer2D.bake_from_source_geometry_data(nav, source)
	navigation_polygon = nav


func _on_map_changed(map: RID) -> void:
	if is_walk_ready or map != get_navigation_map():
		return
	# The map can sync before this region is in it; check the area is really there.
	if NavigationServer2D.map_get_closest_point(map, _probe).distance_to(_probe) < 1.0:
		is_walk_ready = true
		became_ready.emit()


func _centroid(pts: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	return c / pts.size()
