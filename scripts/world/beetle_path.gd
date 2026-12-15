@tool
class_name BeetlePath
extends Node2D
## A set path for a beetle_iron to crawl along the wallpaper: through
## `points` (world positions, the beetle's middle) and back again
## (`loop` false), or round and round (`loop` true). Rooms get these from
## `path` lines in their decor file; a beetle_iron takes the path whose first
## point is nearest it (within a few tiles).

@export var points := PackedVector2Array()
@export var loop := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"beetle_paths")


func _draw() -> void:
	# Shown in the editor only, as a guide.
	if not Engine.is_editor_hint() or points.size() < 2:
		return
	var local := PackedVector2Array()
	for p in points:
		local.append(to_local(p))
	if loop:
		local.append(local[0])
	draw_polyline(local, Color(0.9, 0.7, 0.3, 0.8), 1.0)
