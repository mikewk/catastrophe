class_name Interactable
extends Area2D
## Something the cat can go up to and press up at: an NPC (Npc) or a thing in
## the world (WorldObject). A prompt shows while it could; with more than one
## in reach, only the nearest's. Its origin is on the floor, in its middle.
##
## Ladders and cat beds take up too: keep these clear of them (the quest
## checker, tools/quests.py, does).

## Up has to have been let go of this long before a press counts, so a thumb
## left on the touch joystick through a conversation doesn't start another.
const REARM := 0.2

## How far either side of its middle the cat can be.
var reach := 22.0
## How high over it the prompt shows.
var lift := 40.0
var _cat: Player
var _prompt: PixelText
var _up_free := 0.0


func _ready() -> void:
	add_to_group(&"interactables")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(reach * 2.0, 24.0)
	shape.shape = rect
	shape.position = Vector2(0.0, -12.0)
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(func(body: Node2D) -> void:
			if body is Player:
				_cat = body)
	body_exited.connect(func(body: Node2D) -> void:
			if body == _cat:
				_cat = null)
	ControlHints.changed.connect(_say_how)
	_say_how()


## What pressing up does, in a word ("talk").
func action_name() -> String:
	return "use"


## Whether there's anything to do here now.
func is_usable() -> bool:
	return true


## Up's been pressed at it.
func use(_by: Player) -> void:
	pass


func _is_ready() -> bool:
	return _cat != null and is_usable() and _cat.can_rest()


## Remade, as a PixelText is one line that doesn't change; kept inside the room.
func _say_how() -> void:
	var was := _prompt != null and _prompt.visible
	if _prompt != null:
		_prompt.queue_free()
	_prompt = PixelText.new(ControlHints.up_to(action_name()), 8, Color.WHITE)
	_prompt.z_index = 5
	_prompt.visible = was
	add_child(_prompt)
	_prompt.position = Vector2(-roundf(_prompt.size.x / 2.0), -lift)


func prompt_shows() -> bool:
	return _prompt.visible


func hush() -> void:
	_prompt.hide()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var here := _is_ready()
	if here:
		for other in get_tree().get_nodes_in_group(&"interactables"):
			var o := other as Interactable
			if o != self and o._is_ready() and absf(o.global_position.x - _cat.global_position.x) < absf(global_position.x - _cat.global_position.x):
				here = false
	if here and not _prompt.visible:
		_keep_in_room()
	_prompt.visible = here
	# A press counts from up being let go of for a moment (REARM), not from
	# is_action_just_pressed alone, which can come a frame after the press.
	var up := Input.is_action_pressed(&"move_up") or Input.is_action_just_pressed(&"move_up")
	if here and up and _up_free >= REARM:
		_up_free = 0.0
		hush()
		use(_cat)
	_up_free = 0.0 if up else _up_free + delta


func room() -> Room:
	var node := get_parent()
	while node != null and not node is Room:
		node = node.get_parent()
	return node as Room


func _keep_in_room() -> void:
	var r := room()
	if r == null:
		return
	var bounds := r.get_bounds()
	var left := bounds.position.x + 4.0 - global_position.x
	var right := bounds.end.x - 4.0 - _prompt.size.x - global_position.x
	_prompt.position.x = roundf(clampf(-_prompt.size.x / 2.0, left, maxf(left, right)))
