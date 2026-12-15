class_name GhostAI
extends EnemyAI
## Ghosts float straight through terrain (and over hazards), and notice the
## cat from a long way off: within 2/3 of the screen's width. Both bob
## gently in the air and chill the cat on touch (1 heart).
##
## ghost_pale (the vanishing one): follows the cat at a moderate pace, at
## half speed while the cat faces it. Now and then it vanishes: it flickers
## out over 0.5 s, stays gone for 1-3 s (still drifting after the cat), then
## fades back in over 0.5 s, and stays at least 5 s before vanishing again.
## While fading or gone it can't hit or be hit.
##
## ghost_void (the caster): follows slowly. With the cat in reach it stops
## and winds up for 2 s, a rippling purple disc spreading out from it over
## 0.2 s to show the whole blast area (about 2 cat lengths round it); then a ring of purple flame races out
## across it: the ring is the attack (1 heart).
##
## Ranks: health x1/x2/x3. ghost_pale: elite moves 25% faster and vanishes
## for 2-4 s; ultra moves 50% faster and isn't slowed by the cat's gaze.
## ghost_void: elite moves 25% faster with a 25% bigger blast; ultra moves
## 50% faster with a 1 s wind-up and a 25% smaller blast.

enum State { IDLE, FOLLOW, WINDUP, RECOVER }
enum Fade { SHOWN, FADING_OUT, HIDDEN, FADING_IN }

## How far off a ghost notices the cat: 2/3 of the 640 px screen. It loses
## the cat beyond LOSE times that.
const SIGHT := 430.0
const LOSE := 1.25
const RANK_HEALTH: Array[int] = [1, 2, 3]
const RANK_SPEED: Array[float] = [1.0, 1.25, 1.5]
## Where on the cat a ghost heads for.
const CAT_MIDDLE := Vector2(0.0, -12.0)

const PALE := {
	"health": 2, "speed": 42.0,
	# Speed while the cat faces it, by rank (ultra: unslowed).
	"gazed": [0.5, 0.5, 1.0],
	# Vanishing: fades take this long; out of sight for hide_min..hide_max s
	# (by rank); back for shown_min..shown_max s before the next.
	"fade": 0.5, "fade_pulses": 3.0,
	"hide_min": [1.0, 2.0, 1.0], "hide_max": [3.0, 4.0, 3.0],
	"shown_min": 5.0, "shown_max": 7.0,
}

const VOID := {
	"health": 3, "speed": 22.0,
	# The blast: how far it reaches (2 cat lengths) by rank, the wind-up by
	# rank, and how long after it before the next.
	"radius": 64.0, "radius_scale": [1.0, 1.25, 0.75],
	"windup": [2.0, 2.0, 1.0], "recover": 0.6, "cooldown": 1.5,
	# The telegraph spreads out from the ghost to the blast's edge over this
	# long at the start of the wind-up.
	"grow": 0.2,
	# Starts winding up with the cat this far into the blast's reach, and
	# drifts in until it's this close.
	"trigger": 0.8, "hover": 0.5,
}

var state := State.IDLE
var fade := Fade.SHOWN
var is_void := false
var blast_radius := 64.0
var windup := 2.0
var _p: Dictionary
var _timer := 0.0
var _cd := 0.0
var _fade_timer := 0.0
var _bob := 0.0
var _blast: AreaBlast


func setup() -> void:
	super.setup()
	is_void = enemy.creature_id == "ghost_void"
	_p = VOID if is_void else PALE
	var r := enemy.rank
	enemy.max_health = _p.health * RANK_HEALTH[r]
	enemy.health = enemy.max_health
	speed_scale = RANK_SPEED[r]
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
	enemy.collision_mask = 0  # through terrain
	enemy.hazard_immune = true
	enemy.knockback_resistance = 0.6
	_bob = randf() * TAU
	if is_void:
		blast_radius = VOID.radius * VOID.radius_scale[r]
		windup = VOID.windup[r]
		_cd = 0.5
		enemy.defeated.connect(_drop_blast)
		enemy.tree_exiting.connect(_drop_blast)
	else:
		_fade_timer = _shown_time()


