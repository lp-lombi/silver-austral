extends Node3D

const ProceduralWorld = preload("res://scripts/world/procedural_world.gd")
const Hammer = preload("res://scripts/items/hammer.gd")
const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")

@export var camera_speed := 16.0

var _camera: Camera3D
var _world: ProceduralWorld
var _hammer: Hammer
var _controls: CanvasLayer
var _seed_label: Label
var _active := false


func _ready() -> void:
	_camera = get_node_or_null("Camera3D") as Camera3D
	_world = get_node_or_null("../ProceduralWorld") as ProceduralWorld
	_hammer = get_node_or_null("../Hammer") as Hammer
	if _camera == null or _world == null or _hammer == null:
		push_error(
			"ScenarioEditor requires a Camera3D, ProceduralWorld, and Hammer."
		)
		set_process(false)
		return

	_create_controls()
	_camera.current = false
	set_process(false)


func _process(delta: float) -> void:
	if not _active:
		return
	var menu := get_node_or_null("../GameMenu") as CanvasLayer
	if menu != null and menu.visible:
		return

	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		direction.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		direction.z += 1.0
	if Input.is_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		direction.x += 1.0
	if direction == Vector3.ZERO:
		return

	var camera_position := _camera.global_position
	camera_position += direction.normalized() * camera_speed * delta
	var world_half_size := WorldDimensions.WORLD_SIZE * 0.5
	camera_position.x = clampf(
		camera_position.x,
		-world_half_size,
		world_half_size
	)
	camera_position.z = clampf(
		camera_position.z,
		-world_half_size,
		world_half_size
	)
	_camera.global_position = camera_position


func activate() -> void:
	_active = true
	_camera.current = true
	_controls.visible = true
	set_process(true)
	_update_seed_label()


func deactivate() -> void:
	_active = false
	_camera.current = false
	_controls.visible = false
	set_process(false)


func _create_controls() -> void:
	_controls = CanvasLayer.new()
	_controls.name = "ScenarioEditorControls"
	_controls.layer = 11
	_controls.add_to_group("gameplay")
	_controls.add_to_group("gameplay_ui")
	_controls.visible = false
	add_child(_controls)

	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -300.0
	panel.offset_right = -12.0
	panel.offset_top = 12.0
	panel.offset_bottom = 180.0
	_controls.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	var title := Label.new()
	title.text = "Editor de escenarios"
	title.add_theme_font_size_override("font_size", 20)
	layout.add_child(title)

	var movement_hint := Label.new()
	movement_hint.text = "WASD: mover cámara | Esc: menú"
	layout.add_child(movement_hint)

	_seed_label = Label.new()
	layout.add_child(_seed_label)

	var regenerate_button := Button.new()
	regenerate_button.text = "Regenerar mundo"
	regenerate_button.pressed.connect(_regenerate_world)
	layout.add_child(regenerate_button)


func _regenerate_world() -> void:
	_hammer.clear_constructed_objects()
	_world.regenerate_world()
	_update_seed_label()


func _update_seed_label() -> void:
	if _seed_label != null:
		_seed_label.text = "Semilla: %d" % _world.world_seed
