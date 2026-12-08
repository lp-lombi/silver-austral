extends CharacterBody3D

@export var walk_speed: float = 6.0
@export var run_speed: float = 10.0
@export var acceleration: float = 24.0
@export var friction: float = 32.0

const MIN_CAMERA_FOV := 30.0
const MAX_CAMERA_FOV := 70.0
const ZOOM_STEP := 0.9

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	add_to_group("player")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_change_zoom(ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_change_zoom(1.0 / ZOOM_STEP)


func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.z += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.z -= 1.0

	var current_speed := run_speed if Input.is_key_pressed(KEY_SHIFT) else walk_speed
	var response_rate := acceleration if direction != Vector3.ZERO else friction
	var target_velocity := direction.normalized() * current_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, response_rate * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, response_rate * delta)
	velocity.y = 0.0
	move_and_slide()


func _change_zoom(multiplier: float) -> void:
	camera.fov = clampf(camera.fov * multiplier, MIN_CAMERA_FOV, MAX_CAMERA_FOV)
