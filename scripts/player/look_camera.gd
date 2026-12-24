class_name LookCamera
extends Camera2D
## The cat's camera, with a look-around on the right stick. Pushing the stick
## slides the view that way, up to `look_fraction` of the screen (60%: 384 px
## sideways, 216 px up or down), easing in so it slows down as it nears the
## limit, but still arrives rather than creeping the last few pixels.
## Letting go springs it back quickly. Pushing part way looks part
## way. The view never goes past the room's edges (the camera limits), and
## the look can't build up beyond them either, so it always springs straight
## back.

## A room less than this much bigger than the screen doesn't scroll.
const TILE := 16.0

## How far the view can be pushed, as a fraction of the screen size.
@export var look_fraction := 0.6
## How quickly the view eases towards where the stick points (per second;
## higher is snappier). It slows as it closes in on the limit.
@export var look_rate := 4.0
## How quickly it springs back when the stick is let go.
@export var return_rate := 14.0
## How firmly it finishes, as a fraction of the full look range. Plain
## exponential easing never quite arrives (the last few pixels take ages);
## this keeps a little speed in hand all the way, so it settles in a set
## time: about ln(1 + 1 / settle) / rate seconds from rest to the limit
## (1 s at the default 0.05 and a rate of 3, where plain easing took about
## 1.5 s to finish). 0 is plain exponential easing.
@export_range(0.0, 1.0) var settle := 0.05

## The current look offset, in pixels.
var look := Vector2.ZERO
var touch_look := Vector2.ZERO


## Keep the view inside a room. One that's only part of a tile higher than
## the screen (a screen is 22.5 tiles, so a room "one screen high" is 23)
## doesn't scroll for those few pixels: the view stays down on its floor and
## its ceiling loses them. The same goes for its width.
func set_room(bounds: Rect2) -> void:
	var spare := bounds.size - get_viewport_rect().size / zoom
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)
	if spare.y > 0.0 and spare.y < TILE:
		limit_top += int(spare.y)
	if spare.x > 0.0 and spare.x < TILE:
		limit_right -= int(spare.x)


## Back to the cat at once: no smoothing, no look (room entry, respawn).
func snap() -> void:
	look = Vector2.ZERO
	offset = Vector2.ZERO
	reset_smoothing()


## Clear the touch offset immediately without resetting follow smoothing.
func release_touch_look() -> void:
	touch_look = Vector2.ZERO
	look = Vector2.ZERO
	offset = Vector2.ZERO


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if touch_look != Vector2.ZERO:
		stick = touch_look
	var view := get_viewport_rect().size / zoom
	var target := stick * view * look_fraction
	var rate := look_rate if stick != Vector2.ZERO else return_rate
	# Easing out: speed is proportional to the distance left, plus a little
	# (settle) so it lands instead of creeping. Solved exactly per frame, so it
	# behaves the same at any frame rate:
	#   d(t) + f = (d0 + f) * exp(-rate * t), stopping at d = 0.
	var to_go := target - look
	var dist := to_go.length()
	if dist > 0.0:
		var floor_px := settle * (view * look_fraction).length()
		var left := (dist + floor_px) * exp(-rate * delta) - floor_px
		look = target if left <= 0.0 else target - to_go / dist * left
	# Camera2D.offset isn't held in by the limits, so keep the look within
	# how far the view can actually move from where the camera is.
	var center := get_screen_center_position() - offset
	var half := view / 2.0
	var lowest := Vector2(limit_left, limit_top) + half - center
	var highest := Vector2(limit_right, limit_bottom) - half - center
	look = look.clamp(lowest.min(Vector2.ZERO), highest.max(Vector2.ZERO))
	offset = look
