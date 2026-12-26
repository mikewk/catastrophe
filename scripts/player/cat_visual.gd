extends Node2D
## Drives the cat's AnimatedSprite2D from the Player's state, and spawns the
## shader effects for its attacks (see ShaderBurst):
##   Scratch      claw slash through the hitbox (claw_slash.gdshader)
##   Spin         two great claw-torn crescents (energy_spin.gdshader)
##   Pounce       chevron and speed streaks for the dive (energy_pounce), then
##                a shockwave on landing (energy_shockwave)
##   Dash attack  bow of energy and speed streaks (energy_dash.gdshader)
## Wherever an attack lands, gashes and sparks appear on the target
## (claw_impact.gdshader): cream for scratches, cyan energy for specials.
##
## The sheets face left, so the sprite is flipped when facing right. Moves
## without their own animation reuse frames: Pounce tilts
## a stretched running-jump frame into a dive.

## The sprite pivots around the cat's body centre (feet are at y = 0).
const BODY_CENTER := Vector2(0, -14)
## Colour bands for the specials: core, energy, glow.
const ENERGY_CORE := Color.WHITE
const ENERGY := Color("7fd8ff")
const ENERGY_GLOW := Color("3d9be9bf")
## Full turns in a Spin, quick at first and slowing as the cat lands
## (energy_spin.gdshader turns its arcs the same), and the sheet's steps in one.
const SPIN_TURNS := 2.0
const SPIN_STEPS := 16
const POUNCE_TILT := deg_to_rad(60.0)
const VERTICAL_CLAWS := preload("res://shaders/vertical_claws.gdshader")
const POGO_SPLASH := preload("res://shaders/pogo_splash.gdshader")
const SLASH_SHADER := preload("res://shaders/claw_slash.gdshader")
const IMPACT_SHADER := preload("res://shaders/claw_impact.gdshader")
const SLASH_SIZE := Vector2i(28, 32)
const IMPACT_SIZE := Vector2i(28, 28)
## Extra time the slash lingers after the scratch's hitbox closes.
const SLASH_LINGER := 0.06
const IMPACT_DURATION := 0.24
const SPIN_SHADER := preload("res://shaders/energy_spin.gdshader")
const POUNCE_SHADER := preload("res://shaders/energy_pounce.gdshader")
const DASH_SHADER := preload("res://shaders/energy_dash.gdshader")
const SHOCKWAVE_SHADER := preload("res://shaders/energy_shockwave.gdshader")
const SPIN_SIZE := Vector2i(104, 104)
const POUNCE_SIZE := Vector2i(32, 56)
const DASH_SIZE := Vector2i(72, 32)
const SHOCKWAVE_SIZE := Vector2i(72, 24)
const SHOCKWAVE_DURATION := 0.3
## Pixels from the shockwave quad's centre down to the floor line.
const SHOCKWAVE_GROUND := 6.0
## How long a special's effect takes to fade once the move ends.
const SPECIAL_FADE := 0.08
## Walking and running: the walk cycle's paws keep up with the ground at
## about WALK_NATURAL px/s (its 1x rate), the run cycle's at the cat's run
## speed, so each plays faster or slower with the cat's speed. The run takes
## over above RUN_FROM (60% of the run speed: a stick about 38% pushed) and
## gives way to the walk again below WALK_BELOW, so speeds between the two
## don't flicker from one to the other.
const WALK_NATURAL := 60.0
## One head cycle spans two 20-pixel strides.
const LADDER_CYCLE_DISTANCE := 40.0
## How far up off the floor a cat bed's fleece is.
const BED_HEIGHT := 7.0
const RUN_FROM := 90.0
const WALK_BELOW := 80.0

## Pushing into a wall on the ground: the walk cycle, slowed, on the spot.
## (Set PUSH_ANIM to &"idle" to stand still instead.)
const PUSH_ANIM := &"walk"
const PUSH_ANIM_SPEED := 0.6

var _last_state := -1
var _slash: ShaderBurst
enum PogoImpact { GOLDEN_SHOCKWAVE, SPARK_SHOWER }
@export var pogo_impact := PogoImpact.GOLDEN_SHOCKWAVE

