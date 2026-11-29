extends DirectionalLight2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const SHADOW_CASTER_GROUP := "directional_shadow_casters"
const TREE_SUN_SHADOW_GROUP := "tree_sun_shadow_casters"
const MAX_SHADOW_LENGTH_TILES := 32.0
const CYCLE_DURATION_SECONDS := 360.0
const SOLAR_UPDATE_INTERVAL_SECONDS := 0.1
const SUN_AZIMUTH_LIMIT := deg_to_rad(60.0)
const DAYLIGHT_RAMP_END := 0.6

@export_range(0.0, 10.0, 0.1) var cycle_speed_multiplier: float = 1.0
@export_range(0.1, 0.8, 0.05) var shadow_opacity: float = 0.5

var _shadow_layer: Node2D
var _controls_layer: CanvasLayer
var _controls_button: Button
var _controls_panel: VBoxContainer
var _speed_slider: HSlider
var _speed_label: Label
var _time_slider: HSlider
var _time_label: Label
var _ambient_light: CanvasModulate
var _solar_phase := 0.33
var _daylight_factor := 1.0
var _cycle_update_accumulator := 0.0
var sun_altitude_degrees := 30.0


func _ready() -> void:
	enabled = true
	shadow_enabled = false
	height = 0.8
	range_item_cull_mask = WorldDimensions.SUN_LIGHT_MASK
	add_to_group("directional_sun")
	_ambient_light = get_parent().get_node_or_null("AmbientLight") as CanvasModulate
	if _ambient_light == null:
		push_warning("Directional sun expects an AmbientLight CanvasModulate sibling.")

	_shadow_layer = Node2D.new()
	_shadow_layer.name = "ProjectedShadows"
	_shadow_layer.z_as_relative = false
	get_parent().call_deferred("add_child", _shadow_layer)

	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	_update_solar_state(false)
	_create_cycle_controls()
	call_deferred("refresh_shadows")


func _process(delta: float) -> void:
	_cycle_update_accumulator += delta
	if _cycle_update_accumulator < SOLAR_UPDATE_INTERVAL_SECONDS:
		return

	var elapsed := _cycle_update_accumulator
	_cycle_update_accumulator = 0.0
	if cycle_speed_multiplier <= 0.0:
		return

	_solar_phase = fposmod(
		_solar_phase + elapsed * cycle_speed_multiplier / CYCLE_DURATION_SECONDS,
		1.0
	)
	_update_solar_state()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_F3
	):
		_toggle_cycle_controls()
		get_viewport().set_input_as_handled()


func refresh_shadows() -> void:
	if not is_instance_valid(_shadow_layer):
		return

	for child in _shadow_layer.get_children():
		_shadow_layer.remove_child(child)
		child.queue_free()

	var shadow_direction := global_transform.y.normalized()
	_update_tree_sun_shadows(shadow_direction)
	_shadow_layer.visible = _daylight_factor > 0.01
	if not _shadow_layer.visible:
		return

	var casters := get_tree().get_nodes_in_group(SHADOW_CASTER_GROUP)
	var shadow_groups: Dictionary = {}
	for node in casters:
		var caster := node as LightOccluder2D
		if caster == null or caster.occluder == null or caster.occluder.polygon.size() < 3:
			continue

		var height_tiles := float(
			caster.get_meta("height_tiles", WorldDimensions.STANDARD_BLOCK_HEIGHT_TILES)
		)
		var shadow_length := _shadow_length(height_tiles)
		var shadow_offset := shadow_direction * shadow_length

		var group_id := int(
			caster.get_meta("shadow_group_id", caster.get_parent().get_instance_id())
		)
		var group_points: PackedVector2Array = shadow_groups.get(
			group_id,
			PackedVector2Array()
		)

		for local_point in caster.occluder.polygon:
			var world_point := caster.to_global(local_point)
			group_points.append(world_point)
			group_points.append(world_point + shadow_offset)
		shadow_groups[group_id] = group_points

	for group_id in shadow_groups:
		var hull_points: PackedVector2Array = shadow_groups[group_id]
		var shadow_polygon := Geometry2D.convex_hull(hull_points)
		if (
			shadow_polygon.size() > 1
			and shadow_polygon[0] == shadow_polygon[shadow_polygon.size() - 1]
		):
			shadow_polygon.resize(shadow_polygon.size() - 1)
		if shadow_polygon.size() < 3:
			continue

		_add_shadow_polygon(shadow_polygon)


func _update_tree_sun_shadows(shadow_direction: Vector2) -> void:
	var active := _daylight_factor > 0.01
	for node in get_tree().get_nodes_in_group(TREE_SUN_SHADOW_GROUP):
		var tree := node as Node2D
		if tree == null:
			continue

		var height_tiles := float(tree.get_meta("height_tiles", 0.0))
		tree.call(
			"update_sun_shadow",
			shadow_direction,
			_shadow_length(height_tiles),
			shadow_opacity * _daylight_factor,
			active
		)


