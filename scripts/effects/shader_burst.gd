class_name ShaderBurst
extends Sprite2D
## A one-shot effect drawn entirely by a canvas_item shader on a blank quad.
##
## The quad is `size` pixels with its centre on the node, so each texel is one
## screen pixel. The shader reads `progress`, which runs from 0 to 1 over
## `duration`; the node frees itself when it reaches 1. Pausing the tree
## pauses the effect along with everything else.

## Blank white textures, one per quad size, shared by every effect.
static var _blanks: Dictionary[Vector2i, ImageTexture] = {}

var duration := 0.2
var _time := 0.0
var _shader_material: ShaderMaterial


static func create(shader: Shader, size: Vector2i, life: float) -> ShaderBurst:
	var fx := ShaderBurst.new()
	fx.texture = _blank(size)
	fx.duration = maxf(life, 0.01)
	fx._shader_material = ShaderMaterial.new()
	fx._shader_material.shader = shader
	fx._shader_material.set_shader_parameter(&"progress", 0.0)
	fx.material = fx._shader_material
	return fx


static func _blank(size: Vector2i) -> ImageTexture:
	if not _blanks.has(size):
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_blanks[size] = ImageTexture.create_from_image(image)
	return _blanks[size]


## Sets a shader uniform; returns self so calls can be chained.
func with(param: StringName, value: Variant) -> ShaderBurst:
	_shader_material.set_shader_parameter(param, value)
	return self


func _process(delta: float) -> void:
	_time += delta
	var p := minf(_time / duration, 1.0)
	_shader_material.set_shader_parameter(&"progress", p)
	if p >= 1.0:
		queue_free()
