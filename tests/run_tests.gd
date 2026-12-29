extends SceneTree
## Headless tests of From Scratch 06. They run each step's own main.tscn and noise.gd and measure what the video says about it:
## how far two neighbours are apart, where the hilltops sit, what the smoothing does to a crease, how many small hills the octaves add,
## whether the player stands on what the picture shows, and how far FastNoiseLite is from our noise.
##
##   godot --headless --path . -s tests/run_tests.gd
##
## The script starts itself a second time with --fixed-fps 60, so the walking tests do not wait for the clock.
## "MEASURE <name> <value>" is a figure of docs/plan.md, "FAIL ..." a broken check; the exit code is the number of failures.

const STEPS: Array[String] = [
	"step_00_start", "step_01_value_noise", "step_02_smoothing", "step_03_gradient_noise", "step_04_octaves",
	"step_05_mesh", "step_06_colors", "step_07_walk", "step_08_fast_noise_lite",
]
const NAMES: Array[String] = [
	"Random numbers", "Value noise", "Smoothing", "Gradient noise", "Octaves", "Mesh", "Colors", "Walk", "Our noise",
]
const SIZE := 128
const CELL := 32
const MAP := 6

var failures := 0


func _initialize() -> void:
	if not "--child" in OS.get_cmdline_user_args():
		var output: Array = []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
				"-s", "res://tests/run_tests.gd", "--", "--child"], output, true)
		for chunk: Variant in output:
			printraw(str(chunk))
		quit(code)
		return
	run_all()


func run_all() -> void:
	print("From Scratch 06 tests, Godot %s" % Engine.get_version_info().string)
	await check_steps_load()
	await check_random()
	check_value_noise()
	check_smoothing()
	check_hilltops()
	check_gradient_noise()
	await check_octaves()
	await check_mesh()
	await check_colors()
	await check_collision()
	await check_props()
	await check_walk()
	await check_stride()
	await check_maps()
	await check_fast_noise()
	print("DONE failures=%d" % failures)
	quit(failures)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)


func measure(name: String, value: Variant) -> void:
	print("MEASURE %s %s" % [name, value])


func open(step: int, map: int = MAP, fast: bool = false) -> Node3D:
	var main: Node3D = (load("res://steps/%s/main.tscn" % STEPS[step]) as PackedScene).instantiate()
	main.map_seed = map
	if fast:
		main.use_fast_noise = true
	root.add_child(main)
	return main


func close(main: Node3D) -> void:
	main.queue_free()
	await process_frame


func noise_of(step: int, map: int = MAP) -> RefCounted:
	return (load("res://steps/%s/noise.gd" % STEPS[step]) as GDScript).new(map)


## The heights of a step without its scene.
func field(step: int, map: int = MAP, layered: bool = false) -> PackedFloat32Array:
	var noise := noise_of(step, map)
	var heights := PackedFloat32Array()
	for z: int in SIZE:
		for x: int in SIZE:
			var place := Vector2(x, z) / CELL
			heights.append(noise.layered(place.x, place.y) if layered else noise.at(place.x, place.y))
	return heights


## The mean and the largest difference between a height and its right neighbour.
func neighbour_difference(heights: PackedFloat32Array) -> Vector2:
	var total := 0.0
	var largest := 0.0
	for z: int in SIZE:
		for x: int in SIZE - 1:
			var difference := absf(heights[z * SIZE + x + 1] - heights[z * SIZE + x])
			total += difference
			largest = maxf(largest, difference)
	return Vector2(total / (SIZE * (SIZE - 1)), largest)


## How sharply the slope changes from one pixel to the next: a crease is a large number.
func sharpest_bend(heights: PackedFloat32Array) -> float:
	var sharpest := 0.0
	for z: int in SIZE:
		for x: int in range(1, SIZE - 1):
			var i := z * SIZE + x
			sharpest = maxf(sharpest, absf(heights[i - 1] - 2.0 * heights[i] + heights[i + 1]))
	return sharpest


## Every pixel that is higher than its eight neighbours.
func hilltops(heights: PackedFloat32Array) -> Array[Vector2i]:
	var tops: Array[Vector2i] = []
	for z: int in range(1, SIZE - 1):
		for x: int in range(1, SIZE - 1):
			var highest := true
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					if (dx != 0 or dz != 0) and heights[(z + dz) * SIZE + x + dx] >= heights[z * SIZE + x]:
						highest = false
			if highest:
				tops.append(Vector2i(x, z))
	return tops


