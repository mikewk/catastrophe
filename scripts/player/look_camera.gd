class_name LookCamera
extends Camera2D
## The cat's camera, with a look-around on the right stick. Pushing the stick
## slides the view that way, up to `look_fraction` of the screen (60%: 384 px
## sideways, 216 px up or down), easing in so it slows down as it nears the
## limit. Letting go springs it back quickly. Pushing part way looks part
## way. The view never goes past the room's edges (the camera limits), and
## the look can't build up beyond them either, so it always springs straight
## back.

## How far the view can be pushed, as a fraction of the screen size.
@export var look_fraction := 0.6
## How quickly the view eases towards where the stick points (per second;
## higher is snappier). It slows as it closes in on the limit.
@export var look_rate := 4.0
## How quickly it springs back when the stick is let go.
@export var return_rate := 14.0

## The current look offset, in pixels.
var look := Vector2.ZERO


## Back to the cat at once: no smoothing, no look (room entry, respawn).
func snap() -> void:
	look = Vector2.ZERO
	offset = Vector2.ZERO
	reset_smoothing()


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	var view := get_viewport_rect().size / zoom
	var target := stick * view * look_fraction
	var rate := look_rate if stick != Vector2.ZERO else return_rate
	# Exponential easing: fast at first, slowing as it nears the target.
	look = look.lerp(target, 1.0 - exp(-rate * delta))
	if stick == Vector2.ZERO and look.length() < 0.5:
		look = Vector2.ZERO
	# Camera2D.offset isn't held in by the limits, so keep the look within
	# how far the view can actually move from where the camera is.
	var center := get_screen_center_position() - offset
	var half := view / 2.0
	var lowest := Vector2(limit_left, limit_top) + half - center
	var highest := Vector2(limit_right, limit_bottom) - half - center
	look = look.clamp(lowest.min(Vector2.ZERO), highest.max(Vector2.ZERO))
	offset = look
