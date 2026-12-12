class_name ShaderBurst
extends Sprite2D
## An effect drawn entirely by a canvas_item shader on a blank quad.
##
## The quad is `size` pixels with its centre on the node, so each texel is one
## screen pixel. The shader can read three uniforms:
##   progress  0 -> 1 over `duration`, then held at 1
##   elapsed   seconds since the effect started
##   fade      1, falling to 0 over the fade time once finish() is called
## A one-shot effect frees itself when progress reaches 1. A sustained effect
## (`sustain`) lasts until finish() is called, for moves with no fixed length.
## Pausing the tree pauses the effect along with everything else.

## Blank white textures, one per quad size, shared by every effect.
static var _blanks: Dictionary[Vector2i, ImageTexture] = {}

var duration := 0.2
var sustain := false
var _time := 0.0
var _fade_time := 0.0
var _fade_left := 0.0
var _shader_material: ShaderMaterial


static func create(shader: Shader, size: Vector2i, life: float, sustained := false) -> ShaderBurst:
	var fx := ShaderBurst.new()
	fx.texture = _blank(size)
	fx.duration = maxf(life, 0.01)
	fx.sustain = sustained
	fx._shader_material = ShaderMaterial.new()
	fx._shader_material.shader = shader
	fx._shader_material.set_shader_parameter(&"progress", 0.0)
	fx._shader_material.set_shader_parameter(&"elapsed", 0.0)
	fx._shader_material.set_shader_parameter(&"fade", 1.0)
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


## Fades the effect out over `fade_time` seconds, then frees it.
func finish(fade_time := 0.08) -> void:
	if _fade_time > 0.0:
		return
	if fade_time <= 0.0:
		queue_free()
		return
	_fade_time = fade_time
	_fade_left = fade_time


func _process(delta: float) -> void:
	_time += delta
	var p := minf(_time / duration, 1.0)
	_shader_material.set_shader_parameter(&"progress", p)
	_shader_material.set_shader_parameter(&"elapsed", _time)
	if _fade_time > 0.0:
		_fade_left -= delta
		_shader_material.set_shader_parameter(&"fade", maxf(_fade_left / _fade_time, 0.0))
		if _fade_left <= 0.0:
			queue_free()
	elif p >= 1.0 and not sustain:
		queue_free()
