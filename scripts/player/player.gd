class_name Player
extends CharacterBody2D
## The cat. A single state machine handles movement, the five traversal
## abilities (gated through GameState), the scratch attack and the three
## energy-based specials.
##
## Origin is at the cat's feet. All tuning values are exported so they can be
## adjusted live in the Inspector while the game runs.

signal died
signal scratch_started(dir: ScratchDir)
signal respawned
## Asleep in a cat bed, Special's been pressed: its menu (Game.open_bed_menu).
signal bed_menu_wanted
## The cat's got up out of a cat bed.
signal woke
## Landed a Pounce Slam (Pounce, with that ability).
signal slammed
## Any jump: off the ground, in the air, or off a wall.
signal jumped
signal landed(drop: float)
signal state_entered(next: State)

enum State { NORMAL, WALL_SLIDE, WALL_CLIMB, SPIN, POUNCE, POUNCE_LAND, DASH_ATTACK, HURT, DEAD, LADDER, HELD, REST }
enum ScratchDir { SIDE, UP, DOWN }

const BODY_HEIGHT := 18.0
const SOLID_MASK := 1 | 2  # world + soft_blocks
const ONE_WAY_LAYER := 7
## The tops of furniture and window sills (PropTop): one-way surfaces only the
## cat stands on, dropped through like one-way platforms.
const PROP_TOP_LAYER := 8

@export_group("Run")
## Below this much stick deflection, left / right counts as let go.
const STICK_DEAD_ZONE := 0.2
## From this much stick deflection on, the cat goes at full speed; less,
## proportionally slower (see move_scale).
const FULL_SPEED_AT := 0.5

@export var run_speed := 150.0
## Speed while holding Dash (needs the Dash ability).
@export var sprint_speed := 260.0
@export var ground_accel := 1400.0
@export var ground_decel := 1800.0
@export var air_accel := 1000.0
@export var air_decel := 600.0

@export_group("Jump")
@export var jump_height := 72.0
@export var jump_time_to_apex := 0.36
@export var double_jump_height := 56.0
@export var fall_gravity_multiplier := 1.6
## Upward speed is multiplied by this when jump is released early.
@export var jump_cut_multiplier := 0.45
@export var max_fall_speed := 420.0
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

@export_group("Wall")
@export var wall_slide_speed := 70.0
@export var wall_jump_push := 170.0
@export var wall_jump_height := 64.0
## Time after a wall jump when steering is ignored. Long enough that a wall
## jump can't scale a single wall, which keeps Wall Climb meaningful.
@export var wall_jump_input_lock := 0.2
@export var climb_speed := 90.0
## Speed climbing up while holding Dash (needs the Dash ability). Stamina is
## used per pixel climbed, so sprinting up a wall costs no more for the height.
@export var climb_sprint_speed := 156.0
@export var ledge_hop_speed := 230.0

@export_group("Combat")
@export var scratch_duration := 0.16
@export var scratch_cooldown := 0.28
@export var pogo_velocity := 300.0
@export var spin_duration := 0.4
@export var pounce_speed := 480.0
@export var pounce_bounce := 320.0
@export var pounce_land_recovery := 0.15
## Pounce Slam's shockwave: how far along the ground either side of the cat's
## middle it reaches (about 2 tiles past its body), and its damage and push.
@export var slam_reach := 42.0
@export var slam_damage := 1
@export var slam_push := 260.0
@export var dash_attack_speed := 420.0
@export var dash_attack_duration := 0.25

@export_group("Damage")
@export var hurt_knockback := Vector2(160.0, -180.0)
@export var hurt_stun := 0.25
@export var invulnerable_time := 1.0
@export var hazard_respawn_delay := 0.35
## After a hazard the cat goes back to the last ground it stood on, but only
## to a spot with ground at least this far out on both sides of its centre,
## so it isn't put back on the lip of a ledge and doesn't fall straight off.
## (Its body is 20 px wide, so 16 leaves 6 px of ground beyond each side.)
@export var safe_ground_margin := 16.0
@export var death_respawn_delay := 1.2
## How long the cat's hits stun the enemies they stun, as a share of each
## enemy's own stun time (1 = 100%; an upgrade could raise it).
@export_range(0.0, 10.0, 0.05) var stun_length := 1.0

@export_group("Ladders")
## Climbing speed on ladders. Ladders never use stamina.
@export var ladder_speed := 100.0

@export_group("Roofs")
## Slopes steeper than this can't be stood on: the cat slides down them
## (it can still jump while sliding). The rooftop slopes are 45 degrees.
@export var max_floor_degrees := 40.0
## How hard a jump off a slope pushes away from it.
@export var slope_jump_push := 150.0
## Wind pushes the cat less while it's on the ground.
@export var wind_ground_factor := 0.6

@export_group("Updrafts")
## Upward speed a steam updraft carries the cat to, and how quickly.
@export var updraft_speed := 170.0
@export var updraft_accel := 1100.0

@export_group("Cobwebs")
## Running and falling speed are multiplied by this while caught in a cobweb.
@export var web_slow := 0.4
## Running speed is multiplied by this while drowsy (a fungus_rot's spores).
@export var drowsy_slow := 0.6

var state := State.NORMAL
var facing := 1
var scratch_dir := ScratchDir.SIDE
## Where the cat returns after death (set by the room or a checkpoint).
var spawn_position := Vector2.ZERO

var _gravity := 0.0
var _jump_velocity := 0.0
var _double_jump_velocity := 0.0
var _wall_jump_velocity := 0.0

var _coyote_timer := 0.0
var _drop_from_peak := 0.0
var _jump_buffer_timer := 0.0
var _air_jumps_used := 0
var _input_lock_timer := 0.0
## Hopping out of a floor opening onto the floor beside it (hop_onto): the x
## to land at and the floor's top. NAN when not hopping.
var _hop_x := NAN
var _hop_floor := 0.0
## Only normal and double jumps get shorter when jump is released early;
## wall jumps and bounces always get their full height.
var _jump_cuttable := false
var _ledge_timer := 0.0
var _ledge_dir := 0
var _wall_dir := 0
var _sprinting := false
var _drop_through_timer := 0.0
var _scratch_timer := 0.0
var _scratch_cooldown_timer := 0.0
var _state_timer := 0.0
var _invulnerable_timer := 0.0
var _hazard_pending := false
var _safe_ground_timer := 0.0
var _last_safe_position := Vector2.ZERO
## Cobwebs the cat is touching (see Cobweb).
var _webs: Array[Node] = []
var _traps: Array = []
var _riders: Array = []
var _pins: Array = []
var _tug_kind := &"trap"
## Each hand riding the cat slows it to this share of its speed.
const RIDER_SLOW := 0.75
## How long a damage tick (a rot puddle's sting) shows, and how long an
## aborted jump (trying to jump out of a trap) plays.
const STING_FLASH_TIME := 0.15
const TRAP_TUG_TIME := 0.18
var _sting_flash_timer := 0.0
var _trap_tug_timer := 0.0
## Steam updrafts the cat is in (see Updraft).
var _updrafts: Array[Node] = []
## Ladders the cat is touching (see Ladder), and a moment after jumping or
## stepping off one when it can't grab another.
var _ladders: Array[Node] = []
var _ladder_lock_timer := 0.0
## Wind zones the cat is in (see WindZone).
var _winds: Array[Node] = []
## The slope the cat is sliding down (its surface normal), or zero.
var _slope_normal := Vector2.ZERO