func spread(heights: PackedFloat32Array) -> Dictionary:
	var mean := 0.0
	var lowest := INF
	var highest := -INF
	for height: float in heights:
		mean += height / heights.size()
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	var variance := 0.0
	for height: float in heights:
		variance += (height - mean) * (height - mean) / heights.size()
	return {"mean": mean, "low": lowest, "high": highest, "deviation": sqrt(variance)}


func check_steps_load() -> void:
	for step: int in STEPS.size():
		var main := open(step)
		await process_frame
		var bar: String = main.get_node("View/Text").text
		var picture: Texture2D = main.get_node("View/Picture").texture
		check(main.heights.size() == SIZE * SIZE and bar.begins_with(NAMES[step] + "    Map 6    128 x 128    Noise "), "%s runs, its bar reads '%s'" % [STEPS[step], bar])
		check(picture.get_size() == Vector2(SIZE, SIZE), "%s shows a picture of 128 x 128" % STEPS[step])
		var i := 70 * SIZE + 40
		var shown := picture.get_image().get_pixel(40, 70).r
		check(absf(shown - clampf(0.5 + 0.5 * main.heights[i], 0.0, 1.0)) < 0.003, "%s: the grey of a pixel is its height" % STEPS[step])
		if step < 5:
			var column: Transform3D = main.get_node("View").column(i, main.heights[i])
			var top := column.origin.y + column.basis.y.length() / 2.0
			check(main.get_node("Columns").multimesh.instance_count == SIZE * SIZE and absf(top - main.heights[i] * 50.0) < 0.01, "%s: a column ends at the height of its pixel" % STEPS[step])
		await close(main)


func check_random() -> void:
	var main := open(0)
	var difference := neighbour_difference(main.heights)
	measure("random.neighbours", "mean %.2f (%.0f m), largest %.2f (%.0f m)" % [difference.x, difference.x * 50.0, difference.y, difference.y * 50.0])
	check(difference.x > 0.6, "step 0: two neighbours are far apart")
	measure("random.hilltops", hilltops(main.heights).size())
	await close(main)


func check_value_noise() -> void:
	var noise := noise_of(1)
	var same := true
	for y: int in 5:
		for x: int in 5:
			same = same and is_equal_approx(noise.at(x, y), noise.corner(x, y))
	check(same, "step 1: at a corner the noise is the corner's number")
	check(is_equal_approx(noise.at(1.5, 2.0), (noise.corner(1, 2) + noise.corner(2, 2)) / 2.0), "step 1: halfway between two corners is halfway between their numbers")
	check(field(1) == field(1) and field(1) != field(1, MAP + 1), "step 1: the same map number gives the same map, another number another map")
	check(is_equal_approx(noise.at(-0.25, -3.5), noise.at(63.75, 60.5)), "step 1: left of zero the table goes on")
	var difference := neighbour_difference(field(1))
	measure("value.neighbours", "mean %.3f (%.1f m), largest %.3f (%.1f m)" % [difference.x, difference.x * 50.0, difference.y, difference.y * 50.0])
	check(difference.y <= 2.0 / CELL + 0.0001, "step 1: two neighbours are at most 1/16 apart")


func check_smoothing() -> void:
	var noise := noise_of(2)
	check(noise.fade(0.0) == 0.0 and noise.fade(1.0) == 1.0 and noise.fade(0.5) == 0.5, "step 2: fade keeps 0, a half and 1")
	check(noise.fade(0.01) < 0.001 and noise.fade(0.99) > 0.999, "step 2: fade starts flat and ends flat")
	var same := true
	for i: int in 101:
		same = same and absf(noise.fade(i / 100.0) - smoothstep(0.0, 1.0, i / 100.0)) < 0.000001
	check(same, "step 2: fade is Godot's smoothstep(0, 1, t)")
	var before := sharpest_bend(field(1))
	var after := sharpest_bend(field(2))
	measure("smoothing.bend", "%.4f before, %.4f after, %.1f times less" % [before, after, before / after])
	check(before > 5.0 * after, "step 2: the creases are gone")
	check(is_equal_approx(noise.at(2.0, 3.0), noise_of(1).at(2.0, 3.0)), "step 2: the corners keep their numbers")


