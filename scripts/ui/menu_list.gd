class_name MenuList
extends Control
## A column of menu options (TitleOption), centred: the title screen's menu
## and the pause map's. Up / down choose (D-pad, arrows, W / S, and the left
## stick, which steps once per push: again when it's back to neutral, flicked
## the other way, or every `stick_repeat` s held over); A / Enter / Space, or
## a click, picks. The selected option glows yellow.
##
## It works while the game's paused if its process_mode lets it.

signal chosen(index: int)
## The selection's moved to option `index`.
signal moved(index: int)

## The stick moves the selection once per push: again only once it's back
## to neutral, or after this long held over (so holding it steps along).
@export var stick_repeat := 0.25
## Past this far the stick counts as pushed; under `stick_neutral`, it's
## back to neutral.
@export var stick_push := 0.5
@export var stick_neutral := 0.3
## Off, it ignores input (a menu that's been picked from and is going).
var enabled := true
var options: Array[TitleOption] = []
var selected := 0
## Pixels between the options' tops.
var gap := 34.0
var font_size := 16

## The stick's up / down, as last reported by each controller.
var _stick := {}
## The stick has moved the selection, and won't again until it's back to
## neutral (or flicked the other way) or `_stick_wait` runs out.
var _stick_latched := false
var _stick_wait := 0.0
var _stick_dir := 0


func _init(labels: Array = [], size_px := 16, spacing := 34.0) -> void:
	font_size = size_px
	gap = spacing
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: String in labels:
		add_option(label)


func add_option(label: String) -> void:
	var i := options.size()
	var option := _make_option(label)
	add_child(option)
	option.hovered.connect(func() -> void:
			if enabled:
				select(i))
	option.chosen.connect(func() -> void:
			if enabled:
				select(i)
				choose())
	options.append(option)
	_lay_out()
	select(selected)


## The control for an option (ReplyList's are drawn its own way).
func _make_option(label: String) -> TitleOption:
	return TitleOption.new(label, font_size)


## Changes option `i`'s text, keeping the options centred.
func set_label(i: int, label: String) -> void:
	options[i].set_text(label)
	var middle := position.x + size.x / 2.0
	_lay_out()
	position.x = roundf(middle - size.x / 2.0)


func _lay_out() -> void:
	var widest := 0.0
	for option in options:
		widest = maxf(widest, option.size.x)
	size = Vector2(widest, gap * maxi(options.size() - 1, 0) + (options[0].size.y if options else 0.0))
	for i in options.size():
		options[i].position = Vector2(roundf((widest - options[i].size.x) / 2.0), i * gap)


func select(i: int) -> void:
	selected = clampi(i, 0, maxi(options.size() - 1, 0))
	for j in options.size():
		options[j].selected = j == selected
	moved.emit(selected)


func choose() -> void:
	if enabled and options and not options[selected].disabled:
		chosen.emit(selected)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_stick_step(delta)
	else:
		_stick.clear()
		_stick_latched = false


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	# The stick is debounced by itself (_stick_step), not taken as presses.
	if event is InputEventJoypadMotion and event.axis < JOY_AXIS_TRIGGER_LEFT:
		var motion := event as InputEventJoypadMotion
		if motion.axis == Bindings.nav_y():
			_stick[motion.device] = motion.axis_value
			get_viewport().set_input_as_handled()
		return
	var step := 0
	if Bindings.pressed(event, "nav_up"):
		step = -1
	elif Bindings.pressed(event, "nav_down"):
		step = 1
	elif not Bindings.pressed(event, "nav_ok"):
		return
	# Handled first: picking an option can take the menu out of the tree at
	# once (Exit leaves the scene), and then it has no viewport to tell.
	get_viewport().set_input_as_handled()
	if step != 0:
		select(wrapi(selected + step, 0, options.size()))
	else:
		choose()


## The stick: one step per push. Back to neutral (or flicked the other
## way), or held past `stick_repeat`, and it can step again.
func _stick_step(delta: float) -> void:
	var y := 0.0
	for value: float in _stick.values():
		if absf(value) > absf(y):
			y = value
	if absf(y) < stick_neutral:
		_stick_latched = false
		return
	var dir := 1 if y > 0.0 else -1
	if _stick_latched and dir == _stick_dir:
		_stick_wait -= delta
		if _stick_wait > 0.0:
			return
	if absf(y) < stick_push:
		return
	# A flick straight the other way (past neutral between reports) is a new
	# push too.
	_stick_latched = true
	_stick_dir = dir
	_stick_wait = stick_repeat
	if enabled:
		select(wrapi(selected + dir, 0, options.size()))
