class_name FearDrops
extends Node2D
## Drops of sweat spurting from a frightened head, drawn in code: `count` drops thrown up and fanned
## out, falling back and fading out over `time` s, then freed.

@export var count: int = 1
## Time (s) the drops last.
@export var time: float = 0.5
## Speed (px/s) they are thrown up at, and the gravity (px/s²) that brings them down.
@export var speed: float = 45.0
@export var gravity: float = 220.0
## Angle (degrees) between the outer drops of the fan, and the random tilt of each drop.
@export var fan: float = 80.0
@export var tilt: float = 10.0
@export var color: Color = Color("8fd3ff")

var _age: float = 0.0
var _velocities: Array[Vector2] = []


func _ready() -> void:
	for i in count:
		var angle := 0.0 if count == 1 else lerpf(-fan, fan, float(i) / (count - 1)) / 2.0
		angle += randf_range(-tilt, tilt)
		_velocities.append(Vector2.UP.rotated(deg_to_rad(angle)) * speed)


func _process(delta: float) -> void:
	_age += delta
	if _age >= time:
		queue_free()
		return
	queue_redraw()


## Each drop is 1 px wide and 2 px tall, fading out over the second half of its life.
func _draw() -> void:
	var alpha := clampf(2.0 - 2.0 * _age / time, 0.0, 1.0)
	for velocity in _velocities:
		var point := (velocity * _age + Vector2(0, gravity * _age * _age / 2.0)).round()
		draw_rect(Rect2(point, Vector2(1, 2)), Color(color, color.a * alpha))