func check_hilltops() -> void:
	for step: int in [1, 2, 3]:
		var tops := 0
		var on_corner := 0
		for map: int in range(1, 21):
			for top: Vector2i in hilltops(field(step, map)):
				tops += 1
				if top.x % CELL == 0 and top.y % CELL == 0:
					on_corner += 1
		measure("hilltops.step_%d" % step, "%d of %d on a corner of the grid (20 maps)" % [on_corner, tops])
		if step == 3:
			check(on_corner == 0 and tops > 20, "step 3: no hilltop sits on a corner")
		else:
			check(on_corner == tops and tops > 20, "step %d: every hilltop sits on a corner" % step)


func check_gradient_noise() -> void:
	var noise := noise_of(3)
	var zero := true
	var length := true
	for y: int in 5:
		for x: int in 5:
			zero = zero and is_zero_approx(noise.at(x, y))
			length = length and is_equal_approx(noise.gradient(x, y).length(), 1.0)
	check(zero, "step 3: at a corner the noise is zero")
	check(length, "step 3: every arrow is 1 long")
	var arrow: Vector2 = noise.gradient(1, 1)
	check(noise.at(1.0 + arrow.x * 0.05, 1.0 + arrow.y * 0.05) > 0.0 and noise.at(1.0 - arrow.x * 0.05, 1.0 - arrow.y * 0.05) < 0.0, "step 3: the ground rises where the arrow points and falls behind it")
	var low := 0.0
	var high := 0.0
	for map: int in range(1, 21):
		var numbers := spread(field(3, map))
		low = minf(low, numbers.low)
		high = maxf(high, numbers.high)
	measure("gradient.range", "%.2f to %.2f over 20 maps" % [low, high])
	check(low >= -1.0 and high <= 1.0 and low < -0.7 and high > 0.7, "step 3: the noise fills -1 to 1 and never leaves it")
	measure("gradient.bend", "%.4f" % sharpest_bend(field(3)))


func check_octaves() -> void:
	var before := field(3)
	var after := field(4, MAP, true)
	var noise := noise_of(4)
	check(noise.OCTAVES == 4, "step 4: four octaves")
	measure("octaves.hilltops", "%d before, %d after" % [hilltops(before).size(), hilltops(after).size()])
	check(hilltops(after).size() > 3 * hilltops(before).size(), "step 4: many small hills on the large ones")
	var by_hand: float = (noise.at(1.3, 2.7) + noise.at(3.1, 5.9) / 2.0 + noise.at(6.7, 12.3) / 4.0 + noise.at(13.9, 25.1) / 8.0) / 1.875
	check(absf(noise.layered(1.3, 2.7) - by_hand) < 0.0001, "step 4: each octave is twice as fine and half as strong")
	var numbers := spread(after)
	measure("octaves.range", "%.2f to %.2f" % [numbers.low, numbers.high])
	check(numbers.low >= -1.0 and numbers.high <= 1.0, "step 4: the sum stays in -1 to 1")
	var main := open(4)
	check(main.heights == after, "step 4: the terrain uses all octaves")
	await close(main)


func check_mesh() -> void:
	var main := open(5)
	var arrays: Array = main.get_node("Mesh").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	measure("mesh.triangles", "%d (%d vertices)" % [points.size() / 3, points.size()])
	check(points.size() == 127 * 127 * 6, "step 5: two triangles for each square of the grid")
	var up := true
	var on_heights := true
	for i: int in points.size():
		up = up and normals[i].y > 0.0
		var x := roundi(points[i].x / 2.0)
		var z := roundi(points[i].z / 2.0)
		on_heights = on_heights and absf(points[i].y - main.heights[z * SIZE + x] * 50.0) < 0.001
	check(up, "step 5: every triangle looks up")
	check(on_heights, "step 5: every corner of a triangle is a height of the picture")
	# Godot computes the normal of the side it draws. The same direction means that the visible side is the upper one.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i: int in 300:
		tool.add_vertex(points[i])
	tool.generate_normals()
	var made: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_NORMAL]
	var same := true
	for i: int in 300:
		same = same and made[i].distance_to(normals[i]) < 0.01
	check(same, "step 5: our normals are the ones Godot computes for the visible side")
	check(not main.get_node("Columns").visible, "step 5: the columns are gone")
	await close(main)


