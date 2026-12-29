extends Node3D
## Makes a landscape out of random numbers.

const OurNoise := preload("noise.gd")

const SIZE := 128
const CELL := 32.0
const SPACING := 2.0
const HEIGHT := 50.0

@export var map_seed := 6

var heights := PackedFloat32Array()
var noise: OurNoise


func _ready() -> void:
	generate()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("new_map"):
		map_seed += 1
		generate()


func generate() -> void:
	var started := Time.get_ticks_usec()
	make_heights()
	var noise_time := (Time.get_ticks_usec() - started) / 1000.0
	build_mesh()
	$View.show_heights(heights, noise_time)


func make_heights() -> void:
	noise = OurNoise.new(map_seed)
	heights.resize(SIZE * SIZE)
	for z: int in SIZE:
		for x: int in SIZE:
			heights[z * SIZE + x] = noise.layered(x / CELL, z / CELL)


func point(x: int, z: int) -> Vector3:
	return Vector3(x * SPACING, heights[z * SIZE + x] * HEIGHT, z * SPACING)


func build_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in SIZE - 1:
		for x: int in SIZE - 1:
			add_triangle(surface, point(x, z), point(x + 1, z), point(x, z + 1))
			add_triangle(surface, point(x + 1, z), point(x + 1, z + 1), point(x, z + 1))
	$Mesh.mesh = surface.commit()


func add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
