extends Node3D
## Makes a landscape out of random numbers.

const OurNoise := preload("noise.gd")

const SIZE := 128
const CELL := 32.0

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
	$View.show_heights(heights, noise_time)


func make_heights() -> void:
	noise = OurNoise.new(map_seed)
	heights.resize(SIZE * SIZE)
	for z: int in SIZE:
		for x: int in SIZE:
			heights[z * SIZE + x] = noise.layered(x / CELL, z / CELL)
