class_name WallMap
extends RefCounted
## Where a room's wallpaper shows: cells with wallpaper and no ground or
## platform in front of them (not windows or holes onto the parallax).
## Beetles crawl only there.

var _terrain: TileMapLayer
var _wallpaper: TileMapLayer


## The map for the room `node` is in (one per room, shared).
static func of(node: Node) -> WallMap:
	var room := node
	while room and not (room.has_node(^"Terrain") and room.get_node(^"Terrain") is TileMapLayer):
		room = room.get_parent()
	if room == null:
		return WallMap.new()
	if room.has_meta(&"wall_map"):
		return room.get_meta(&"wall_map")
	var map := WallMap.new()
	map._terrain = room.get_node(^"Terrain")
	map._wallpaper = room.get_node_or_null(^"Wallpaper") as TileMapLayer
	room.set_meta(&"wall_map", map)
	return map


## Visible wallpaper at a world point. Rooms with no wallpaper layer (the
## placeholder tiles) count every open cell.
func shows(point: Vector2) -> bool:
	if _terrain == null:
		return true
	if _terrain.get_cell_source_id(_terrain.local_to_map(_terrain.to_local(point))) != -1:
		return false
	if _wallpaper == null:
		return true
	return _wallpaper.get_cell_source_id(_wallpaper.local_to_map(_wallpaper.to_local(point))) != -1


## A body `radius` px round `center` lies wholly on visible wallpaper.
func fits(center: Vector2, radius: float) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(radius, 0), Vector2(-radius, 0), Vector2(0, radius), Vector2(0, -radius),
			Vector2(radius, radius) * 0.7, Vector2(-radius, radius) * 0.7, Vector2(radius, -radius) * 0.7, Vector2(-radius, -radius) * 0.7]:
		if not shows(center + off):
			return false
	return true
