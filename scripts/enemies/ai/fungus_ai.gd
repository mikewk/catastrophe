class_name FungusAI
extends EnemyAI
## Fungi are rooted in place. Each grows on the floor, wall or ceiling
## nearest where it's put (within about a tile of its middle, the floor
## first when it's a tie), turned to face away from it as hazards are; its
## health bar stays upright.
##
## fungus_blood (the bramble cap): touching it is like spikes: 1 heart, and
## the cat goes back to the last safe ground. Unlike spikes it can be
## killed, clearing the way. Hit, it flinches shut for 0.5 s (still a
## hazard). 4 health.
##
## fungus_rot (the puffer): with the cat within 3 tiles, or when hit, it
## swells for 0.5 s and puffs a spore cloud about 4 tiles across (SporeCloud)
## lasting 3 s. In it the cat is drowsy: 40% slower, tinted a sleepy blue,
## with z's over its head; no damage. Then it refills for 4 s before it can
## puff again. Harmless to touch. 3 health.
##
## Ranks:
## - fungus_blood: elite 6 health, and every 3 s it throbs, swelling 50%
##   bigger for half a second (its glow warns just before); ultra can't be
##   killed (it throbs too): a hit turns it into a harmless stump for 1 s,
##   the way through, and a downward scratch pogos off it.
## - fungus_rot: elite 5 health, the cloud lasts 5 s; ultra 6 health (5 s),
##   and while the cat's in the cloud its energy doesn't refill.

enum State { GROW, FLINCH, STUMP, SWELL, REFILL }

const TILE := 16.0
## How far from its middle it looks for something to grow on.
const ROOT_REACH := 12.0

const BLOOD := {
	"health": [4, 6, 6], "immune": [false, false, true],
	"flinch": 0.5, "stump": 1.0,
	"throb": [false, true, true], "throb_every": 3.0, "throb_warn": 0.4,
	"throb_grow": 0.15, "throb_hold": 0.2, "throb_shrink": 0.15, "throb_size": 1.5,
}

const ROT := {
	"health": [3, 5, 6], "trigger": 3.0 * TILE, "swell": 0.5, "refill": 4.0,
	"cloud_radius": 2.0 * TILE, "cloud_life": [3.0, 5.0, 5.0], "sicken": [false, false, true],
}

const STEM := Color("6b4e6e")
const STEM_DARK := Color("4a3350")
const CUT := Color("c9a7a0")
const RING := Color("8f6c6a")

var is_blood := true
var state := State.GROW
## The way it faces (away from what it grows on).
var up := Vector2.UP
var _timer := 0.0
var _throb_clock := 0.0
var _hazard_box: CollisionShape2D
var _hazard_size := Vector2.ZERO


func setup() -> void:
	super.setup()
	is_blood = enemy.creature_id == "fungus_blood"
	var r := enemy.rank
	enemy.flying = true  # rooted: no falling
	enemy.collision_mask = 0  # and nothing shoves it about
	enemy.knockback_resistance = 1.0
	enemy.damage_scale = 1.0
	enemy.hazard_immune = true
	enemy.velocity = Vector2.ZERO
	_root()
	if is_blood:
		enemy.max_health = BLOOD.health[r]
		enemy.immune = BLOOD.immune[r]
		enemy.blocked.connect(func(_h: Hitbox) -> void: _stump())
		# Its touch is a hazard, sized to its cap.
		var hit := enemy.contact_hitbox
		hit.is_hazard = true
		hit.damage = 1
		hit.heart_damage = 0.0
		_hazard_box = hit.get_node("CollisionShape2D")
		_hazard_size = enemy.art_size * Vector2(0.75, 0.8)
		(_hazard_box.shape as RectangleShape2D).size = _hazard_size
		_hazard_box.position = Vector2(0.0, -_hazard_size.y / 2.0)
		add_to_group(&"hazard_zones")  # the cat's never sent back onto it
		enemy.defeated.connect(func() -> void: remove_from_group(&"hazard_zones"))
		_throb_clock = randf() * BLOOD.throb_every
	else:
		enemy.max_health = ROT.health[r]
		enemy.contact_hitbox.deactivate()  # harmless to touch
	enemy.health = enemy.max_health


## Finds the surface it grows on and turns to face away from it.
func _root() -> void:
	var middle := enemy.global_position + Vector2(0.0, -8.0)
	var space := get_world_2d().direct_space_state
	var best := {}
	var best_d := INF
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		var mask := SOLID_MASK | (64 if dir == Vector2.DOWN else 0)  # tops of platforms too
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(middle, middle + dir * ROOT_REACH, mask))
		if hit.is_empty():
			continue
		var d := middle.distance_to(hit.position)
		if d < best_d - 0.5:
			best_d = d
			best = hit
			best.dir = dir
	if best.is_empty():
		return  # nothing near: stays as placed, upright
	up = -(best.dir as Vector2)
	enemy.global_position = best.position
	enemy.rotation = up.angle() + PI / 2.0
	# Its health bar (and the arena's name label) stay upright.
	enemy.health_bar.rotation = -enemy.rotation
	for child in enemy.get_children():
		if child is Label:
			(child as Label).pivot_offset = (child as Label).size / 2.0
			(child as Label).rotation = -enemy.rotation


## Its middle, in the world.
func middle() -> Vector2:
	return enemy.global_position + up * enemy.art_size.y / 2.0


