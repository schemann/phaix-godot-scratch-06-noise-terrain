extends Node3D
## Makes a landscape out of random numbers.

const SIZE := 128

@export var map_seed := 6

var heights := PackedFloat32Array()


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
	$View.show_heights(heights, noise_time)


func make_heights() -> void:
	seed(map_seed)
	heights.resize(SIZE * SIZE)
	for z: int in SIZE:
		for x: int in SIZE:
			heights[z * SIZE + x] = randf_range(-1.0, 1.0)
