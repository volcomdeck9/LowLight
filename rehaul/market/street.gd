extends Node3D
## The street in front of the market: vans going by with their headlights on the wet road, and rain beyond the deck's edge.

const LANES := [[-1.0, 5.0], [1.0, 9.6]]   # direction along x, z
const EDGE := 7.2                          # z where the deck ends and the rain starts

var vans: Array = []       # [node, direction, speed, wait]
var _rng := RandomNumberGenerator.new()
var rain: Array[GPUParticles3D] = []


func setup(models: Array, tyres: AudioStream) -> void:
	_rng.seed = 9
	for i in models.size():
		var v: Node3D = models[i]
		v.get_parent().remove_child(v)
		add_child(v)
		var lane: Array = LANES[i % 2]
		v.rotation = Vector3(0.0, 0.0 if lane[0] > 0.0 else PI, 0.0)
		v.position = Vector3(-60.0 * lane[0], -0.14, lane[1])
		for s in [-1.0, 1.0]:
			var l := SpotLight3D.new()
			l.light_color = Color(1.0, 0.90, 0.72)
			l.light_energy = 7.0
			l.spot_range = 17.0
			l.spot_angle = 24.0
			l.spot_attenuation = 1.2
			l.light_volumetric_fog_energy = 1.6
			l.shadow_enabled = s > 0.0
			l.position = Vector3(2.12, 0.86, 0.58 * s)
			l.rotation = Vector3(-0.09, -PI * 0.5, 0.0)
			v.add_child(l)
		var tail := OmniLight3D.new()
		tail.light_color = Color(1.0, 0.10, 0.05)
		tail.light_energy = 1.2
		tail.omni_range = 3.5
		tail.position = Vector3(-2.4, 0.9, 0.0)
		v.add_child(tail)
		var a := AudioStreamPlayer3D.new()
		a.stream = tyres
		a.unit_size = 5.0
		a.max_distance = 45.0
		a.volume_db = -5.0
		a.pitch_scale = _rng.randf_range(0.9, 1.08)
		a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		a.bus = "Market"
		v.add_child(a)
		a.play()
		vans.append([v, lane[0], 8.5, 3.0 + 9.0 * i])
	if OS.get_environment("SLICE_VAN") != "":   # for a picture: one stands in view
		vans[0][0].position.x = float(OS.get_environment("SLICE_VAN"))
		vans[0][2] = 0.01
		vans[0][3] = 0.0
	rain.append(_fall(1500, Vector3(32.0, 0.5, 4.2), Vector3(0.0, 11.5, EDGE + 4.4), Vector2(0.010, 0.55), 0.20))
	rain.append(_fall(260, Vector3(32.0, 0.1, 0.05), Vector3(0.0, 10.8, EDGE + 0.05), Vector2(0.016, 0.24), 0.34))   # off the edge
	rain.append(_splashes())


func _fall(count: int, half: Vector3, at: Vector3, size: Vector2, alpha: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = 0.95
	p.preprocess = 1.0
	p.visibility_aabb = AABB(Vector3(-half.x, -13.0, -half.z - 1.0), Vector3(half.x * 2.0, 14.0, half.z * 2.0 + 2.0))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = half
	m.direction = Vector3(0.04, -1.0, 0.0)
	m.spread = 1.0
	m.initial_velocity_min = 11.0
	m.initial_velocity_max = 13.0
	m.gravity = Vector3(0.0, -2.0, 0.0)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = size
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.72, 0.78, 0.86, alpha)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.backlight_enabled = true
	mat.backlight = Color.WHITE
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = at
	return p


## Little crowns where the drops land.
func _splashes() -> GPUParticles3D:
	var p := _fall(420, Vector3(30.0, 0.0, 4.0), Vector3(0.0, -0.11, EDGE + 4.2), Vector2(0.07, 0.05), 0.30)
	p.lifetime = 0.16
	var m: ParticleProcessMaterial = p.process_material
	m.initial_velocity_min = 0.1
	m.initial_velocity_max = 0.3
	m.direction = Vector3.UP
	m.gravity = Vector3.ZERO
	return p


func _process(delta: float) -> void:
	for v: Array in vans:
		var n: Node3D = v[0]
		if v[3] > 0.0:
			v[3] -= delta
			n.visible = v[3] <= 0.0
			continue
		n.position.x += float(v[1]) * float(v[2]) * delta
		if n.position.x * float(v[1]) > 60.0:
			n.position.x = -60.0 * float(v[1])
			n.reset_physics_interpolation()
			v[2] = _rng.randf_range(6.5, 10.5)
			v[3] = _rng.randf_range(4.0, 16.0)
