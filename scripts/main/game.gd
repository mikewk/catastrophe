extends Node
## Root of a play session. Owns the cat and the HUD, which persist while rooms
## are swapped underneath them.

@export var start_room: PackedScene

var _rt_down := false
var current_room: Room

@onready var rooms: Node2D = $World/Rooms
@onready var player: Player = $World/Player
@onready var hud: Hud = $HUD


## Starting in the AI arena (a test build), the cat has every ability.
const ARENA := "res://scenes/rooms/test_arena.tscn"


func _ready() -> void:
	GameState.new_game()
	if start_room and start_room.resource_path == ARENA and GameState.test_tools_enabled():
		GameState.unlock_all_abilities()
	load_room(start_room)


func load_room(room_scene: PackedScene, spawn_name: StringName = &"Default") -> void:
	if current_room:
		# Out of the world at once: freed only at the end of the frame, its
		# bodies would still be there and shove the new room's (re-entering
		# the same room puts everything in the same places).
		rooms.remove_child(current_room)
		current_room.queue_free()
	current_room = room_scene.instantiate()
	rooms.add_child(current_room)
	player.set_camera_limits(current_room.get_bounds())
	player.place_at(current_room.get_spawn(spawn_name))
	hud.set_hint(current_room.hud_hint)  # shown with the debug controls on


func _unhandled_input(event: InputEvent) -> void:
	if GameState.test_tools_enabled():
		var step := _test_room_step(event)
		if step != 0:
			_cycle_test_room(step)
			get_viewport().set_input_as_handled()
			return
		# Debug controls: Right Trigger defeats every enemy in the room and
		# refills the cat (once per pull).
		if GameState.debug_controls and event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
			if event.axis_value > 0.6 and not _rt_down:
				_rt_down = true
				clear_enemies()
				GameState.refill()
				get_viewport().set_input_as_handled()
			elif event.axis_value < 0.3:
				_rt_down = false
			return
	if event.is_action_pressed(&"pause"):
		get_tree().paused = not get_tree().paused
		hud.set_paused(get_tree().paused)


## With the test tools on (GameState.test_tools_enabled: debug builds, and
## release builds while catastrophe/debug/test_tools is set): F4 goes to the
## next test room, Shift+F4 to the previous one (the AI arena, the house
## mechanics room, then one art room per zone); with the debug controls on
## (View), RB and LB do too.
## Rooms that haven't been baked are skipped.
const TEST_ROOMS := [
	"res://scenes/rooms/test_arena.tscn",
	"res://scenes/rooms/test_room.tscn",
	"res://scenes/rooms/test_alley.tscn",
	"res://scenes/rooms/test_basement.tscn",
	"res://scenes/rooms/test_sewer.tscn",
	"res://scenes/rooms/test_barn.tscn",
	"res://scenes/rooms/test_rooftop.tscn",
	"res://scenes/rooms/test_park.tscn",
	"res://scenes/rooms/test_dark_forest.tscn",
]


## +1 (next test room), -1 (previous) or 0 for an input event.
static func _test_room_step(event: InputEvent) -> int:
	if GameState.debug_controls and event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_RIGHT_SHOULDER:
				return 1
			JOY_BUTTON_LEFT_SHOULDER:
				return -1
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F4:
		return -1 if event.shift_pressed else 1
	return 0


## Defeats every enemy in the room (even ones that can't be hurt).
func clear_enemies() -> void:
	if current_room == null:
		return
	for enemy in current_room.find_children("*", "Enemy", true, false):
		if not enemy.dead:
			enemy._die()


func _cycle_test_room(step: int) -> void:
	var current := TEST_ROOMS.find(current_room.scene_file_path) if current_room else -1
	for i in range(1, TEST_ROOMS.size() + 1):
		var next: String = TEST_ROOMS[posmod(current + i * step, TEST_ROOMS.size())]
		if ResourceLoader.exists(next):
			load_room(load(next))
			return
