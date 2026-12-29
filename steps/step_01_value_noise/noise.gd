extends RefCounted
## Our own noise: neighbours get similar numbers, and the same place always gets the same number.

const TABLE := 64

var numbers := PackedFloat32Array()


func _init(map_seed: int) -> void:
	seed(map_seed)
	numbers.resize(TABLE * TABLE)
	for i: int in numbers.size():
		numbers[i] = randf_range(-1.0, 1.0)


func corner(x: int, y: int) -> float:
	return numbers[posmod(y, TABLE) * TABLE + posmod(x, TABLE)]


func at(x: float, y: float) -> float:
	var left := floori(x)
	var top := floori(y)
	var across := x - left
	var down := y - top
	var upper := lerpf(corner(left, top), corner(left + 1, top), across)
	var lower := lerpf(corner(left, top + 1), corner(left + 1, top + 1), across)
	return lerpf(upper, lower, down)
