extends Node2D
## The owner's cuff and hand enter from above, in the same pixels as the room.
## The player and the hand move together while the simulation is paused.
func _draw() -> void:
	var ink := Color("271d34")
	var skin := Color("f5b88d")
	draw_rect(Rect2(-21,-480,42,464), ink)
	draw_rect(Rect2(-18,-480,36,460), Color("49629a"))
	draw_rect(Rect2(-16,-480,7,450), Color("6889b5"))
	draw_rect(Rect2(-24,-49,48,18), ink)
	draw_rect(Rect2(-21,-46,42,12), Color("e6c891"))
	draw_rect(Rect2(-16,-31,32,28), ink)
	draw_rect(Rect2(-13,-31,26,25), skin)
	for i in 4:
		var y := -15 + absi(i - 2) * 3
		draw_rect(Rect2(-18 + i * 9, y, 11, 22), ink)
		draw_rect(Rect2(-16 + i * 9, y, 7, 19), skin)
		draw_rect(Rect2(-16 + i * 9, y + 14, 7, 4), Color("d98b71"))


static func hint(room: String) -> String:
	var scratch := ControlHints.binding(&"attack", true)
	var jump := ControlHints.binding(&"jump", true)
	match Quests.state("outside"):
		Quests.AVAILABLE:
			if room != "intro_lounge":
				if room == "intro_kitchen":
					return "%s: scratch    Find Biscuit two rooms right" % scratch
				return "Find Biscuit in the living room."
			return "%s: move    %s: jump    %s" % [ControlHints.movement(), jump, ControlHints.up_to("talk")]
		Quests.ACTIVE:
			if Quests.step_index("outside") == 0:
				if room == "intro_kitchen":
					return "%s: scratch Crumbs before he bites!" % scratch
				return "Kitchen to the left    %s: map and journal" % ControlHints.binding(&"pause", true)
			var remaining := Quests.open_objectives("outside").filter(func(o: Dictionary) -> bool: return not Quests.is_objective_done("outside", o.id))
			if remaining.is_empty():
				return ""
			for objective: Dictionary in remaining:
				if WorldData.room(room).get("objects", {}).has(objective.id):
					return "%s: jump up the shelves    %s: scratch the vase" % [jump, scratch]
			var next: Dictionary = remaining.front()
			return "%s    %s: map" % [next.text, ControlHints.binding(&"pause", true)]
	return ""
