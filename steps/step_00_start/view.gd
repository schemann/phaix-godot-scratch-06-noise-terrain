extends CanvasLayer
## A helper: it shows the heights as a grey picture (white is high, black is low) and as columns, one column for every pixel.
## It only draws. It never changes a height.

const SPACING := 2.0 ## Metres between two columns.
const HEIGHT := 50.0 ## Metres of a column above or below zero when its number is 1 or -1.
const BIG := Rect2(48, 144, 512, 512) ## Where the picture is while nobody walks on the terrain ...
const SMALL := Rect2(28, 492, 200, 200) ## ... and once there is a Player: a small map.
const LINE := Color(0.98, 0.78, 0.25)

@export var step_name := "Start"
## One column for every pixel of the picture.
@export var columns := true
## The grid of the noise over the picture: its corners with their numbers, or their arrows.
@export var grid := false

var size := 0
var milliseconds := 0.0

@onready var terrain: Node3D = get_parent()
@onready var column_mesh: MultiMeshInstance3D = $"../Columns"
@onready var camera: Camera3D = $"../Camera"
@onready var player: Node3D = get_node_or_null("../Player")
@onready var text: Label = $Text
@onready var frame: ColorRect = $Frame
@onready var picture: TextureRect = $Picture
@onready var marks: Control = $Marks


func _ready() -> void:
	marks.draw.connect(draw_marks)
	place_picture()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("overview") and player:
		camera.current = not camera.current
		place_picture()
	marks.queue_redraw()


func place_picture() -> void:
	var walking := player != null and not camera.current
	var place := SMALL if walking else BIG
	frame.position = place.position - Vector2(6, 6)
	frame.size = place.size + Vector2(12, 12)
	picture.position = place.position
	picture.size = place.size
	marks.position = place.position
	marks.size = place.size


func show_heights(heights: PackedFloat32Array, noise_time: float) -> void:
	size = roundi(sqrt(heights.size()))
	milliseconds = noise_time
	var pixels := PackedByteArray()
	pixels.resize(heights.size())
	for i: int in heights.size():
		pixels[i] = roundi(255.0 * grey(heights[i]))
	var image := Image.create_from_data(size, size, false, Image.FORMAT_L8, pixels)
	picture.texture = ImageTexture.create_from_image(image)
	column_mesh.visible = columns
	if columns:
		show_columns(heights)
	text.text = "%s    Map %d    %d x %d    Noise %.0f ms" % [step_name, terrain.map_seed, size, size, milliseconds]


## 0 is black, 1 is white; the number 0 is the grey in the middle.
func grey(height: float) -> float:
	return clampf(0.5 + 0.5 * height, 0.0, 1.0)


func show_columns(heights: PackedFloat32Array) -> void:
	var multimesh := column_mesh.multimesh
	multimesh.instance_count = heights.size()
	for i: int in heights.size():
		multimesh.set_instance_transform(i, column(i, heights[i]))
		var shade := grey(heights[i])
		multimesh.set_instance_color(i, Color(shade, shade, shade))


## A box as wide as the space between two pixels, from under the map up to the height of its pixel.
func column(i: int, height: float) -> Transform3D:
	var bottom := -HEIGHT - 2.0
	var top := height * HEIGHT
	return Transform3D(Basis.from_scale(Vector3(SPACING, top - bottom, SPACING)),
			Vector3((i % size) * SPACING, (top + bottom) / 2.0, floori(i / float(size)) * SPACING))


func draw_marks() -> void:
	if player and size > 0:
		var spot := Vector2(player.position.x, player.position.z) / (SPACING * (size - 1)) * marks.size
		marks.draw_circle(spot, 7.0, Color(0.1, 0.1, 0.12))
		marks.draw_circle(spot, 5.0, LINE)
	if not grid or not "noise" in terrain or terrain.noise == null:
		return
	var step: float = terrain.CELL / size * marks.size.x
	var cells := floori(size / terrain.CELL)
	for i: int in cells + 1:
		marks.draw_line(Vector2(i * step, 0), Vector2(i * step, marks.size.y), Color(LINE, 0.55), 2.0)
		marks.draw_line(Vector2(0, i * step), Vector2(marks.size.x, i * step), Color(LINE, 0.55), 2.0)
	for y: int in cells + 1:
		for x: int in cells + 1:
			var spot := Vector2(x, y) * step
			if "gradients" in terrain.noise:
				draw_arrow(spot, terrain.noise.gradient(x, y) * step * 0.36)
			else:
				var shade := grey(terrain.noise.corner(x, y))
				marks.draw_circle(spot, 13.0, LINE)
				marks.draw_circle(spot, 10.0, Color(shade, shade, shade))


func draw_arrow(from: Vector2, arrow: Vector2) -> void:
	var tip := from + arrow
	var side := arrow.normalized().orthogonal() * 7.0
	var back := tip - arrow.normalized() * 15.0
	marks.draw_line(from, back, LINE, 4.0, true)
	marks.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), LINE)
	marks.draw_circle(from, 5.0, LINE)
