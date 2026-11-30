extends Node2D

@export var sheep_scene: PackedScene
@export var sheep_count: int = 10
@export var lamb_scene: PackedScene
@export var ram_scene: PackedScene
## Share of the starting sheep that have a lamb.
@export_range(0.0, 1.0) var lamb_ratio: float = 0.3
## A lamb grows into a sheep after this many trips (drawn between min and max).
@export var lamb_grow_trips: Vector2i = Vector2i(2, 4)
@export var spawn_radius: float = 60.0
@export var dog_scene: PackedScene
## What happened during the trip, shown on the pasture before the power choice.
@export var trip_report_scene: PackedScene = preload("res://ui/trip_report.tscn")
## Escape pauses the game and shows it (resume, restart run, quit).
@export var pause_menu_scene: PackedScene = preload("res://ui/pause_menu.tscn")
## The game's first trip opens on it, over the start pasture (Play, Options, Credits).
@export var title_menu_scene: PackedScene = preload("res://ui/title_menu.tscn")

@onready var _shepherd: Shepherd = $Shepherd
@onready var _ground: Ground = $Ground
@onready var _camera: FlockCamera = $FlockCamera
@onready var _trip: Trip = $Trip
@onready var _attacks: AttackDirector = $AttackDirector
@onready var _end_screen: CanvasLayer = $EndScreen
@onready var _pasture: PastureScreen = $PastureScreen
@onready var _shop: ShopScreen = $ShopScreen
@onready var _map: MapScreen = $MapScreen
@onready var _shearing: Shearing = $Shearing
@onready var _dog_mode: DogModeLabel = $Hud/DogMode
@onready var _trip_label: Label = $Hud/TripLabel
@onready var _wool: WoolCounter = $Hud/Wool
## Hides the HUD during the trip, but on a change and on the pasture.
var _hud := HudFader.new()
var _report: TripReport


func _ready() -> void:
	# The camera never shows past the forest edges.
	var view := _ground.bounds().grow(_ground.edge_depth)
	_camera.limit_left = int(view.position.x)
	_camera.limit_top = int(view.position.y)
	_camera.limit_right = int(view.end.x)
	_camera.limit_bottom = int(view.end.y)

	# The first trip of a run starts with sheep_count sheep and their lambs, the next ones with
	# those that arrived. Each lamb is put by a mother of its own (as long as there are enough).
	if RunManager.sheep < 0:
		RunManager.start_flock(sheep_count, lamb_ratio, lamb_grow_trips)
	var mothers: Array[Sheep] = []
	for i in RunManager.sheep:
		var scene := ram_scene if i < RunManager.rams else sheep_scene
		var sheep := scene.instantiate() as Sheep
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(spawn_radius * 0.5, spawn_radius)
		sheep.position = _shepherd.position + offset
		add_child(sheep)
		mothers.append(sheep)
	mothers.shuffle()
	for i in RunManager.lambs.size():
		var lamb := lamb_scene.instantiate() as Sheep
		lamb.grow_trips = RunManager.lambs[i]
		if mothers.is_empty():
			lamb.position = _shepherd.position + Vector2(-spawn_radius * 0.5, 0)
		else:
			lamb.mother = mothers[i % mothers.size()]
			lamb.position = lamb.mother.position + Vector2(-6, 2)
		add_child(lamb)
	var count := RunManager.sheep + RunManager.lambs.size()
	add_child(_hud)
	_hud.track([_dog_mode, _trip_label, _wool])
	_wool.changed.connect(_hud.flash.bind(_wool))
	if dog_scene:
		var dog := dog_scene.instantiate() as Dog
		dog.position = _shepherd.position + Vector2(-16, 0)
		_shepherd.dog_mode_called.connect(dog.next_mode)
		dog.mode_changed.connect(_dog_mode.show_mode)
		dog.mode_changed.connect(func(_mode_name: String) -> void: _hud.flash(_dog_mode))
		add_child(dog)
	_attacks.sheep_captured.connect(_trip.on_sheep_captured)
	_attacks.sheep_lost.connect(_trip.on_sheep_lost)
	_trip.born.connect(_shearing.recruit.bind(&"lamb"))
	($Strays as Strays).joined.connect(_trip.on_stray_joined)

	_trip_label.text = "Trip %d" % RunManager.trip
	# The theme's pixel font, at its size.
	_trip_label.remove_theme_font_size_override(&"font_size")
	add_child(AimPreview.new())
	add_child(Crosshair.new())
	_trip.finished.connect(_on_trip_finished)
	_report = trip_report_scene.instantiate() as TripReport
	add_child(_report)
	_report.closed.connect(_pasture.show_choice)
	_shop.bought.connect(_shearing.recruit)
	_shop.closed.connect(_map.open.bind(false))
	_trip.begin(count)
	_start()


## The game's first trip opens on the title menu, zoomed on the shepherd and the dog standing still
## while the flock grazes; Play zooms back out. Then (or at once) the trip opens, and Escape pauses.
func _start() -> void:
	if RunManager.show_title:
		var camera := _camera
		get_tree().set_group("shepherd", "resting", true)
		get_tree().set_group("dog", "resting", true)
		camera.zoom = Vector2.ONE * camera.title_zoom
		# No HUD on the title (the dog's first mode would show it).
		_hud.track([_dog_mode, _trip_label, _wool])
		var title := title_menu_scene.instantiate() as TitleMenu
		add_child(title)
		await title.play_pressed
		RunManager.show_title = false
		await camera.zoom_out().finished
		get_tree().set_group("shepherd", "resting", false)
		get_tree().set_group("dog", "resting", false)
	add_child(pause_menu_scene.instantiate())
	_open_trip()


## A run opens with a power chosen, then its first trip on the map, the game paused; then the
## trip's banner slides across.
func _open_trip() -> void:
	if RunManager.trip == 1 and RunManager.powers.is_empty():
		_pasture.show_opening()
		await _pasture.chosen
	if RunManager.map_node == Vector2i.ZERO:
		_map.open(true)
		await _map.chosen
	_map.chosen.connect(_shearing.leave)
	_pasture.chosen.connect(_shop.open)
	var banner := TripBanner.new()
	add_child(banner)
	banner.play(_trip_label.text + (" - Night" if Night.active else ""))
	_hud.flash()


## A flock that arrives on the pasture is shorn and shown the trip report, then a power is chosen,
## recruits bought and the next trip picked on the map. The run is over once no sheep is left.
func _on_trip_finished(arrived: bool, _saved: int, _total: int) -> void:
	if arrived:
		Sound.play_music(&"pasture")
		_hud.pinned = true
		_shearing.shorn.connect(_report.show_report.bind(_trip), CONNECT_ONE_SHOT)
		_shearing.start()
	else:
		Sound.play_music(&"defeat")
		get_tree().paused = true
		_end_screen.show_result(RunManager.trip - 1)
