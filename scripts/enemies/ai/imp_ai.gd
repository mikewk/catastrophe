class_name ImpAI
extends EnemyAI
## Imps fly, through one-way platforms (walls stop them).
##
## imp_ember (the thief): flits about erratically near home. With the cat
## in view within 8 tiles, it winds up (an orange glow) and dives at it.
## Reaching the cat, it snatches 25 energy (no damage) and the cat's energy
## won't refill for 4 s (GameState.sicken); a cat with no energy to take
## gets a 1-heart bite instead. Then it flees with the energy glowing in
## its claws: killed within 4 s it drops it as an orb (EnergyOrb) to pick
## up; after that it's gone, and the imp flies home and comes back for
## more. Harmless to touch except while diving. 3 health.
##
## imp_void (the trickster): with the cat in view within 10 tiles, it
## hovers 3 to 5 tiles from it and a little above, throwing a void spark at
## it every 2 s (ImpShot: half a heart). Every 6 s it splits off a decoy
## (it keeps at most 1): an identical copy that moves and throws too, but
## whose sparks do nothing. One hit pops a decoy, and they all pop when the
## real one dies. The tells: every imp_void blinks now and then, together,
## except the real one blinks a beat late; decoys shimmer faintly every
## 1.5 s, like a heat haze; and only the real one casts a shadow on the
## ground below. Harmless to touch. 3 health.
##
## Ranks:
## - imp_ember: elite 4 health, flees 50% faster; ultra 6 health (fleeing
##   as fast), and flings small fireballs back at the cat as it flees (half
##   a heart each).
## - imp_void: elite 4 health, starts with 2 decoys and splits off more
##   (every 6 s) to keep 2; ultra 5 health, 3 decoys, and hit, it swaps
##   places with one of them.

enum State { FLIT, WIND, DIVE, FLEE, RETURN, IDLE, HOVER }

const TILE := 16.0
const SOLID := 1

const EMBER := {
	"health": [3, 4, 6], "sight": 8.0 * TILE,
	"flit": 2.0 * TILE, "flit_speed": 80.0, "flit_every": [0.25, 0.6],
	"wind": 0.35, "dive_speed": 210.0, "dive_time": 0.9,
	"steal": 25.0, "no_refill": 4.0, "carry": 4.0, "bite": 1.0,
	"flee_speed": [90.0, 135.0, 135.0], "return_speed": 70.0, "rearm": 1.5,
	"fireballs": [false, false, true], "fireball_every": 0.7, "fireball_speed": 120.0,
}

const VOID := {
	"health": [3, 4, 5], "notice": 10.0 * TILE, "lose": 2.0,
	"keep": [3.0 * TILE, 5.0 * TILE], "above": [1.5 * TILE, 3.0 * TILE],
	"speed": 70.0, "retarget": [1.0, 2.0],
	"throw_every": 2.0, "wind": 0.4, "spark_speed": 100.0,
	"decoy_every": 6.0, "decoys": [1, 2, 3], "start_decoys": [0, 2, 3],
	"swap": [false, false, true],
	# The tells.
	"blink_every": 2.5, "blink": 0.12, "blink_late": 0.25,
	"shimmer_every": 1.5, "shimmer": 0.3, "shadow_reach": 10.0 * TILE,
}

const CARRY := Color(1.0, 0.85, 0.4)
const CARRY_GLOW := Color(1.0, 0.55, 0.15, 0.5)
const SHADOW := Color(0.0, 0.0, 0.0, 0.5)

var is_ember := true
var state := State.IDLE
var _timer := 0.0
var _home := Vector2.ZERO
var _target := Vector2.ZERO
var _rearm := 0.0
var _unseen := 99.0
# imp_ember
var _dive_dir := Vector2.ZERO
var _carried := 0.0
var _carry_time := 0.0
var _fire_cd := 0.0
# imp_void
var is_decoy := false
## The real imp_void (a decoy's), or the real one itself.
var real: BestiaryEnemy
var decoys: Array = []
var _throw_cd := 0.0
var _decoy_cd := 0.0
var _side := 1.0
var _retarget := 0.0
var _shimmer_offset := 0.0
var _shadow_at := Vector2.INF


