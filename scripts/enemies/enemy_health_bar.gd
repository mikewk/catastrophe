class_name EnemyHealthBar
extends Node2D
## A small health bar over an enemy, shown once it has taken damage. The fill
## shrinks with the health left and shades from green (full) through yellow
## (half) to red (nearly gone). The border shows the enemy's rank: a plain
## dark outline for normal, silver for elite, gold for ultra.
##
## Drawn centred on the node's origin, which the Enemy puts just above its
## hurtbox.

const GREEN := Color("4cd65a")
const YELLOW := Color("f2d03c")
const RED := Color("e0403a")
const BACKING := Color("2a1f26")
const OUTLINE := Color("14101a")
const SILVER := Color("c9d1db")
const GOLD := Color("f0c040")
const HEIGHT := 2

## Inner width of the bar in pixels (the fill at full health).
var width := 18
var rank := Enemy.Rank.NORMAL
var ratio := 1.0


func _ready() -> void:
	z_index = 10  # Over the creature's sprite.
	visible = false


## Updates the bar from health / max_health; hidden until the enemy is hurt,
## and once it's dead.
func show_health(health: int, max_health: int, dead: bool) -> void:
	ratio = clampf(float(health) / maxf(1.0, float(max_health)), 0.0, 1.0)
	visible = not dead and health < max_health
	queue_redraw()


## The fill colour for a fraction of health left: green to yellow from full
## to half, then yellow to red from half to empty.
static func color_for(fraction: float) -> Color:
	if fraction >= 0.5:
		return YELLOW.lerp(GREEN, (fraction - 0.5) * 2.0)
	return RED.lerp(YELLOW, fraction * 2.0)


func _draw() -> void:
	var inner := Rect2(-width / 2, -HEIGHT / 2, width, HEIGHT)
	# Elite and ultra get a metal frame inside the dark outline.
	var metal := SILVER if rank == Enemy.Rank.ELITE else (GOLD if rank == Enemy.Rank.ULTRA else Color.TRANSPARENT)
	var frame := inner.grow(1)
	if metal.a > 0.0:
		draw_rect(frame.grow(1), OUTLINE)
		draw_rect(frame, metal)
	else:
		draw_rect(frame, OUTLINE)
	draw_rect(inner, BACKING)
	if ratio > 0.0:
		var fill := maxi(1, roundi(width * ratio))
		draw_rect(Rect2(inner.position, Vector2(fill, HEIGHT)), color_for(ratio))
