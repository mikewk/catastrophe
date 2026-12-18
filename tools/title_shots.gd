extends Node
## Takes the title screen's background shots: a screen-sized (640x360) view
## of an early zone's test room each, parallax and all, saved to
## assets/ui/title/bg_<zone>.png. Rerun it when those zones' art changes.
## Needs a display, so it can't run with --headless; on a server, use a
## virtual one:
##   xvfb-run godot --rendering-driver opengl3 res://tools/title_shots.tscn

## Room, and the middle of the view (in the room).
const SHOTS := {
	"alley": ["test_alley", Vector2(660, 340)],
	"basement": ["test_basement", Vector2(760, 316)],
	"sewer": ["test_sewer", Vector2(500, 330)],
}
const SIZE := Vector2i(640, 360)
const OUT := "res://assets/ui/title/bg_%s.png"


func _ready() -> void:
	var failed := false
	for zone: String in SHOTS:
		var view := SubViewport.new()
		view.size = SIZE
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(view)
		var room: Room = load("res://scenes/rooms/%s.tscn" % SHOTS[zone][0]).instantiate()
		view.add_child(room)
		var camera := Camera2D.new()
		camera.position = SHOTS[zone][1]
		view.add_child(camera)
		camera.make_current()
		# Let tweens, particles and the first frames settle.
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path(OUT % zone)
		var err := view.get_texture().get_image().save_png(path)
		print("Saved ", path, ": ", error_string(err))
		failed = failed or err != OK
		view.queue_free()
		await get_tree().process_frame
	get_tree().quit(1 if failed else 0)