@onready var hurtbox: Hurtbox = $Hurtbox
@onready var scratch_shape: RectangleShape2D = $ScratchHitbox/CollisionShape2D.shape
@onready var scratch_hitbox: Hitbox = $ScratchHitbox
@onready var spin_hitbox: Hitbox = $SpinHitbox
@onready var pounce_hitbox: Hitbox = $PounceHitbox
@onready var dash_attack_hitbox: Hitbox = $DashAttackHitbox
@onready var camera: LookCamera = $Camera2D


## Story players use the autoload and shared bindings. Duels supply one set per cat.
var stats := GameState
var input_actions := {}
var fixed_coat := -1


func _action(id: StringName) -> StringName:
	return input_actions.get(id, id)


func _ready() -> void:
	add_to_group(&"player")
	floor_max_angle = deg_to_rad(max_floor_degrees)
	_recalculate_jump_physics()
	hurtbox.hit_received.connect(_on_hit_received)
	scratch_hitbox.hit_landed.connect(_on_scratch_landed)
	pounce_hitbox.hit_landed.connect(_on_pounce_landed)
	_make_slam_hitbox()
	spin_hitbox.move = &"spin"
	pounce_hitbox.move = &"pounce"
	dash_attack_hitbox.move = &"dash_attack"
	slam_hitbox.move = &"slam"
	spawn_position = global_position
	_last_safe_position = global_position


func _recalculate_jump_physics() -> void:
	_gravity = 2.0 * jump_height / (jump_time_to_apex * jump_time_to_apex)
	_jump_velocity = -2.0 * jump_height / jump_time_to_apex
	_double_jump_velocity = -sqrt(2.0 * _gravity * double_jump_height)
	_wall_jump_velocity = -sqrt(2.0 * _gravity * wall_jump_height)


## Places the cat at a spawn point (room entry, checkpoint) and makes it the
## respawn position.
func place_at(spawn: Vector2) -> void:
	if state == State.REST:
		_change_state(State.NORMAL)  # taken out of bed
	global_position = spawn
	_drop_from_peak = 0.0
	spawn_position = spawn
	_last_safe_position = spawn
	velocity = Vector2.ZERO
	camera.snap()


## Coming into a room through a portal: at `pos`, moving at `vel` (carried
## over from the room it left), the camera jumping there. For `hold` seconds
## it keeps that sideways speed whatever's pressed (hopping up through a
## floor onto the ledge beside it).
func enter_at(pos: Vector2, vel: Vector2, hold := 0.0) -> void:
	global_position = pos
	_drop_from_peak = 0.0
	velocity = vel
	_last_safe_position = pos
	_input_lock_timer = maxf(_input_lock_timer, hold)
	camera.snap()


## Carries the cat, just come up through a floor opening, onto the floor
## beside it: straight up until its feet clear the floor's top (`floor_y`),
## then across to `x`, with the controls held off until it lands (or a
## second passes).
func hop_onto(x: float, floor_y: float) -> void:
	_hop_x = x
	_hop_floor = floor_y
	_input_lock_timer = maxf(_input_lock_timer, 1.0)


func is_hopping() -> bool:
	return not is_nan(_hop_x)


## The upward speed that rises `height` px (negative: up).
func jump_velocity_for(height: float) -> float:
	return -sqrt(2.0 * _gravity * height)


func set_camera_limits(bounds: Rect2) -> void:
	camera.set_room(bounds)


func is_invulnerable() -> bool:
	return _invulnerable_timer > 0.0 or _wake_timer > 0.0


## Flickering, since a hit (just out of bed, it can't be hurt either, but
## doesn't flicker).
func is_flickering() -> bool:
	return _invulnerable_timer > 0.0


## Dead, or asleep in a cat bed: nothing goes after it, or can hurt it.
func is_out_of_play() -> bool:
	return state == State.DEAD or state == State.REST


## Standing still on the ground, up to nothing (a HealingBeam heals it).
func is_still() -> bool:
	return state == State.NORMAL and is_on_floor() and absf(velocity.x) < 5.0 and not is_scratching() \
			and not is_hopping() and not is_pinned() and not is_trapped()


func is_scratching() -> bool:
	return _scratch_timer > 0.0


func is_sprinting() -> bool:
	return _sprinting


## Called by a Cobweb when the cat touches it, and when it lets go.
func enter_web(web: Node) -> void:
	if web not in _webs:
		_webs.append(web)
	# Webs grab at once: no carrying full speed into them.
	var run := (sprint_speed if _sprinting else run_speed) * web_slow
	velocity.x = clampf(velocity.x, -run, run)
	velocity.y = minf(velocity.y, max_fall_speed * web_slow)


func exit_web(web: Node) -> void:
	_webs.erase(web)


func is_in_web() -> bool:
	return not _webs.is_empty()


## Called by a trap (grub_rot's death puddle) the cat is in, and when it
## gets out. While in one it can't jump (walking out is the only way).
func enter_trap(trap: Node) -> void:
	if trap not in _traps:
		_traps.append(trap)


func exit_trap(trap: Node) -> void:
	_traps.erase(trap)


func is_trapped() -> bool:
	_traps = _traps.filter(func(t: Node) -> bool: return is_instance_valid(t))
	return not _traps.is_empty()


## A damage tick that doesn't knock the cat back (standing in a rot
## puddle): `amount` hearts, a quick flash, and `immunity` seconds of
## invulnerability after. It doesn't land while the cat is invulnerable
## (false then).
func sting(amount: float, immunity := 0.0) -> bool:
	if is_out_of_play() or is_invulnerable():
		return false
	_sting_flash_timer = STING_FLASH_TIME
	_invulnerable_timer = maxf(_invulnerable_timer, immunity)
	if stats.damage(amount):
		_holder = null
		_die()
	return true


## 0-1 through a damage tick's flash (0: none).
func sting_flash() -> float:
	return _sting_flash_timer / STING_FLASH_TIME


## 0-1 through an aborted jump (0: none).
func trap_tug() -> float:
	return _trap_tug_timer / TRAP_TUG_TIME


## What the cat just tried and couldn't do (for its aborted-move flash):
## "trap" (jumping out of a trap), "jump" (a double jump) or "climb"
## (climbing up a wall) with its stamina locked out.
func tug_kind() -> StringName:
	return _tug_kind


