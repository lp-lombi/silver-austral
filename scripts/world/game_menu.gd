extends CanvasLayer

const PlayerController = preload("res://scripts/player/player_controller.gd")
const ScenarioEditorController = preload("res://scripts/world/scenario_editor.gd")

const DEFAULT_SHADOW_QUALITY := 1

var _main_menu: VBoxContainer
var _options_menu: VBoxContainer
var _overlay: ColorRect
var _title_label: Label
var _status_label: Label
var _start_button: Button
var _editor_button: Button
var _resume_button: Button
var _return_to_title_button: Button
var _shadow_quality_option: OptionButton
var _player: PlayerController
var _player_camera: Camera3D
var _scenario_editor: ScenarioEditorController
var _game_started := false
var _editor_mode := false
var _player_collision_layer := 1
var _player_collision_mask := 1


func _ready() -> void:
	_player = get_node_or_null("../Player") as PlayerController
	_player_camera = get_node_or_null("../Player/Camera3D") as Camera3D
	_scenario_editor = get_node_or_null(
		"../ScenarioEditor"
	) as ScenarioEditorController
	if _player == null or _player_camera == null or _scenario_editor == null:
		push_error(
			"GameMenu requires a Player, its Camera3D, and a ScenarioEditor."
		)
		set_process_unhandled_input(false)
		return
	_player_collision_layer = _player.collision_layer
	_player_collision_mask = _player.collision_mask

	layer = 20
	_create_menu()
	_apply_shadow_quality(DEFAULT_SHADOW_QUALITY)
	_set_gameplay_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_show_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_ESCAPE
	):
		if not _game_started:
			return
		visible = not visible
		if visible:
			_show_main_menu()
		get_viewport().set_input_as_handled()


