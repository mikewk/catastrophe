class_name Ambush
extends Node2D
## A stretch of a room the cat has to fight its way out of. Once it's well
## inside, gates drop over the ways out and enemies come in waves, each once the
## last is beaten; then the gates go up again, for good (the world flag
## "ambush:<id>", so once a saved game).
##
## If the cat dies it's all off: the gates go up, what had come goes, and it
## starts from the first wave when the cat's back.
##
## Placed by a room's decor file:
##   ambush <id> x y w h            the cells it's fought in, gates not included
##   shut x y w h                   a gate over one way out (solid ground above it,
##                                  as tall as it is: that's where it waits)
##   wave <n> <creature> x y [rank]  one of the nth wave (from 1), standing on the
##                                  bottom of that cell; a flyer's at its middle

signal started
signal wave_coming(number: int, of: int)
signal cleared
## The cat died, and it's to do again.
signal called_off
## One of its gates has come down.
signal shut

enum Phase { WAITING, CLOSING, COMING, FIGHTING, RESTING, OVER }

const FLAG := "ambush:"
const TILE := 16.0
## How far in the cat has to be, so no gate drops on it.
const INSET := 5 * TILE
const DROP_TIME := 0.22
const RAISE_TIME := 0.7
const FIRST_WAIT := 1.0
## How long the places a wave comes up show first.
const WARNING := 0.9
const BETWEEN := 1.1
## An enemy that's got out is put back where it came in, after this long.
const ASTRAY := 3.0
const DUST := Color("cfc6d8")
const GLOW := Color("8a5cd0")
const STEEL := Color("5d5a60")
const STEEL_LIGHT := Color("8b878c")
const STEEL_DARK := Color("35333a")

@export var ambush_id := ""
@export var size_cells := Vector2i(30, 16)
@export var gates: Array[Rect2i] = []
## Each {"wave": 1, "id": "rat_grey", "at": Vector2, "rank": 0}.
@export var foes: Array[Dictionary] = []

var phase := Phase.WAITING
## Which wave it's on, from 1.
var wave := 0
var _timer := 0.0
var _spots: Array[Dictionary] = []
var _doors: Array[StaticBody2D] = []
var _before := {}  # enemies that were in the room already
var _came := {}  # each that's come: [where, how long it's been astray]


func _ready() -> void:
	z_index = 2
	if is_over():
		phase = Phase.OVER
		return
	for gate in gates:
		_doors.append(_make_gate(gate))
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat != null:
		cat.died.connect(_call_off)


func is_over() -> bool:
	return GameState.has_world_flag(FLAG + ambush_id)


func is_on() -> bool:
	return phase not in [Phase.WAITING, Phase.OVER]


func waves() -> int:
	var most := 0
	for foe in foes:
		most = maxi(most, foe.wave)
	return most


## Where it's fought, in the world.
func area() -> Rect2:
	return Rect2(global_position, Vector2(size_cells) * TILE)


## What the camera keeps to meanwhile: where it's fought and a cell either side,
## as high as the room, or all of the room if that's no more than a screen's worth.
func view(room: Rect2) -> Rect2:
	var here := area().grow_individual(TILE, 0.0, TILE, 0.0)
	if here.size.x < get_viewport_rect().size.x:
		return room
	return Rect2(here.position.x, room.position.y, here.size.x, room.size.y).intersection(room)


## What's come and is still to be beaten, whatever they've split into too.
func left() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for node in get_parent().find_children("*", "Enemy", true, false):
		if not _before.has(node) and not (node as Enemy).dead:
			out.append(node)
	return out


func _physics_process(delta: float) -> void:
	_timer -= delta
	match phase:
		Phase.WAITING:
			var cat := get_tree().get_first_node_in_group(&"player") as Player
			if cat != null and not cat.is_out_of_play() and area().grow_individual(-INSET, 0.0, -INSET, 0.0).has_point(cat.global_position - Vector2(0.0, 4.0)):
				_start()
		Phase.CLOSING:
			if _timer <= 0.0:
				_next()
		Phase.RESTING:
			if not left().is_empty():  # one that split after it was beaten
				phase = Phase.FIGHTING
			elif _timer <= 0.0:
				_next()
		Phase.COMING:
			queue_redraw()
			if _timer <= 0.0:
				_arrive()
		Phase.FIGHTING:
			var foes_left := left()
			_keep_in(foes_left, delta)
			if foes_left.is_empty():
				phase = Phase.RESTING
				_timer = BETWEEN


func _start() -> void:
	_before.clear()
	for node in get_parent().find_children("*", "Enemy", true, false):
		_before[node] = true
	phase = Phase.CLOSING
	wave = 0
	_timer = FIRST_WAIT
	for door in _doors:
		_move_gate(door, true)
	started.emit()