func check_colors() -> void:
	var main := open(6)
	var up := Vector3.UP
	var steep := Vector3(1.0, 0.5, 0.0).normalized()
	check(main.ground_color(-4.0, up) == main.SAND and main.ground_color(-4.0, steep) == main.SAND, "step 6: sand at the water")
	check(main.ground_color(5.0, up) == main.GRASS and main.ground_color(20.0, up) == main.SNOW, "step 6: grass, and snow above it")
	check(main.ground_color(5.0, steep) == main.ROCK and main.ground_color(20.0, steep) == main.ROCK, "step 6: a steep triangle is rock at every height")
	measure("colors.steep", "%.0f degrees" % rad_to_deg(acos(main.STEEP)))
	var arrays: Array = main.get_node("Mesh").mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var water: float = main.get_node("Water").position.y
	var count := {"sand": 0, "grass": 0, "rock": 0, "snow": 0}
	var under := 0
	for i: int in range(0, points.size(), 3):
		if (points[i].y + points[i + 1].y + points[i + 2].y) / 3.0 < water:
			under += 1
			continue
		for pair: Array in [["sand", main.SAND], ["grass", main.GRASS], ["rock", main.ROCK], ["snow", main.SNOW]]:
			if absf(colors[i].r - pair[1].r) < 0.01 and absf(colors[i].b - pair[1].b) < 0.01:
				count[pair[0]] += 1
	var all := points.size() / 3
	measure("colors.shares", "under water %.0f %%, sand %.0f %%, grass %.0f %%, rock %.0f %%, snow %.1f %%" % [100.0 * under / all, 100.0 * count.sand / all, 100.0 * count.grass / all, 100.0 * count.rock / all, 100.0 * count.snow / all])
	check(under + count.sand + count.grass + count.rock + count.snow == all, "step 6: every triangle has one of the four colors")
	check(mini(mini(count.sand, count.grass), mini(count.rock, count.snow)) > all * 0.01, "step 6: map 6 shows all four")
	measure("colors.heights", "%.1f m to %.1f m" % [spread(main.heights).low * 50.0, spread(main.heights).high * 50.0])
	await close(main)


## The height of the mesh under a place, from the two triangles of its square.
func ground_at(main: Node3D, x: float, z: float) -> float:
	var column := clampi(floori(x / 2.0), 0, SIZE - 2)
	var row := clampi(floori(z / 2.0), 0, SIZE - 2)
	var across := x / 2.0 - column
	var down := z / 2.0 - row
	var right: float = main.point(column + 1, row).y
	var below: float = main.point(column, row + 1).y
	if across + down < 1.0:
		var corner: float = main.point(column, row).y
		return corner + (right - corner) * across + (below - corner) * down
	var far: float = main.point(column + 1, row + 1).y
	return far + (below - far) * (1.0 - across) + (right - far) * (1.0 - down)


func check_collision() -> void:
	var main := open(7)
	await physics_frame
	await physics_frame
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var worst := 0.0
	var missed := 0
	for i: int in 1000:
		var x := random.randf_range(1.0, 253.0)
		var z := random.randf_range(1.0, 253.0)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 100.0, z), Vector3(x, -100.0, z), 1)
		var trunk_free: Array[RID] = [main.get_node("Props").get_child(0).get_rid()]
		ray.exclude = trunk_free
		var hit := main.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			missed += 1
		else:
			worst = maxf(worst, absf(hit.position.y - ground_at(main, x, z)))
	measure("collision.difference", "largest %.4f m at 1000 places" % worst)
	check(missed == 0 and worst < 0.01, "step 7: the collision is the ground the picture shows")
	await close(main)