func _tug(kind: StringName) -> void:
	_tug_kind = kind
	_trap_tug_timer = TRAP_TUG_TIME


## A move that needs stamina, while stamina's locked out (crow_plague's
## cloud): it doesn't happen, and the cat flashes and starts it anyway.
func _stamina_locked(kind: StringName) -> bool:
	if not stats.is_stamina_locked():
		return false
	if _trap_tug_timer <= 0.0:
		_tug(kind)
	return true


## Hands riding on the cat's back (hand_flesh): each slows it by a quarter.
func add_rider(rider: Node) -> void:
	if rider not in _riders:
		_riders.append(rider)


func remove_rider(rider: Node) -> void:
	_riders.erase(rider)


## A jump or an up-scratch shakes the first hand on its back (each needs
## its own).
func _shake_rider() -> void:
	if rider_count() > 0:
		var rider: Node = _riders[0]
		if rider is BestiaryEnemy and rider.ai and rider.ai.has_method(&"shake"):
			rider.ai.shake()


func rider_count() -> int:
	_riders = _riders.filter(func(r: Node) -> bool: return is_instance_valid(r))
	return _riders.size()


## Pinned in place (hand_grave has its leg): it can't move across, but can
## still scratch and jump (which frees it).
func pin(holder: Node) -> void:
	if holder not in _pins:
		_pins.append(holder)


func unpin(holder: Node) -> void:
	_pins.erase(holder)


func is_pinned() -> bool:
	_pins = _pins.filter(func(p: Node) -> bool: return is_instance_valid(p))
	return not _pins.is_empty()


## Called by an Updraft when the cat enters and leaves its column.
func enter_updraft(updraft: Node) -> void:
	if updraft not in _updrafts:
		_updrafts.append(updraft)


func exit_updraft(updraft: Node) -> void:
	_updrafts.erase(updraft)


func is_in_updraft() -> bool:
	return not _updrafts.is_empty()


## Launched straight up by a Bouncer or a FountainJet: like a jump that
## can't be cut short, and it gives back the double jump.
func bounce(speed: float) -> void:
	if state in [State.DEAD, State.HURT, State.REST]:
		return
	if state != State.NORMAL:
		_change_state(State.NORMAL)
	velocity.y = -speed
	_jump_cuttable = false
	_air_jumps_used = 0
	_coyote_timer = 0.0


## Called by a WindZone when the cat enters and leaves it.
func enter_wind(zone: Node) -> void:
	if zone not in _winds:
		_winds.append(zone)


func exit_wind(zone: Node) -> void:
	_winds.erase(zone)


## The wind's push on the cat right now (+ right, - left), in pixels per second.
func wind_push() -> float:
	var push := 0.0
	for zone: Node in _winds:
		push += (zone as WindZone).push()
	return push * (wind_ground_factor if is_on_floor() else 1.0)


## Whether the cat is on the ground pushing into a wall (or a bale) it isn't
## moving. Its speed flickers while it does (it speeds up, then stops against
## the wall, every other frame), so the sprite asks this instead of reading
## the speed.
func is_pushing_wall() -> bool:
	if state != State.NORMAL or not is_on_floor():
		return false
	var x := _input_x()
	if x == 0.0:
		return false
	var hit := move_and_collide(Vector2(x, 0.0), true)
	return hit != null and absf(hit.get_normal().y) < 0.3


func is_sliding() -> bool:
	return _slope_normal != Vector2.ZERO


## Called by a Ladder when the cat touches it, and when it lets go.
func enter_ladder(ladder: Node) -> void:
	if ladder not in _ladders:
		_ladders.append(ladder)


func exit_ladder(ladder: Node) -> void:
	_ladders.erase(ladder)


# --- Main loop ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	if Input.is_action_just_pressed(_action(&"jump")):
		_jump_buffer_timer = jump_buffer_time
	if is_trapped():
		if _jump_buffer_timer > 0.0 and Input.is_action_just_pressed(_action(&"jump")):
			_tug(&"trap")  # tries, and can't: an aborted jump
		_jump_buffer_timer = 0.0  # stuck in a trap (grub_rot's death puddle): no jumping out

	match state:
		State.NORMAL:
			_state_normal(delta)
		State.WALL_SLIDE, State.WALL_CLIMB:
			_state_wall(delta)
		State.SPIN:
			_state_spin(delta)
		State.POUNCE:
			_state_pounce()
		State.POUNCE_LAND:
			_state_pounce_land(delta)
		State.DASH_ATTACK:
			_state_dash_attack()
		State.HURT:
			_state_hurt(delta)
		State.DEAD:
			_state_dead()
		State.LADDER:
			_state_ladder(delta)
		State.HELD:
			_state_held()
		State.REST:
			_state_rest()

	# Accumulate actual vertical travel. Rising past the peak starts a new one.
	var start_y := global_position.y
	var airborne := not is_on_floor()
	if not airborne or state in [State.LADDER, State.HELD, State.REST, State.DEAD]:
		_drop_from_peak = 0.0
	move_and_slide()
	_drop_from_peak = maxf(0.0, _drop_from_peak + (global_position.y - start_y))
	if airborne and is_on_floor() and _drop_from_peak > 0.0:
		landed.emit(_drop_from_peak)
	_find_slope()
	_hazard_while_unhurtable()
	_track_safe_ground(delta)
	_regen_stamina(delta)


## Still can't be hurt after a hit, and touching a hazard: back to safe
## ground all the same (no heart lost), so hazards can't be crossed by taking
## a hit and walking on through them.
func _hazard_while_unhurtable() -> void:
	if not hurtbox.invulnerable or state == State.HURT or is_out_of_play():
		return
	if not _touches_hazard(global_position, 0.0):
		return
	_cancel_scratch()
	_sprinting = false
	_change_state(State.HURT)
	_hazard_pending = true
	_state_timer = hazard_respawn_delay
	velocity = Vector2.ZERO


func _tick_timers(delta: float) -> void:
	_tick_poison(delta)
	_drowsy_time = maxf(_drowsy_time - delta, 0.0)
	if _curse_time > 0.0:
		_curse_time = maxf(_curse_time - delta, 0.0)
	_sting_flash_timer = maxf(_sting_flash_timer - delta, 0.0)
	_trap_tug_timer = maxf(_trap_tug_timer - delta, 0.0)
	_coyote_timer -= delta
	_jump_buffer_timer -= delta
	_input_lock_timer -= delta
	_ladder_lock_timer -= delta
	_ledge_timer -= delta
	_scratch_cooldown_timer -= delta
	_state_timer -= delta
	_invulnerable_timer -= delta
	_wake_timer -= delta
	hurtbox.invulnerable = is_invulnerable() or is_out_of_play() or state == State.HELD
	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			_set_one_way(true)
	if _slam_timer > 0.0:
		_slam_timer -= delta
		if _slam_timer <= 0.0:
			slam_hitbox.deactivate()
	if _scratch_timer > 0.0:
		_scratch_timer -= delta
		_position_scratch_hitbox()
		if _scratch_timer <= 0.0:
			scratch_hitbox.deactivate()


