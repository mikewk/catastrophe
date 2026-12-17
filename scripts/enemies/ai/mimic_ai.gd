class_name MimicAI
extends EnemyAI
## Mimics hide as props: while disguised the creature's own sprite is hidden
## and a plain prop with no face is drawn in its place (PropArt), with no
## name label or health bar. Their tell: every 5 to 8 s the prop twitches.
##
## mimic_wood (the chest): disguised as a closed chest. With the cat within 3
## tiles (in view), or hit, it snaps open and lunges with a bite (1 heart),
## then hops after the cat for 4 s (1 heart on touch while awake) and settles
## back into a chest wherever it stops. 4 health.
##
## mimic_grave (the urn): disguised as an urn or headstone. With the cat
## within 3 tiles (in view), or hit, it rises, sprays 3 clods of grave dirt in
## a fan at the cat (half a heart each), then hops 4 to 6 tiles away and
## disguises itself again, resting 2 s before it can ambush again. Harmless
## to touch. 3 health.
##
## Ranks:
## - mimic_wood: elite 6 health, hops 50% faster, chases for 6 s; ultra 8
##   health, hops twice as fast, chases until it loses sight of the cat.
## - mimic_grave: elite 5 health, 5 clods; ultra 6 health, 5 clods, and when
##   it disguises itself again it leaves a fake urn (FakeUrn) where it
##   ambushed: one that never twitches, and bursts into a puff of dirt (1
##   heart) when the cat touches it.

enum State { DISGUISED, LUNGE, CHASE, SETTLE, RISE, SPRAY, HOP }

const TILE := 16.0

const WOOD := {
	"health": [4, 6, 8], "speed": [1.0, 1.5, 2.0],
	"wake": 3.0 * TILE, "lunge": Vector2(150.0, -140.0),
	"hop": Vector2(60.0, -150.0), "hop_rest": 0.25,
	"chase": [4.0, 6.0, -1.0], "lose_sight": 1.0, "rearm": 1.5,
}

const GRAVE := {
	"health": [3, 5, 6], "clods": [3, 5, 5], "spread": deg_to_rad(40.0),
	"clod_speed": 190.0, "wake": 3.0 * TILE, "rise": 0.35,
	"away": [4.0 * TILE, 6.0 * TILE], "hop": Vector2(70.0, -150.0),
	"rest": 2.0, "fakes": [false, false, true], "max_fakes": 2,
}

## The tell: a twitch every 5 to 8 s.
const TWITCH := [5.0, 8.0]
const TWITCH_TIME := 0.18

var state := State.DISGUISED
var is_grave := false
## A headstone rather than an urn (mimic_grave).
var headstone := false
var _timer := 0.0
var _chase := 0.0
var _twitch_in := 0.0
var _twitch := 0.0
var _rearm := 0.0
var _unseen := 0.0
var _hop_to := 0.0
var _hop_dir := 1.0
var _rose_at := Vector2.ZERO
var _fakes: Array[FakeUrn] = []
var _bar_hidden := false


func setup() -> void:
	super.setup()
	is_grave = enemy.creature_id == "mimic_grave"
	var r := enemy.rank
	enemy.max_health = (GRAVE if is_grave else WOOD).health[r]
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0
	enemy.flying = false
	enemy.knockback_resistance = 0.5
	enemy.contact_hitbox.damage = 1
	enemy.contact_hitbox.heart_damage = 0.0
	if not is_grave:
		speed_scale = WOOD.speed[r]
	headstone = is_grave and randf() < 0.5
	_twitch_in = randf_range(TWITCH[0], TWITCH[1])
	_disguise()


func behave(delta: float) -> void:
	_timer -= delta
	_rearm -= delta
	if state == State.DISGUISED:
		_behave_disguised(delta)
	elif is_grave:
		_behave_grave(delta)
	else:
		_behave_wood(delta)
	_show_disguise(state == State.DISGUISED)
	queue_redraw()