## Nothing floats (series rule 65): the lowest ring of every tree, bush and stone is in the ground all around.
func check_props() -> void:
	var main := open(7)
	await process_frame
	var props: Node3D = main.get_node("Props")
	var worst := -INF
	var things := 0
	var in_water := 0
	for model: PackedScene in props.things:
		var mesh: Mesh = props.mesh_of(model)
		var ring: Array[Vector3] = []
		var low := mesh.get_aabb().position.y
		for surface: int in mesh.get_surface_count():
			for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				if vertex.y < low + 0.01:
					ring.append(vertex)
		var model_worst := -INF
		for place: Transform3D in props.things[model]:
			things += 1
			in_water += int(place.origin.y < main.get_node("Water").position.y)
			for vertex: Vector3 in ring:
				var spot := place * vertex
				model_worst = maxf(model_worst, spot.y - ground_at(main, spot.x, spot.z))
		measure("props.%s" % model.resource_path.get_file(), "%d, highest gap %.3f m" % [props.things[model].size(), model_worst])
		worst = maxf(worst, model_worst)
	measure("props", "%d things, the highest gap under one %.3f m" % [things, worst])
	check(things > 200 and worst < 0.01, "step 7: nothing floats")
	check(in_water == 0, "step 7: nothing grows in the water")
	await close(main)


func check_walk() -> void:
	var main := open(7)
	var player: CharacterBody3D = main.get_node("Player")
	var start: Vector3 = player.position
	check(absf(start.y - 1.0 - main.highest_point().y) < 0.001, "step 7: the player starts one metre over the highest point")
	for i: int in 60:
		await physics_frame
	check(player.is_on_floor() and absf(player.position.y - ground_at(main, player.position.x, player.position.z)) < 0.3, "step 7: the player lands on the ground")
	var model: Node3D = player.get_node("Model")
	var worst := 0.0
	var fell := 0
	var deepest := INF
	var on_floor := 0
	var frames := 0
	for turn: int in 8:
		player.position = start
		player.velocity = Vector3.ZERO
		player.rig.rotation.y = turn * TAU / 8.0
		for i: int in 60:
			await physics_frame
		Input.action_press("forward")
		var from := player.position
		for i: int in 600:
			await physics_frame
			deepest = minf(deepest, player.position.y)
			if player.position.y > main.get_node("Water").position.y:
				frames += 1
				on_floor += int(player.is_on_floor())
			var ground := ground_at(main, player.position.x, player.position.z)
			fell += int(player.position.y < ground - 0.5)
			if player.is_on_floor():
				worst = maxf(worst, absf(model.global_position.y - ground_at(main, player.position.x, player.position.z)))
		Input.action_release("forward")
		measure("walk.direction_%d" % turn, "%.0f m in 10 s, from %.1f m to %.1f m" % [Vector2(player.position.x - from.x, player.position.z - from.z).length(), from.y, player.position.y])
	measure("walk.floor", "%.1f %% of %d frames on dry land on the floor, the feet at most %.3f m off the ground" % [100.0 * on_floor / frames, frames, worst])
	check(worst < 0.01, "step 7: the feet are on the ground")
	check(deepest > main.get_node("Water").position.y - 1.02, "step 7: deep water carries the player")
	check(fell == 0, "step 7: the player never falls through the ground")
	check(on_floor > frames * 0.9, "step 7: the player stays on the ground on the way down")
	await close(main)


## The run fits the speed: while a foot is on the ground it moves back as fast as the player moves forward.
func check_stride() -> void:
	var main := open(7)
	var player: CharacterBody3D = main.get_node("Player")
	player.set_physics_process(false)
	player.set_process(false)
	var animation: AnimationPlayer = player.get_node("AnimationPlayer")
	var skeleton: Skeleton3D = player.find_children("*", "Skeleton3D", true, false)[0]
	var feet: Array[int] = []
	for bone: int in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone) in ["LeftToes", "RightToes"]:
			feet.append(bone)
	animation.play("run/Run")
	var length := animation.current_animation_length
	var speeds: Array[float] = []
	for foot: int in feet:
		var lowest := INF
		var places: Array[Vector3] = []
		for i: int in 81:
			animation.seek(length * i / 80.0, true)
			var spot := player.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin
			places.append(spot)
			lowest = minf(lowest, spot.y)
		for i: int in range(1, 81):
			if places[i].y < lowest + 0.012 and places[i].z < places[i - 1].z:
				speeds.append((places[i - 1].z - places[i].z) / (length / 80.0))
	speeds.sort()
	var foot_speed := speeds[speeds.size() / 2]
	measure("walk.stride", "a foot on the ground moves back at %.2f m/s (median of %d samples), the player runs at %.1f m/s with the animation %.2f times as fast" % [foot_speed, speeds.size(), player.SPEED, player.SPEED / player.STRIDE])
	check(feet.size() == 2 and absf(foot_speed - player.STRIDE) < 0.2, "step 7: the feet do not slide")
	await close(main)


