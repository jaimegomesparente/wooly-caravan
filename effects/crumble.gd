class_name Crumble
extends CPUParticles2D
## One burst of square crumbs that jump and fall back, then frees itself (a clod breaking up).

## Placed at a point on the ground, the burst starts this high (px) above it: sorted in depth there
## (in a y-sorted parent), so a tree in front hides it, like the clod.
var height: float = 0.0


func _ready() -> void:
	if height != 0.0:
		emission_shape = EMISSION_SHAPE_POINTS
		emission_points = PackedVector2Array([Vector2(0.0, -height)])
	finished.connect(queue_free)
	restart()
