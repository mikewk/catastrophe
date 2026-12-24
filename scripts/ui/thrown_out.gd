class_name ThrownOut
extends Control
## The end of the introduction: Biscuit barks, the owner comes and finds the
## cat, carries it through the house by the scruff (past what's left of the
## urn) and throws it out into the yard. Nobody ever sees more of the owner than legs
## and an arm. Any press after the first moment skips to the end.
##
## Game plays it over everything, held still; once it's faded to black
## (`covered`) the cat's put in the yard, and `lift` brings that in.

signal covered
signal finished

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const URN := preload("res://assets/breakables/urn.png")
const FRONT_DOOR := preload("res://assets/tilesets/house/Props/FrontDoor.png")
const COATS := preload("res://assets/tilesets/house/Props/CoatStand.png")
const OWNER: Array[Texture2D] = [preload("res://assets/story/owner_0.png"), preload("res://assets/story/owner_1.png"), preload("res://assets/story/owner_2.png")]
const STRIDE := preload("res://assets/story/stride.png")
const ARM := preload("res://assets/story/owner_arm.png")
const DOORWAY := preload("res://assets/story/doorway.png")
const BACK_DOOR := preload("res://assets/tilesets/alley/Props/BackDoor.png")
const BAGS := preload("res://assets/tilesets/alley/Props/TrashBags.png")
const BINS := preload("res://assets/tilesets/alley/Props/DumpsterOpen.png")
const CAN := preload("res://assets/tilesets/alley/Props/TrashCanTipped.png")
const BISCUIT := preload("res://assets/npcs/biscuit.png")
const FURNITURE: Array[Texture2D] = [preload("res://assets/tilesets/house/Props/Dresser.png"), preload("res://assets/tilesets/house/Props/GrandfatherClock.png"),
		preload("res://assets/tilesets/house/Props/Plinth.png"), preload("res://assets/tilesets/house/Props/InnerDoor.png"), preload("res://assets/tilesets/house/Props/HallTable.png")]

## When each part starts: caught, carried, out; when it's black; and the end.
const CARRIED := 5.4
const OUT := 8.6
const BLACK := 11.9
## Biscuit's barks, and how long his mouth's open for each.
const BARKS := [0.45, 1.0, 1.55, 2.3]
const BARK := 0.3
## When the owner walks in, and stops; when the arm comes down, and has it.
const COMES := 1.9
const STOPS := 3.2
const REACHES := 4.27
const HAS := 4.9
const FADE := 0.35
const LIFT := 0.7
const SKIP_AFTER := 0.5
const BAR := 40.0  # the bars above and below
const FLOOR := 292.0
## The cat's middle, held up.
const HELD := Vector2(300.0, 196.0)
## Where the door is, outside, and where the cat comes down.
const DOOR_X := 150.0
const LANDING := Vector2(432.0, 262.0)
const LANDS := OUT + 1.75
## Where the cat sits, by the basket.
const SAT := 262.0
## Which of the furniture on the way is what the urn was on.
const PLINTH := 2

const WALL := Color("a4686c")
const WALL_STRIPE := Color("b27a7a")
const DADO := Color("e6d8ba")
const PANEL := Color("583026")
const PANEL_LINE := Color("3e201d")
const CARPET := Color("882a32")
const CARPET_EDGE := Color("d6aa54")
const BRICK := Color("5c4a48")
const BRICK_LINE := Color("453636")
const GROUND := Color("4a4a50")

var t := 0.0
## The cat's sheets have its colours; its eyes need the coat's material.
var _cat := Sprite2D.new()
var _front := Node2D.new()
var _covered := false
var _lifting := -1.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cat.material = GameState.coat_materials[GameState.coat]
	add_child(_cat)
	_front.draw.connect(_draw_front)
	add_child(_front)
	_place()


## Straight to the end of it.
func skip() -> void:
	if t >= SKIP_AFTER and t < BLACK - FADE:
		t = BLACK - FADE


## The yard's there: fade in on it.
func lift() -> void:
	_lifting = 0.0


func _input(event: InputEvent) -> void:
	if _covered:
		return
	ControlHints.observe(event)
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed) or (event is InputEventAction and event.pressed)
	if press or event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
	if press:
		skip()


