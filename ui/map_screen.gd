class_name MapScreen
extends CanvasLayer
## The run's map (`TripMap`, kept by `RunManager`), read left to right on a parchment held between
## two fixed rollers, over a dark veil. Each column has its own `segment` of paper (the frames of
## row 0 of `sheet`, in turn) with one of the markings of row 1, drawn from the map's seed; the paper
## scrolls with the run: the current column's segment is the second one seen between the rollers
## (the one before it partly seen at the left, then three whole ones, the last partly seen). The
## path already walked is drawn solid, the other links dotted. One of the nodes linked to the
## current one is clicked, then the screen fades out (`chosen`). It opens after the shop between two
## trips (the game goes on behind); the run's first trip is not chosen.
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
const COLUMNS_AHEAD := 3
## Rows of `sheet`, how many paper and marking frames it holds, and the rollers' frames.
const PAPER_ROW := 0
const MARKING_ROW := 1
const ROLLER_ROW := 2
const PAPER_FRAMES := 6
## The paper's frames are read this many px further right: the strip's first column is its rounded
## end (it is drawn a few px longer than its frames), which would show a notch where it loops.
const PAPER_SHIFT := 1.0
const MARKING_FRAMES := 4
const LEFT_ROLLER := 0
const RIGHT_ROLLER := 4
## Spacing (px) between two dots of a dotted link.
const DOT_STEP := 3.0
## Plain shapes, until the sheet comes: node radius, ring radius (current, hovered), click radius.
const NODE_RADIUS := 5.0
const RING_RADIUS := 8.0
const PICK_RADIUS := 9.0
## Inks on the paper.
const INK := Color8(64, 36, 31)
const BROWN := Color8(140, 98, 62)
const FADED := Color8(64, 36, 31, 90)

## Paper, markings and rollers: frames of `segment` x the screen's height.
@export var sheet: Texture2D
@export var segment: int = 64
## Where the rollers' frames are drawn (px from the left: the left roller's frame there, the right
## one's RIGHT_ROLLER segments further), and the paper seen between them.
@export var rollers_x: int = 8
@export var paper_left: int = 43
@export var paper_right: int = 277
## Where the current column's segment starts (px from the left).
@export var current_segment_x: int = 64

## Sprite sheet of the nodes (frames of node_frame px), or null for plain shapes.
@export var node_sheet: Texture2D
@export var node_frame: Vector2i = Vector2i(16, 16)
## Height (px) of the top lane, and spacing (px) between lanes; the start pasture and the first
## trip stand in the middle.
@export var lane_top: float = 53.0
@export var lane_spacing: float = 26.0

var _closing: bool = false
var _hovered: Vector2i = Vector2i(-1, -1)

@onready var _veil: ColorRect = $Veil
@onready var _view: Control = $View
@onready var _paper: Control = $View/Paper
@onready var _rollers: Control = $View/Rollers


func _ready() -> void:
	visible = false
	_paper.position = Vector2(paper_left, 0.0)
	_paper.size = Vector2(paper_right - paper_left, get_viewport().get_visible_rect().size.y)
	_paper.draw.connect(_draw_map)
	_rollers.draw.connect(_draw_rollers)
	_view.gui_input.connect(_on_view_input)


func open() -> void:
	_closing = false
	_hovered = Vector2i(-1, -1)
	_veil.modulate.a = 0.0
	_view.modulate.a = 0.0
	var fade := create_tween().set_parallel()
	for item: CanvasItem in [_veil, _view]:
		fade.tween_property(item, ^"modulate:a", 1.0, FADE_TIME)
	visible = true
	_paper.queue_redraw()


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
			_paper.queue_redraw()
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
	_paper.queue_redraw()
	var fade := create_tween().set_parallel()
	for item: CanvasItem in [_veil, _view]:
		fade.tween_property(item, ^"modulate:a", 0.0, FADE_TIME)
	await fade.finished
	visible = false
	chosen.emit()


## The reachable node under `point`, or (-1, -1).
func _node_at(point: Vector2) -> Vector2i:
	for node in RunManager.map.reachable(RunManager.map_node):
		if _position(node).distance_to(point) <= PICK_RADIUS:
			return node
	return Vector2i(-1, -1)