var _attacking := false
## The effect for the special move in progress, if any.
var _special_fx: ShaderBurst

## The cat's tint while poisoned, its flash for a damage tick, and its flash
## trying to jump out of a trap.
const POISON_TINT := Color(0.62, 1.0, 0.5)
const STING_TINT := Color(1.0, 0.32, 0.28)
## The plague cloud's olive (PlagueCloud.PUFF, brightened to a tint) while
## stamina's locked out.
const PLAGUE_TINT := Color(0.8, 1.0, 0.4)
## Violet while cursed (shade_void), with swirls over its head.
const CURSE_TINT := Color(0.78, 0.55, 1.0)
const SWIRL := Color(0.75, 0.45, 1.0)
## A sleepy grey-blue while drowsy (fungus_rot), with little z's drifting up.
const DROWSY_TINT := Color(0.72, 0.76, 0.95)
const ZED := Color(0.85, 0.88, 1.0)
const TUG_FLASH := Color(1.6, 1.6, 1.3)
const TUG_RED := Color(1.7, 0.55, 0.5)

@onready var player: Player = get_parent()
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var effects: Node2D = $Effects
var _swirl_time := 0.0
var _swirling := false


func _ready() -> void:
	GameState.coat_changed.connect(_apply_coat)
	_apply_coat()
	effects.draw.connect(_draw_curse)
	effects.draw.connect(_draw_drowsy)
	player.scratch_started.connect(_on_scratch_started)
	# The Player's @onready vars aren't set yet (children are ready first).
	(player.get_node(^"ScratchHitbox") as Hitbox).hit_landed.connect(_on_scratch_landed)
	for special in [^"SpinHitbox", ^"PounceHitbox", ^"DashAttackHitbox"]:
		var hitbox := player.get_node(special) as Hitbox
		hitbox.hit_landed.connect(_on_special_landed.bind(hitbox))
	player.slammed.connect(_on_slammed)
	sprite.animation_finished.connect(func() -> void: _attacking = false)


## The curse's swirls: three violet motes circling over the cat's head.
func _draw_curse() -> void:
	if not player.is_cursed():
		return
	var head := Vector2(0.0, -30.0)
	for i in 3:
		var a := _swirl_time * 4.0 + TAU * i / 3.0
		var at := head + Vector2(cos(a) * 7.0, sin(a) * 2.5)
		var size := 2.0 if sin(a) > 0.0 else 1.0
		effects.draw_rect(Rect2(at.round() - Vector2(size, size) / 2.0, Vector2(size, size)), SWIRL)


## Drowsy, or asleep in a cat bed: small z's rising from its head, one after
## another.
func _draw_drowsy() -> void:
	if not player.is_drowsy() and not player.is_asleep():
		return
	for i in 2:
		var t := fmod(_swirl_time * 0.8 + i * 0.5, 1.0)
		var at := (Vector2(4.0 + t * 6.0, -26.0 - t * 12.0)).round()
		if player.is_asleep():
			at.x += player.facing * 8.0  # it's lying down: from its head
		var c := ZED
		c.a = 1.0 - t
		var s := 3.0 if t > 0.4 else 2.0
		effects.draw_line(at, at + Vector2(s, 0.0), c, 1.0)
		effects.draw_line(at + Vector2(s, 0.0), at + Vector2(0.0, s), c, 1.0)
		effects.draw_line(at + Vector2(0.0, s), at + Vector2(s, s), c, 1.0)