func animation() -> StringName:
	match state:
		State.LUNGE, State.SPRAY, State.RISE:
			return &"attack"
		State.CHASE, State.HOP:
			return &"move"
	return &"idle"


func on_hit(hitbox: Hitbox) -> void:
	# Hits on the disguise land, and wake it.
	if state == State.DISGUISED and is_cat_attack(hitbox):
		_wake(cat())


func forget_cat() -> void:
	super.forget_cat()
	if state in [State.CHASE, State.LUNGE]:
		state = State.SETTLE


# --- Disguised ---------------------------------------------------------------------

func _behave_disguised(delta: float) -> void:
	enemy.velocity.x = 0.0
	# The tell.
	_twitch_in -= delta
	_twitch -= delta
	if _twitch_in <= 0.0:
		_twitch_in = randf_range(TWITCH[0], TWITCH[1])
		_twitch = TWITCH_TIME
	if _rearm > 0.0:
		return
	var p: Dictionary = GRAVE if is_grave else WOOD
	var c := cat_in_sight(p.wake, p.wake)
	if c:
		_wake(c)


func _wake(c: Node2D) -> void:
	if is_grave:
		state = State.RISE
		_timer = GRAVE.rise
		_rose_at = enemy.global_position
		squash = Vector2(0.8, 1.25)
	else:
		state = State.LUNGE
		enemy.contact_hitbox.activate()
		var dir := signf(c.global_position.x - enemy.global_position.x) if c else float(enemy.facing)
		if dir != 0.0:
			enemy.facing = int(dir)
		enemy.velocity = Vector2(dir * WOOD.lunge.x * speed_scale, WOOD.lunge.y)
		_chase = WOOD.chase[enemy.rank]
		_unseen = 0.0
		_timer = 0.15
	enemy.sprite.attack()


## Hidden as a prop: the creature's sprite off, the prop drawn instead; no
## label, no health bar, no touch.
func _disguise() -> void:
	state = State.DISGUISED
	enemy.contact_hitbox.deactivate()
	squash = Vector2.ONE


func _show_disguise(on: bool) -> void:
	enemy.sprite.visible = not on
	if on:
		enemy.health_bar.visible = false
		_bar_hidden = true
	elif _bar_hidden:
		_bar_hidden = false
		enemy.health_bar.visible = enemy.health < enemy.max_health
	for child in enemy.get_children():
		if child is Label and child.is_in_group(MobArena.NAME_LABELS):
			child.visible = GameState.debug_controls and not on


func _draw() -> void:
	if state != State.DISGUISED:
		return
	var feet := Vector2.ZERO
	if _twitch > 0.0:
		# The tell: a quick jolt to one side and a hop.
		var t := 1.0 - _twitch / TWITCH_TIME
		feet += Vector2(roundf(sin(t * TAU * 2.0) * 1.0), -roundf(sin(t * PI) * 2.0))
	if not is_grave:
		PropArt.chest(self, feet)
	elif headstone:
		PropArt.headstone(self, feet)
	else:
		PropArt.urn(self, feet)


# --- mimic_wood ---------------------------------------------------------------------

func _behave_wood(delta: float) -> void:
	var c := cat()
	match state:
		State.LUNGE:
			if _timer <= 0.0 and enemy.is_on_floor():
				state = State.CHASE
				_timer = 0.0
		State.CHASE:
			if c and _sees(c):
				_unseen = 0.0
			else:
				_unseen += delta
			var endless: bool = WOOD.chase[enemy.rank] < 0.0
			_chase -= delta
			if c == null or (endless and _unseen > WOOD.lose_sight) or (not endless and _chase <= 0.0):
				state = State.SETTLE
				return
			if enemy.is_on_floor():
				enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 600.0 * delta)
				if _timer <= 0.0:
					var dir := signf(c.global_position.x - enemy.global_position.x)
					if dir != 0.0:
						enemy.facing = int(dir)
					enemy.velocity = Vector2(dir * WOOD.hop.x * speed_scale, WOOD.hop.y)
					_timer = WOOD.hop_rest
					squash = Vector2(0.85, 1.15)
				else:
					squash = squash.lerp(Vector2.ONE, 0.3)
		State.SETTLE:
			if enemy.is_on_floor():
				enemy.velocity.x = 0.0
				_disguise()
				_rearm = WOOD.rearm


