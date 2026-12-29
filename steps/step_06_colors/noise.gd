extends RefCounted
## Our own noise: neighbours get similar numbers, and the same place always gets the same number.

const TABLE := 64
const OCTAVES := 4

var gradients := PackedVector2Array()


func _init(map_seed: int) -> void:
	seed(map_seed)
	gradients.resize(TABLE * TABLE)
	for i: int in gradients.size():
		gradients[i] = Vector2.from_angle(randf() * TAU)


func gradient(x: int, y: int) -> Vector2:
	return gradients[posmod(y, TABLE) * TABLE + posmod(x, TABLE)]


func ramp(corner_x: int, corner_y: int, x: float, y: float) -> float:
	return gradient(corner_x, corner_y).dot(Vector2(x - corner_x, y - corner_y))


func fade(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func at(x: float, y: float) -> float:
	var left := floori(x)
	var top := floori(y)
	var across := fade(x - left)
	var down := fade(y - top)
	var upper := lerpf(ramp(left, top, x, y), ramp(left + 1, top, x, y), across)
	var lower := lerpf(ramp(left, top + 1, x, y), ramp(left + 1, top + 1, x, y), across)
	return lerpf(upper, lower, down) * sqrt(2.0)


func layered(x: float, y: float) -> float:
	var total := 0.0
	var strength := 1.0
	var strongest := 0.0
	for i: int in OCTAVES:
		total += at(x, y) * strength
		strongest += strength
		strength *= 0.5
		x = x * 2.0 + 0.5
		y = y * 2.0 + 0.5
	return total / strongest