func setup() -> void:
	super.setup()
	is_ember = enemy.creature_id == "imp_ember"
	var r := enemy.rank
	enemy.flying = true
	enemy.collision_mask = SOLID  # walls, not one-way platforms
	enemy.damage_scale = 1.0
	# Harmless to touch: the contact box only finds the cat for an
	# imp_ember's dive (_reached_cat), which bites (or steals) by itself.
	enemy.contact_hitbox.deactivate()
	_home = enemy.global_position
	_target = _home
	if is_ember:
		enemy.max_health = EMBER.health[r]
		enemy.contact_hitbox.damage = 1
		enemy.contact_hitbox.heart_damage = EMBER.bite
		enemy.defeated.connect(_drop_energy)
		state = State.FLIT
	else:
		_side = 1.0 if randf() < 0.5 else -1.0
		_throw_cd = randf_range(0.5, VOID.throw_every)
		_shimmer_offset = randf() * VOID.shimmer_every
		if enemy.has_meta(&"decoy_of"):
			is_decoy = true
			real = enemy.get_meta(&"decoy_of")
			enemy.max_health = 1
			enemy.heal_chance = 0.0
			enemy.defeated.connect(_pop_decoy)
			state = State.IDLE
		else:
			real = enemy
			enemy.max_health = VOID.health[r]
			enemy.defeated.connect(_pop_all)
			_decoy_cd = VOID.decoy_every
			for i in VOID.start_decoys[r]:
				_split_decoy.call_deferred(true)
	enemy.health = enemy.max_health


func behave(delta: float) -> void:
	_timer -= delta
	_rearm -= delta
	if is_ember:
		_behave_ember(delta)
	else:
		_behave_void(delta)
	queue_redraw()


func animation() -> StringName:
	if state in [State.WIND, State.DIVE]:
		return &"attack"
	if state == State.HOVER and _throw_cd < VOID.wind:
		return &"attack"
	return &"move"


func charge() -> float:
	if state == State.WIND:
		return clampf(1.0 - _timer / EMBER.wind, 0.0, 1.0)
	if not is_ember and state == State.HOVER and _throw_cd < VOID.wind:
		return clampf(1.0 - _throw_cd / VOID.wind, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(1.0, 0.55, 0.15) if is_ember else Color(0.7, 0.4, 1.0)


func forget_cat() -> void:
	super.forget_cat()
	if is_ember:
		if state in [State.WIND, State.DIVE]:
			state = State.RETURN
	else:
		state = State.IDLE
		_home = enemy.global_position


func on_hit(_hitbox: Hitbox) -> void:
	if not is_ember and not is_decoy and VOID.swap[enemy.rank]:
		_swap()


# --- imp_ember ---------------------------------------------------------------------

func _behave_ember(delta: float) -> void:
	var r := enemy.rank
	var c := cat()
	if _carried > 0.0:
		_carry_time -= delta
		if _carry_time <= 0.0:
			_carried = 0.0  # spent: gone for good
	match state:
		State.FLIT:
			_flit(delta)
			if _rearm <= 0.0 and cat_in_sight(EMBER.sight, EMBER.sight):
				state = State.WIND
				_timer = EMBER.wind
				enemy.velocity = Vector2.ZERO
		State.WIND:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 0.3)
			squash = Vector2(1.0 + 0.06 * sin(_timer * 70.0), 1.0)
			if c:
				_face(c.global_position.x - enemy.global_position.x)
			if _timer <= 0.0:
				if c == null:
					state = State.RETURN
					return
				_dive_dir = (_middle_of(c) - _middle()).normalized()
				state = State.DIVE
				_timer = EMBER.dive_time
		State.DIVE:
			enemy.velocity = _dive_dir * EMBER.dive_speed * speed_scale
			_face(_dive_dir.x)
			if _reached_cat():
				return
			if _timer <= 0.0 or enemy.get_slide_collision_count() > 0:
				state = State.RETURN
				_rearm = EMBER.rearm
		State.FLEE:
			var away := Vector2(signf(enemy.global_position.x - c.global_position.x), -0.6).normalized() if c else Vector2.UP
			if away.x == 0.0:
				away = Vector2(-1.0, -0.6).normalized()
			enemy.velocity = enemy.velocity.lerp(away * EMBER.flee_speed[r], 0.15)
			if enemy.is_on_wall():
				enemy.velocity.y = -EMBER.flee_speed[r]  # up and over
			_face(enemy.velocity.x)
			if EMBER.fireballs[r] and c:
				_fire_cd -= delta
				if _fire_cd <= 0.0:
					_fire_cd = EMBER.fireball_every
					_shoot(c, true, false, EMBER.fireball_speed)
			if _carried <= 0.0:
				state = State.RETURN
				_rearm = EMBER.rearm
		State.RETURN:
			var to := _home - enemy.global_position
			enemy.velocity = to.limit_length(EMBER.return_speed * speed_scale)
			_face(to.x)
			if to.length() < 6.0:
				state = State.FLIT
				_timer = 0.0


