extends Node
## Saves a picture of a whole baked room (parallax layers drawn as seen from
## the bottom-left corner), for reviewing art. Needs a display, so it can't
## run with --headless; on a server, use a virtual one:
##   xvfb-run godot --rendering-driver opengl3 res://tools/room_snapshot.tscn -- test_sewer out.png
## The picture is the room at 1:1 (16 px per map cell).

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: godot res://tools/room_snapshot.tscn -- <room_name> <out.png>")
		get_tree().quit(1)
		return
	# Draw into an off-screen viewport the size of the room (the window is
	# held to the game's resolution by the project's stretch settings).
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(view)
	var room: Room = load("res://scenes/rooms/%s.tscn" % args[0]).instantiate()
	view.add_child(room)
	var bounds := room.get_bounds()
	view.size = Vector2i(bounds.size)
	var camera := Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	camera.position = bounds.position
	view.add_child(camera)
	camera.make_current()
	# Let tweens, particles and the first frames settle.
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var err := view.get_texture().get_image().save_png(args[1])
	print("Saved ", args[1], ": ", error_string(err))
	get_tree().quit(0 if err == OK else 1)
