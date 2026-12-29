extends CharacterBody3D
## Comes with the starting project: W, A, S, D or the arrow keys run where the camera looks, the mouse turns the camera
## (click into the game first, Escape lets the mouse go).

const SPEED := 4.0
const STRIDE := 3.7 ## At this speed the feet of the run animation stand still on the ground.
const TURN := 10.0
const MOUSE := 0.004
const DEEPEST := 1.0 ## Metres under the water line: deeper than that the feet never go.
const BORDER := Vector2(3.0, 251.0) ## The terrain ends at 254 metres.

@onready var model: Node3D = $Model
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var ground: RayCast3D = $Ground
@onready var rig: Node3D = $Rig


func _ready() -> void:
	rig.global_position = global_position + Vector3.UP * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rig.rotation.y -= event.screen_relative.x * MOUSE
		rig.rotation.x = clampf(rig.rotation.x - event.screen_relative.y * MOUSE, -1.2, 0.3)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("left", "right", "forward", "back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rig.rotation.y)
	velocity.x = move_toward(velocity.x, direction.x * SPEED, 20.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * SPEED, 20.0 * delta)
	velocity.y -= 20.0 * delta
	if is_on_floor():
		velocity.y = maxf(velocity.y, -1.0)
	var before := position
	move_and_slide()
	stay_on_the_map()
	if direction:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(direction.x, direction.z), TURN * delta)
	var speed := Vector2(position.x - before.x, position.z - before.z).length() / delta
	if speed > 0.3:
		animation.play("run/Run", 0.15, speed / STRIDE)
	else:
		animation.play("idle/Idle", 0.2)


func _process(delta: float) -> void:
	# The capsule touches a slope beside its middle, so the feet follow the ground right under the player.
	if is_on_floor() and ground.is_colliding():
		model.global_position.y = ground.get_collision_point().y
	else:
		model.position.y = 0.0
	rig.global_position = rig.global_position.lerp(global_position + Vector3.UP * 1.5, 1.0 - exp(-12.0 * delta))


## No step over the edge of the map, and deep water carries the player.
func stay_on_the_map() -> void:
	position.x = clampf(position.x, BORDER.x, BORDER.y)
	position.z = clampf(position.z, BORDER.x, BORDER.y)
	var water: Node3D = get_node_or_null("../Water")
	if water and position.y < water.position.y - DEEPEST:
		position.y = water.position.y - DEEPEST
		velocity.y = 0.0