func _process(delta: float) -> void:
	if player.is_scratching() and is_instance_valid(_slash):
		_align_slash(player.scratch_dir)
	var entered := player.state != _last_state
	if entered:
		_on_state_changed(_last_state, player.state)
	_last_state = player.state
	_update_sprite(delta, entered)

	# Flicker while invulnerable; fade while dead.
	visible = not (player.is_flickering() and int(GameState.game_time() * 1000.0 / 60.0) % 2 == 0)
	modulate = Color(1, 1, 1, 0.4) if player.state == Player.State.DEAD else Color.WHITE
	# Tinted green while poisoned.
	sprite.self_modulate = POISON_TINT if player.is_poisoned() else Color.WHITE
	# Tinted plague olive while its stamina's locked out (crow_plague).
	if player.stats.is_stamina_locked():
		sprite.self_modulate *= PLAGUE_TINT
	if player.is_cursed():
		sprite.self_modulate *= CURSE_TINT
	if player.is_drowsy():
		sprite.self_modulate *= DROWSY_TINT
	_swirl_time += delta
	var over_head := player.is_cursed() or player.is_drowsy() or player.is_asleep()
	if over_head or _swirling:
		_swirling = over_head
		effects.queue_redraw()
	# A damage tick (a rot puddle's sting): a red flash and a shudder.
	var sting := player.sting_flash()
	if sting > 0.0:
		sprite.self_modulate = sprite.self_modulate.lerp(STING_TINT, sting)
		sprite.position.x += roundf(sin(sting * 40.0) * 1.5)
	# An aborted move (stuck in a trap, or no stamina): a quick flash at the
	# start, bright (a trap) or red (stamina locked out).
	var tug := player.trap_tug()
	if tug > 0.7:
		sprite.self_modulate = TUG_FLASH if player.tug_kind() == &"trap" else TUG_RED


func _update_sprite(delta: float, entered: bool) -> void:
	var f := player.facing
	sprite.position = BODY_CENTER
	sprite.rotation = 0.0
	sprite.flip_h = f > 0
	sprite.flip_v = false
	if player.state != Player.State.NORMAL:
		_attacking = false

	match player.state:
		Player.State.LADDER:
			if absf(player.velocity.y) > 1.0:
				var frames := sprite.sprite_frames
				var cycle_time := frames.get_frame_count(&"ladder_climb") / frames.get_animation_speed(&"ladder_climb")
				_play(&"ladder_climb", -player.velocity.y * cycle_time / LADDER_CYCLE_DISTANCE)
			else:
				_hold(&"ladder_climb", 0)
		Player.State.WALL_CLIMB:
			sprite.position.x -= f * 4.0
			var upward := -player.velocity.y
			if upward < -1.0:
				_play(&"wall_slide")
			elif player.trap_tug() > 0.0 and player.tug_kind() == &"climb":
				# The reach cell includes the lift. Keep the rear paws planted.
				_hold(&"wall_strain", 0 if player.trap_tug() > 0.5 else 1)
			elif upward <= 1.0:
				_play(&"wall_hang")
			else:
				var pose := &"wall_sprint" if upward > player.climb_speed else &"wall_climb"
				_play(pose, upward / player.climb_speed)
		Player.State.WALL_SLIDE:
			sprite.position.x -= f * 4.0
			_play(&"wall_slide")
		Player.State.SPIN:
			_hold(&"spin", spin_frame(player.spin_progress()))
		Player.State.POUNCE:
			sprite.rotation = f * POUNCE_TILT
			_hold(&"running_jump", 2)
		Player.State.POUNCE_LAND:
			_hold(&"jump", 0)
		Player.State.DASH_ATTACK:
			_hold(&"running_jump", 1)
		Player.State.HURT:
			if entered:
				sprite.play(&"hurt")
		Player.State.DEAD:
			_hold(&"hurt", 3)
		Player.State.HELD:
			_hold(&"hurt", 1)  # struggling inside a cube
		Player.State.REST:
			# On the bed's fleece, a little off the floor.
			sprite.position.y -= BED_HEIGHT * minf(player.curl_progress() * 4.0, 1.0)
			if player.is_asleep():
				_play(&"sleep")
			else:
				_hold(&"curl", mini(int(player.curl_progress() * 4.0), 3))
		_:
			_update_normal()


## The cell of the Spin's sheet at `progress`: gathering itself, round and
## round, and out of it.
static func spin_frame(progress: float) -> int:
	if progress < 0.05:
		return 0
	if progress > 0.95:
		return SPIN_STEPS + 1
	return 1 + int((1.0 - pow(1.0 - progress, 1.5)) * SPIN_TURNS * SPIN_STEPS) % SPIN_STEPS


