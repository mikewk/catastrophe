extends SceneTree
## Builds resources/sprites/cat_frames.tres (SpriteFrames) from the sheets in
## assets/sprites/player/. Re-run after replacing or adding sheets:
##   godot --headless --script res://tools/build_cat_frames.gd
##
## Read 80x64 cells in row-major order, with the cat facing left and its
## feet at y=48.

const FRAME := Vector2i(80, 64)
const DIR := "res://assets/sprites/player/"
const OUT := "res://resources/sprites/cat_frames.tres"

## animation name: [sheet file, fps, loops]. fps 0 = frames picked in code.
const ANIMATIONS := {
	"idle": ["IDLE.png", 8.0, true],
	"walk": ["WALK.png", 14.0, true],
	"run": ["RUN.png", 14.0, true],
	"wall_climb": ["WALL_CLIMB.png", 14.0, true],
	"wall_hang": ["WALL_HANG.png", 1.0 / 0.12, true],
	"wall_slide": ["WALL_SLIDE.png", 20.0, true],
	"wall_sprint": ["WALL_SPRINT.png", 14.0, true],
	"wall_strain": ["WALL_STRAIN.png", 0.0, false],
	"attack": ["ATTACK 1.png", 20.0, false],
	"attack_up": ["ATTACK_UP.png", 25.0, false],
	"attack_down": ["ATTACK_DOWN.png", 25.0, false],
	"spin": ["SPIN.png", 0.0, false],
	"curl": ["CURL.png", 0.0, false],
	"sleep": ["SLEEP.png", 3.0, true],
	"hurt": ["HURT.png", 12.0, false],
	"jump": ["JUMP.png", 0.0, false],
	"ladder_climb": ["LADDER_CLIMB.png", 25.0, true],
	"running_jump": ["RUNNING JUMP.png", 0.0, false],
}


func _init() -> void:
	var tuxedo := "--tuxedo" in OS.get_cmdline_user_args()
	var directory := DIR + "tuxedo/" if tuxedo else DIR
	var output := "res://resources/sprites/tuxedo_frames.tres" if tuxedo else OUT
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_name: String in ANIMATIONS:
		var spec: Array = ANIMATIONS[anim_name]
		var sheet: Texture2D = load(directory + spec[0])
		if sheet == null:
			push_error("Missing sheet " + spec[0])
			quit(1)
			return
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, maxf(spec[1], 1.0))
		frames.set_animation_loop(anim_name, spec[2])
		for row in sheet.get_height() / FRAME.y:
			for col in sheet.get_width() / FRAME.x:
				var atlas := AtlasTexture.new()
				atlas.atlas = sheet
				atlas.region = Rect2(col * FRAME.x, row * FRAME.y, FRAME.x, FRAME.y)
				frames.add_frame(anim_name, atlas)
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var err := ResourceSaver.save(frames, output)
	print("Saved ", output, ": ", error_string(err))
	quit(0 if err == OK else 1)