## R makes a new map: every map has its start on dry land.
func check_maps() -> void:
	var lowest := INF
	var dry := 1.0
	for map: int in range(1, 31):
		var main := open(7, map)
		lowest = minf(lowest, main.highest_point().y)
		var land := 0
		for height: float in main.heights:
			land += int(height * 50.0 > main.get_node("Water").position.y)
		dry = minf(dry, float(land) / main.heights.size())
		await close(main)
	measure("maps", "the lowest start of 30 maps is %.1f m high, the wettest map is %.0f %% land" % [lowest, dry * 100.0])
	check(lowest > 5.0 and dry > 0.3, "step 7: 30 maps start on dry land")


func check_fast_noise() -> void:
	var plain := FastNoiseLite.new()
	measure("fast.defaults", "type %d, frequency %.3f, fractal %d, octaves %d, lacunarity %.1f, gain %.1f" % [plain.noise_type, plain.frequency, plain.fractal_type, plain.fractal_octaves, plain.fractal_lacunarity, plain.fractal_gain])
	check(plain.noise_type == FastNoiseLite.TYPE_SIMPLEX_SMOOTH and is_equal_approx(plain.frequency, 0.01) and plain.fractal_type == FastNoiseLite.FRACTAL_FBM and plain.fractal_octaves == 5, "FastNoiseLite's own start values are the ones the plan names")
	var ours := open(8)
	var fast := open(8, MAP, true)
	check(fast.fast_noise.fractal_octaves == 4 and is_equal_approx(fast.fast_noise.frequency, 1.0 / CELL), "step 8: FastNoiseLite gets our cell and our octaves")
	var a := {"low": 0.0, "high": 0.0, "deviation": 0.0}
	var b := {"low": 0.0, "high": 0.0, "deviation": 0.0}
	for map: int in range(1, 21):
		ours.map_seed = map
		fast.map_seed = map
		ours.make_heights()
		fast.make_heights()
		for pair: Array in [[a, ours], [b, fast]]:
			var numbers := spread(pair[1].heights)
			pair[0].low = minf(pair[0].low, numbers.low)
			pair[0].high = maxf(pair[0].high, numbers.high)
			pair[0].deviation += numbers.deviation / 20.0
	measure("fast.ours", "%.2f to %.2f, deviation %.3f (20 maps)" % [a.low, a.high, a.deviation])
	measure("fast.theirs", "%.2f to %.2f, deviation %.3f (20 maps)" % [b.low, b.high, b.deviation])
	check(absf(a.deviation - b.deviation) < 0.05, "step 8: both landscapes are equally hilly")
	measure("fast.neighbours", "ours %.4f, FastNoiseLite %.4f" % [neighbour_difference(ours.heights).x, neighbour_difference(fast.heights).x])
	var times := [[], []]
	for i: int in 15:
		for j: int in 2:
			var started := Time.get_ticks_usec()
			[ours, fast][j].make_heights()
			times[j].append(Time.get_ticks_usec() - started)
	times[0].sort()
	times[1].sort()
	measure("fast.time", "ours %.1f ms, FastNoiseLite %.2f ms, %.0f times faster" % [times[0][7] / 1000.0, times[1][7] / 1000.0, float(times[0][7]) / times[1][7]])
	check(times[0][7] > 10 * times[1][7], "step 8: FastNoiseLite is more than ten times faster")
	var image: Image = fast.fast_noise.get_image(SIZE, SIZE)
	measure("fast.image", "format %d (L8 is %d)" % [image.get_format(), Image.FORMAT_L8])
	await close(ours)
	await close(fast)
	var main := open(8)
	await process_frame
	var before: PackedFloat32Array = main.heights.duplicate()
	Input.action_press("switch_noise")
	await process_frame
	await process_frame
	Input.action_release("switch_noise")
	check(main.use_fast_noise and main.heights != before and main.get_node("View/Text").text.begins_with("FastNoiseLite"), "step 8: F switches to FastNoiseLite, and the bar says so")
	await process_frame
	Input.action_press("new_map")
	await process_frame
	await process_frame
	Input.action_release("new_map")
	check(main.map_seed == MAP + 1, "step 8: R makes the next map")
	await close(main)