## Darting about near home: quick hops between random spots.
func _flit(_delta: float) -> void:
	if _timer <= 0.0:
		# Each dart to the other side of home from where it is, up or down a bit.
		var side := -signf(enemy.global_position.x - _home.x)
		if side == 0.0:
			side = 1.0 if randf() < 0.5 else -1.0
		_target = _home + Vector2(side * randf_range(0.3, 1.0), randf_range(-0.6, 0.6)) * EMBER.flit
		_timer = randf_range(EMBER.flit_every[0], EMBER.flit_every[1])
	var to := _target - enemy.global_position
	enemy.velocity = enemy.velocity.lerp(to.limit_length(EMBER.flit_speed * speed_scale) * 2.0, 0.25)
	_face(enemy.velocity.x)


## Diving: touching the cat, it snatches its energy (or bites, with none to take).
func _reached_cat() -> bool:
	for area in enemy.contact_hitbox.get_overlapping_areas():
		if area is Hurtbox and area.get_parent() is Player:
			var p := area.get_parent() as Player
			if p.state == Player.State.DEAD:
				return false
			var take := minf(EMBER.steal, GameState.energy)
			if take >= 1.0:
				GameState.drain_energy(take)
				GameState.sicken(maxf(EMBER.no_refill, GameState.sick_time))
				_carried = take
				_carry_time = EMBER.carry
				_fire_cd = EMBER.fireball_every * 0.5
			else:
				(area as Hurtbox).receive_hit(enemy.contact_hitbox)
				_rearm = EMBER.rearm
			state = State.FLEE if _carried > 0.0 else State.RETURN
			squash = Vector2(1.3, 0.8)
			return true
	return false


func carrying() -> float:
	return _carried


## Killed while it still has the energy: it drops it.
func _drop_energy() -> void:
	if _carried <= 0.0:
		return
	var orb := EnergyOrb.new()
	orb.amount = _carried
	_carried = 0.0
	var parent := enemy.get_parent()
	var at := _middle()
	parent.add_child.call_deferred(orb)
	orb.set_deferred(&"global_position", at)


# --- imp_void ----------------------------------------------------------------------

func _behave_void(delta: float) -> void:
	var r := enemy.rank
	var c := cat()
	var seen := c != null and cat_in_sight(VOID.notice, VOID.notice) != null
	_unseen = 0.0 if seen else _unseen + delta
	match state:
		State.IDLE:
			_hover_home()
			if seen:
				state = State.HOVER
				_retarget = 0.0
		State.HOVER:
			if c == null or _unseen > VOID.lose:
				state = State.IDLE
				_home = enemy.global_position
				return
			_hover_near(c, delta)
			_throw_cd -= delta
			if _throw_cd <= 0.0:
				_throw_cd = VOID.throw_every
				_shoot(c, false, is_decoy, VOID.spark_speed)
				squash = Vector2(1.2, 0.85)
	if not is_decoy:
		decoys = decoys.filter(func(d) -> bool: return is_instance_valid(d) and not d.dead)
		if state == State.HOVER:
			_decoy_cd -= delta
			if _decoy_cd <= 0.0:
				_decoy_cd = VOID.decoy_every
				if decoys.size() < VOID.decoys[r]:
					_split_decoy(false)
	_tells()


func _hover_home() -> void:
	var t := GameState.game_time() + _shimmer_offset * 3.0
	var want := _home + Vector2(sin(t * 0.9) * 10.0, sin(t * 2.1) * 4.0)
	enemy.velocity = (want - enemy.global_position) * 3.0


