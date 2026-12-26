class_name Enemy
extends CharacterBody2D
## Base class for enemies: health, taking hits, knockback, hit flash and
## contact damage. Subclasses override `_behave(delta)` to move.
##
## Once hurt, a small health bar shows over it (EnemyHealthBar); its border
## shows the enemy's rank. Pit hazards (spikes at the bottom of a pit) hurt
## enemies too: a heart's worth of damage and a hop, then a moment before the
## next.
##
## Defeating an enemy has a chance to restore a heart (see `heal_chance`).
## Subclasses can override `_on_defeated()` to play a death animation before
## removing themselves.

signal defeated
## A hit that did nothing (an immune enemy).
signal blocked(hitbox: Hitbox)

## Power level, shown by the health bar's border: plain for normal, silver
## for elite, gold for ultra. It scales the enemy's stats (below); the way it
## behaves stays the same.
enum Rank { NORMAL, ELITE, ULTRA }

## What each rank does to an enemy, indexed by Rank: health, move speed and
## damage (contact damage, and any attack that goes through scaled_damage)
## are multiplied by these when it spawns.
const RANK_HEALTH: Array[float] = [1.0, 2.0, 3.0]
const RANK_SPEED: Array[float] = [1.0, 1.15, 1.3]
const RANK_DAMAGE: Array[float] = [1.0, 1.0, 2.0]

@export var max_health := 3
@export var move_speed := 40.0
## Chance (0–1) that defeating this enemy restores one heart.
@export_range(0.0, 1.0) var heal_chance := 0.25
## 0 = full knockback, 1 = immovable (useful for bosses).
@export_range(0.0, 1.0) var knockback_resistance := 0.0
@export var gravity := 900.0
## Flying enemies ignore gravity and move freely in _behave().
@export var flying := false
@export var rank := Rank.NORMAL
## After a hazard hurts it, the enemy hops and can't be hurt by hazards again
## for this long (spikes would otherwise hit every frame).
@export var hazard_cooldown := 0.6
@export var hazard_hop := 220.0

var health := 0
var dead := false
## The move the cat last hurt it with (Hitbox.move), "" if it was something
## else (spikes).
var struck_by := &""
var facing := -1
var _flash_timer := 0.0
var _knockback := 0.0
var _hazard_timer := 0.0
var health_bar: EnemyHealthBar
## The rank's damage multiplier (an AI can set its own, see EnemyAI).
var damage_scale := 1.0
## Contact damage before the rank scaled it.
var base_contact_damage := 1

@onready var hurtbox: Hurtbox = $Hurtbox
@onready var contact_hitbox: Hitbox = $ContactHitbox


func _ready() -> void:
	add_to_group(&"enemies")
	apply_freeze()
	max_health = maxi(1, roundi(max_health * RANK_HEALTH[rank]))
	move_speed *= RANK_SPEED[rank]
	damage_scale = RANK_DAMAGE[rank]
	base_contact_damage = contact_hitbox.damage
	contact_hitbox.damage = scaled_damage(base_contact_damage)
	health = max_health
	hurtbox.hit_received.connect(_on_hit_received)
	health_bar = EnemyHealthBar.new()
	health_bar.name = "HealthBar"
	health_bar.rank = rank
	var hurt_shape := $Hurtbox/CollisionShape2D as CollisionShape2D
	var top := -16.0
	var bar_width := 18.0
	if hurt_shape.shape is RectangleShape2D:
		var size := (hurt_shape.shape as RectangleShape2D).size
		top = hurt_shape.position.y - size.y / 2.0
		bar_width = clampf(size.x, 16.0, 32.0)
	health_bar.width = int(bar_width / 2.0) * 2
	health_bar.position = Vector2(0.0, roundf(top) - 5.0)
	add_child(health_bar)


## A base damage scaled for this enemy's rank (at least 1).
func scaled_damage(base: int) -> int:
	return maxi(1, roundi(base * damage_scale))


func _physics_process(delta: float) -> void:
	_flash_timer -= delta
	_hazard_timer -= delta
	if dead:
		velocity = Vector2.ZERO
		return
	if not flying and not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, 400.0)
	_behave(delta)
	if absf(_knockback) > 1.0:
		velocity.x = _knockback
		_knockback = move_toward(_knockback, 0.0, 900.0 * delta)
	move_and_slide()
	queue_redraw()


## Override for movement. Set velocity.x here; gravity is handled already.
func _behave(_delta: float) -> void:
	pass


## True when there's no floor just ahead in the facing direction.
func _ledge_ahead() -> bool:
	var ahead := global_transform.translated(Vector2(facing * 8.0, 0.0))
	return not test_move(ahead, Vector2(0.0, 4.0))


func is_flashing() -> bool:
	return _flash_timer > 0.0


func _on_hit_received(hitbox: Hitbox) -> void:
	if dead:
		return
	if immune:
		# The hit lands (a downward scratch still pogos off it) but does nothing.
		_flash_timer = 0.06
		blocked.emit(hitbox)
		return
	if hitbox.is_hazard:
		if hazard_immune or _hazard_timer > 0.0:
			return
		_hazard_timer = hazard_cooldown
		if not flying:
			velocity.y = -hazard_hop
	else:
		# Away from whoever hit it: the cat's own hitboxes reach out in front
		# of it, so for those it's away from the cat, not the hitbox (an enemy
		# closer to the cat than the middle of its scratch would otherwise be
		# shoved toward it).
		var from := hitbox.global_position
		if hitbox.get_parent() is Player:
			from = (hitbox.get_parent() as Node2D).global_position
		var away := signf(global_position.x - from.x)
		_knockback = away * hitbox.knockback_force * (1.0 - knockback_resistance)
	health -= hitbox.damage
	struck_by = hitbox.move
	_flash_timer = 0.1
	health_bar.show_health(health, max_health, false)
	if health <= 0:
		_die()


## Stops it in place while the enemies are frozen (a debug toggle): no AI,
## movement, animation or touch damage. It can still be hit (for pogoing).
func apply_freeze() -> void:
	if GameState.enemies_frozen:
		# A disabled node's collision shapes leave the physics world by
		# default; keep its body and hurtbox there so it can still be hit.
		disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		for shape in find_children("*", "CollisionObject2D", true, false):
			(shape as CollisionObject2D).disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	process_mode = Node.PROCESS_MODE_DISABLED if GameState.enemies_frozen else Node.PROCESS_MODE_INHERIT


## Floats over hazards (ghosts): pit spikes don't hurt it.
var hazard_immune := false
## Can't be hurt at all (beetle_iron): hits land, for pogoing, but do nothing.
var immune := false



func _die() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT  # even frozen, it plays its death and goes
	dead = true
	health_bar.show_health(0, max_health, true)
	hurtbox.invulnerable = true
	contact_hitbox.deactivate()
	if randf() < heal_chance:
		GameState.heal(1)
	defeated.emit()
	_on_defeated()


## Called once health reaches zero. Default: disappear immediately.
func _on_defeated() -> void:
	queue_free()
