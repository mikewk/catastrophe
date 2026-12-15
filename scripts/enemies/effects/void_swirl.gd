class_name VoidSwirl
extends Node2D
## A swirl of dark purple smoke marking where a bat_void is about to
## teleport (shaders/void_swirl.gdshader). The bat moves it and raises
## `intensity` as it winds up; vanish() spins it away once the bat arrives.

const SHADER := preload("res://shaders/void_swirl.gdshader")
const SIZE := 40.0

var intensity := 0.3:
	set(value):
		intensity = clampf(value, 0.0, 1.0)
		if _material:
			_material.set_shader_parameter(&"intensity", intensity)

var _material: ShaderMaterial


func _ready() -> void:
	z_index = 2
	var rect := ColorRect.new()
	rect.size = Vector2(SIZE, SIZE)
	rect.position = -rect.size / 2.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	rect.material = _material
	add_child(rect)
	intensity = intensity


## Spins up and fades out, then frees itself.
func vanish() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(1.6, 1.6), 0.25)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)
