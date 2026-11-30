class_name TripMap
extends RefCounted
## The run's map, read left to right and endless: column 0 is the start pasture and column 1 the
## run's first trip (one node each, no choice), column k the trip k, with MIN_NODES to MAX_NODES
## nodes set on LANES horizontal lanes. Each node links to
## one or more nodes of the next column, the links never crossing. Columns are made when first
## asked for, each from the run's seed alone, so the same seed always gives the same map.

## What a node holds: only plain trips for now, other kinds (and their icons) will come.
enum Kind { TRIP }

const LANES := 4
const MIN_NODES := 2
const MAX_NODES := 4
## Each node is moved off its lane by up to this much (px), so the map looks less rigid.
const JITTER := 3.0


class MapNode:
	## Lane (0 at the top), and offset (px) from its place on the lane.
	var lane: int = 0
	var offset: Vector2 = Vector2.ZERO
	var kind: Kind = Kind.TRIP
	## Indices of the nodes it links to in the next column.
	var next: Array[int] = []


var _seed: int
## Column index -> Array[MapNode], links included (made with the next column).
var _columns: Dictionary[int, Array] = {}


func _init(map_seed: int) -> void:
	_seed = map_seed


## The nodes of column `k`, top to bottom, with their links to column k + 1.
func column(k: int) -> Array:
	if _columns.has(k):
		return _columns[k]
	var nodes := _nodes(k)
	_link(nodes, k, _nodes(k + 1).size())
	_columns[k] = nodes
	return nodes


## The nodes that can be chosen from `from` (column, index): its links into the next column.
func reachable(from: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var nodes := column(from.x)
	if from.y < 0 or from.y >= nodes.size():
		return result
	for index: int in (nodes[from.y] as MapNode).next:
		result.append(Vector2i(from.x + 1, index))
	return result


## The nodes of column `k`, without their links (the same every time for the same seed).
func _nodes(k: int) -> Array:
	var rng := _rng(k, 0)
	var nodes: Array = []
	if k <= 1:
		var single := MapNode.new()
		single.lane = -1
		nodes.append(single)
		return nodes
	var lanes := range(LANES)
	for i in lanes.size():
		var j := rng.randi_range(i, lanes.size() - 1)
		var swap: int = lanes[i]
		lanes[i] = lanes[j]
		lanes[j] = swap
	lanes = lanes.slice(0, rng.randi_range(MIN_NODES, MAX_NODES))
	lanes.sort()
	for lane: int in lanes:
		var node := MapNode.new()
		node.lane = lane
		node.offset = Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER)).round()
		nodes.append(node)
	return nodes


## Links `nodes` (column k, top to bottom) to the `count` nodes of column k + 1 without crossings:
## both columns are walked together from the top, one link at each step, stepping on in one column,
## the other or both, until both ends meet.
func _link(nodes: Array, k: int, count: int) -> void:
	var rng := _rng(k, 1)
	var i := 0
	var j := 0
	(nodes[0] as MapNode).next.append(0)
	while i < nodes.size() - 1 or j < count - 1:
		var step := rng.randi_range(0, 2)
		if i == nodes.size() - 1:
			step = 1
		elif j == count - 1:
			step = 0
		if step != 1:
			i += 1
		if step != 0:
			j += 1
		(nodes[i] as MapNode).next.append(j)


func _rng(k: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(_seed, k, salt))
	return rng
