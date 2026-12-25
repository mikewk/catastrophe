class_name Hud
extends CanvasLayer
## Hearts, energy, ability-unlock messages, room hint text, and the map
## (MapScreen) while paused.

@onready var toast: Label = $Toast
@onready var hint: Label = $Hint
@onready var paused_label: Label = $Paused

var _toast_ability: StringName
var _toast_timer := 0.0
## The map, shown while paused.
var map_screen: MapScreen
## A cat bed's menu, and its fast travel map.
var bed_menu: BedMenu
var travel_map: TravelMap
## Says what a newly found ability does (an AbilityShrine shows it).
var banner: AbilityBanner
## Conversations with NPCs; quests' notices; what a finished one's given.
var dialogue: DialogueBox
var notes: QuestNotes
var quest_banner: QuestBanner
## The control being taught where the cat is.
var lesson: LessonPrompt
## What's to be said about something the cat's tried.
var caption: Caption
## The end of the story so far.
var card: ChapterCard


var _hint_text := ""
## Which debug toggles are on (freeze, god mode, hitboxes), shown whether or
## not the debug controls are.
var _toggles: Label


func _ready() -> void:
	map_screen = MapScreen.new()
	map_screen.name = "Map"
	map_screen.z_index = 1  # Keep paused options above frozen lessons and captions.
	add_child(map_screen)
	bed_menu = BedMenu.new()
	bed_menu.name = "BedMenu"
	add_child(bed_menu)
	travel_map = TravelMap.new()
	travel_map.name = "TravelMap"
	add_child(travel_map)
	lesson = LessonPrompt.new()
	lesson.name = "Lesson"
	add_child(lesson)
	caption = Caption.new()
	caption.name = "Caption"
	add_child(caption)
	lesson.caption = caption
	notes = QuestNotes.new()
	notes.name = "QuestNotes"
	add_child(notes)
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	add_child(dialogue)
	quest_banner = QuestBanner.new()
	quest_banner.name = "QuestBanner"
	add_child(quest_banner)
	banner = AbilityBanner.new()
	banner.name = "AbilityBanner"
	add_child(banner)
	card = ChapterCard.new()
	card.name = "ChapterCard"
	add_child(card)
	_toggles = Label.new()
	_toggles.name = "DebugToggles"
	# Under the hearts and energy, clear of the room's help text.
	_toggles.position = Vector2(8.0, 26.0)
	_toggles.add_theme_font_size_override("font_size", 8)
	_toggles.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_toggles.add_theme_color_override("font_outline_color", Color.BLACK)
	_toggles.add_theme_constant_override("outline_size", 3)
	add_child(_toggles)
	_show_toggles()
	GameState.debug_toggles_changed.connect(_show_toggles)
	GameState.ability_unlocked.connect(_on_ability_unlocked)
	ControlHints.changed.connect(_refresh_hints)
	toast.visible = false
	paused_label.visible = false


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast.modulate.a = clampf(_toast_timer, 0.0, 1.0)
		toast.visible = _toast_timer > 0.0


## The room's control help (test rooms): shown only with the debug controls on.
func set_hint(text: String) -> void:
	_hint_text = text
	_show_hint()


func _show_toggles() -> void:
	_toggles.text = GameState.debug_toggles_text()
	_toggles.visible = not _toggles.text.is_empty()


func _show_hint() -> void:
	hint.text = ControlHints.room(_hint_text) if GameState.debug_controls else ""
	hint.visible = GameState.debug_controls and not _hint_text.is_empty()


## Paused, the map shows (centred on the cat); unpaused, it goes.
func set_paused(is_paused: bool) -> void:
	paused_label.visible = false
	if is_paused:
		map_screen.open()
	else:
		map_screen.close()


func _on_ability_unlocked(ability: StringName) -> void:
	if banner.showing:
		return  # the banner says so already
	_toast_ability = ability
	_update_toast()
	_toast_timer = 2.5
	toast.visible = true


## A short message (the game's saved), in the same place.
func say(text: String) -> void:
	_toast_ability = &""
	toast.text = text
	_toast_timer = 2.0
	toast.modulate.a = 1.0
	toast.visible = true


func _refresh_hints() -> void:
	_show_hint()
	if toast.visible and _toast_ability != &"":
		_update_toast()


func _update_toast() -> void:
	toast.text = "Unlocked: %s" % GameState.ability_display_name(_toast_ability)
	var help := ControlHints.ability(_toast_ability)
	if help != "":
		toast.text += "\n" + help
