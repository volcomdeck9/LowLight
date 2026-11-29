extends CharacterBody3D
## Player controller. Mouse look is fed in from main.gd. The view is third
## person by default, showing the stand-in body (hero.gd); C switches to first person.

const SPEED := 2.2          # a brisk walk; matches the walk clip without hurrying it much
const SPRINT := 4.4
const GRAVITY := 18.0
const JUMP := 5.5
const EYE_HEIGHT := 1.55
const REACH := 2.6
const Hero := preload("res://scripts/hero.gd")
const BOOM := 3.0          # third-person camera distance

var cam: Camera3D
var pitch := 0.0
var bob := 0.0
var focus: Object = null
var vehicle = null  # the car being driven, if any
var body_shape: CollisionShape3D
var hero: Node3D
var third := true
var jump_pressed := false   # set by main.gd when the jump control goes down in the game (not in a menu)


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
	cam.far = 1400.0
	add_child(cam)
	cam.current = true


## Called by main.gd once the world exists (the body needs a world material).
func add_body(world) -> void:
	hero = Hero.new()
	hero.rotation.y = PI   # the model faces +Z; the player looks along -Z
	add_child(hero)
	hero.setup(world)
	set_meta("mats", [hero.material])   # island.gd re-lights these as the player moves


func toggle_view() -> void:
	third = not third


func look(rel: Vector2) -> void:
	rotate_y(-rel.x * 0.0025)
	pitch = clampf(pitch - rel.y * 0.0025, -1.4, 1.4)
	cam.rotation.x = pitch


func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	var jump_now := jump_pressed
	jump_pressed = false
	if vehicle != null:
		# Ride along so position-based things (delivery hints) follow the car.
		global_position = vehicle.global_position
		rotation.y = vehicle.rotation.y + PI
		return
	if bool(get_meta("seated", false)):
		velocity = Vector3.ZERO
		if hero != null:
			hero.visible = third
			hero.play("idle", 1.0)
		_place_camera()
		_update_focus()
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).limit_length(1.0)   # a half-pushed stick walks slower
	var top := (SPRINT if Input.is_action_pressed("sprint") else SPEED) * Game.speed_factor()
	var sp := top * dir.length()
	velocity.x = dir.x * top
	velocity.z = dir.z * top
	if is_on_floor():
		if jump_now:
			velocity.y = JUMP
			if hero != null:
				hero.jump()
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var moving := dir.length() > 0.0
	if is_on_floor() and moving:
		bob += delta * sp * 1.8
	if hero != null:
		hero.visible = third
		if moving:
			# The body turns to face the way it is going.
			hero.rotation.y = lerp_angle(hero.rotation.y, atan2(input.x, input.y), minf(1.0, 10.0 * delta))
		if hero.clip == "jump" and not is_on_floor():
			pass   # in the air: let the jump play out
		elif moving:
			hero.move("run" if Input.is_action_pressed("sprint") else "walk", sp)
		else:
			hero.play("idle", 1.0)
	_place_camera()
	_update_focus()


func _place_camera() -> void:
	if not third or hero == null:
		cam.position = Vector3(0.0, EYE_HEIGHT + sin(bob) * 0.04, 0.0)
		return
	# Over the right shoulder, pulled in if a wall is in the way.
	var pivot := Vector3(0.0, 1.5, 0.0)
	var arm := Basis(Vector3.RIGHT, pitch) * Vector3(0.45, 0.2, BOOM)
	var from := global_position + pivot
	var to := from + global_transform.basis * arm
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var reach := 1.0
	if not hit.is_empty():
		reach = clampf((hit.position - from).length() / arm.length() - 0.08, 0.1, 1.0)
	cam.position = pivot + arm * reach


func _update_focus() -> void:
	var from := global_position + Vector3(0.0, 1.5, 0.0)   # from the head, in either view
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
	if hero != null:
		hero.visible = false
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
