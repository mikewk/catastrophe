class_name FlickerGlow
extends Sprite2D
## A small glow that breathes and flickers like a gas flame: its brightness
## and size wander a little, never in step with its neighbours. The baker
## puts one on each wall sconce (with additive blending, so it lightens the
## wall behind it).

## How bright it is on average (alpha, 0-1), and how far that wanders.
@export var brightness := 0.8
@export var flicker := 0.2
## How much it swells and shrinks (fraction of its size).
@export var pulse := 0.08
## Speed of the slow breathing, in cycles per second (the flicker is faster).
@export var speed := 0.7

var _time := 0.0
var _phase := 0.0


func _ready() -> void:
	# Out of step with the other sconces, but the same each time the room loads.
	_phase = float(hash(global_position)) / 1000.0
	_time = fmod(_phase, TAU)


func _process(delta: float) -> void:
	_time += delta
	var t := _time * TAU * speed
	# A slow breath, a quicker waver and a fast shiver, added together.
	var wave := 0.5 * sin(t) + 0.3 * sin(t * 2.7 + _phase) + 0.2 * sin(t * 7.3 + _phase * 2.0)
	modulate.a = clampf(brightness + flicker * wave, 0.0, 1.0)
	var s := 1.0 + pulse * (0.6 * sin(t * 0.9 + _phase) + 0.4 * wave)
	scale = Vector2(s, s)
