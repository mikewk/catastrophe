class_name BestiaryEnemy
extends Enemy
## An enemy drawn with a creature from the BESTIARY pack. Set `creature_id`
## and `movement`; the sprite placement, body size and (by default) health are
## worked out from the creature's artwork.
##
## Animations: move/idle while patrolling, attack when the cat comes close,
## hit when struck, and death before the enemy is removed. A hit also washes
## the sprite with a flash, and an AI's charge() shows as a glowing aura
## (both shaders/hit_flash.gdshader).

enum Movement { WALK, FLY, STATIC }

## Creatures that hover, and ones that stay rooted in place. Everything else walks.
const FLYING_PREFIXES := ["bat_", "crow_", "ghost_", "imp_", "wisp_", "eye_",
		"skull_", "shade_", "wraith_"]
const STATIC_PREFIXES := ["mimic_", "fungus_", "hand_", "bonepile_"]
const HIT_FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
## Behaviours by enemy type (the first part of the creature id). A type with
## one gets it as a child (EnemyAI) that moves it; others use `movement`.
const AI_SCRIPTS := {
	"slime": "res://scripts/enemies/ai/slime_ai.gd",
	"ooze": "res://scripts/enemies/ai/ooze_ai.gd",
	"cube": "res://scripts/enemies/ai/cube_ai.gd",
	"bat": "res://scripts/enemies/ai/bat_ai.gd",
	"ghost": "res://scripts/enemies/ai/ghost_ai.gd",
	"wisp": "res://scripts/enemies/ai/wisp_ai.gd",
	"spider": "res://scripts/enemies/ai/spider_ai.gd",
	"beetle": "res://scripts/enemies/ai/beetle_ai.gd",
	"rat": "res://scripts/enemies/ai/rat_ai.gd",
	"grub": "res://scripts/enemies/ai/grub_ai.gd",
	"snake": "res://scripts/enemies/ai/snake_ai.gd",
	"hand": "res://scripts/enemies/ai/hand_ai.gd",
	"crow": "res://scripts/enemies/ai/crow_ai.gd",
	"skull": "res://scripts/enemies/ai/skull_ai.gd",
	"skeleton": "res://scripts/enemies/ai/skeleton_ai.gd",
	"bonepile": "res://scripts/enemies/ai/bonepile_ai.gd",
	"shade": "res://scripts/enemies/ai/shade_ai.gd",
	"mimic": "res://scripts/enemies/ai/mimic_ai.gd",
	"eye": "res://scripts/enemies/ai/eye_ai.gd",
	"fungus": "res://scripts/enemies/ai/fungus_ai.gd",
	"jelly": "res://scripts/enemies/ai/jelly_ai.gd",
	"imp": "res://scripts/enemies/ai/imp_ai.gd",
}
## Types drawn bigger than the pack's art (whole numbers keep the pixels
## square). The cube is doubled so a cat fits right inside it.
const ART_SCALE := {
	"cube": 2.0,
}

@export var creature_id := "rat_grey"
@export var movement := Movement.WALK
## Flyers patrol this far either side of where they spawn.
@export var patrol_range := 40.0
## Distance at which the creature plays its attack animation at the cat.
@export var attack_range := 40.0
@export var attack_cooldown := 1.6
## Drawn (and sized) this much bigger or smaller than usual: a jelly_venom's
## smaller splits.
@export var size_scale := 1.0
## A named enemy's id (data/quests.json, "foes"): its name shows over it, and
## once beaten it never comes back.
@export var foe_id := ""

## Opaque area of each creature's first idle frame, shared between instances.
static var _bounds_cache: Dictionary[String, Rect2] = {}