# --- States ------------------------------------------------------------------

func _state_normal(delta: float) -> void:
	var x := _input_x()
	var grounded := is_on_floor()

	if grounded:
		_coyote_timer = coyote_time
		_air_jumps_used = 0
		_sprinting = stats.has_ability(GameState.DASH) and Input.is_action_pressed(_action(&"dash")) and x != 0.0

	_apply_horizontal(delta, x, grounded, 1.0)
	if _ledge_timer > 0.0:
		velocity.x = _ledge_dir * 100.0  # Keep pushing onto the ledge after a climb.
	_apply_gravity(delta)

	# Drop through one-way platforms with down + jump.
	if grounded and _jump_buffer_timer > 0.0 and _input_y() > 0.0 and _standing_on_one_way_only():
		_jump_buffer_timer = 0.0
		_set_one_way(false)
		_drop_through_timer = 0.2  # (longer, and it falls past a shelf four tiles down)
		position.y += 1.0

	_wall_dir = 0 if grounded else _get_wall_dir()

	if is_sliding() and not grounded:
		_air_jumps_used = 0  # Sliding counts as touching the roof.
		if _jump_buffer_timer > 0.0:
			# Leap off the slope, pushed away from it.
			_jump(_jump_velocity)
			velocity.x = _slope_normal.x * slope_jump_push / absf(_slope_normal.x) if _slope_normal.x != 0.0 else 0.0
			_input_lock_timer = 0.12

	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			_jump(_jump_velocity)
		elif _wall_dir != 0 and stats.has_ability(GameState.WALL_JUMP):
			_wall_jump(_wall_dir)
		elif stats.has_ability(GameState.DOUBLE_JUMP) and _air_jumps_used < 1 \
				and not _stamina_locked(&"jump") and stats.try_spend_stamina(GameState.DOUBLE_JUMP_STAMINA):
			_air_jumps_used += 1
			_jump(_double_jump_velocity)

	if Input.is_action_just_released(_action(&"jump")) and velocity.y < 0.0 and _jump_cuttable:
		velocity.y *= jump_cut_multiplier
		_jump_cuttable = false

	# Grab a ladder by pressing up while touching it (or down, in the air).
	var y_input := _input_y_cursed()
	if not _ladders.is_empty() and _ladder_lock_timer <= 0.0 \
			and (y_input < 0.0 or (y_input > 0.0 and not grounded)):
		_change_state(State.LADDER)
		velocity = Vector2.ZERO
		return

	# Grab a wall when pressing into it in the air.
	if _wall_dir != 0 and x == float(_wall_dir) and _input_lock_timer <= 0.0:
		if stats.has_ability(GameState.WALL_CLIMB):
			_enter_wall_state(State.WALL_CLIMB)
			return
		if stats.has_ability(GameState.WALL_JUMP) and velocity.y > 0.0:
			_enter_wall_state(State.WALL_SLIDE)
			return

	_handle_attack_input()


## On a ladder: up and down at ladder_speed, free of stamina. Jump to leap
## off, or step off sideways; climbing down onto the floor lets go too.
func _state_ladder(delta: float) -> void:
	var ladder := _ladders[0] as Node2D if not _ladders.is_empty() else null
	if ladder == null:
		_change_state(State.NORMAL)
		return
	var x := _input_x()
	var y := _input_y_cursed()
	_air_jumps_used = 0
	if _jump_buffer_timer > 0.0:
		_ladder_lock_timer = 0.3
		_change_state(State.NORMAL)
		_jump(_jump_velocity)
		velocity.x = x * run_speed
		return
	if x != 0.0 and y == 0.0:
		_ladder_lock_timer = 0.25
		_change_state(State.NORMAL)
		velocity.x = x * run_speed * 0.5
		return
	if x != 0.0:
		_set_facing(int(x))
	# Keep centred on the ladder.
	velocity.x = (ladder.global_position.x - global_position.x) / delta * 0.5
	velocity.y = y * ladder_speed
	# The feet stop at the top of the ladder (of a stack of ladders, the highest).
	var top := INF
	for l: Node in _ladders:
		top = minf(top, (l as Ladder).top_y())
	if velocity.y < 0.0:
		velocity.y = maxf(velocity.y, (top - global_position.y) / delta)
	if y > 0.0 and is_on_floor():
		_change_state(State.NORMAL)


func _state_wall(delta: float) -> void:
	var x := _input_x()
	var y := _input_y_cursed()
	_wall_dir = _get_wall_dir()
	if _wall_dir == 0 or is_on_floor():
		_change_state(State.NORMAL)
		return
	_set_facing(_wall_dir)
	_air_jumps_used = 0

	if _jump_buffer_timer > 0.0:
		_wall_jump(_wall_dir)
		return
	if x == float(-_wall_dir):
		_change_state(State.NORMAL)  # Let go by pushing away.
		return

	velocity.x = _wall_dir * 20.0  # Keep pressed against the wall.
	if state == State.WALL_CLIMB:
		# Clinging holds indefinitely and moving down is free; climbing up
		# uses stamina and slows to a stop as it runs out. Pulling up over a
		# ledge at the top is always free.
		if y < 0.0 and not _wall_at_head(_wall_dir):
			_ledge_hop(_wall_dir)
			return
		var speed := climb_speed
		var climb := y
		if y < 0.0 and _stamina_locked(&"climb"):
			climb = 0.0  # no stamina: clings, and can't climb
		elif y < 0.0:
			if stats.has_ability(GameState.DASH) and Input.is_action_pressed(_action(&"dash")):
				speed = climb_sprint_speed
			# CLIMB_STAMINA_PER_SECOND is for climb_speed; scale it with the
			# speed so the cost per pixel climbed stays the same.
			var cost := GameState.CLIMB_STAMINA_PER_SECOND * delta * speed / climb_speed
			climb *= stats.drain_stamina(cost)
		velocity.y = climb * speed
	else:
		if x != float(_wall_dir):
			_change_state(State.NORMAL)  # Sliding needs the stick held toward the wall.
			return
		velocity.y = minf(velocity.y + _gravity * delta, wall_slide_speed)


## How far through a Spin the cat is, 0 to 1.
func spin_progress() -> float:
	return clampf(1.0 - _state_timer / spin_duration, 0.0, 1.0)


func _state_spin(delta: float) -> void:
	_apply_horizontal(delta, _input_x(), is_on_floor(), 0.5)
	_apply_gravity(delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y, 30.0)  # Hang in the air a little while spinning.
	if _state_timer <= 0.0:
		_change_state(State.NORMAL)