## Hovering a few tiles to one side of the cat and above it, drifting
## between spots.
func _hover_near(c: Node2D, delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = randf_range(VOID.retarget[0], VOID.retarget[1])
		if randf() < 0.25:
			_side = -_side
		_target = Vector2(_side * randf_range(VOID.keep[0], VOID.keep[1]), -randf_range(VOID.above[0], VOID.above[1]))
	var want := c.global_position + _target
	var to := want - enemy.global_position
	enemy.velocity = enemy.velocity.lerp(to.limit_length(VOID.speed * speed_scale) * 1.5, 0.1)
	_face(c.global_position.x - enemy.global_position.x)


## A decoy splits off: it appears where the real one is and they dart apart.
## `at_start` (an elite's or ultra's first decoys): spread about it.
func _split_decoy(at_start: bool) -> void:
	if enemy.dead or not is_instance_valid(enemy.get_parent()):
		return
	var at := enemy.global_position
	if at_start:
		at += Vector2(randf_range(-1.0, 1.0) * 2.0 * TILE, randf_range(-1.0, 0.5) * TILE)
	var d := BestiaryEnemy.spawn(enemy.get_parent(), enemy.creature_id, enemy.rank, at, 1.0, {&"decoy_of": enemy})
	d.facing = enemy.facing
	for child in enemy.get_children():  # the arena's name label, so names don't give it away
		if child is Label:
			var label := (child as Label).duplicate() as Label
			d.add_child(label)
	decoys.append(d)
	var ai := d.ai as ImpAI
	ai.state = state
	ai._side = -_side
	ai._retarget = 0.0
	ai._throw_cd = randf_range(0.6, VOID.throw_every)
	if not at_start:
		var apart := Vector2(_side, -0.3).normalized() * 120.0
		enemy.velocity = apart
		d.velocity = Vector2(-apart.x, apart.y)
		_puff(at)


## Ultra, hit: it swaps places with one of its decoys.
func _swap() -> void:
	decoys = decoys.filter(func(d) -> bool: return is_instance_valid(d) and not d.dead)
	if decoys.is_empty():
		return
	var d: BestiaryEnemy = decoys.pick_random()
	var mine := enemy.global_position
	_puff(mine)
	_puff(d.global_position)
	enemy.global_position = d.global_position
	d.global_position = mine
	var v := enemy.velocity
	enemy.velocity = d.velocity
	d.velocity = v


func _pop_decoy() -> void:
	enemy.sprite.visible = false
	_puff(enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0))


func _pop_all() -> void:
	for d in decoys:
		if is_instance_valid(d) and not d.dead:
			d.health = 0
			d._die()
	decoys.clear()


func _puff(at: Vector2) -> void:
	var puff := ImpPuff.new()
	enemy.get_parent().add_child.call_deferred(puff)
	puff.set_deferred(&"global_position", at)


## The tells: the blink (the real one a beat late), a decoy's shimmer, and
## the real one's shadow.
func _tells() -> void:
	var t := GameState.game_time()
	var late: float = 0.0 if is_decoy else VOID.blink_late
	var b := fmod(t - late + VOID.blink_every * 4.0, VOID.blink_every)
	enemy.set_shader(&"blink", 1.0 if b < VOID.blink else 0.0)
	if is_decoy:
		var s := fmod(t + _shimmer_offset, VOID.shimmer_every)
		var amount := sin(PI * s / VOID.shimmer) if s < VOID.shimmer else 0.0
		enemy.set_shader(&"shimmer", amount)
		enemy.set_shader(&"shimmer_phase", t * 14.0)
		_shadow_at = Vector2.INF
	else:
		enemy.set_shader(&"shimmer", 0.0)
		var from := enemy.global_position
		var hit := get_world_2d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, VOID.shadow_reach), SOLID | 64))
		_shadow_at = hit.position if not hit.is_empty() else Vector2.INF


func is_blinking() -> bool:
	var t := GameState.game_time()
	var late: float = 0.0 if is_decoy else VOID.blink_late
	return fmod(t - late + VOID.blink_every * 4.0, VOID.blink_every) < VOID.blink


func has_shadow() -> bool:
	return _shadow_at != Vector2.INF


# --- Shared ------------------------------------------------------------------------

func _shoot(c: Node2D, fire: bool, harmless: bool, speed: float) -> void:
	var shot := ImpShot.new()
	shot.fire = fire
	shot.harmless = harmless
	var from := _middle()
	shot.velocity = (_middle_of(c) - from).normalized() * speed
	enemy.get_parent().add_child(shot)
	shot.global_position = from


func _face(dx: float) -> void:
	if absf(dx) > 1.0:
		enemy.facing = 1 if dx > 0.0 else -1


func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _middle_of(c: Node2D) -> Vector2:
	return c.global_position + Vector2(0.0, -10.0)


func _draw() -> void:
	if enemy.dead:
		return
	if _carried > 0.0:
		# The stolen energy, glowing in its claws.
		var at := Vector2(0.0, -enemy.art_size.y * 0.3)
		var pulse := 1.0 + 0.3 * sin(GameState.game_time() * 10.0)
		draw_circle(at, 4.0 * pulse, CARRY_GLOW)
		draw_circle(at, 2.0, CARRY)
	if _shadow_at != Vector2.INF:
		var at := to_local(_shadow_at)
		var height := _shadow_at.y - enemy.global_position.y
		var fade := clampf(1.0 - height / VOID.shadow_reach, 0.2, 1.0)
		var c := SHADOW
		c.a *= fade
		var w := roundf(12.0 * (0.6 + 0.4 * fade))
		draw_rect(Rect2(at + Vector2(-w / 2.0, -2.0), Vector2(w, 2.0)), c)
		draw_rect(Rect2(at + Vector2(-w / 2.0 + 2.0, -3.0), Vector2(w - 4.0, 1.0)), c)