func behave(delta: float) -> void:
	enemy.velocity = Vector2.ZERO
	_timer -= delta
	if is_blood:
		_behave_blood(delta)
	else:
		_behave_rot(delta)
	queue_redraw()


func animation() -> StringName:
	if state == State.SWELL:
		return &"attack"
	return &"idle"


func charge() -> float:
	if state == State.SWELL:
		return clampf(1.0 - _timer / ROT.swell, 0.0, 1.0)
	if is_blood and BLOOD.throb[enemy.rank] and state != State.STUMP:
		# Glowing up just before it throbs.
		var warn: float = BLOOD.throb_every - BLOOD.throb_warn
		if _throb_clock > warn:
			return clampf((_throb_clock - warn) / BLOOD.throb_warn, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(1.0, 0.3, 0.35) if is_blood else Color(0.85, 0.85, 0.4)


func on_hit(_hitbox: Hitbox) -> void:
	if is_blood:
		state = State.FLINCH
		_timer = BLOOD.flinch
	elif state == State.GROW:
		_swell()


# --- fungus_blood ------------------------------------------------------------------

func _behave_blood(delta: float) -> void:
	var size := 1.0
	match state:
		State.FLINCH:
			# Shut tight, still a hazard.
			squash = Vector2(0.8, 0.65)
			if _timer <= 0.0:
				state = State.GROW
		State.STUMP:
			if _timer <= 0.0:
				state = State.GROW
				enemy.sprite.visible = true
				enemy.contact_hitbox.activate()
				squash = Vector2(0.6, 1.3)  # springs back up
	if state != State.STUMP and BLOOD.throb[enemy.rank]:
		_throb_clock += delta
		if _throb_clock >= BLOOD.throb_every:
			var t: float = _throb_clock - BLOOD.throb_every
			var grow: float = BLOOD.throb_grow
			var hold: float = BLOOD.throb_hold
			var shrink: float = BLOOD.throb_shrink
			var big: float = BLOOD.throb_size - 1.0
			if t < grow:
				size = 1.0 + big * t / grow
			elif t < grow + hold:
				size = BLOOD.throb_size
			elif t < grow + hold + shrink:
				size = 1.0 + big * (1.0 - (t - grow - hold) / shrink)
			else:
				_throb_clock = 0.0
			if state == State.GROW:
				squash = Vector2(size, size)
	enemy.contact_hitbox.scale = Vector2(size, size)


## Throbbing: how much bigger it is right now (1 = its usual size).
func throb_size() -> float:
	return enemy.contact_hitbox.scale.x


## Where its touch hurts (in the world), for the cat's safe ground; nothing
## while it's a stump.
func hazard_rect() -> Rect2:
	if not enemy.contact_hitbox.active or enemy.dead:
		return Rect2()
	return _hazard_box.global_transform * Rect2(-_hazard_size / 2.0, _hazard_size)


## Ultra, hit: a stump for a moment, harmless, then it grows back.
func _stump() -> void:
	state = State.STUMP
	_timer = BLOOD.stump
	enemy.sprite.visible = false
	enemy.contact_hitbox.deactivate()
	enemy.contact_hitbox.scale = Vector2.ONE
	_throb_clock = 0.0


func is_stump() -> bool:
	return state == State.STUMP


# --- fungus_rot --------------------------------------------------------------------

func _behave_rot(_delta: float) -> void:
	match state:
		State.GROW:
			var c := cat()
			if c and (c.global_position + Vector2(0.0, -10.0)).distance_to(middle()) <= ROT.trigger:
				_swell()
		State.SWELL:
			var t := 1.0 - _timer / ROT.swell
			squash = Vector2(1.0 + 0.3 * t, 1.0 + 0.25 * t)
			if _timer <= 0.0:
				_puff()
		State.REFILL:
			# Deflated, filling back out.
			var t := clampf(1.0 - _timer / ROT.refill, 0.0, 1.0)
			squash = Vector2(1.0, 0.8 + 0.2 * t)
			if _timer <= 0.0:
				state = State.GROW


func _swell() -> void:
	state = State.SWELL
	_timer = ROT.swell


func _puff() -> void:
	var r := enemy.rank
	var cloud := SporeCloud.new()
	cloud.radius = ROT.cloud_radius
	cloud.life = ROT.cloud_life[r]
	cloud.sickens = ROT.sicken[r]
	enemy.get_parent().add_child(cloud)
	cloud.global_position = middle() + up * 8.0
	squash = Vector2(1.3, 0.6)
	state = State.REFILL
	_timer = ROT.refill


func is_refilling() -> bool:
	return state == State.REFILL


# --- Drawing -----------------------------------------------------------------------

## The ultra's stump (drawn in its own turned frame: up is away from the
## surface).
func _draw() -> void:
	if state != State.STUMP:
		return
	var w := 8.0
	var h := 7.0
	draw_rect(Rect2(-w / 2.0, -h, w, h), STEM)
	draw_rect(Rect2(w / 2.0 - 2.0, -h, 2.0, h), STEM_DARK)
	draw_rect(Rect2(-w / 2.0 - 1.0, -2.0, w + 2.0, 2.0), STEM_DARK)  # roots
	draw_rect(Rect2(-w / 2.0, -h - 1.0, w, 2.0), CUT)  # the cut top
	draw_rect(Rect2(-1.0, -h - 1.0, 2.0, 1.0), RING)
