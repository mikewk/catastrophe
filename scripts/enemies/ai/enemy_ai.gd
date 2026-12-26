class_name EnemyAI
extends Node2D
## Base for an enemy type's behaviour. A BestiaryEnemy whose type (the first
## part of its creature id: "slime" for slime_green) has an AI in
## BestiaryEnemy.AI_SCRIPTS gets one as a child; the AI then moves it, picks
## its animations and can squash and stretch its sprite. Subclasses look at
## `enemy.creature_id` to tell subtypes apart.
##
## Helpers here cover what most walking AIs need: finding the cat, seeing it,
## and checking the ground ahead.

const SOLID_MASK := 1
## How much further one that's hunting (BestiaryEnemy.hunting) notices the cat.
const HUNTING := 6.0

var enemy: BestiaryEnemy
## Squash and stretch for the sprite (1, 1 = normal). Eases back to normal on
## its own; set it for a moment of squash, or every frame to hold one.
var squash := Vector2.ONE
## Moves the sprite from where it would be drawn (e.g. to hang a flipped
## sprite from the ceiling).
var sprite_shift := Vector2.ZERO
## Hides the sprite past a line across the world (hit_flash.gdshader): 0
## none, 1 below `clip_y`, 2 above it.
var clip_mode := 0
var clip_y := 0.0


## How fast this enemy moves and uses its abilities for its rank (see
## use_rank_table): multiply speeds by speed_scale, divide cooldowns and
## wind-ups by ability_rate.
var speed_scale := 1.0
var ability_rate := 1.0

# Whether the cat was dead last frame (to notice it dying).
var _cat_dead := false


## Called once the enemy is ready (its shapes are sized).
func setup() -> void:
	speed_scale = Enemy.RANK_SPEED[enemy.rank]


## Gives this type its own rank stats in place of Enemy's defaults. Each
## entry is indexed by rank (normal, elite, ultra) and optional:
##   health   max health
##   speed    speed multiplier (speed_scale)
##   ability  how much faster abilities come round (ability_rate)
##   damage   damage multiplier
func use_rank_table(table: Dictionary) -> void:
	var r := enemy.rank
	if table.has("health"):
		enemy.max_health = int(table.health[r])
		enemy.health = enemy.max_health
	speed_scale = table.get("speed", Enemy.RANK_SPEED)[r]
	ability_rate = table.get("ability", [1.0, 1.0, 1.0])[r]
	enemy.damage_scale = table.get("damage", Enemy.RANK_DAMAGE)[r]
	enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)


## Called every physics frame instead of the default movement. Gravity and
## knockback are handled by Enemy. Set enemy.velocity here.
func behave(_delta: float) -> void:
	pass


## The animation the sprite should play now (attack and hit play through).
func animation() -> StringName:
	return &"move" if absf(enemy.velocity.x) > 1.0 else &"idle"


## How charged up it is for an attack (0-1), shown as a glowing aura on the
## sprite that strengthens toward 1. 0 most of the time.
func charge() -> float:
	return 0.0


## The colour of that aura.
func charge_color() -> Color:
	return Color(0.55, 0.95, 1.0)


## Called when the enemy takes a hit (after the damage).
func on_hit(_hitbox: Hitbox) -> void:
	pass


## The cat has died: whatever this enemy was doing about it is over. It
## forgets the cat and goes back to idling (each type resets its own state;
## here, any memory of having seen it). A dead cat can't be seen at all
## (cat() is null), so it isn't picked up again until it's back.
func forget_cat() -> void:
	if "_unseen" in self:
		set("_unseen", 999.0)


func _physics_process(delta: float) -> void:
	squash = squash.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
	var p := get_tree().get_first_node_in_group(&"player") as Player
	var dead := p != null and p.is_out_of_play()
	if dead and not _cat_dead and enemy and not enemy.dead:
		forget_cat()
	_cat_dead = dead


# --- Helpers --------------------------------------------------------------------

## The cat, or null while it's dead or asleep in a cat bed (nothing goes
## after it then).
func cat() -> Node2D:
	var c := get_tree().get_first_node_in_group(&"player") as Node2D
	if c is Player and (c as Player).is_out_of_play():
		return null
	return c


## Whether a hit came from the cat (its scratches and specials), rather
## than a hazard or another enemy's attack.
func is_cat_attack(hitbox: Hitbox) -> bool:
	var p := get_tree().get_first_node_in_group(&"player") as Node
	return p != null and not hitbox.is_hazard and p.is_ancestor_of(hitbox)


## How many times further off than usual it notices the cat.
func keenness() -> float:
	return HUNTING if enemy.hunting else 1.0


## The cat if it's within `range_px` (and `height_px` up or down) and in
## view (no solid ground in between), else null.
func cat_in_sight(range_px: float, height_px: float) -> Node2D:
	range_px *= keenness()
	height_px *= keenness()
	var c := cat()
	if c == null:
		return null
	var d := c.global_position - enemy.global_position
	if absf(d.x) > range_px or absf(d.y) > height_px or d.length() > range_px * 1.2:
		return null
	# Low and high sight lines, so a lip of ground between them (the cat up
	# on a ledge) doesn't hide it.
	var space := get_world_2d().direct_space_state
	for lift: float in [8.0, 24.0, 48.0]:
		var eye := enemy.global_position + Vector2(0.0, -lift)
		var query := PhysicsRayQueryParameters2D.create(eye, c.global_position + Vector2(0.0, -lift - 4.0), SOLID_MASK)
		if space.intersect_ray(query).is_empty():
			return c
	return null


## Whether there's ground to land on `ahead` px in front (dir), at most
## `drop` px lower than the feet.
func ground_ahead(dir: float, ahead: float, drop: float) -> bool:
	var at := enemy.global_position + Vector2(dir * ahead, 0.0)
	var query := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -4.0), at + Vector2(0.0, drop + 4.0), enemy.collision_mask)
	query.exclude = [enemy.get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Whether a wall blocks moving `ahead` px along `dir` on the ground.
func wall_ahead(dir: float, ahead: float) -> bool:
	return enemy.test_move(enemy.global_transform.translated(Vector2(0.0, -2.0)), Vector2(dir * ahead, 0.0))


## How high the wall in front is (in px, a multiple of 16), if it's no
## higher than `limit` and there's head room to get over it; -1 otherwise.
func wall_height(dir: float, limit: float) -> float:
	var h := 16.0
	while h <= limit:
		var up := Vector2(0.0, -h - 2.0)
		if not enemy.test_move(enemy.global_transform, up) \
				and not enemy.test_move(enemy.global_transform.translated(up), Vector2(dir * 16.0, 0.0)):
			return h
		h += 16.0
	return -1.0


## Launch speed for a jump `height` px high under the enemy's gravity.
func jump_speed(height: float) -> float:
	return sqrt(2.0 * enemy.gravity * maxf(height, 1.0))


## Time in the air for a jump `height` px high that lands at the same level.
func air_time(height: float) -> float:
	return 2.0 * jump_speed(height) / enemy.gravity