func behave(delta: float) -> void:
	_timer -= delta
	_cd -= delta
	_bob += delta * 2.4
	sprite_shift = Vector2(0.0, sin(_bob) * 2.0)
	if not is_void:
		_fade_step(delta)
	var c := cat() as Node2D
	var dist := INF
	if c:
		dist = (c.global_position + CAT_MIDDLE).distance_to(_middle())
	match state:
		State.IDLE:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
			if dist <= SIGHT:
				state = State.FOLLOW
		State.FOLLOW:
			if dist > SIGHT * LOSE:
				state = State.IDLE
				return
			if is_void:
				_follow_void(c, dist, delta)
			else:
				_follow(c, _p.speed * speed_scale * _gaze(c), 0.0, delta)
		State.WINDUP:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			squash = Vector2(1.0 + randf_range(-0.04, 0.04), 1.0 + randf_range(-0.04, 0.04))
			if is_instance_valid(_blast):
				_blast.global_position = _middle()
				var grow := clampf((windup - _timer) / VOID.grow, 0.0, 1.0)
				_blast.telegraph(charge(), 1.0 - (1.0 - grow) * (1.0 - grow))  # eases out
			if _timer <= 0.0:
				_cast()
		State.RECOVER:
			enemy.velocity = Vector2.ZERO
			if _timer <= 0.0:
				state = State.FOLLOW


func animation() -> StringName:
	match state:
		State.IDLE:
			return &"idle"
	return &"move"


func charge() -> float:
	if state == State.WINDUP:
		return clampf(1.0 - _timer / windup, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.75, 0.5, 1.0)


func forget_cat() -> void:
	if state != State.IDLE:
		_drop_blast()
		state = State.IDLE


## Visible and solid: it can hit and be hit.
func is_shown() -> bool:
	return fade == Fade.SHOWN


func _follow(c: Node2D, speed: float, stop_at: float, delta: float) -> void:
	var to := c.global_position + CAT_MIDDLE - _middle()
	var want := Vector2.ZERO
	if to.length() > stop_at:
		want = to.normalized() * speed
	enemy.velocity = enemy.velocity.lerp(want, 1.0 - exp(-5.0 * delta))
	if absf(to.x) > 2.0:
		enemy.facing = 1 if to.x > 0.0 else -1


## The cat looking its way slows a ghost_pale down.
func _gaze(c: Node2D) -> float:
	var p := c as Player
	if p == null:
		return 1.0
	var side := signf(enemy.global_position.x - p.global_position.x)
	var facing := side == 0.0 or int(side) == p.facing
	return _p.gazed[enemy.rank] if facing else 1.0


# --- ghost_pale's vanishing --------------------------------------------------------

func _fade_step(delta: float) -> void:
	_fade_timer -= delta
	var a := 1.0
	match fade:
		Fade.SHOWN:
			if _fade_timer <= 0.0:
				_set_fade(Fade.FADING_OUT, PALE.fade)
				a = 1.0
		Fade.FADING_OUT:
			# Flickers in and out as it goes.
			var t := clampf(1.0 - _fade_timer / PALE.fade, 0.0, 1.0)
			a = (1.0 - t) * (0.55 + 0.45 * cos(TAU * PALE.fade_pulses * t))
			if _fade_timer <= 0.0:
				_set_fade(Fade.HIDDEN, randf_range(PALE.hide_min[enemy.rank], PALE.hide_max[enemy.rank]))
				a = 0.0
		Fade.HIDDEN:
			a = 0.0
			if _fade_timer <= 0.0:
				_set_fade(Fade.FADING_IN, PALE.fade)
		Fade.FADING_IN:
			a = clampf(1.0 - _fade_timer / PALE.fade, 0.0, 1.0)
			if _fade_timer <= 0.0:
				_set_fade(Fade.SHOWN, _shown_time())
				a = 1.0
	enemy.sprite.self_modulate.a = a
	enemy.health_bar.modulate.a = a


func _set_fade(to: Fade, time: float) -> void:
	fade = to
	_fade_timer = time
	var shown := to == Fade.SHOWN
	enemy.hurtbox.invulnerable = not shown
	if shown:
		enemy.contact_hitbox.activate()
	else:
		enemy.contact_hitbox.deactivate()


func _shown_time() -> float:
	return randf_range(PALE.shown_min, PALE.shown_max)


# --- ghost_void's blast ---------------------------------------------------------

func _follow_void(c: Node2D, dist: float, delta: float) -> void:
	_follow(c, VOID.speed * speed_scale, blast_radius * VOID.hover, delta)
	if _cd <= 0.0 and dist <= blast_radius * VOID.trigger:
		state = State.WINDUP
		_timer = windup
		_drop_blast()
		_blast = AreaBlast.new()
		_blast.name = "AreaBlast"
		_blast.radius = blast_radius
		_blast.damage = enemy.scaled_damage(1)
		enemy.get_parent().add_child(_blast)
		_blast.global_position = _middle()


func _cast() -> void:
	enemy.sprite.attack()
	squash = Vector2(1.3, 0.8)
	if is_instance_valid(_blast):
		_blast.blast()
	_blast = null
	state = State.RECOVER
	_timer = VOID.recover
	_cd = VOID.cooldown + VOID.recover


## Gone with the ghost: a wind-up that never went off.
func _drop_blast() -> void:
	if is_instance_valid(_blast):
		_blast.queue_free()
	_blast = null


func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)
