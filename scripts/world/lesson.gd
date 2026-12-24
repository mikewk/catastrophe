class_name Lesson
extends Node2D
## A part of a room where the player's shown a control (data/quests.json,
## "lessons"): while the cat's there, and its conditions (`when`) are met, the
## HUD says so near the top of the screen (LessonPrompt), with the binding as
## it is now on whatever's being played with.
##
## Placed by a room's decor file: `lesson <id> x y w h` (a block of cells). Its
## origin is that block's top left.

@export var lesson_id := ""
@export var size_cells := Vector2i(6, 4)


func _ready() -> void:
	add_to_group(&"lessons")


func area() -> Rect2:
	return Rect2(global_position, Vector2(size_cells) * 16.0)


## Whether it's to be shown to a cat at `at`.
func fits(at: Vector2) -> bool:
	var info := QuestData.lesson(lesson_id)
	return not info.is_empty() and area().has_point(at) and Quests.fits(info.get("when", {}))


## Its words, the controls in them ({jump}) named as they're bound now.
static func words(text: String) -> String:
	return text.format({
		"move": ControlHints.movement(),
		"up": ControlHints.pick(ControlHints.binding(&"move_up", true), ControlHints.stick(false) + " up", "Joystick up"),
		"down": ControlHints.pick(ControlHints.binding(&"move_down", true), ControlHints.stick(false) + " down", "Joystick down"),
		"jump": ControlHints.binding(&"jump", true),
		"attack": ControlHints.binding(&"attack", true),
		"special": ControlHints.binding(&"special", true),
		"pause": ControlHints.binding(&"pause", true),
	})
