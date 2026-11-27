extends CharacterBody2D

@export var move_speed: float = 220.0

const BODY_COLOR := Color(0.92, 0.78, 0.43)
const OUTLINE_COLOR := Color(0.16, 0.13, 0.10)
const SHADOW_COLOR := Color(0.03, 0.04, 0.06, 0.28)
const MIN_ZOOM := 0.4
const MAX_ZOOM := 2.5
const ZOOM_STEP := 1.15

@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_change_zoom(ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_change_zoom(1.0 / ZOOM_STEP)


func _physics_process(_delta: float) -> void:
	var direction := Vector2.ZERO

	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0

	velocity = direction.normalized() * move_speed
	move_and_slide()


func _change_zoom(multiplier: float) -> void:
	var new_zoom := clampf(camera.zoom.x * multiplier, MIN_ZOOM, MAX_ZOOM)
	camera.zoom = Vector2.ONE * new_zoom


func _draw() -> void:
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-8.0, 7.0),
			Vector2(-2.0, 4.0),
			Vector2(7.0, 5.0),
			Vector2(14.0, 9.0),
			Vector2(8.0, 12.0),
			Vector2(-3.0, 11.0),
		]),
		SHADOW_COLOR
	)
	draw_circle(Vector2.ZERO, 10.0, BODY_COLOR)
	draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, OUTLINE_COLOR, 1.5)
