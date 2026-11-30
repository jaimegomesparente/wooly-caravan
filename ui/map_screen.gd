class_name MapScreen
extends CanvasLayer
## The run's map (`TripMap`, kept by `RunManager`), read left to right, over a dark veil: the
## column the flock stands on at the left, the next ones on its right; the path already walked is
## drawn solid, the other links dotted. One of the nodes linked to the current one is clicked, then
## the screen fades out (`chosen`). It opens before the run's first trip (the game paused while
## choosing) and after the shop between two trips (the game goes on behind).
## Nodes are drawn from `node_sheet` when it is set (a column per kind of node, a row per state:
## reachable, walked, other), otherwise as plain shapes; the current and hovered rings, the links
## and the veil are drawn in code.

signal chosen

## Rows of `node_sheet`.
enum State { REACHABLE, WALKED, OTHER }

## Time (s) of the veil's fade in and out.
const FADE_TIME := 0.2
## Columns drawn on each side of the current one (those off screen are skipped).
const COLUMNS_BEHIND := 1
const COLUMNS_AHEAD := 5
## Spacing (px) between two dots of a dotted link.
const DOT_STEP := 3.0
## Plain shapes, until the sheet comes: node radius, ring radius (current, hovered), click radius.
const NODE_RADIUS := 5.0
const RING_RADIUS := 8.0
const PICK_RADIUS := 9.0
const CREAM := Color(0.96, 0.91, 0.78)
const BROWN := Color(0.45, 0.29, 0.18)
const FADED := Color(0.96, 0.91, 0.78, 0.35)

## Sprite sheet of the nodes (frames of node_frame px), or null for plain shapes.
@export var node_sheet: Texture2D
@export var node_frame: Vector2i = Vector2i(16, 16)
## Where the current column stands (px from the left), and the spacing (px) between columns.
@export var first_column_x: float = 40.0
@export var column_spacing: float = 56.0
## Height (px) of the top lane, and spacing (px) between lanes; the start node stands in the middle.
@export var lane_top: float = 60.0
@export var lane_spacing: float = 26.0

var _opening: bool = false
var _closing: bool = false
var _hovered: Vector2i = Vector2i(-1, -1)

@onready var _veil: ColorRect = $Veil
@onready var _view: Control = $View
@onready var _title: Label = $Title


func _ready() -> void:
	visible = false
	_view.draw.connect(_draw_map)
	_view.gui_input.connect(_on_view_input)


## Shows the map; the game is paused while choosing when `opening` (before the run's first trip).
func open(opening: bool) -> void:
	_opening = opening
	_closing = false
	_hovered = Vector2i(-1, -1)
	if opening:
		get_tree().paused = true
	_veil.modulate.a = 0.0
	_view.modulate.a = 0.0
	_title.modulate.a = 0.0
	var fade := create_tween().set_parallel()
	for item: CanvasItem in [_veil, _view, _title]:
		fade.tween_property(item, ^"modulate:a", 1.0, FADE_TIME)
	visible = true
	_view.queue_redraw()


func _on_view_input(event: InputEvent) -> void:
	if _closing:
		return
	var motion := event as InputEventMouseMotion
	if motion:
		var hovered := _node_at(motion.position)
		if hovered != _hovered:
			_hovered = hovered
			_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered.x >= 0 \
					else Control.CURSOR_ARROW
			_view.queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var node := _node_at(click.position)
		if node.x >= 0:
			_choose(node)


func _choose(node: Vector2i) -> void:
	_closing = true
	Sound.play(&"ui_click")
	RunManager.go_to(node)
	_hovered = Vector2i(-1, -1)
	_view.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_view.queue_redraw()
	var fade := create_tween().set_parallel()
	for item: CanvasItem in [_veil, _view, _title]:
		fade.tween_property(item, ^"modulate:a", 0.0, FADE_TIME)
	await fade.finished
	visible = false
	if _opening:
		get_tree().paused = false
	chosen.emit()


## The reachable node under `point`, or (-1, -1).
func _node_at(point: Vector2) -> Vector2i:
	for node in RunManager.map.reachable(RunManager.map_node):
		if _position(node).distance_to(point) <= PICK_RADIUS:
			return node
	return Vector2i(-1, -1)


## Where `node` (column, index) is drawn, in whole pixels.
func _position(node: Vector2i) -> Vector2:
	var map_node := RunManager.map.column(node.x)[node.y] as TripMap.MapNode
	var x := first_column_x + (node.x - RunManager.map_node.x) * column_spacing
	var middle := lane_top + (TripMap.LANES - 1) * lane_spacing * 0.5
	var y := middle if map_node.lane < 0 else lane_top + map_node.lane * lane_spacing
	return (Vector2(x, y) + map_node.offset).round()


func _draw_map() -> void:
	var current := RunManager.map_node
	var reachable := RunManager.map.reachable(current)
	var first := maxi(current.x - COLUMNS_BEHIND, 0)
	var last := current.x + COLUMNS_AHEAD
	# Links first, under the nodes: walked ones solid, the others dotted.
	for k in range(first, last):
		var nodes := RunManager.map.column(k)
		for i in nodes.size():
			for j: int in (nodes[i] as TripMap.MapNode).next:
				var from := Vector2i(k, i)
				var to := Vector2i(k + 1, j)
				var walked := _walked(from, to)
				_draw_link(_position(from), _position(to), BROWN if walked else FADED, 1.0 if walked else DOT_STEP)
	for k in range(first, last + 1):
		for i in RunManager.map.column(k).size():
			var node := Vector2i(k, i)
			var state := State.REACHABLE if node in reachable else State.WALKED \
					if node in RunManager.map_path else State.OTHER
			_draw_node(node, state)
			if node == current or node == _hovered:
				_draw_ring(_position(node), BROWN if node == current else CREAM)


## True when the flock went from `from` straight to `to`.
func _walked(from: Vector2i, to: Vector2i) -> bool:
	var at := RunManager.map_path.find(from)
	return at >= 0 and at + 1 < RunManager.map_path.size() and RunManager.map_path[at + 1] == to


## A line of single pixels every `step` px (1: solid).
func _draw_link(from: Vector2, to: Vector2, color: Color, step: float) -> void:
	var length := from.distance_to(to)
	var count := maxi(int(length / step), 1)
	for i in count + 1:
		var point := from.lerp(to, float(i) / count).floor()
		_view.draw_rect(Rect2(point, Vector2.ONE), color)


func _draw_node(node: Vector2i, state: State) -> void:
	var at := _position(node)
	var map_node := RunManager.map.column(node.x)[node.y] as TripMap.MapNode
	if node_sheet:
		var frame := Vector2(node_frame)
		var region := Rect2(Vector2(map_node.kind, state) * frame, frame)
		_view.draw_texture_rect_region(node_sheet, Rect2((at - frame * 0.5).round(), frame), region)
		return
	match state:
		State.REACHABLE:
			_view.draw_circle(at, NODE_RADIUS, CREAM, true, -1.0, false)
		State.WALKED:
			_view.draw_circle(at, NODE_RADIUS, BROWN, true, -1.0, false)
		State.OTHER:
			_view.draw_circle(at, NODE_RADIUS, FADED, false, 1.0, false)


func _draw_ring(at: Vector2, color: Color) -> void:
	_view.draw_circle(at, RING_RADIUS, color, false, 1.0, false)
