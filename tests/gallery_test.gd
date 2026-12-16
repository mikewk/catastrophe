extends Node
## Checks the test room's bestiary gallery: every creature in creatures.json is
## placed, animates, and can be defeated (death animation, then removed) --
## a quick check that the whole pack loads and plays in a real room. (What
## each type does is ai_test's job; with their AI, plenty roam off.)
##   godot --headless res://tests/gallery_test.tscn

## The gallery starts through the doorway at map column 80.
const GALLERY_START_X := 80 * 16

var _failures: Array[String] = []


func _ready() -> void:
	var game: Node = load("res://scenes/main/game.tscn").instantiate()
	game.start_room = load("res://scenes/rooms/test_room.tscn")  # Not the AI arena.
	add_child(game)
	game.player.global_position = Vector2(40, 672)  # Keep the cat out of the gallery.
	await _frames(5)

	var enemies: Array[BestiaryEnemy] = []
	for n in game.current_room.get_node("Entities").get_children():
		if n is BestiaryEnemy and n.global_position.x > GALLERY_START_X:
			enemies.append(n)
	var ids := enemies.map(func(e: BestiaryEnemy) -> String: return e.creature_id)
	for id in Bestiary.all_ids():
		_check(id in ids, "%s is in the gallery" % id, true)
	_check(enemies.size() == Bestiary.all_ids().size(), "%d creatures placed" % enemies.size())

	await _frames(60)  # A second to get going.
	var still := 0
	for e in enemies:
		if not (is_instance_valid(e) and e.sprite.is_playing()):
			still += 1
			_check(false, "%s animates" % e.creature_id, true)
	_check(still == 0, "every creature animates")

	# Defeat everything: each should play its death animation, then disappear.
	var hit := Hitbox.new()
	hit.damage = 99
	add_child(hit)
	# beetle_iron can't be hurt (it's for pogo puzzles): it shrugs this off.
	var immune := enemies.filter(func(e: BestiaryEnemy) -> bool: return e.immune)
	enemies.assign(enemies.filter(func(e: BestiaryEnemy) -> bool: return not e.immune))
	for e in enemies + immune:
		# (a hidden hand can't be hit until it comes out: this is out of hiding)
		e.hurtbox.invulnerable = false
		e.hurtbox.receive_hit(hit)
	await _frames(10)
	_check(immune.all(func(e: BestiaryEnemy) -> bool: return is_instance_valid(e) and not e.dead),
			"creatures that can't be hurt survive (%d)" % immune.size())
	var dying := enemies.filter(func(e: BestiaryEnemy) -> bool:
		return is_instance_valid(e) and e.sprite.animation == &"death")
	_check(dying.size() == enemies.size(), "defeated creatures play their death animation (%d/%d)" % [dying.size(), enemies.size()])
	await _frames(60)
	var remaining := enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e))
	_check(remaining.is_empty(), "creatures are removed after dying (%d left)" % remaining.size())

	print("\n%d check(s) failed" % _failures.size() if _failures else "\nAll checks passed")
	get_tree().quit(1 if _failures else 0)


func _check(ok: bool, what: String, quiet_when_ok := false) -> void:
	if not ok:
		_failures.append(what)
	if not (ok and quiet_when_ok):
		print(("  ok   " if ok else "  FAIL ") + what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
