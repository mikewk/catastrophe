extends SceneTree
## Builds resources/tilesets/<zone>_tileset.tres from the 8x8 tiles in
## assets/tilesets/<zone>/Tiles/.
##   godot --headless --script res://tools/build_zone_tileset.gd -- alley
##
## All of a zone's tiles are packed into one atlas image, so the renderer can
## draw a whole room's tiles in a few batches. (With a texture per tile,
## every change of tile was a separate draw call: hundreds a frame, which
## browsers in particular are slow at.) The atlas is written next to the
## tiles as assets/tilesets/<zone>/TileAtlas.png for reference, and embedded
## in the tileset so no import step is needed.
##
## Rooms still ask for tiles by name ("Ground_05_2", "Grate_Left",
## "BrickBack_Tile1"...): the tileset's "tiles" metadata maps each PNG's
## name (without .png) to its position in the atlas. See tile_ids() in
## tools/bake_room.gd.
##
## Generated zones (tools/art/<zone>_art.py) use this; the house has its own
## builder because its pack keeps tiles in a different folder. The tileset is
## visual only: collision comes from the room's Terrain layer.

const TILE := Vector2i(8, 8)
## Tiles per row in the atlas.
const COLUMNS := 16


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Usage: godot --headless --script res://tools/build_zone_tileset.gd -- <zone>")
		quit(1)
		return
	var zone: String = args[0]
	var dir := "res://assets/tilesets/%s/Tiles/" % zone
	var out := "res://resources/tilesets/%s_tileset.tres" % zone

	# Read every 8x8 tile, in name order so rebuilds are stable.
	var names: Array[String] = []
	var images: Array[Image] = []
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file in files:
		if not file.ends_with(".png"):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(dir + file))
		if img == null or img.get_size() != TILE:
			continue
		img.convert(Image.FORMAT_RGBA8)
		names.append(file.get_basename())
		images.append(img)
	if names.is_empty():
		push_error("No 8x8 tiles in " + dir)
		quit(1)
		return

	# Pack them into one atlas, left to right, top to bottom. Those already in
	# the zone's tileset keep their places (rooms are baked with them), and new
	# ones go after.
	var places := {}
	var before: Dictionary = (load(out) as TileSet).get_meta(&"tiles", {}) if ResourceLoader.exists(out) else {}
	var next := 0
	for at: Vector2i in before.values():
		next = maxi(next, at.y * COLUMNS + at.x + 1)
	for tile_name in names:
		if before.has(tile_name):
			places[tile_name] = before[tile_name].y * COLUMNS + before[tile_name].x
		else:
			places[tile_name] = next
			next += 1
	var rows := ceili(float(next) / COLUMNS)
	var atlas := Image.create_empty(COLUMNS * TILE.x, rows * TILE.y, false, Image.FORMAT_RGBA8)
	var coords := {}
	for i in names.size():
		var place: int = places[names[i]]
		var at := Vector2i(place % COLUMNS, place / COLUMNS)
		atlas.blit_rect(images[i], Rect2i(Vector2i.ZERO, TILE), at * TILE)
		coords[names[i]] = at
	atlas.save_png(ProjectSettings.globalize_path("res://assets/tilesets/%s/TileAtlas.png" % zone))

	var ts := TileSet.new()
	ts.tile_size = TILE
	var source := TileSetAtlasSource.new()
	source.resource_name = zone
	source.texture = ImageTexture.create_from_image(atlas)
	source.texture_region_size = TILE
	source.use_texture_padding = true  # No bleeding between neighbouring tiles.
	for tile_name: String in coords:
		source.create_tile(coords[tile_name])
	ts.add_source(source, 0)
	ts.set_meta(&"tiles", coords)
	var err := ResourceSaver.save(ts, out)
	print("Saved %s with %d tiles in one %dx%d atlas: %s" % [out, names.size(), atlas.get_width(), atlas.get_height(), error_string(err)])
	quit(0 if err == OK else 1)