func _state_pounce() -> void:
	# A little forward; straight down once it's gone through a floor, so it
	# drops through the hole it's made and whatever's under it.
	velocity = Vector2(0.0 if _slamming_through else facing * 90.0, pounce_speed)
	_through_frames -= 1
	if not is_on_floor():
		return
	if _smash_floor():
		_through_frames = THROUGH_FRAMES
	if _through_frames > 0:
		return  # on down, through a cracked floor it's just smashed
	_change_state(State.POUNCE_LAND)
	_state_timer = pounce_land_recovery
	if stats.has_ability(GameState.POUNCE_SLAM):
		_slam()


## The cracked floors right under the cat's feet: a Pounce Slam smashes them
## (true: it's going on through); a plain Pounce only shakes them.
func _smash_floor() -> bool:
	var slam := stats.has_ability(GameState.POUNCE_SLAM)
	var feet := Rect2(global_position + Vector2(-9.0, -2.0), Vector2(18.0, 6.0))
	var smashed := false
	for node in get_tree().get_nodes_in_group(&"cracked_floors"):
		var crack := node as CrackedFloor
		if not crack.area().intersects(feet):
			continue
		if slam:
			crack.smash(global_position)
			smashed = true
			_slamming_through = true
		else:
			crack.shake()
	# Anything solid that any Pounce goes through (Breakable: tea chests).
	for node in get_tree().get_nodes_in_group(&"pounce_breaks"):
		if (node as Breakable).is_time() and (node as Breakable).area().intersects(feet):
			(node as Breakable).smash()
			smashed = true
			_slamming_through = true
	return smashed


const SLAM_TIME := 0.12
const SLAM_HEIGHT := 16.0
var slam_hitbox: Hitbox
var _slamming_through := false
## A smashed floor can still be underfoot for a step or so: the cat hasn't
## landed until it's had this many to start falling.
const THROUGH_FRAMES := 4
var _through_frames := 0
var _slam_shape: RectangleShape2D
var _slam_timer := 0.0


func _make_slam_hitbox() -> void:
	slam_hitbox = Hitbox.new()
	slam_hitbox.name = "SlamHitbox"
	slam_hitbox.collision_layer = 0
	slam_hitbox.collision_mask = 32
	slam_hitbox.active = false
	_slam_shape = RectangleShape2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = _slam_shape
	slam_hitbox.add_child(shape)
	add_child(slam_hitbox)


## The shockwave: along the ground either side, as far as the walls.
func _slam() -> void:
	var left := _slam_way(-1)
	var right := _slam_way(1)
	_slam_shape.size = Vector2(left + right, SLAM_HEIGHT)
	slam_hitbox.position = Vector2((right - left) / 2.0, -SLAM_HEIGHT / 2.0)
	slam_hitbox.damage = slam_damage
	slam_hitbox.knockback_force = slam_push
	slam_hitbox.activate()
	_slam_timer = SLAM_TIME
	slammed.emit()