func _process(delta: float) -> void:
	if _lifting >= 0.0:
		_lifting += delta
		if _lifting >= LIFT:
			set_process(false)
			finished.emit()
	else:
		t = minf(t + minf(delta, 0.05), BLACK)
		if t >= BLACK and not _covered:
			_covered = true
			covered.emit()
	_place()
	queue_redraw()
	_front.queue_redraw()


func _part(a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## How dark it is.
func _dark() -> float:
	if _lifting >= 0.0:
		return 1.0 - clampf(_lifting / LIFT, 0.0, 1.0)
	var cut := 0.0
	for at: float in [CARRIED, OUT]:
		cut = maxf(cut, 1.0 - absf(t - at) / 0.14)
	return maxf(maxf(1.0 - t / FADE, _part(BLACK - FADE, BLACK)), cut)


## Where the owner's legs are, being walked to the cat.
func _owner_x() -> float:
	return lerpf(size.x + 80.0, 440.0, smoothstep(0.0, 1.0, _part(COMES, STOPS)))


## The cat, wherever it's got to.
func _place() -> void:
	var frames: SpriteFrames = GameState.COATS[GameState.coat]
	var anim := &"idle"
	_cat.visible = not _covered
	_cat.scale = Vector2(2, 2)
	_cat.rotation = 0.0
	_cat.flip_h = true
	if t < CARRIED:
		_cat.position = Vector2(SAT, FLOOR - 32.0)
		_cat.flip_h = t >= COMES + 0.3  # at Biscuit, and then at what's coming
		if t > HAS:  # up it goes
			_cat.position.y -= 150.0 * smoothstep(HAS, CARRIED, t)
	elif t < OUT:
		anim = &"hurt"
		var swing := sin((t - CARRIED) * 5.2)
		_cat.rotation = swing * 0.16
		_cat.position = HELD + Vector2(swing * 8.0, absf(cos((t - CARRIED) * 5.2)) * 4.0)
	else:
		var k := _part(OUT + 0.85, LANDS)
		anim = &"hurt" if t < LANDS else &"idle"
		_cat.visible = not _covered and t > OUT + 0.85
		_cat.position = Vector2(DOOR_X + 20.0, 214.0).lerp(LANDING, k) + Vector2(0.0, -120.0 * sin(k * PI))
		_cat.rotation = k * TAU * 1.0 if t < LANDS else 0.0
		if t >= LANDS:  # in among the bags, and then a look back
			_cat.position = LANDING + Vector2(0.0, 8.0 * (1.0 - _part(LANDS + 0.3, LANDS + 0.6)))
			_cat.flip_h = false
	if not frames.has_animation(anim):
		anim = &"idle"
	var from := 1 if anim == &"hurt" else 0  # its first frame's the white flash
	_cat.texture = frames.get_frame_texture(anim, from + int(t * frames.get_animation_speed(anim)) % maxi(frames.get_frame_count(anim) - from, 1))
	_cat.offset = Vector2.ZERO


func _put(on: CanvasItem, tex: Texture2D, foot: Vector2, flip := false) -> void:
	var s := tex.get_size() * 2.0
	var box := Rect2((foot - Vector2(s.x / 2.0, s.y)).round(), s)
	if flip:
		box.position.x += s.x
		box.size.x = -s.x
	on.draw_texture_rect(tex, box, false)


func _draw() -> void:
	if t < CARRIED:
		_draw_wall(0.0)
		_put(self, FRONT_DOOR, Vector2(330.0, FLOOR))
		_put(self, COATS, Vector2(420.0, FLOOR))
		_draw_dog(Vector2(150.0, FLOOR))
		if t < STOPS:
			# Advance by distance, so the slippers slow with the owner.
			var phase := (size.x + 80.0 - _owner_x()) / 144.0
			var frame := posmod(roundi(phase * 12), 12)
			var rise := roundf(4 * pow(sin(phase * TAU), 2))
			draw_texture_rect_region(STRIDE, Rect2(roundf(_owner_x()) - 64, FLOOR - 276 - rise, 128, 280), Rect2(frame * 64, 0, 64, 140))
		else:
			var bend := smoothstep(REACHES - 0.25, HAS, t) - smoothstep(HAS, CARRIED, t)
			var tap := sin(_part(STOPS, REACHES) * TAU * 2)
			var foot := Vector2(440 - 18 * bend, FLOOR + 4)
			draw_set_transform(foot.round(), -0.12 * bend, Vector2(1, 1 - 0.12 * bend))
			_put(self, OWNER[2 if tap > 0.65 else 0], Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
	elif t < OUT:
		var gone := (t - CARRIED) * 190.0
		_draw_wall(gone)
		for i in FURNITURE.size():
			var x := 90.0 + i * 230.0 - gone + 60.0
			_put(self, FURNITURE[i], Vector2(x, FLOOR))
			if i == PLINTH:
				for j in 9:  # what's left of what was on it
					draw_texture_rect_region(URN, Rect2(Vector2(x - 74.0 + j * 17.0 + (j * 7) % 5, FLOOR - 8.0 - (j % 3) * 2.0).round(), Vector2(12, 8)), Rect2(6 + (j * 5) % 18, 4 + (j * 3) % 16, 6, 4))
	else:
		_draw_yard()


## Whether Biscuit's in the middle of a bark.
func _barking() -> bool:
	return BARKS.any(func(at: float) -> bool: return t >= at and t < at + BARK)


## Biscuit in his basket, facing the cat (his sheet has him facing left). He
## comes up a little out of it with each bark.
func _draw_dog(foot: Vector2) -> void:
	var row := 1 if _barking() else 0
	var frame := 2 if row == 1 else int(t * 4.0) % 8  # its open mouth
	var hop := 4.0 if row == 1 else 0.0
	draw_set_transform(foot.round(), 0.0, Vector2(-1, 1))
	# The basket (the bottom of the picture) stays where it is.
	draw_texture_rect_region(BISCUIT, Rect2(-68.0, -80.0 - hop, 136.0, 52.0 + hop), Rect2(frame * 68, row * 40, 68, 26))
	draw_texture_rect_region(BISCUIT, Rect2(-68.0, -28.0, 136.0, 28.0), Rect2(frame * 68, row * 40 + 26, 68, 14))
	draw_set_transform(Vector2.ZERO)


func _draw_wall(gone: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WALL)
	var x := -fposmod(gone, 32.0)
	while x < size.x:
		draw_rect(Rect2(roundf(x), 0.0, 14.0, 210.0), WALL_STRIPE)
		for y in range(48, 210, 32):
			draw_rect(Rect2(roundf(x) + 5.0, y, 4.0, 4.0), CARPET_EDGE)
		x += 32.0
	draw_rect(Rect2(0.0, 206.0, size.x, 86.0), PANEL)
	draw_rect(Rect2(0.0, 206.0, size.x, 8.0), DADO)
	draw_rect(Rect2(0.0, 214.0, size.x, 2.0), PANEL_LINE)
	x = -fposmod(gone, 48.0)
	while x < size.x:
		draw_rect(Rect2(roundf(x) + 6.0, 224.0, 36.0, 56.0), PANEL_LINE, false, 2.0)
		x += 48.0
	draw_rect(Rect2(0.0, FLOOR, size.x, size.y - FLOOR), CARPET)
	draw_rect(Rect2(0.0, FLOOR, size.x, 2.0), CARPET_EDGE)
	draw_rect(Rect2(0.0, FLOOR + 8.0, size.x, 2.0), CARPET_EDGE)


func _draw_yard() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BRICK)
	for row in 19:
		draw_rect(Rect2(0.0, row * 16.0, size.x, 2.0), BRICK_LINE)
		var x := -16.0 if row % 2 else 0.0
		while x < size.x:
			draw_rect(Rect2(x, row * 16.0, 2.0, 16.0), BRICK_LINE)
			x += 32.0
	draw_rect(Rect2(0.0, FLOOR, size.x, size.y - FLOOR), GROUND)
	draw_rect(Rect2(0.0, FLOOR, size.x, 2.0), GROUND.lightened(0.25))
	var open := t > OUT + 0.45 and t < LANDS + 0.35
	if open:
		_put(self, DOORWAY, Vector2(DOOR_X, FLOOR))
		draw_colored_polygon([Vector2(DOOR_X - 26.0, FLOOR), Vector2(DOOR_X + 28.0, FLOOR), Vector2(DOOR_X + 130.0, size.y), Vector2(DOOR_X - 60.0, size.y)], Color(1.0, 0.93, 0.7, 0.28))
	else:
		var jolt := 2.0 * sin(t * 80.0) if t > LANDS + 0.35 and t < LANDS + 0.55 else 0.0
		var tall := DOORWAY.get_size() * 2.0
		draw_texture_rect(BACK_DOOR, Rect2(Vector2(DOOR_X - tall.x / 2.0 + jolt, FLOOR - tall.y), tall), false)
	_put(self, BINS, Vector2(540.0, FLOOR))


## What's in front of the cat: the owner's arm, the bags, the words, the bars.
func _draw_front() -> void:
	if t >= REACHES and t < CARRIED:
		var reach := smoothstep(REACHES, HAS, t)
		var hand := Vector2(lerpf(384, SAT + 10, reach), lerpf(20, FLOOR - 60, reach))
		hand.y -= 150 * smoothstep(HAS, CARRIED, t)
		_front.draw_set_transform(hand.round(), 0.38 * reach)
		_put(_front, ARM, Vector2.ZERO)
		_front.draw_set_transform(Vector2.ZERO)
	elif t >= CARRIED and t < OUT:
		_put(_front, ARM, HELD + Vector2(sin((t - CARRIED) * 5.2) * 4.0 + 6.0, -18.0 + absf(cos((t - CARRIED) * 5.2)) * 4.0))
	elif t >= OUT:
		_put(_front, BAGS, LANDING + Vector2(-14.0, FLOOR - LANDING.y))
		_put(_front, BAGS, LANDING + Vector2(20.0, FLOOR - LANDING.y + 2.0), true)
		_put(_front, CAN, Vector2(620.0, FLOOR + 2.0))
		if t >= LANDS and t < LANDS + 0.4:
			var k := _part(LANDS, LANDS + 0.4)
			for i in 5:
				_front.draw_circle(LANDING + Vector2((i - 2) * (14.0 + 22.0 * k), 14.0 - 26.0 * k), 9.0 * (1.0 - k) + 2.0, Color(0.85, 0.83, 0.78, 0.6 * (1.0 - k)))
	_words()
	_front.draw_rect(Rect2(0.0, 0.0, size.x, BAR), Color.BLACK)
	_front.draw_rect(Rect2(0.0, size.y - BAR, size.x, BAR), Color.BLACK)
	_front.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _dark()))


