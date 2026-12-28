extends Node3D

const D := preload("res://scripts/dimensions.gd")
const Ball := preload("res://scripts/ball.gd")
const COUNT: int = 18
const RINGS: int = 4
const SPARKS: int = 18
var trail := ImmediateMesh.new()
var paint := StandardMaterial3D.new()
var samples := PackedVector3Array()
var cursor: int = 0
var used: int = 0
var rings: Array[MeshInstance3D] = []
var sparks: Array[MeshInstance3D] = []
var ages := PackedFloat32Array()
var velocities := PackedVector3Array()
var ring_index: int = 0
var spark_index: int = 0
var freeze: int = 0
var trauma: float = 0.0
var phase: float = 0.0

func _instance(mesh: Mesh) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() == "headless":
		item.tree_exiting.connect(item.set.bind("mesh", null))
	add_child(item)
	return item

func _ready() -> void:
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	_instance(trail)
	samples.resize(COUNT)
	ages.resize(RINGS + SPARKS)
	velocities.resize(SPARKS)
	var pixels := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d: float = Vector2(x-31.5,y-31.5).length()
			pixels.set_pixel(x,y,Color(1,1,1,1.0-smoothstep(1,3,absf(d-27))))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var ink: StandardMaterial3D = paint.duplicate() as StandardMaterial3D
	ink.albedo_texture = ImageTexture.create_from_image(pixels)
	for i in range(RINGS):
		var item: MeshInstance3D = _instance(plane)
		item.material_override = ink.duplicate() as StandardMaterial3D
		rings.append(item)
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.009,0.009,0.031)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("ffe397")
	fleck.material = gold
	for i in range(SPARKS):
		sparks.append(_instance(fleck))
	clear()

func clear() -> void:
	used = 0
	freeze = 0
	trauma = 0
	ages.fill(0)
	trail.clear_surfaces()
	for item in rings:
		item.hide()
	for item in sparks:
		item.hide()

func record(pos: Vector3) -> void:
	samples[cursor] = pos
	cursor = (cursor + 1) % COUNT
	used = mini(COUNT, used + 1)

func tint(ball: Ball) -> Color:
	var spin: Vector3 = ball.omega
	if spin.length() < 40:
		return Color.WHITE
	if absf(spin.y) > absf(spin.x):
		return Color("be76ff")
	return Color("ff5831") if spin.x * ball.vel.z > 0 else Color("41efff")

func _ribbon(ball: Ball, camera: Camera3D) -> void:
	trail.clear_surfaces()
	if not ball.active:
		used = 0
	if used < 2 or DisplayServer.get_name() == "headless":
		return
	var color: Color = tint(ball)
	var gain: float = clampf(ball.vel.length() / 9.0, 0.14, 1.0)
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,paint)
	for i in range(used):
		var n: int = (cursor - used + i + COUNT) % COUNT
		var at: Vector3 = samples[n]
		var tangent: Vector3 = samples[(n+1)%COUNT] - at if i < used-1 else at - samples[(n+COUNT-1)%COUNT]
		var u: float = float(i) / (used-1)
		var side: Vector3 = tangent.cross(camera.position-at).normalized() * u * 0.015
		color.a = gain * u * 0.86
		trail.surface_set_color(color)
		trail.surface_add_vertex(at-side)
		trail.surface_add_vertex(at+side)
	trail.surface_end()

func bounce(at: Vector3, speed: float) -> void:
	var item: MeshInstance3D = rings[ring_index]
	item.position = Vector3(at.x,D.HEIGHT + 0.0015,at.z)
	ages[ring_index] = 0.195
	ring_index = (ring_index+1)%RINGS
	if absf(at.x) > D.WIDTH*0.5-0.022 or absf(at.z) > D.LENGTH*0.5-0.022:
		trauma = maxf(trauma,clampf(speed*0.11,0.20,0.65))

func strike(ball: Ball, center: Vector3, incoming: float) -> void:
	var pace: float = ball.vel.length()
	if pace >= 9.0 or (pace >= 7.1 and ball.omega.x * ball.vel.z > 0 and absf(ball.omega.x) >= 140 and incoming > 3.0):
		freeze = clampi(roundi(pace*0.85),6,9)
		trauma = clampf(pace/13.0,0.42,1.0)
	if ball.pos.distance_squared_to(center) > 0.0036:
		return
	for i in range(6):
		var angle: float = TAU*i/6.0
		var v := Vector3(cos(angle),sin(angle)+0.35,0.25)
		var item: MeshInstance3D = sparks[spark_index]
		item.position = ball.pos
		item.basis = Basis.looking_at(v,Vector3.UP)
		velocities[spark_index] = v * 1.16
		ages[RINGS+spark_index] = 0.098
		spark_index = (spark_index+1)%SPARKS

func draw_frame(ball: Ball, camera: Camera3D, dt: float) -> void:
	_ribbon(ball,camera)
	phase = fmod(phase+dt,10.0)
	camera.h_offset = 0.009 * trauma * sin(phase*119)
	camera.v_offset = 0.006 * trauma * cos(phase*87)
	trauma *= exp(-22*dt)
	for i in range(ages.size()):
		if ages[i] <= 0:
			continue
		ages[i] -= dt
		if i < RINGS:
			var ring: MeshInstance3D = rings[i]
			ring.visible = ages[i] > 0
			ring.scale = Vector3.ONE * (0.264-ages[i])
			(ring.material_override as StandardMaterial3D).albedo_color.a = maxf(0,ages[i]*3.6)
		else:
			var j: int = i-RINGS
			sparks[j].visible = ages[i] > 0
			sparks[j].position += velocities[j]*dt
			velocities[j].y -= 6.0*dt
			sparks[j].scale = Vector3.ONE * maxf(0.01,ages[i]*10)
