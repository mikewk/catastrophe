class_name BloodFall
extends Node2D
## A drop of blood falling from an elite or ultra shade_blood to the ground
## below, where it splashes into a puddle (BloodDrop). Just for show: only
## the puddle hurts. It falls under gravity to `ground_y`, stretching as it
## speeds up, and drips off the shade with a little bead first.

const RED := Color(0.55, 0.03, 0.07)
const SHINE := Color(0.95, 0.35, 0.35)
const GRAVITY := 600.0

var ground_y := 0.0
var puddle_life := 1.2
var velocity := Vector2(0.0, 20.0)


func _init() -> void:
	z_index = 1


func _physics_process(delta: float) -> void:
	velocity.y += GRAVITY * delta
	global_position += velocity * delta
	if global_position.y >= ground_y:
		var puddle := BloodDrop.new()
		puddle.life = puddle_life
		get_parent().add_child(puddle)
		puddle.global_position = Vector2(global_position.x, ground_y)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	# A drop that stretches as it falls faster.
	var stretch := clampf(velocity.y / 220.0, 0.0, 1.0)
	var h := snappedf(2.0 + 3.0 * stretch, 1.0)
	draw_rect(Rect2(-1.0, -h, 2.0, h), RED)
	draw_rect(Rect2(-1.0, -h, 1.0, 1.0), SHINE)
