extends Node3D
## Comes with the starting project: it sets trees, bushes and stones on the terrain. Call place() when the terrain is ready.

const WATER_EDGE := 1.2 ## Metres above the water line where the first plant stands.
const TREE_LINE := 16.0 ## No tree above this height ...
const FLAT := 0.8 ## ... and none where the ground is steeper than this (1 is flat, 0 is a wall).
const FLAT_SMALL := 0.9 ## The same for bushes and stones.

const TREES: Array[PackedScene] = [
	preload("res://assets/nature-kit/tree_pineTallA.glb"), preload("res://assets/nature-kit/tree_pineTallB.glb"),
	preload("res://assets/nature-kit/tree_pineRoundA.glb"), preload("res://assets/nature-kit/tree_pineRoundC.glb"),
	preload("res://assets/nature-kit/tree_default.glb"), preload("res://assets/nature-kit/tree_oak.glb"),
]
const SMALL: Array[PackedScene] = [
	preload("res://assets/nature-kit/plant_bush.glb"), preload("res://assets/nature-kit/plant_bushDetailed.glb"),
	preload("res://assets/nature-kit/stone_largeA.glb"), preload("res://assets/nature-kit/stone_largeC.glb"),
	preload("res://assets/nature-kit/stone_largeE.glb"),
]

@export var trees := 700
@export var small_things := 700

var things := {} ## For each model the places where it stands.


func place(terrain: Node3D) -> void:
	things.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var random := RandomNumberGenerator.new()
	random.seed = terrain.map_seed
	var trunks := StaticBody3D.new()
	add_child(trunks)
	scatter(terrain, random, TREES, trees, Vector2(4.2, 6.4), FLAT, trunks)
	scatter(terrain, random, SMALL, small_things, Vector2(1.6, 3.0), FLAT_SMALL, null)


## One MultiMeshInstance3D for each model: hundreds of trees are drawn in one go.
func scatter(terrain: Node3D, random: RandomNumberGenerator, models: Array[PackedScene], count: int, scales: Vector2, flat: float, trunks: StaticBody3D) -> void:
	var feet := {}
	for model: PackedScene in models:
		things[model] = []
		feet[model] = foot_of(mesh_of(model))
	var water: Node3D = terrain.get_node("Water")
	for i: int in count:
		var x := random.randi_range(2, terrain.SIZE - 3)
		var z := random.randi_range(2, terrain.SIZE - 3)
		var spot: Vector3 = terrain.point(x, z)
		var slope: float = slope_at(terrain, x, z)
		if spot.y < water.position.y + WATER_EDGE or spot.y > TREE_LINE or slope < flat:
			continue
		var size := random.randf_range(scales.x, scales.y)
		var turn := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
		var model := models[random.randi_range(0, models.size() - 1)]
		(things[model] as Array).append(Transform3D(turn, Vector3(spot.x, lowest_ground(terrain, spot, feet[model] * size), spot.z)))
		if trunks:
			var trunk := CollisionShape3D.new()
			trunk.shape = CylinderShape3D.new()
			trunk.shape.radius = 0.06 * size
			trunk.shape.height = 4.0
			trunk.position = spot + Vector3.UP * 1.5
			trunks.add_child(trunk)
	for model: PackedScene in models:
		var places: Array = things[model]
		var instances := MultiMeshInstance3D.new()
		instances.multimesh = MultiMesh.new()
		instances.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		instances.multimesh.mesh = mesh_of(model)
		instances.multimesh.instance_count = places.size()
		for j: int in places.size():
			instances.multimesh.set_instance_transform(j, places[j])
		add_child(instances)


## The lowest ground in a circle: a thing that stands there has no gap under it on the side where the slope goes down.
func lowest_ground(terrain: Node3D, spot: Vector3, radius: float) -> float:
	var lowest := spot.y
	for i: int in 16:
		var place := spot + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16.0) * radius
		lowest = minf(lowest, ground(terrain, place.x / terrain.SPACING, place.z / terrain.SPACING))
	return lowest


## The height of the terrain between its points: each square is two triangles.
func ground(terrain: Node3D, x: float, z: float) -> float:
	var column := clampi(floori(x), 0, terrain.SIZE - 2)
	var row := clampi(floori(z), 0, terrain.SIZE - 2)
	var right: float = terrain.point(column + 1, row).y
	var below: float = terrain.point(column, row + 1).y
	if x - column + z - row < 1.0:
		var near: float = terrain.point(column, row).y
		return near + (right - near) * (x - column) + (below - near) * (z - row)
	var far: float = terrain.point(column + 1, row + 1).y
	return far + (below - far) * (column + 1 - x) + (right - far) * (row + 1 - z)


## How far the lowest part of a model reaches to the side.
func foot_of(mesh: Mesh) -> float:
	var reach := 0.0
	var low := mesh.get_aabb().position.y
	for surface: int in mesh.get_surface_count():
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.y < low + 0.02:
				reach = maxf(reach, Vector2(vertex.x, vertex.z).length())
	return reach


## 1 on flat ground, less the steeper it is.
func slope_at(terrain: Node3D, x: int, z: int) -> float:
	var along_x: Vector3 = terrain.point(x + 1, z) - terrain.point(x - 1, z)
	var along_z: Vector3 = terrain.point(x, z + 1) - terrain.point(x, z - 1)
	return along_z.cross(along_x).normalized().y


func mesh_of(model: PackedScene) -> Mesh:
	var scene := model.instantiate()
	var mesh := (scene.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
	scene.free()
	return mesh