func _update_normal() -> void:
	var tug := player.trap_tug()
	if tug > 0.0:
		# Stuck in a trap: crouches to jump, rises a little, and sinks back.
		var frame := 0 if tug > 0.66 else (1 if tug > 0.33 else 0)
		_hold(&"jump", frame)
		sprite.position.y += -2.0 if frame == 1 else 1.0
		return
	if _attacking:
		return
	var vx := absf(player.velocity.x)
	if not player.is_on_floor():
		var vy := player.velocity.y
		_hold(&"running_jump" if vx > 160.0 else &"jump", 0 if vy < -120.0 else (1 if vy < 120.0 else 2))
	elif player.is_pushing_wall():
		_play(PUSH_ANIM, PUSH_ANIM_SPEED)
	elif _running(vx):
		_play(&"run", clampf(vx / player.run_speed, 0.6, 1.6))
	elif vx > 10.0:
		_play(&"walk", clampf(vx / WALK_NATURAL, 0.5, 1.5))
	else:
		_play(&"idle")


var _is_running := false


## Whether the cat at `vx` px/s looks to be running (or else walking).
func _running(vx: float) -> bool:
	if vx > RUN_FROM:
		_is_running = true
	elif vx < WALK_BELOW:
		_is_running = false
	return _is_running


func is_running() -> bool:
	return _is_running


func _on_scratch_started(dir: Player.ScratchDir) -> void:
	_spawn_slash(dir)
	_attacking = true
	sprite.speed_scale = 1.0
	match dir:
		Player.ScratchDir.UP:
			sprite.play(&"attack_up")
		Player.ScratchDir.DOWN:
			sprite.play(&"attack_down")
		Player.ScratchDir.SIDE:
			# Start at the reach pose so the sheet's slash lines up with the hitbox.
			sprite.play(&"attack")
			sprite.frame = 3


func _play(anim: StringName, speed: float = 1.0) -> void:
	sprite.speed_scale = speed
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _hold(anim: StringName, frame: int) -> void:
	if sprite.animation != anim:
		sprite.animation = anim
	sprite.pause()
	sprite.frame = frame


# --- Scratch shader effects ---------------------------------------------------

## The slash is a child of the effects layer, so it travels with the cat.
func _spawn_slash(dir: Player.ScratchDir) -> void:
	var shader := SLASH_SHADER if dir == Player.ScratchDir.SIDE else VERTICAL_CLAWS
	var fx := ShaderBurst.create(shader, SLASH_SIZE, player.scratch_duration + SLASH_LINGER)
	var size := player.scratch_shape.size
	if dir != Player.ScratchDir.SIDE:
		size = Vector2(size.y, size.x)
	fx.with(&"extent", size)
	fx.scale = size / Vector2(SLASH_SIZE)
	_slash = fx
	_align_slash(dir)
	effects.add_child(fx)


func _align_slash(dir: Player.ScratchDir) -> void:
	_slash.position = player.scratch_hitbox.position
	_slash.flip_h = dir == Player.ScratchDir.SIDE and _slash.position.x < 0
	if dir != Player.ScratchDir.SIDE:
		var up := dir == Player.ScratchDir.UP
		_slash.rotation = -PI / 2 if up else PI / 2
		_slash.flip_v = (player.facing > 0) == up


func _on_scratch_landed(target: Node) -> void:
	if player.scratch_dir == Player.ScratchDir.DOWN and target is Node2D:
		var box := player.scratch_hitbox
		var half := player.scratch_shape.size * 0.5
		var point := _target_center(target).clamp(box.global_position - half, box.global_position + half)
		var splash := ShaderBurst.create(POGO_SPLASH, Vector2i(112, 80), 0.24)
		splash.with(&"spark_shower", pogo_impact == PogoImpact.SPARK_SHOWER)
		player.get_parent().add_child(splash)
		splash.global_position = point.round()
		return
	var angle := 0.9 * player.facing
	match player.scratch_dir:
		Player.ScratchDir.UP:
			angle = PI / 2.0 - 0.5 * player.facing
	_spawn_impact(target, player.scratch_hitbox, angle)


## The impact stays where it landed, so it goes in the world, not on the cat.
func _spawn_impact(target: Node, hitbox: Hitbox, angle: float) -> ShaderBurst:
	if target is not Node2D:
		return null
	var point := _target_center(target).lerp(hitbox.global_position, 0.35)
	var fx := ShaderBurst.create(IMPACT_SHADER, IMPACT_SIZE, IMPACT_DURATION) \
			.with(&"gash_angle", angle) \
			.with(&"seed", randf() * TAU)
	player.get_parent().add_child(fx)
	fx.global_position = point.round()
	return fx


