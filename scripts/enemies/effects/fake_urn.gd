class_name FakeUrn
extends Area2D
## The decoy an ultra mimic_grave leaves where it ambushed: the same urn or
## headstone, but it never twitches (the tell). The cat touching it makes it
## burst into a puff of grave dirt: 1 heart if the puff catches the cat.
## Then it's gone.

var headstone := false
var _burst := false
var _puff: Hitbox
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(14.0, 18.0)
	shape.shape = box
	shape.position = Vector2(0.0, -9.0)
	add_child(shape)


func _physics_process(delta: float) -> void:
	if _burst:
		_age += delta
		queue_redraw()
		if _age > 0.15 and _puff:
			_puff.deactivate()
		if _age > 0.5:
			queue_free()
		return
	for body in get_overlapping_bodies():
		if body is Player:
			_burst_open()
			return


func _burst_open() -> void:
	_burst = true
	set_deferred(&"monitoring", false)
	_puff = Hitbox.new()
	_puff.collision_layer = 0
	_puff.collision_mask = 16
	_puff.damage = 1
	_puff.knockback_force = 140.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	shape.position = Vector2(0.0, -9.0)
	_puff.add_child(shape)
	add_child(_puff)
	_puff.activate()
	queue_redraw()


func _draw() -> void:
	if not _burst:
		if headstone:
			PropArt.headstone(self, Vector2.ZERO)
		else:
			PropArt.urn(self, Vector2.ZERO)
		return
	# A puff of dirt, spreading and fading.
	var t := clampf(_age / 0.5, 0.0, 1.0)
	for i in 10:
		var a := TAU * i / 10.0 + i * 0.7
		var at := Vector2(cos(a), sin(a) * 0.7) * (4.0 + 16.0 * t) + Vector2(0.0, -9.0)
		var c := DirtClod.DIRT if i % 2 == 0 else DirtClod.DIRT_LIGHT
		c.a = 1.0 - t
		var size := snappedf(5.0 * (1.0 - t * 0.5), 1.0)
		draw_rect(Rect2((at - Vector2(size, size) / 2.0).round(), Vector2(size, size)), c)