## Where the segment of column `k` starts (px from the left of the screen).
func _segment_x(k: int) -> int:
	return current_segment_x + (k - RunManager.map_node.x) * segment


## The marking drawn on the segment of column `k` (the same every time for the same seed).
func _marking(k: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(RunManager.map_seed, k, 2))
	return rng.randi() % MARKING_FRAMES


## Where `node` (column, index) is drawn on the screen, in whole pixels: the middle of its segment.
func _position(node: Vector2i) -> Vector2:
	var map_node := RunManager.map.column(node.x)[node.y] as TripMap.MapNode
	var x := _segment_x(node.x) + segment * 0.5
	var middle := lane_top + (TripMap.LANES - 1) * lane_spacing * 0.5
	var y := middle if map_node.lane < 0 else lane_top + map_node.lane * lane_spacing
	return (Vector2(x, y) + map_node.offset).round()


## Drawn on `Paper` (clipped between the rollers), in screen coordinates.
func _draw_map() -> void:
	_paper.draw_set_transform(Vector2(-paper_left, 0.0))
	var current := RunManager.map_node
	var reachable := RunManager.map.reachable(current)
	var first := maxi(current.x - COLUMNS_BEHIND, 0)
	var last := current.x + COLUMNS_AHEAD
	# The paper, then its marking: a segment per column.
	var frame := Vector2(segment, _paper.size.y)
	for k in range(current.x - COLUMNS_BEHIND, last + 1):
		var at := Rect2(Vector2(_segment_x(k), 0.0), frame)
		var paper := Vector2(posmod(k, PAPER_FRAMES), PAPER_ROW)
		_paper.draw_texture_rect_region(sheet, at, Rect2(paper * frame + Vector2(PAPER_SHIFT, 0.0), frame))
		var marking := Vector2(_marking(k), MARKING_ROW)
		_paper.draw_texture_rect_region(sheet, at, Rect2(marking * frame, frame))
	# Links first, under the nodes: walked ones solid, the others dotted.
	for k in range(first, last):
		var nodes := RunManager.map.column(k)
		for i in nodes.size():
			for j: int in (nodes[i] as TripMap.MapNode).next:
				var from := Vector2i(k, i)
				var to := Vector2i(k + 1, j)
				var walked := _walked(from, to)
				_draw_link(_position(from), _position(to), INK if walked else FADED, 1.0 if walked else DOT_STEP)
	for k in range(first, last + 1):
		for i in RunManager.map.column(k).size():
			var node := Vector2i(k, i)
			var state := State.REACHABLE if node in reachable else State.WALKED \
					if node in RunManager.map_path else State.OTHER
			_draw_node(node, state)
			if node == current or node == _hovered:
				_draw_ring(_position(node), INK if node == current else BROWN)


## The two rollers, over the ends of the paper.
func _draw_rollers() -> void:
	var frame := Vector2(segment, _rollers.size.y)
	for roller: int in [LEFT_ROLLER, RIGHT_ROLLER]:
		var at := Rect2(Vector2(rollers_x + roller * segment, 0.0), frame)
		_rollers.draw_texture_rect_region(sheet, at, Rect2(Vector2(roller, ROLLER_ROW) * frame, frame))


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
		_paper.draw_rect(Rect2(point, Vector2.ONE), color)


func _draw_node(node: Vector2i, state: State) -> void:
	var at := _position(node)
	var map_node := RunManager.map.column(node.x)[node.y] as TripMap.MapNode
	if node_sheet:
		var frame := Vector2(node_frame)
		var region := Rect2(Vector2(map_node.kind, state) * frame, frame)
		_paper.draw_texture_rect_region(node_sheet, Rect2((at - frame * 0.5).round(), frame), region)
		return
	match state:
		State.REACHABLE:
			_paper.draw_circle(at, NODE_RADIUS, INK, true, -1.0, false)
		State.WALKED:
			_paper.draw_circle(at, NODE_RADIUS, BROWN, true, -1.0, false)
		State.OTHER:
			_paper.draw_circle(at, NODE_RADIUS, FADED, false, 1.0, false)


func _draw_ring(at: Vector2, color: Color) -> void:
	_paper.draw_circle(at, RING_RADIUS, color, false, 1.0, false)