func _add_shadow_polygon(points: PackedVector2Array) -> void:
	if points.size() < 3:
		return

	var shadow := Polygon2D.new()
	shadow.polygon = points
	shadow.color = Color(0.0, 0.0, 0.0, shadow_opacity * _daylight_factor)
	shadow.z_as_relative = false
	var max_world_y := points[0].y
	for point in points:
		max_world_y = maxf(max_world_y, point.y)
	shadow.z_index = WorldDimensions.depth_sort_z_index(max_world_y) + 1
	_shadow_layer.add_child(shadow)


func _create_cycle_controls() -> void:
	_controls_layer = CanvasLayer.new()
	_controls_layer.name = "SolarCycleControls"
	_controls_layer.layer = 100
	get_tree().root.call_deferred("add_child", _controls_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	_controls_layer.add_child(panel)

	var layout := VBoxContainer.new()
	panel.add_child(layout)

	_controls_button = Button.new()
	_controls_button.text = "Ciclo solar (F3)"
	_controls_button.pressed.connect(_toggle_cycle_controls)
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
	_update_cycle_speed_label()

	_time_label = Label.new()
	_controls_panel.add_child(_time_label)

	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.1
	_time_slider.set_value_no_signal(_solar_phase * 24.0)
	_time_slider.custom_minimum_size = Vector2(280.0, 24.0)
	_time_slider.value_changed.connect(_on_time_changed)
	_controls_panel.add_child(_time_slider)
	_update_time_label()


func _toggle_cycle_controls() -> void:
	_controls_panel.visible = not _controls_panel.visible
	_controls_button.text = (
		"Cerrar controles solares (F3)"
		if _controls_panel.visible
		else "Ciclo solar (F3)"
	)


func _on_cycle_speed_changed(value: float) -> void:
	cycle_speed_multiplier = value
	_update_cycle_speed_label()


func _on_time_changed(value: float) -> void:
	_solar_phase = fposmod(value / 24.0, 1.0)
	_update_solar_state()


func _update_cycle_speed_label() -> void:
	if cycle_speed_multiplier <= 0.0:
		_speed_label.text = "Velocidad del ciclo: pausado"
		return

	var cycle_minutes := CYCLE_DURATION_SECONDS / 60.0 / cycle_speed_multiplier
	_speed_label.text = "Velocidad: %.1fx  |  ciclo completo: %.1f min" % [
		cycle_speed_multiplier,
		cycle_minutes
	]


func _update_time_label() -> void:
	var total_minutes := posmod(roundi(_solar_phase * 1440.0), 1440)
	var hour := floori(float(total_minutes) / 60.0)
	var minute := total_minutes % 60
	_time_label.text = "Hora del dia: %02d:%02d" % [hour, minute]
	if _time_slider != null:
		_time_slider.set_value_no_signal(_solar_phase * 24.0)


func _update_solar_state(refresh_shadow_geometry: bool = true) -> void:
	var elevation := sin(TAU * _solar_phase - PI / 2.0)
	var raw_daylight := clampf(elevation, 0.0, 1.0)
	var light_ramp_progress := clampf(raw_daylight / DAYLIGHT_RAMP_END, 0.0, 1.0)
	_daylight_factor = light_ramp_progress * light_ramp_progress * (
		3.0 - 2.0 * light_ramp_progress
	)
	sun_altitude_degrees = lerpf(5.0, 80.0, raw_daylight)

	if _daylight_factor > 0.0:
		var daylight_progress := clampf((_solar_phase - 0.25) / 0.5, 0.0, 1.0)
		rotation = lerpf(-SUN_AZIMUTH_LIMIT, SUN_AZIMUTH_LIMIT, daylight_progress)

	enabled = _daylight_factor > 0.001
	_update_sun_appearance()
	if _ambient_light != null:
		_ambient_light.color = Color(0.07, 0.09, 0.17).lerp(
			Color(0.45, 0.5, 0.62),
			_daylight_factor
		)
	if _time_label != null:
		_update_time_label()
	if refresh_shadow_geometry:
		refresh_shadows()


func _exit_tree() -> void:
	if is_instance_valid(_controls_layer):
		_controls_layer.queue_free()


func _shadow_length(height_tiles: float) -> float:
	var altitude := deg_to_rad(sun_altitude_degrees)
	var physical_height := height_tiles * WorldDimensions.TILE_SIZE
	var maximum_length := MAX_SHADOW_LENGTH_TILES * WorldDimensions.TILE_SIZE
	return minf(physical_height / tan(altitude), maximum_length)


func _update_sun_appearance() -> void:
	var daylight := _daylight_factor
	var smoothed_daylight := daylight * daylight * (3.0 - 2.0 * daylight)
	energy = 1.35 * smoothed_daylight
	color = Color(
		1.0,
		lerpf(0.4, 0.9, daylight),
		lerpf(0.2, 0.72, daylight)
	)


func _on_node_added(node: Node) -> void:
	if node.is_in_group(SHADOW_CASTER_GROUP):
		call_deferred("refresh_shadows")


func _on_node_removed(node: Node) -> void:
	if node.is_in_group(SHADOW_CASTER_GROUP):
		call_deferred("refresh_shadows")
