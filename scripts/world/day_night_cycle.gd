extends DirectionalLight3D

const CYCLE_DURATION_SECONDS := 360.0

@export_range(0.0, 10.0, 0.1) var cycle_speed_multiplier := 1.0
@export_range(0.0, 24.0, 0.1) var start_hour := 9.0

var _solar_phase := 0.0
var _environment: Environment
var _controls_layer: CanvasLayer
var _controls_panel: VBoxContainer
var _controls_button: Button
var _speed_slider: HSlider
var _speed_label: Label
var _time_slider: HSlider
var _time_label: Label


func _ready() -> void:
	var world_environment := get_parent().get_node_or_null(
		"WorldEnvironment"
	) as WorldEnvironment
	if world_environment == null or world_environment.environment == null:
		push_error("DayNightCycle requires a WorldEnvironment with an Environment.")
		set_process(false)
		set_process_unhandled_input(false)
		return

	_environment = world_environment.environment
	_solar_phase = fposmod(start_hour / 24.0, 1.0)
	_create_cycle_controls()
	_update_solar_state()


func _process(delta: float) -> void:
	if cycle_speed_multiplier > 0.0:
		_solar_phase = fposmod(
			_solar_phase + delta * cycle_speed_multiplier / CYCLE_DURATION_SECONDS,
			1.0
		)
	_update_solar_state()


func get_current_hour() -> float:
	return _solar_phase * 24.0


func get_cycle_state() -> String:
	var solar_angle := TAU * _solar_phase - PI * 0.5
	var sun_elevation := sin(solar_angle)
	var daylight := _smooth_transition(-0.12, 0.18, sun_elevation)
	if daylight <= 0.01:
		return "Noche"
	if daylight >= 0.99:
		return "Dia"
	return "Amanecer" if cos(solar_angle) > 0.0 else "Atardecer"


func _create_cycle_controls() -> void:
	_controls_layer = CanvasLayer.new()
	_controls_layer.name = "DayNightControls"
	_controls_layer.layer = 10
	_controls_layer.add_to_group("gameplay")
	_controls_layer.add_to_group("gameplay_ui")
	add_child(_controls_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	_controls_layer.add_child(panel)

	var layout := VBoxContainer.new()
	panel.add_child(layout)

	_controls_button = Button.new()
	_controls_button.text = "Ciclo dia/noche (F1)"
	_controls_button.pressed.connect(toggle_cycle_controls)
	layout.add_child(_controls_button)

	_controls_panel = VBoxContainer.new()
	_controls_panel.visible = false
	layout.add_child(_controls_panel)

	_speed_label = Label.new()
	_controls_panel.add_child(_speed_label)

	_speed_slider = HSlider.new()
	_speed_slider.min_value = 0.0
	_speed_slider.max_value = 10.0
	_speed_slider.step = 0.1
	_speed_slider.value = cycle_speed_multiplier
	_speed_slider.custom_minimum_size = Vector2(280.0, 24.0)
	_speed_slider.value_changed.connect(_on_cycle_speed_changed)
	_controls_panel.add_child(_speed_slider)

	_time_label = Label.new()
	_controls_panel.add_child(_time_label)

	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.1
	_time_slider.value = start_hour
	_time_slider.custom_minimum_size = Vector2(280.0, 24.0)
	_time_slider.value_changed.connect(_on_time_changed)
	_controls_panel.add_child(_time_slider)

	_update_cycle_speed_label()
	_update_time_label()


func toggle_cycle_controls() -> void:
	_controls_panel.visible = not _controls_panel.visible
	_controls_button.text = (
		"Cerrar controles dia/noche (F1)"
		if _controls_panel.visible
		else "Ciclo dia/noche (F1)"
	)


func _on_cycle_speed_changed(value: float) -> void:
	cycle_speed_multiplier = value
	_update_cycle_speed_label()


func _on_time_changed(value: float) -> void:
	_solar_phase = fposmod(value / 24.0, 1.0)
	_update_solar_state()


func _update_solar_state() -> void:
	var solar_angle := TAU * _solar_phase - PI * 0.5
	var sun_elevation := sin(solar_angle)
	var daylight := _smooth_transition(-0.12, 0.18, sun_elevation)
	var sun_direction := Vector3(cos(solar_angle), sun_elevation, 0.0).normalized()
	look_at(-sun_direction, Vector3.FORWARD)

	light_energy = 1.25 * daylight
	light_color = Color(1.0, 0.5, 0.28).lerp(
		Color(1.0, 0.94, 0.82),
		clampf((sun_elevation + 0.02) / 0.55, 0.0, 1.0)
	)
	_environment.ambient_light_color = Color(0.08, 0.11, 0.25).lerp(
		Color(0.78, 0.82, 0.86),
		daylight
	)
	_environment.ambient_light_energy = lerpf(0.12, 0.75, daylight)
	_environment.background_color = Color(0.02, 0.035, 0.09).lerp(
		Color(0.52, 0.68, 0.78),
		daylight
	)
	_update_time_label()


func _update_cycle_speed_label() -> void:
	if _speed_label == null:
		return
	if cycle_speed_multiplier <= 0.0:
		_speed_label.text = "Velocidad del ciclo: pausado"
		return

	var cycle_minutes := CYCLE_DURATION_SECONDS / 60.0 / cycle_speed_multiplier
	_speed_label.text = "Velocidad: %.1fx | dia completo: %.1f min" % [
		cycle_speed_multiplier,
		cycle_minutes
	]


func _update_time_label() -> void:
	if _time_label == null:
		return

	var total_minutes := posmod(roundi(_solar_phase * 1440.0), 1440)
	var hour := floori(float(total_minutes) / 60.0)
	var minute := total_minutes % 60
	_time_label.text = "Hora del dia: %02d:%02d" % [hour, minute]
	if _time_slider != null:
		_time_slider.set_value_no_signal(_solar_phase * 24.0)


func _smooth_transition(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / (end - start), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
