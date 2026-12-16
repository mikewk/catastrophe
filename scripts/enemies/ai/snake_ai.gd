class_name SnakeAI
extends EnemyAI
## Snakes sit coiled, swaying, and slither slowly toward a cat they can see
## within about 8 tiles (never off an edge). With the cat about 3 tiles in
## front of it, a snake rattles for 0.5 s (an aura), then attacks:
##
## snake_venom (the striker): strikes forward fast about 2 tiles and snaps
## back. Its bite poisons like a spider_venom's: half a heart, then a heart
## more over 3 s. 3 health.
##
## snake_void (the shadow): fires 4 void orbs over 1 s, each straight at
## where the cat is as it's fired. An orb costs half a heart, and lasts 3 s
## or until it hits a surface. 4 health.
##
## Ranks:
## - snake_venom: elite 6 health, strikes 50% faster; ultra 8 health,
##   strikes 50% faster, reaching 3 tiles.
## - snake_void: elite 6 health, orbs 50% faster; ultra 8 health, orbs
##   bounce off terrain and last 4 s.

enum State { COILED, SLITHER, RATTLE, STRIKE, RECOIL, CAST, REST }

const COMMON := {
	"sight": 128.0, "sight_height": 64.0, "memory": 1.5,
	"slither": 20.0,
	# Attacks with the cat this close in front (and not far above or below).
	"reach_x": 48.0, "reach_y": 28.0,
	"rattle": 0.5,
	# Swaying while coiled.
	"sway": 2.6,
}

const VENOM := {
	"health": [3, 6, 8],
	# The strike: how far (tiles), and how long out and back, by rank.
	"lunge": [2, 2, 3], "strike_time": [0.12, 0.08, 0.08], "recoil_time": [0.25, 0.17, 0.17],
	"rest": 1.0,
	"bite": 0.5, "poison_ticks": 2, "poison_every": 1.5, "poison_amount": 0.5,
}

const VOID := {
	"health": [4, 6, 8],
	# Four orbs over a second, then a rest.
	"orbs": 4, "cast": 1.0, "rest": 1.5,
	"orb_speed": [110.0, 165.0, 110.0], "orb_life": [3.0, 3.0, 4.0], "bounces": [false, false, true],
}

const TILE := 16.0

var state := State.COILED
var is_void := false
var _timer := 0.0
var _unseen := 99.0
var _t := 0.0
var _from_x := 0.0
var _to_x := 0.0
var _fired := 0


func setup() -> void:
	super.setup()
	is_void = enemy.creature_id == "snake_void"
	var r := enemy.rank
	var p: Dictionary = VOID if is_void else VENOM
	enemy.max_health = p.health[r]
	enemy.health = enemy.max_health
	speed_scale = 1.0
	enemy.damage_scale = 1.0
	if is_void:
		enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
	else:
		enemy.contact_hitbox.heart_damage = VENOM.bite
		enemy.contact_hitbox.hit_landed.connect(_on_bite)
	_t = randf() * TAU


func behave(delta: float) -> void:
	_timer -= delta
	_t += delta
	var c := cat_in_sight(COMMON.sight, COMMON.sight_height)
	if c:
		_unseen = 0.0
	else:
		_unseen += delta
		if _unseen <= COMMON.memory:
			c = cat()
	var engaged: bool = c != null and _unseen <= COMMON.memory
	sprite_shift = Vector2.ZERO
	match state:
		State.COILED, State.SLITHER:
			if not engaged:
				state = State.COILED
				enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 300.0 * delta)
				_sway()
				return
			var dx := c.global_position.x - enemy.global_position.x
			var dir := signf(dx)
			if dir != 0.0:
				enemy.facing = int(dir)
			if _in_reach(c):
				state = State.RATTLE
				_timer = COMMON.rattle
				enemy.velocity.x = 0.0
				return
			state = State.SLITHER
			if enemy.is_on_floor() and (not ground_ahead(dir, 8.0, 18.0) or wall_ahead(dir, 6.0)):
				enemy.velocity.x = 0.0  # never off an edge
			else:
				enemy.velocity.x = dir * COMMON.slither
		State.RATTLE:
			enemy.velocity.x = 0.0
			# A quick rattling shiver.
			sprite_shift = Vector2(sin(_t * 70.0) * 1.0, 0.0)
			if c and absf(c.global_position.x - enemy.global_position.x) > 2.0:
				enemy.facing = 1 if c.global_position.x > enemy.global_position.x else -1
			if _timer <= 0.0:
				if is_void:
					state = State.CAST
					_fired = 0
					_timer = 0.0
				else:
					_strike()
		State.STRIKE:
			var p := clampf(1.0 - _timer / VENOM.strike_time[enemy.rank], 0.0, 1.0)
			_slide_to(lerpf(_from_x, _to_x, p))
			squash = Vector2(1.35, 0.8)
			if _timer <= 0.0:
				state = State.RECOIL
				_timer = VENOM.recoil_time[enemy.rank]
				_to_x = enemy.global_position.x  # where the strike got to
		State.RECOIL:
			var p := clampf(1.0 - _timer / VENOM.recoil_time[enemy.rank], 0.0, 1.0)
			_slide_to(lerpf(_to_x, _from_x, p * p * (3.0 - 2.0 * p)))
			if _timer <= 0.0:
				state = State.REST
				_timer = VENOM.rest
		State.CAST:
			enemy.velocity.x = 0.0
			# Orbs at 0, 1/3, 2/3 and 1 s.
			var gap: float = VOID.cast / maxf(VOID.orbs - 1, 1)
			while _fired < VOID.orbs and _timer <= -gap * _fired:
				_fire(c)
				_fired += 1
			if _fired >= VOID.orbs:
				state = State.REST
				_timer = VOID.rest
		State.REST:
			enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 300.0 * delta)
			_sway()
			if _timer <= 0.0:
				state = State.COILED