var sprite: Bestiary
var _sprite_offset := Vector2.ZERO
var _home := Vector2.ZERO
var _attack_timer := 0.0
var _bob_time := 0.0
var _player: Node2D
var _flash_material: ShaderMaterial
var ai: EnemyAI
## It knows the cat's about, and comes for it from much further off than it
## would (an Ambush's).
var hunting := false
## Size of the creature's artwork (its opaque pixels, after art_scale), feet
## at the origin.
var art_size := Vector2.ZERO
var art_scale := 1.0


## The usual way a creature moves, from its id.
## A new creature `id` of `rank`, standing at `pos` (in the world) in
## `parent` (an enemy raised or left behind by another, mid-game).
## An eye_blood's own list of the creature ids it calls in as reinforcements,
## overriding its zone's (ZonePools); empty: the zone's.
@export var reinforcements := PackedStringArray()


## `size` scales it (size_scale), and `meta` is set on it before it's ready,
## for its AI to read (a decoy's original, a split jelly's generation).
static func spawn(parent: Node, id: String, rank: Enemy.Rank, pos: Vector2, size := 1.0, meta := {}) -> BestiaryEnemy:
	var enemy := (load("res://scenes/enemies/bestiary_enemy.tscn") as PackedScene).instantiate() as BestiaryEnemy
	enemy.creature_id = id
	enemy.movement = movement_for(id)
	enemy.rank = rank
	enemy.size_scale = size
	for key: StringName in meta:
		enemy.set_meta(key, meta[key])
	enemy.name = id.to_pascal_case()
	enemy.position = (parent as Node2D).to_local(pos) if parent is Node2D else pos
	parent.add_child(enemy)
	return enemy


static func movement_for(id: String) -> Movement:
	for prefix: String in FLYING_PREFIXES:
		if id.begins_with(prefix):
			return Movement.FLY
	for prefix: String in STATIC_PREFIXES:
		if id.begins_with(prefix):
			return Movement.STATIC
	return Movement.WALK


func _ready() -> void:
	flying = movement == Movement.FLY
	_home = global_position
	_bob_time = randf() * TAU
	facing = -1 if randf() < 0.5 else 1
	if foe_id != "":
		size_scale = float(QuestData.foe(foe_id).get("size", 1.0))

	var frames := Bestiary.load_frames(creature_id)
	if frames == null:
		push_error("BestiaryEnemy: unknown creature " + creature_id)
		queue_free()
		return
	var cell := frames.get_frame_texture(&"idle", 0).get_size()
	art_scale = ART_SCALE.get(creature_id.get_slice("_", 0), 1.0) * size_scale
	var used := _opaque_bounds(creature_id, frames)
	art_size = used.size * art_scale
	if max_health <= 0:
		max_health = 8 if cell.x >= 48 else 3

	# Sprite: feet (bottom of the artwork) at the origin, centred horizontally.
	sprite = Bestiary.new()
	sprite.creature_id = creature_id
	sprite.start_state = &"idle"
	_sprite_offset = Vector2(cell.x / 2.0 - used.get_center().x, cell.y / 2.0 - used.end.y) * art_scale
	sprite.position = _sprite_offset
	sprite.scale = Vector2.ONE * art_scale
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	sprite.material = _flash_material
	add_child(sprite)

	# Collision shapes sized from the artwork.
	_set_box($CollisionShape2D, art_size * Vector2(0.6, 0.7), true)
	_set_box($Hurtbox/CollisionShape2D, art_size * 0.85, false, art_size.y)
	_set_box($ContactHitbox/CollisionShape2D, art_size * 0.6, false, art_size.y)

	super._ready()
	if foe_id != "":
		# Its name, over its health bar.
		var label := PixelText.new(QuestData.foe(foe_id).get("name", ""), 8, Color("ffcf6a"))
		label.position = Vector2(-roundf(label.size.x / 2.0), -art_size.y - 24.0)
		label.z_index = 4
		add_child(label)
		defeated.connect(label.hide)
	var type := creature_id.get_slice("_", 0)
	if AI_SCRIPTS.has(type):
		ai = load(AI_SCRIPTS[type]).new()
		ai.name = "AI"
		ai.enemy = self
		add_child(ai)
		ai.setup()
		_flash_material.set_shader_parameter(&"aura_color", ai.charge_color())