static func _target_center(target: Node2D) -> Vector2:
	for child in target.get_children():
		if child is CollisionShape2D:
			return child.global_position
	return target.global_position


# --- Special move shader effects ---------------------------------------------

func _on_state_changed(old_state: int, new_state: int) -> void:
	if _special_fx and is_instance_valid(_special_fx):
		_special_fx.finish(SPECIAL_FADE)
	_special_fx = null
	var f := float(player.facing)
	match new_state:
		Player.State.SPIN:
			# The claws lead its paws: as many turns as it makes, rolling forward.
			_special_fx = _spawn_special(SPIN_SHADER, SPIN_SIZE, player.spin_duration) \
					.with(&"turns", SPIN_TURNS) \
					.with(&"radius", (player.spin_hitbox.get_node(^"CollisionShape2D") as CollisionShape2D).shape.radius)
			_special_fx.scale.x = f
		Player.State.POUNCE:
			_special_fx = _spawn_special(POUNCE_SHADER, POUNCE_SIZE, 1.0)
			# Lean the streaks along the dive (a little forward of straight down).
			_special_fx.rotation = -f * atan2(90.0, player.pounce_speed)
		Player.State.POUNCE_LAND:
			if old_state == Player.State.POUNCE:
				_spawn_shockwave()
		Player.State.DASH_ATTACK:
			_special_fx = _spawn_special(DASH_SHADER, DASH_SIZE, player.dash_attack_duration)
			_special_fx.scale.x = f


## A special's effect rides on the cat and lasts until the move ends.
func _spawn_special(shader: Shader, size: Vector2i, life: float) -> ShaderBurst:
	var fx := _energy(ShaderBurst.create(shader, size, life, true))
	fx.position = BODY_CENTER
	effects.add_child(fx)
	return fx


## A Pounce Slam's shockwave: energy racing out along the ground to the edges
## of its reach, over the Pounce's own.
func _on_slammed() -> void:
	var wave := SlamWave.new()
	wave.setup(player.slam_hitbox)
	player.get_parent().add_child(wave)


func _spawn_shockwave() -> void:
	var fx := _energy(ShaderBurst.create(SHOCKWAVE_SHADER, SHOCKWAVE_SIZE, SHOCKWAVE_DURATION)) \
			.with(&"seed", randf() * TAU) \
			.with(&"ground_y", SHOCKWAVE_GROUND)
	player.get_parent().add_child(fx)
	# Put the shader's floor line on the cat's feet.
	fx.global_position = (player.global_position - Vector2(0.0, SHOCKWAVE_GROUND)).round()


func _on_special_landed(target: Node, hitbox: Hitbox) -> void:
	var angle := randf_range(-0.4, 0.4) + 0.9 * player.facing
	if hitbox == player.pounce_hitbox:
		angle = PI / 2.0 - 0.3 * player.facing
	elif hitbox == player.dash_attack_hitbox:
		angle = 0.25 * player.facing
	var fx := _spawn_impact(target, hitbox, angle)
	if fx:
		_energy(fx)


static func _energy(fx: ShaderBurst) -> ShaderBurst:
	return fx.with(&"core_color", ENERGY_CORE) \
			.with(&"claw_color", ENERGY) \
			.with(&"energy_color", ENERGY) \
			.with(&"glow_color", ENERGY_GLOW)


func _apply_coat() -> void:
	var coat := player.fixed_coat if player.fixed_coat >= 0 else GameState.coat
	sprite.material = GameState.coat_materials[coat]
	var frames: SpriteFrames = GameState.COATS[coat]
	if frames == sprite.sprite_frames:
		return
	var pose := sprite.animation
	var current := sprite.frame
	var progress := sprite.frame_progress
	var playing := sprite.is_playing()
	sprite.sprite_frames = frames
	sprite.animation = pose
	if playing:
		sprite.play(pose)
	else:
		sprite.pause()
	sprite.set_frame_and_progress(current, progress)
