extends CharacterBody3D
## First-person controller. Mouse look is fed in from main.gd.

const SPEED := 4.2
const SPRINT := 6.5
const GRAVITY := 18.0
const JUMP := 5.5
const EYE_HEIGHT := 1.55
const REACH := 2.6

var cam: Camera3D
var pitch := 0.0
var bob := 0.0
var focus: Object = null
var vehicle = null  # the car being driven, if any
var body_shape: CollisionShape3D


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.85
	add_child(cs)
	body_shape = cs

	cam = Camera3D.new()
	cam.position.y = EYE_HEIGHT
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 120.0
	add_child(cam)
	cam.current = true


func look(rel: Vector2) -> void:
	rotate_y(-rel.x * 0.0025)
	pitch = clampf(pitch - rel.y * 0.0025, -1.4, 1.4)
	cam.rotation.x = pitch


func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	if vehicle != null:
		# Ride along so position-based things (delivery hints) follow the car.
		global_position = vehicle.global_position
		rotation.y = vehicle.rotation.y + PI
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var sp := (SPRINT if Input.is_action_pressed("sprint") else SPEED) * Game.speed_factor()
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if is_on_floor() and dir.length() > 0.0:
		bob += delta * sp * 1.8
	cam.position.y = EYE_HEIGHT + sin(bob) * 0.04
	_update_focus()


func _update_focus() -> void:
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	focus = null
	if not hit.is_empty() and hit.collider.has_meta("action"):
		focus = hit.collider


func enter_vehicle(car) -> void:
	vehicle = car
	focus = null
	body_shape.disabled = true
	velocity = Vector3.ZERO
	car.enter(self)


func exit_vehicle() -> void:
	var car = vehicle
	vehicle = null
	global_position = car.exit_point()
	rotation.y = car.rotation.y + PI  # face the way the car is pointing
	pitch = 0.0
	cam.rotation.x = 0.0
	velocity = Vector3.ZERO
	body_shape.disabled = false
	car.leave()
	cam.current = true


func prompt() -> String:
	if vehicle != null:
		return ""
	if focus == null:
		return ""
	return focus.get_meta("prompt").call()


func interact() -> void:
	if vehicle != null:
		if vehicle.can_exit():
			exit_vehicle()
		else:
			Game.message.emit("Land and stop before getting out.")
		return
	if focus != null:
		focus.get_meta("action").call()