func _slam_way(dir: int) -> float:
	var from := global_position + Vector2(0.0, -6.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * slam_reach, 0.0), SOLID_MASK, [get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return absf((hit.position as Vector2).x - from.x) if not hit.is_empty() else slam_reach


func _state_pounce_land(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
	_apply_gravity(delta)
	if _state_timer <= 0.0:
		_change_state(State.NORMAL)


func _state_dash_attack() -> void:
	velocity = Vector2(facing * dash_attack_speed, 0.0)
	if _state_timer <= 0.0 or is_on_wall():
		velocity.x = facing * sprint_speed
		_change_state(State.NORMAL)


func _state_hurt(delta: float) -> void:
	if _hazard_pending:
		velocity = Vector2.ZERO
		if _state_timer <= 0.0:
			_hazard_pending = false
			global_position = _last_safe_position
			_drop_from_peak = 0.0
			camera.snap()
			_change_state(State.NORMAL)
		return
	velocity.x = move_toward(velocity.x, 0.0, air_decel * delta)
	_apply_gravity(delta)
	if _state_timer <= 0.0:
		_change_state(State.NORMAL)


func _state_dead() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_respawn()


func _change_state(new_state: State) -> void:
	if state == new_state:
		return
	match state:
		State.SPIN:
			spin_hitbox.deactivate()
		State.POUNCE:
			pounce_hitbox.deactivate()
			_slamming_through = false
		State.DASH_ATTACK:
			dash_attack_hitbox.deactivate()
	state = new_state
	state_entered.emit(new_state)


func _enter_wall_state(wall_state: State) -> void:
	_change_state(wall_state)
	_sprinting = false
	velocity = Vector2.ZERO


# --- Movement helpers --------------------------------------------------------

## Left / right, swapped while cursed (shade_void): every left / right input
## (walking, facing, dashing, wall jumps) comes through here.
## Left / right as pushed: -1, 0 or 1 (a stick counts once it's past
## STICK_DEAD_ZONE).
func _input_x() -> float:
	var x := stick_x()
	x = 0.0 if absf(x) < STICK_DEAD_ZONE else signf(x)
	return -x if _curse_time > 0.0 else x


## How far left / right is pushed, -1 to 1: a stick's (or the touch
## joystick's) deflection; keys and the D-pad are all the way.
func stick_x() -> float:
	return Input.get_action_raw_strength(_action(&"move_right")) - Input.get_action_raw_strength(_action(&"move_left"))


## The share of its speed the cat goes at for how far the stick's pushed:
## nothing at the dead zone, rising evenly to full at FULL_SPEED_AT (half
## way) and beyond. Keys and the D-pad: full.
func move_scale() -> float:
	return clampf((absf(stick_x()) - STICK_DEAD_ZONE) / (FULL_SPEED_AT - STICK_DEAD_ZONE), 0.0, 1.0)


## Up / down as pressed (dropping through platforms, pouncing).
func _input_y() -> float:
	var y := Input.get_axis(_action(&"move_up"), _action(&"move_down"))
	return 0.0 if absf(y) < 0.3 else signf(y)


func _hop_step() -> void:
	var landed := is_on_floor() and global_position.y <= _hop_floor + 1.0
	if landed or _input_lock_timer <= 0.0 or state == State.DEAD:
		_hop_x = NAN
		_input_lock_timer = 0.0
		return
	if global_position.y > _hop_floor - 1.0:
		velocity.x = 0.0  # still below the floor's top: straight up
	else:
		velocity.x = clampf((_hop_x - global_position.x) * 10.0, -run_speed, run_speed)


## Up / down for scratching and climbing: swapped too while under an ultra
## shade_void's curse.
func _input_y_cursed() -> float:
	var y := _input_y()
	return -y if _curse_time > 0.0 and _curse_vertical else y


func _apply_horizontal(delta: float, x: float, grounded: bool, control: float) -> void:
	if is_hopping():
		_hop_step()
		return
	if _input_lock_timer > 0.0:
		return
	var speed := sprint_speed if _sprinting else run_speed
	if x != 0.0:
		speed *= move_scale()
	if is_in_web():
		speed *= web_slow
	if is_drowsy():
		speed *= drowsy_slow
	speed *= pow(RIDER_SLOW, rider_count())
	if is_pinned():
		velocity.x = 0.0  # held by the leg
		return
	var accel: float
	if grounded:
		accel = ground_accel if x != 0.0 else ground_decel
	else:
		accel = air_accel if x != 0.0 else air_decel
	# Wind shifts the speed the cat settles at: standing still, it drifts.
	velocity.x = move_toward(velocity.x, x * speed + wind_push(), accel * control * delta)
	if is_in_web():
		velocity.x = clampf(velocity.x, -speed, speed)  # Webs grab at once.
	if x != 0.0 and not is_scratching():
		_set_facing(int(x))


func _apply_gravity(delta: float) -> void:
	if is_in_updraft():
		# Steam carries the cat up instead of gravity pulling it down.
		velocity.y = move_toward(velocity.y, -updraft_speed, updraft_accel * delta)
		return
	var g := _gravity if velocity.y < 0.0 else _gravity * fall_gravity_multiplier
	var max_fall := max_fall_speed * (web_slow if is_in_web() else 1.0)
	velocity.y = minf(velocity.y + g * delta, max_fall)


func _jump(jump_velocity: float) -> void:
	jumped.emit()
	_shake_rider()
	velocity.y = jump_velocity
	_jump_cuttable = true
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0


func _wall_jump(wall_dir: int) -> void:
	jumped.emit()
	_shake_rider()
	_change_state(State.NORMAL)
	velocity = Vector2(-wall_dir * wall_jump_push, _wall_jump_velocity)
	_input_lock_timer = wall_jump_input_lock
	_jump_cuttable = false
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_sprinting = false
	_set_facing(-wall_dir)


func _ledge_hop(wall_dir: int) -> void:
	_change_state(State.NORMAL)
	velocity = Vector2(wall_dir * 100.0, -ledge_hop_speed)
	_input_lock_timer = 0.15
	_ledge_timer = 0.25
	_ledge_dir = wall_dir
	_jump_cuttable = false


## Turns the cat to face -1 (left) or 1 (right): toward whoever it's
## talking to.
func face(dir: float) -> void:
	_set_facing(int(dir))
	_sprinting = false
	velocity.x = 0.0


func _set_facing(dir: int) -> void:
	if dir != 0:
		facing = dir


## -1 if a wall is touching the cat's left side, 1 for the right, 0 for none.
## The side a wall the cat could cling to is on (1 right, -1 left), or 0.
## Only upright walls count: not slopes, and not things in the
## "no_wall_grab" group (hay bales).
func _get_wall_dir() -> int:
	for dir: int in [1, -1]:
		var hit := move_and_collide(Vector2(dir * 2.0, 0.0), true)
		if hit and absf(hit.get_normal().y) < 0.3 \
				and not (hit.get_collider() as Node).is_in_group(&"no_wall_grab"):
			return dir
	return 0


## Notes a steep slope the cat is up against (too steep to stand on, so it
## slides), from this frame's collisions.
func _find_slope() -> void:
	_slope_normal = Vector2.ZERO
	if is_on_floor():
		return
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y < -0.3 and n.y > -0.95:
			_slope_normal = n
			return


## Whether there is still wall in front of the cat's head (false at a ledge top).
func _wall_at_head(dir: int) -> bool:
	var from := global_position + Vector2(0.0, -BODY_HEIGHT + 2.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * 14.0, 0.0), SOLID_MASK, [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Whether the cat stands on (collides with) one-way platforms and prop tops.
func _set_one_way(on: bool) -> void:
	set_collision_mask_value(ONE_WAY_LAYER, on)
	set_collision_mask_value(PROP_TOP_LAYER, on)


func _standing_on_one_way_only() -> bool:
	_set_one_way(false)
	var on_solid := test_move(global_transform, Vector2(0.0, 1.0))
	_set_one_way(true)
	return not on_solid


## Stamina only comes back while standing on the ground (never on a wall).
func _regen_stamina(delta: float) -> void:
	if is_on_floor() and state not in [State.WALL_SLIDE, State.WALL_CLIMB, State.DEAD]:
		stats.regen_stamina(delta)


func _track_safe_ground(delta: float) -> void:
	if state == State.NORMAL and is_on_floor() and _drop_through_timer <= 0.0 and not _on_unsafe_ground():
		_safe_ground_timer += delta
		if _safe_ground_timer > 0.15:
			var spot: Variant = _safe_spot_near()
			if spot != null and not _touches_hazard(spot):
				_last_safe_position = spot
	else:
		_safe_ground_timer = 0.0


## Whether the cat standing at `feet` would touch (or almost touch) a
## hazard: spikes and the like (Spikes), or an enemy whose touch works like
## them (a fungus_blood). Each one is in the "hazard_zones" group and gives
## its area with hazard_rect(). Such a spot is never taken as safe ground:
## the cat would land straight back in the hazard, or, walking on through
## spikes while it can't be hurt, carry its safe spot along with it.
## `margin` px of room all round (none: actually touching).
func _touches_hazard(feet: Vector2, margin := 2.0) -> bool:
	var me := Rect2(feet + Vector2(-10.0, -BODY_HEIGHT), Vector2(20.0, BODY_HEIGHT)).grow(margin)
	for zone in get_tree().get_nodes_in_group(&"hazard_zones"):
		var r: Rect2 = zone.hazard_rect()
		if r.has_area() and me.intersects(r):
			return true
	return false


## The nearest spot to the cat (within safe_ground_margin, along the ground
## it's on) that's well back from any edge, or null if there isn't one. Near
## an edge this is a little way back from it.
func _safe_spot_near() -> Variant:
	var step := 4.0
	for i in int(safe_ground_margin / step) * 2 + 1:
		var shift := ceilf(i / 2.0) * step * (1.0 if i % 2 == 1 else -1.0)
		var spot := global_position + Vector2(shift, 0.0)
		if _well_supported(spot) and (shift == 0.0 or _fits_at(spot)):
			return spot
	return null


## Whether there's ground under `feet` and safe_ground_margin out on both
## sides. (Short rays down past the feet: unlike point queries they find
## one-way platforms. A ray that starts inside a wall counts as ground: that
## side has no edge to fall off.)
func _well_supported(feet: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	for dx: float in [-safe_ground_margin, 0.0, safe_ground_margin]:
		var at := feet + Vector2(dx, 0.0)
		var query := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -4.0), at + Vector2(0.0, 4.0), collision_mask, [get_rid()])
		query.hit_from_inside = true
		if space.intersect_ray(query).is_empty():
			return false
	return true


## Whether the cat's body would fit standing with its feet at `feet`.
func _fits_at(feet: Vector2) -> bool:
	var body := $CollisionShape2D as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body.shape
	query.transform = Transform2D(0.0, feet + body.position - Vector2(0.0, 1.0))
	query.collision_mask = SOLID_MASK
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## Standing on something that isn't a safe place to come back to after a
## hazard (a raft bobbing on water), or anywhere a pool of water can fill
## (a drained pool's floor), so it isn't remembered as safe ground.
func _on_unsafe_ground() -> bool:
	for pool: Node in get_tree().get_nodes_in_group(&"water"):
		if (pool as Water).area().has_point(global_position + Vector2(0.0, -2.0)):
			return true
	# What's right under the feet (slide collisions aren't reported every
	# frame while riding a moving platform, so probe for it).
	var below := move_and_collide(Vector2(0.0, 2.0), true)
	if below and (below.get_collider() as Node).is_in_group(&"unsafe_ground"):
		return true
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as Node
		if hit.get_normal().y < -0.5 and body and body.is_in_group(&"unsafe_ground"):
			return true
	return false


# --- Attacks -----------------------------------------------------------------

func _handle_attack_input() -> void:
	if Input.is_action_just_pressed(_action(&"special")):
		_try_special()
	elif Input.is_action_just_pressed(_action(&"attack")) and _scratch_cooldown_timer <= 0.0:
		_start_scratch()


func _start_scratch() -> void:
	var y := _input_y_cursed()
	if y < 0.0:
		scratch_dir = ScratchDir.UP
	elif y > 0.0 and not is_on_floor():
		scratch_dir = ScratchDir.DOWN
	else:
		scratch_dir = ScratchDir.SIDE
	scratch_hitbox.move = {ScratchDir.SIDE: &"scratch", ScratchDir.UP: &"scratch_up", ScratchDir.DOWN: &"scratch_down"}[scratch_dir]
	_size_scratch()
	_scratch_timer = scratch_duration
	_scratch_cooldown_timer = scratch_cooldown
	_position_scratch_hitbox()
	scratch_hitbox.activate()
	scratch_started.emit(scratch_dir)
	if scratch_dir == ScratchDir.UP:
		_shake_rider()


## Measure from the body centre (nine pixels above the feet). Keep the
## inner edge and transverse width fixed, even with multiple bonuses.
const SCRATCH_ORIGIN := Vector2(0, -9)
const SIDE_REACH := 68.0
const VERTICAL_REACH := 45.0
const OVERHEAD_WIDTH := 42.0  # 1.5 times the 28 px idle silhouette.


func _size_scratch() -> void:
	if scratch_dir == ScratchDir.DOWN:
		# Pogo spacing must stay predictable across equipment changes.
		scratch_shape.size = Vector2(24, VERTICAL_REACH - 8)
		return
	var factor := stats.scratch_range_multiplier()
	if scratch_dir == ScratchDir.SIDE:
		scratch_shape.size = Vector2(maxf(1, roundf(SIDE_REACH * factor) - 10), 22)
	else:
		scratch_shape.size = Vector2(OVERHEAD_WIDTH, maxf(1, roundf(VERTICAL_REACH * factor) - 8))


func _position_scratch_hitbox() -> void:
	if scratch_dir == ScratchDir.SIDE:
		scratch_hitbox.position = SCRATCH_ORIGIN + Vector2(facing * (10 + scratch_shape.size.x / 2), 0)
	else:
		var axis := Vector2.UP if scratch_dir == ScratchDir.UP else Vector2.DOWN
		scratch_hitbox.position = SCRATCH_ORIGIN + axis * (8 + scratch_shape.size.y / 2)


func _cancel_scratch() -> void:
	_scratch_timer = 0.0
	scratch_hitbox.deactivate()


func _try_special() -> void:
	var dashing := _sprinting and absf(velocity.x) > run_speed + 1.0
	var pouncing := not is_on_floor() and _input_y() > 0.0
	if not stats.try_spend_energy(GameState.SPECIAL_COST):
		return
	_cancel_scratch()
	if dashing:
		# Dash attack: a fast, high-damage lunge out of a sprint.
		_change_state(State.DASH_ATTACK)
		_state_timer = dash_attack_duration
		dash_attack_hitbox.position.x = facing * 18.0
		dash_attack_hitbox.activate()
	elif pouncing:
		# Pounce: dive straight down; bounces off whatever it hits.
		_change_state(State.POUNCE)
		pounce_hitbox.activate()
	else:
		# Spin: hits everything in a circle around the cat.
		_change_state(State.SPIN)
		_state_timer = spin_duration
		spin_hitbox.activate()


func _on_scratch_landed(_target: Node) -> void:
	if scratch_dir == ScratchDir.DOWN and state == State.NORMAL:
		velocity.y = -pogo_velocity  # Pogo bounce off enemies and blocks.
		_air_jumps_used = 0
		_jump_cuttable = false


func _on_pounce_landed(target: Node) -> void:
	if state == State.POUNCE and target is Hurtbox:
		_change_state(State.NORMAL)
		velocity.y = -pounce_bounce
		_air_jumps_used = 0
		_jump_cuttable = false


# --- Damage ------------------------------------------------------------------

func _on_hit_received(hitbox: Hitbox) -> void:
	if state == State.DEAD:
		return
	# Block any other hits arriving this same physics frame (overlapping spike
	# tiles, two enemies at once) before the timer takes over next frame.
	hurtbox.invulnerable = true
	_cancel_scratch()
	_sprinting = false
	if stats.damage(hitbox.cat_damage()):
		_die()
		return
	_invulnerable_timer = invulnerable_time
	_change_state(State.HURT)
	if hitbox.is_hazard:
		_hazard_pending = true
		_state_timer = hazard_respawn_delay
		velocity = Vector2.ZERO
	else:
		var away := signf(global_position.x - hitbox.global_position.x)
		if away == 0.0:
			away = -facing
		velocity = Vector2(away * hurt_knockback.x, hurt_knockback.y)
		_state_timer = hurt_stun


# --- Held (engulfed by a cube_gel) ----------------------------------------------

var _holder: Node2D
var _hold_offset := Vector2.ZERO
# Poison: damage still to come, and when the next tick lands.
var _poison_ticks := 0
var _poison_every := 0.0
var _poison_amount := 0.0
var _poison_timer := 0.0
var _curse_time := 0.0
var _curse_vertical := false
var _drowsy_time := 0.0


## Something has swallowed the cat: it can't move and stays at `holder`'s
## position plus `offset` until released (other hits can't reach it). The
## holder does the damage (hold_damage) and lets go (release_hold).
func hold(holder: Node2D, offset := Vector2.ZERO) -> void:
	if is_out_of_play():
		return
	_cancel_scratch()
	_sprinting = false
	_hazard_pending = false
	_change_state(State.HELD)
	_holder = holder
	_hold_offset = offset
	velocity = Vector2.ZERO


func is_held() -> bool:
	return state == State.HELD


## Where the cat sits relative to its holder, e.g. to drag it in.
func set_hold_offset(offset: Vector2) -> void:
	_hold_offset = offset


func hold_offset() -> Vector2:
	return _hold_offset


## Lets the cat go with a push (`launch` is its new velocity), then the usual
## invulnerability so it isn't grabbed straight back.
func release_hold(launch := Vector2(0.0, -300.0)) -> void:
	if state != State.HELD:
		return
	_holder = null
	_change_state(State.NORMAL)
	velocity = launch
	_invulnerable_timer = invulnerable_time


## Damage while held: no knockback or stun, but a flicker, and death if it
## was the last of the cat's hearts.
func hold_damage(amount: float) -> void:
	if state == State.DEAD:
		return
	if stats.damage(amount):
		_holder = null
		_die()
		return
	_invulnerable_timer = maxf(_invulnerable_timer, 0.2)  # a flicker


func _state_held() -> void:
	velocity = Vector2.ZERO
	if not is_instance_valid(_holder) or _holder.is_queued_for_deletion():
		release_hold()
		return
	global_position = _holder.global_position + _hold_offset


## Poisoned (a spider_venom's bite): `amount` hearts every `every` seconds,
## `ticks` times. The ticks ignore invulnerability and don't knock the cat
## back. Poisoned again before it wears off, it starts over (no stacking).
func poison(ticks: int, every: float, amount: float) -> void:
	if is_out_of_play():
		return
	_poison_ticks = ticks
	_poison_every = every
	_poison_amount = amount
	_poison_timer = every


func is_poisoned() -> bool:
	return _poison_ticks > 0


func cure_poison() -> void:
	_poison_ticks = 0


## Curses the cat (shade_void's bolt): left and right swap for `seconds`
## (and up and down for scratching and climbing too, if `vertical`). A cat
## already cursed shrugs it off: returns whether it took.
func curse(seconds: float, vertical := false) -> bool:
	if _curse_time > 0.0 or is_out_of_play():
		return false
	_curse_time = seconds
	_curse_vertical = vertical
	return true


## Drowsy (in a fungus_rot's spore cloud): 40% slower for `seconds`, or
## longer if it already was. The cloud keeps it topped up while the cat's
## inside, so it wears off just after the cat leaves.
func drowse(seconds: float) -> void:
	if not is_out_of_play():
		_drowsy_time = maxf(_drowsy_time, seconds)


func is_drowsy() -> bool:
	return _drowsy_time > 0.0


func is_cursed() -> bool:
	return _curse_time > 0.0


func cure_curse() -> void:
	_curse_time = 0.0


func _tick_poison(delta: float) -> void:
	if _poison_ticks <= 0:
		return
	if state == State.DEAD:
		_poison_ticks = 0
		return
	_poison_timer -= delta
	if _poison_timer > 0.0:
		return
	_poison_ticks -= 1
	_poison_timer = _poison_every
	if stats.damage(_poison_amount):
		_poison_ticks = 0
		_holder = null
		_die()


# --- Resting in a cat bed (CatBed) --------------------------------------------

## How long the cat takes to get into the middle of the bed, and to curl up
## (CatVisual's curl animation).
const BED_STEP_TIME := 0.15
const CURL_TIME := 0.5
## Just out of bed, how long nothing can hurt it.
const WAKE_GRACE := 1.0
var _wake_timer := 0.0
var _bed_from := 0.0
var _bed_x := 0.0
var _bed_time := 0.0
var _doze := 0.0  # presses don't wake it for this long (stay_asleep)


## Whether the cat could lie down in a bed now: standing free on the ground
## (and not only just up: the press that got it up doesn't put it back).
func can_rest() -> bool:
	return state == State.NORMAL and is_on_floor() and not is_scratching() and not is_hopping() \
			and not is_pinned() and not is_trapped() and _wake_timer < WAKE_GRACE - 0.2


## Lies down in the bed at `spot` (its foot) and sleeps, whatever ailed it
## gone, until something's pressed. `asleep`: it already is (a saved game's
## start, or back in bed on Hard), rather than getting in and curling up.
func rest_at(spot: Vector2, asleep := false) -> void:
	_cancel_scratch()
	_sprinting = false
	_hazard_pending = false
	_holder = null
	_poison_ticks = 0
	_curse_time = 0.0
	_drowsy_time = 0.0
	_invulnerable_timer = 0.0
	_jump_buffer_timer = 0.0
	velocity = Vector2.ZERO
	_bed_from = global_position.x
	_bed_x = spot.x
	_bed_time = 0.0
	_last_safe_position = spot
	_change_state(State.REST)
	if asleep:
		_traps.clear()
		_riders.clear()
		_pins.clear()
		_bed_time = BED_STEP_TIME + CURL_TIME
		global_position = spot
		_drop_from_peak = 0.0
		camera.snap()


func is_resting() -> bool:
	return state == State.REST


## Sleeps through the press that closed its bed's menu.
func stay_asleep() -> void:
	_doze = 0.12


## Curled up, with its eyes shut (rather than still getting comfortable).
func is_asleep() -> bool:
	return state == State.REST and _bed_time >= BED_STEP_TIME + CURL_TIME


## 0-1 through curling up.
func curl_progress() -> float:
	return clampf((_bed_time - BED_STEP_TIME) / CURL_TIME, 0.0, 1.0)


func _state_rest() -> void:
	velocity = Vector2.ZERO
	var was_asleep := is_asleep()
	_bed_time += get_physics_process_delta_time()
	global_position.x = lerpf(_bed_from, _bed_x, minf(_bed_time / BED_STEP_TIME, 1.0)) if not was_asleep else _bed_x
	if not was_asleep:
		return
	if _doze > 0.0:
		_doze -= get_physics_process_delta_time()
		return
	if Input.is_action_just_pressed(_action(&"special")):
		bed_menu_wanted.emit()
		return
	# Any other press gets it up (a jump gets it up jumping).
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack", &"dash"]:
		if Input.is_action_just_pressed(_action(action)):
			_wake_timer = WAKE_GRACE
			_change_state(State.NORMAL)
			woke.emit()
			return


func _die() -> void:
	_poison_ticks = 0
	_curse_time = 0.0
	_drowsy_time = 0.0
	_change_state(State.DEAD)
	_hazard_pending = false
	_state_timer = death_respawn_delay
	died.emit()


func _respawn() -> void:
	stats.refill()
	_traps.clear()
	_riders.clear()
	_pins.clear()
	global_position = spawn_position
	_drop_from_peak = 0.0
	_last_safe_position = spawn_position
	velocity = Vector2.ZERO
	_invulnerable_timer = invulnerable_time
	camera.snap()
	_change_state(State.NORMAL)
	respawned.emit()