# --- mimic_grave ---------------------------------------------------------------------

func _behave_grave(delta: float) -> void:
	match state:
		State.RISE:
			enemy.velocity.x = 0.0
			squash = squash.lerp(Vector2.ONE, 0.2)
			if _timer <= 0.0:
				state = State.SPRAY
				_spray(cat())
				_timer = 0.3
		State.SPRAY:
			enemy.velocity.x = 0.0
			if _timer <= 0.0:
				_start_hop()
		State.HOP:
			var gone := absf(enemy.global_position.x - _rose_at.x)
			var blocked := not ground_ahead(_hop_dir, 10.0, 40.0) or wall_ahead(_hop_dir, 6.0)
			if enemy.is_on_floor():
				if gone >= _hop_to or blocked:
					enemy.velocity.x = 0.0
					_settle_grave()
					return
				if _timer <= 0.0:
					enemy.velocity = Vector2(_hop_dir * GRAVE.hop.x, GRAVE.hop.y)
					enemy.facing = int(_hop_dir)
					_timer = 0.2
				else:
					enemy.velocity.x = 0.0
			elif blocked:
				enemy.velocity.x = 0.0


## A fan of clods at the cat.
func _spray(c: Node2D) -> void:
	var n: int = GRAVE.clods[enemy.rank]
	var from := enemy.global_position + Vector2(0.0, -enemy.art_size.y * 0.6)
	var at := (c.global_position + Vector2(0.0, -10.0) - from).angle() if c else (PI if enemy.facing < 0 else 0.0)
	at -= 0.15  # (a little high: they arc down)
	for i in n:
		var clod := DirtClod.new()
		var off := (float(i) / float(maxi(n - 1, 1)) - 0.5) * GRAVE.spread
		clod.velocity = Vector2.from_angle(at + off) * GRAVE.clod_speed
		enemy.get_parent().add_child(clod)
		clod.global_position = from
	squash = Vector2(1.2, 0.85)


## Away from the cat (or wherever there's room), 4 to 6 tiles.
func _start_hop() -> void:
	state = State.HOP
	var c := cat_any()
	_hop_dir = -signf(c.global_position.x - enemy.global_position.x) if c else -float(enemy.facing)
	if _hop_dir == 0.0:
		_hop_dir = 1.0
	if not ground_ahead(_hop_dir, 10.0, 40.0) or wall_ahead(_hop_dir, 6.0):
		_hop_dir = -_hop_dir
	_hop_to = randf_range(GRAVE.away[0], GRAVE.away[1])
	_timer = 0.0


func _settle_grave() -> void:
	_disguise()
	_rearm = GRAVE.rest
	headstone = randf() < 0.5
	if GRAVE.fakes[enemy.rank]:
		_leave_fake()


## The ultra's decoy, where it ambushed (a couple at most).
func _leave_fake() -> void:
	_fakes.assign(_fakes.filter(func(f) -> bool: return is_instance_valid(f)))
	if _fakes.size() >= GRAVE.max_fakes:
		_fakes[0].queue_free()
		_fakes.remove_at(0)
	if _rose_at.distance_to(enemy.global_position) < 20.0:
		return  # (it didn't get away from it)
	var fake := FakeUrn.new()
	fake.headstone = randf() < 0.5
	enemy.get_parent().add_child(fake)
	fake.global_position = _rose_at
	_fakes.append(fake)


# --- Shared ---------------------------------------------------------------------

func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(enemy.global_position + Vector2(0.0, -10.0), c.global_position + Vector2(0.0, -12.0), 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func cat_any() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player