func _words() -> void:
	for line: Array in [
			[BARKS[0], BARKS[0] + 0.45, "WOOF!", Vector2(196.0, 176.0), 1.0],
			[BARKS[1], BARKS[1] + 0.45, "WOOF!", Vector2(180.0, 164.0), 1.0],
			[BARKS[2], BARKS[2] + 0.45, "WOOF! WOOF!", Vector2(172.0, 176.0), 1.0],
			[BARKS[3], BARKS[3] + 0.45, "WOOF!", Vector2(196.0, 168.0), 1.0],
			[COMES + 0.4, STOPS + 0.3, "So THERE you are!", Vector2(size.x - 200.0, 66.0), 1.0],
			[STOPS + 0.35, HAS, "Good boy, Biscuit.", Vector2(size.x - 220.0, 72.0), 0.0],
			[HAS - 0.2, CARRIED, "Mrow?", Vector2(SAT - 70.0, 196.0), 0.0],
			[CARRIED + 0.9, CARRIED + 2.6, "That was GRANDMOTHER!", Vector2(size.x - 230.0, 60.0), 1.0],
			[LANDS + 0.35, BLACK, "And STAY out!", Vector2(96.0, 142.0), 1.0]]:
		if t < line[0] or t >= line[1]:
			continue
		var text: String = line[2]
		var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var at: Vector2 = (line[3] as Vector2).round()
		at += Vector2(sin(t * 60.0), 0.0).round() * float(line[4]) * (1.0 if t < line[0] + 0.25 else 0.0)
		var box := Rect2(at, Vector2(wide + 16.0, 20.0))
		_front.draw_rect(box.grow(1.0), Color("33283a"))
		_front.draw_rect(box, Color("fbf4e2"))
		_front.draw_string(FONT, at + Vector2(8.0, 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("8c2430") if line[4] > 0.0 else Color("33283a"))