func _create_menu() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -195.0
	panel.offset_right = 195.0
	panel.offset_top = -165.0
	panel.offset_bottom = 165.0
	add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)

	_main_menu = VBoxContainer.new()
	_main_menu.add_theme_constant_override("separation", 12)
	layout.add_child(_main_menu)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_main_menu.add_child(_title_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_menu.add_child(_status_label)

	_start_button = Button.new()
	_start_button.text = "Jugar"
	_start_button.custom_minimum_size = Vector2(280.0, 42.0)
	_start_button.pressed.connect(_start_game)
	_main_menu.add_child(_start_button)

	_editor_button = Button.new()
	_editor_button.text = "Editor de escenarios"
	_editor_button.custom_minimum_size = Vector2(280.0, 42.0)
	_editor_button.pressed.connect(_start_editor)
	_main_menu.add_child(_editor_button)

	var options_button := Button.new()
	options_button.text = "Opciones"
	options_button.custom_minimum_size = Vector2(280.0, 42.0)
	options_button.pressed.connect(_show_options)
	_main_menu.add_child(options_button)

	_resume_button = Button.new()
	_resume_button.text = "Continuar"
	_resume_button.custom_minimum_size = Vector2(280.0, 42.0)
	_resume_button.pressed.connect(_close_menu)
	_main_menu.add_child(_resume_button)

	_return_to_title_button = Button.new()
	_return_to_title_button.text = "Volver al menú principal"
	_return_to_title_button.custom_minimum_size = Vector2(280.0, 42.0)
	_return_to_title_button.pressed.connect(_return_to_title)
	_main_menu.add_child(_return_to_title_button)

	var quit_button := Button.new()
	quit_button.text = "Salir del juego"
	quit_button.custom_minimum_size = Vector2(280.0, 42.0)
	quit_button.pressed.connect(_quit_game)
	_main_menu.add_child(quit_button)

	_options_menu = VBoxContainer.new()
	_options_menu.add_theme_constant_override("separation", 12)
	_options_menu.visible = false
	layout.add_child(_options_menu)

	var options_title := Label.new()
	options_title.text = "Opciones"
	options_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options_title.add_theme_font_size_override("font_size", 24)
	_options_menu.add_child(options_title)

	var graphics_heading := Label.new()
	graphics_heading.text = "Gráficas"
	_options_menu.add_child(graphics_heading)

	var vsync_toggle := CheckButton.new()
	vsync_toggle.text = "VSync"
	vsync_toggle.button_pressed = (
		DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	)
	vsync_toggle.toggled.connect(_on_vsync_toggled)
	_options_menu.add_child(vsync_toggle)

	var shadow_quality_label := Label.new()
	shadow_quality_label.text = "Resolución de sombras (sol / luces)"
	_options_menu.add_child(shadow_quality_label)

	_shadow_quality_option = OptionButton.new()
	_shadow_quality_option.add_item("Baja (1024 / 512)")
	_shadow_quality_option.add_item("Media (2048 / 1024)")
	_shadow_quality_option.add_item("Alta (4096 / 2048)")
	_shadow_quality_option.custom_minimum_size = Vector2(280.0, 42.0)
	_shadow_quality_option.select(DEFAULT_SHADOW_QUALITY)
	_shadow_quality_option.item_selected.connect(_on_shadow_quality_selected)
	_options_menu.add_child(_shadow_quality_option)

	var back_button := Button.new()
	back_button.text = "Volver"
	back_button.custom_minimum_size = Vector2(280.0, 42.0)
	back_button.pressed.connect(_show_main_menu)
	_options_menu.add_child(back_button)


func _show_options() -> void:
	_main_menu.visible = false
	_options_menu.visible = true


func _show_main_menu() -> void:
	_main_menu.visible = true
	_options_menu.visible = false
	_start_button.visible = not _game_started
	_editor_button.visible = not _game_started
	_resume_button.visible = _game_started
	_return_to_title_button.visible = _game_started
	_title_label.text = (
		"Menú de pausa"
		if _game_started
		else str(ProjectSettings.get_setting("application/config/name"))
	)
	_status_label.visible = _game_started
	if _game_started:
		_status_label.text = (
			"El editor sigue en curso."
			if _editor_mode
			else "La partida sigue en curso."
		)
	_overlay.color = (
		Color(0.0, 0.0, 0.0, 0.35)
		if _game_started
		else Color(0.0, 0.0, 0.0, 1.0)
	)


func _start_game() -> void:
	_game_started = true
	_editor_mode = false
	_set_gameplay_active(true)
	_scenario_editor.deactivate()
	_player.visible = true
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.collision_layer = _player_collision_layer
	_player.collision_mask = _player_collision_mask
	_player.add_to_group("player")
	_player_camera.current = true
	visible = false


func _start_editor() -> void:
	_game_started = true
	_editor_mode = true
	_set_gameplay_active(true)
	_player.visible = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.collision_layer = 0
	_player.collision_mask = 0
	_player.remove_from_group("player")
	_player_camera.current = false
	_scenario_editor.activate()
	visible = false


func _return_to_title() -> void:
	get_tree().reload_current_scene()


func _set_gameplay_active(active: bool) -> void:
	for node in get_tree().get_nodes_in_group("gameplay"):
		node.process_mode = (
			Node.PROCESS_MODE_INHERIT
			if active
			else Node.PROCESS_MODE_DISABLED
		)
		if node is Node3D:
			node.visible = active
		elif node is CanvasLayer:
			if node.is_in_group("gameplay_ui"):
				node.visible = active


func _on_vsync_toggled(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED
		if enabled
		else DisplayServer.VSYNC_DISABLED
	)


func _on_shadow_quality_selected(quality_index: int) -> void:
	_apply_shadow_quality(quality_index)


func _apply_shadow_quality(quality_index: int) -> void:
	var directional_size := 2048
	var positional_size := 1024
	match clampi(quality_index, 0, 2):
		0:
			directional_size = 1024
			positional_size = 512
		2:
			directional_size = 4096
			positional_size = 2048

	var viewport := get_viewport()
	RenderingServer.directional_shadow_atlas_set_size(
		directional_size,
		true
	)
	RenderingServer.viewport_set_positional_shadow_atlas_size(
		viewport.get_viewport_rid(),
		positional_size,
		true
	)


func _close_menu() -> void:
	visible = false


func _quit_game() -> void:
	get_tree().quit()