## The next wave's places show; or that was the last, and it's over.
func _next() -> void:
	if wave >= waves():
		phase = Phase.OVER
		GameState.set_world_flag(FLAG + ambush_id)
		for door in _doors:
			_move_gate(door, false)
		cleared.emit()
		return
	wave += 1
	phase = Phase.COMING
	_timer = WARNING
	_spots.assign(foes.filter(func(foe: Dictionary) -> bool: return foe.wave == wave))
	wave_coming.emit(wave, waves())


func _arrive() -> void:
	_came.clear()
	for spot in _spots:
		var enemy := BestiaryEnemy.spawn(get_parent(), spot.id, spot.rank, to_global(spot.at))
		enemy.hunting = true
		_came[enemy] = [enemy.global_position, 0.0]
	_spots.clear()
	queue_redraw()
	phase = Phase.FIGHTING


## Nothing gets away: one that's been out of here a while is back where it came in.
func _keep_in(foes_left: Array[Enemy], delta: float) -> void:
	var here := area().grow(TILE * 2.0)
	for enemy in foes_left:
		if not _came.has(enemy):
			_came[enemy] = [area().get_center(), 0.0]  # split off another
		var note: Array = _came[enemy]
		note[1] = 0.0 if here.has_point(enemy.global_position) else note[1] + delta
		if note[1] >= ASTRAY:
			enemy.global_position = note[0]
			enemy.velocity = Vector2.ZERO
			note[1] = 0.0


func _call_off() -> void:
	if not is_on():
		return
	for enemy in left():
		enemy.queue_free()
	_came.clear()
	_spots.clear()
	queue_redraw()
	phase = Phase.WAITING
	wave = 0
	for door in _doors:
		_move_gate(door, false)
	called_off.emit()


# --- The gates --------------------------------------------------------------------

func _make_gate(cells: Rect2i) -> StaticBody2D:
	var size := Vector2(cells.size) * TILE
	var door := StaticBody2D.new()
	door.collision_layer = 0
	door.collision_mask = 0
	door.z_index = -3  # behind the ground (and this is at 2), so it's out of sight up there
	# In the room's own cells, whatever this is placed at.
	door.position = Vector2(cells.position) * TILE - position - Vector2(0.0, size.y)
	door.set_meta(&"down", door.position.y + size.y)
	door.set_meta(&"up", door.position.y)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = size / 2.0
	door.add_child(shape)
	door.draw.connect(_draw_gate.bind(door, size))
	add_child(door)
	return door


func _move_gate(door: StaticBody2D, down: bool) -> void:
	door.collision_layer = 1 if down else 0
	var tween := create_tween()
	tween.tween_property(door, ^"position:y", float(door.get_meta(&"down" if down else &"up")), DROP_TIME if down else RAISE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if down else Tween.EASE_IN_OUT)
	if down:
		tween.tween_callback(shut.emit)


## A roller shutter: slats, two pixels to the pixel, and a heavy bottom rail.
func _draw_gate(door: StaticBody2D, size: Vector2) -> void:
	door.draw_rect(Rect2(Vector2.ZERO, size), STEEL_DARK)
	for y in range(0, int(size.y) - 6, 8):
		door.draw_rect(Rect2(2.0, y, size.x - 4.0, 6.0), STEEL)
		door.draw_rect(Rect2(2.0, y, size.x - 4.0, 2.0), STEEL_LIGHT)
	door.draw_rect(Rect2(0.0, size.y - 6.0, size.x, 6.0), STEEL_LIGHT)
	door.draw_rect(Rect2(0.0, size.y - 2.0, size.x, 2.0), STEEL_DARK)


# --- Where they'll come -------------------------------------------------------------

## Dust turning over each place, faster and tighter till it comes.
func _draw() -> void:
	if phase != Phase.COMING:
		return
	var k := clampf(1.0 - _timer / WARNING, 0.0, 1.0)
	for spot in _spots:
		var at: Vector2 = spot.at - Vector2(0.0, 12.0)
		draw_circle(at, 6.0 + 10.0 * k, Color(GLOW, 0.12 + 0.28 * k))
		for i in 10:
			var turn := TAU * i / 10.0 + k * 9.0 + (0.5 if i % 2 else 0.0)
			var out := lerpf(26.0, 8.0, k) * (1.0 if i % 2 else 0.7)
			var p := (at + Vector2(cos(turn), sin(turn) * 0.7) * out).snapped(Vector2(2.0, 2.0))
			draw_rect(Rect2(p, Vector2(4.0, 4.0) if i % 3 == 0 else Vector2(2.0, 2.0)), Color(DUST, 0.35 + 0.6 * k))
