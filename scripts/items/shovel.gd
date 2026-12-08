extends RefCounted

const ProceduralWorld = preload("res://scripts/world/procedural_world.gd")
const MATERIAL_NAMES := ["Agua", "Arena", "Tierra"]

var _terrain_world: ProceduralWorld
var _selected_material_index := 2


func _init(terrain_world: ProceduralWorld) -> void:
	_terrain_world = terrain_world


func apply_at(world_position: Vector3) -> void:
	_terrain_world.increase_material_proportion_at(
		world_position,
		_selected_material_index
	)


func cycle_material() -> void:
	_selected_material_index = (
		_selected_material_index + 1
	) % MATERIAL_NAMES.size()


func material_name() -> String:
	return MATERIAL_NAMES[_selected_material_index]