func animation() -> StringName:
	match state:
		State.SLITHER:
			return &"move"
	return &"idle"


func charge() -> float:
	if state == State.RATTLE:
		return clampf(1.0 - _timer / COMMON.rattle, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.75, 0.45, 1.0) if is_void else Color(0.6, 1.0, 0.35)


func forget_cat() -> void:
	super.forget_cat()
	if state in [State.SLITHER, State.RATTLE, State.CAST]:
		state = State.COILED
	elif state == State.STRIKE:
		state = State.RECOIL
		_timer = VENOM.recoil_time[enemy.rank]
		_to_x = enemy.global_position.x


func _sway() -> void:
	squash = Vector2(1.0 + 0.04 * sin(_t * COMMON.sway), 1.0 - 0.03 * sin(_t * COMMON.sway))
	sprite_shift = Vector2(sin(_t * COMMON.sway * 0.5) * 1.0, 0.0)


func _in_reach(c: Node2D) -> bool:
	var d := c.global_position - enemy.global_position
	return absf(d.x) <= COMMON.reach_x and absf(d.y) <= COMMON.reach_y and signf(d.x) == float(enemy.facing)


# --- snake_venom ---------------------------------------------------------------------

func _strike() -> void:
	state = State.STRIKE
	_timer = VENOM.strike_time[enemy.rank]
	_from_x = enemy.global_position.x
	_to_x = _from_x + float(enemy.facing) * VENOM.lunge[enemy.rank] * TILE
	enemy.sprite.attack()


## Moves it along the floor to `x`, stopping at walls and edges.
func _slide_to(x: float) -> void:
	var want := x - enemy.global_position.x
	if absf(want) < 0.01:
		enemy.velocity.x = 0.0
		return
	var dir := signf(want)
	if enemy.is_on_floor() and (not ground_ahead(dir, 6.0, 18.0) or wall_ahead(dir, 4.0)):
		enemy.velocity.x = 0.0
		return
	enemy.velocity.x = want * float(Engine.physics_ticks_per_second)


func _on_bite(target: Node) -> void:
	var victim := target as Player
	if victim == null and target:
		victim = target.get_parent() as Player
	if victim:
		victim.poison(VENOM.poison_ticks, VENOM.poison_every, VENOM.poison_amount)


# --- snake_void ---------------------------------------------------------------------

func _fire(c: Node2D) -> void:
	enemy.sprite.attack()
	squash = Vector2(0.85, 1.15)
	var mouth := enemy.global_position + Vector2(float(enemy.facing) * enemy.art_size.x * 0.3, -enemy.art_size.y * 0.75)
	var aim := (c.global_position + Vector2(0.0, -12.0) - mouth).normalized() if c else Vector2(float(enemy.facing), 0.0)
	var orb := VoidOrb.new()
	orb.velocity = aim * VOID.orb_speed[enemy.rank]
	orb.life = VOID.orb_life[enemy.rank]
	orb.bounces = VOID.bounces[enemy.rank]
	enemy.get_parent().add_child(orb)
	orb.global_position = mouth
