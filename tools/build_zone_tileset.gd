extends SceneTree
## Builds resources/tilesets/<zone>_tileset.tres from the 8x8 tiles in
## assets/tilesets/<zone>/Tiles/. Each PNG becomes one atlas source whose
## resource_name is the file name (without .png), so rooms can ask for tiles by
## name ("Ground_05_2", "Grate_Left", "BrickBack_Tile1"...).
##   godot --headless --script res://tools/build_zone_tileset.gd -- alley
##
## Generated zones (tools/art/<zone>_art.py) use this; the house has its own
## builder because its pack keeps tiles in a different folder. The tileset is
## visual only: collision comes from the room's Terrain layer.

const TILE := Vector2i(8, 8)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Usage: godot --headless --script res://tools/build_zone_tileset.gd -- <zone>")
		quit(1)
		return
	var zone: String = args[0]
	var dir := "res://assets/tilesets/%s/Tiles/" % zone
	var out := "res://resources/tilesets/%s_tileset.tres" % zone
	var ts := TileSet.new()
	ts.tile_size = TILE
	var count := 0
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file in files:
		if not file.ends_with(".png"):
			continue
		var tex: Texture2D = load(dir + file)
		if tex == null or Vector2i(tex.get_size()) != TILE:
			continue
		var source := TileSetAtlasSource.new()
		source.resource_name = file.get_basename()
		source.texture = tex
		source.texture_region_size = TILE
		source.create_tile(Vector2i.ZERO)
		ts.add_source(source)
		count += 1
	var err := ResourceSaver.save(ts, out)
	print("Saved %s with %d tiles: %s" % [out, count, error_string(err)])
	quit(0 if err == OK and count > 0 else 1)
