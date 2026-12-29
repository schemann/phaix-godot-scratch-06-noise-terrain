extends Node3D
## Makes a landscape out of random numbers.

const OurNoise := preload("noise.gd")

const SIZE := 128
const CELL := 32.0
const SPACING := 2.0
const HEIGHT := 50.0
const BORDER := 16

const SAND_LINE := -3.0
const SNOW_LINE := 16.0
const STEEP := 0.7
const SAND := Color(0.82, 0.74, 0.52)
const GRASS := Color(0.36, 0.56, 0.25)
const ROCK := Color(0.45, 0.42, 0.39)
const SNOW := Color(0.82, 0.86, 0.92)

@export var map_seed := 6
@export var use_fast_noise := false

var heights := PackedFloat32Array()
var noise: OurNoise
var fast_noise := FastNoiseLite.new()


func _ready() -> void:
	generate()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("new_map"):
		map_seed += 1
		generate()
	if Input.is_action_just_pressed("switch_noise"):
		use_fast_noise = not use_fast_noise
		generate()


func generate() -> void:
	var started := Time.get_ticks_usec()
	make_heights()
	var noise_time := (Time.get_ticks_usec() - started) / 1000.0
	build_mesh()
	$Body/Shape.shape = $Mesh.mesh.create_trimesh_shape()
	$Player.position = highest_point() + Vector3.UP
	$Props.place(self)
	$View.step_name = "FastNoiseLite" if use_fast_noise else "Our noise"
	$View.show_heights(heights, noise_time)


func make_heights() -> void:
	noise = OurNoise.new(map_seed)
	fast_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	fast_noise.seed = map_seed
	fast_noise.frequency = 1.0 / CELL
	fast_noise.fractal_octaves = OurNoise.OCTAVES
	heights.resize(SIZE * SIZE)
	for z: int in SIZE:
		for x: int in SIZE:
			if use_fast_noise:
				heights[z * SIZE + x] = fast_noise.get_noise_2d(x, z)
			else:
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
	var normal := (c - a).cross(b - a).normalized()
	surface.set_normal(normal)
	surface.set_color(ground_color((a.y + b.y + c.y) / 3.0, normal))
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func ground_color(height: float, normal: Vector3) -> Color:
	if height < SAND_LINE:
		return SAND
	if normal.y < STEEP:
		return ROCK
	if height > SNOW_LINE:
		return SNOW
	return GRASS


func highest_point() -> Vector3:
	var highest := point(BORDER, BORDER)
	for z: int in range(BORDER, SIZE - BORDER):
		for x: int in range(BORDER, SIZE - BORDER):
			if point(x, z).y > highest.y:
				highest = point(x, z)
	return highest
