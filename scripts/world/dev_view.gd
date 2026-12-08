extends CanvasLayer

const DayNightCycle = preload("res://scripts/world/day_night_cycle.gd")
const ProceduralWorld = preload("res://scripts/world/procedural_world.gd")

const REFRESH_INTERVAL := 0.25
const TERRAIN_SURFACE_Y := 0.04

var _day_night_cycle: DayNightCycle
var _procedural_world: ProceduralWorld
var _info_label: Label
var _refresh_elapsed := 0.0


func _ready() -> void:
	_day_night_cycle = get_node_or_null("../DirectionalLight") as DayNightCycle
	_procedural_world = get_node_or_null("../ProceduralWorld") as ProceduralWorld
	if _day_night_cycle == null or _procedural_world == null:
		push_error(
			"DevView requires the main scene's DirectionalLight and ProceduralWorld."
		)
		set_process_unhandled_input(false)
		return

	_create_view()
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_refresh_elapsed += delta
	if _refresh_elapsed < REFRESH_INTERVAL:
		return
	_refresh_elapsed = 0.0
	_update_info()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_F1
	):
		visible = not visible
		set_process(visible)
		_day_night_cycle.toggle_cycle_controls()
		if visible:
			_update_info()
		get_viewport().set_input_as_handled()


func _create_view() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -392.0
	panel.offset_right = -12.0
	panel.offset_top = 12.0
	panel.offset_bottom = 120.0
	add_child(panel)

	_info_label = Label.new()
	_info_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	panel.add_child(_info_label)


func _update_info() -> void:
	var hour := _day_night_cycle.get_current_hour()
	var total_minutes := posmod(roundi(hour * 60.0), 1440)
	var hour_text := "%02d:%02d" % [
		floori(float(total_minutes) / 60.0),
		total_minutes % 60,
	]
	var speed_text := (
		"Pausado"
		if _day_night_cycle.cycle_speed_multiplier <= 0.0
		else "%.1fx" % _day_night_cycle.cycle_speed_multiplier
	)
	var ground_text := "Sin superficie bajo el cursor"
	var cursor_coordinates := "N/D"
	var cursor_ground_position := Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var mouse_position := get_viewport().get_mouse_position()
		var ray_origin := camera.project_ray_origin(mouse_position)
		var ray_direction := camera.project_ray_normal(mouse_position)
		if absf(ray_direction.y) >= 0.0001:
			var ray_distance := (
				TERRAIN_SURFACE_Y - ray_origin.y
			) / ray_direction.y
			if ray_distance >= 0.0:
				cursor_ground_position = ray_origin + ray_direction * ray_distance
				cursor_coordinates = "(%.1f, %.1f)" % [
					cursor_ground_position.x,
					cursor_ground_position.z,
				]
				var proportions := _procedural_world.get_material_proportions_at(
					cursor_ground_position
				)
				if proportions.a > 0.0:
					ground_text = (
						"Agua %.0f%% | Arena %.0f%% | Tierra %.0f%%"
						% [
							proportions.r * 100.0,
							proportions.g * 100.0,
							proportions.b * 100.0,
						]
					)
				else:
					ground_text = "Fuera del terreno"

	_info_label.text = (
		"Vista de desarrollo (F1)\n"
		+ "FPS: %d\n" % Engine.get_frames_per_second()
		+ "Ciclo dia/noche: %s | %s | %s\n"
		% [hour_text, _day_night_cycle.get_cycle_state(), speed_text]
		+ "Suelo bajo cursor %s: %s" % [cursor_coordinates, ground_text]
	)