## Sets a parameter of the sprite's shader (hit_flash.gdshader), e.g. an
## AI's own effect on its sprite.
func set_shader(param: StringName, value: Variant) -> void:
	if _flash_material:
		_flash_material.set_shader_parameter(param, value)


func _set_box(shape_node: CollisionShape2D, size: Vector2, from_feet: bool, art_height := 0.0) -> void:
	var box := RectangleShape2D.new()
	box.size = size.max(Vector2(6, 6))
	shape_node.shape = box
	# Body sits on the feet; hurt/contact boxes are centred on the artwork.
	shape_node.position = Vector2(0, -size.y / 2.0 if from_feet else -art_height / 2.0)


static func _opaque_bounds(id: String, frames: SpriteFrames) -> Rect2:
	if not _bounds_cache.has(id):
		var image := frames.get_frame_texture(&"idle", 0).get_image()
		_bounds_cache[id] = Rect2(image.get_used_rect())
	return _bounds_cache[id]


func _process(_delta: float) -> void:
	if _flash_material:
		_flash_material.set_shader_parameter(&"flash", 1.0 if is_flashing() else 0.0)
		_flash_material.set_shader_parameter(&"aura", ai.charge() if ai and not dead else 0.0)
		if ai:
			_flash_material.set_shader_parameter(&"clip_mode", ai.clip_mode)
			_flash_material.set_shader_parameter(&"clip_y", ai.clip_y)
		if ai:
			_flash_material.set_shader_parameter(&"aura_color", ai.charge_color())


func _behave(delta: float) -> void:
	if ai:
		ai.behave(delta)
		if dead:
			return  # it died during its own move (a wisp_ember's burst): leave the death animation be
		_update_sprite()
		return
	_attack_timer -= delta
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")

	match movement:
		Movement.WALK:
			if is_on_floor() and (is_on_wall() or _ledge_ahead()):
				facing = -facing
			velocity.x = facing * move_speed
		Movement.FLY:
			_bob_time += delta
			if is_on_wall() or (global_position.x - _home.x) * facing > patrol_range:
				facing = -facing
			velocity.x = facing * move_speed
			var target_y := _home.y + sin(_bob_time * 2.0) * 6.0
			velocity.y = (target_y - global_position.y) * 4.0
		Movement.STATIC:
			velocity.x = 0.0
			if _player:
				facing = 1 if _player.global_position.x > global_position.x else -1

	if _player and _attack_timer <= 0.0 and global_position.distance_to(_player.global_position) < attack_range:
		_attack_timer = attack_cooldown
		sprite.attack()
	_update_sprite()


func _update_sprite() -> void:
	# The pack's side-on creatures face left, so mirror them when facing right.
	sprite.flip_h = facing > 0
	# Squash and stretch about the feet: the offset scales with the sprite.
	var squash := ai.squash if ai else Vector2.ONE
	sprite.scale = squash * art_scale
	sprite.position = Vector2(-_sprite_offset.x if sprite.flip_h else _sprite_offset.x, _sprite_offset.y) * squash
	if ai:
		sprite.position += ai.sprite_shift
	var state := sprite.current_state()
	if state in [&"attack", &"hit"] and sprite.is_playing():
		return
	var want := ai.animation() if ai else (&"move" if movement == Movement.FLY or absf(velocity.x) > 1.0 else &"idle")
	if state != want or not sprite.is_playing():
		sprite.play_state(want)


func _on_hit_received(hitbox: Hitbox) -> void:
	var before := health
	super._on_hit_received(hitbox)
	if not dead and health < before:
		sprite.hurt()
		if ai:
			ai.on_hit(hitbox)


func _on_defeated() -> void:
	sprite.die()
	await sprite.died
	queue_free()
