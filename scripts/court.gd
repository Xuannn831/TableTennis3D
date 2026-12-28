extends Node3D

const D := preload("res://scripts/dimensions.gd")
const INK := Color("111c27")
const WHITE := Color("f5fcff")
const LIME := Color("d4fe57")

func _ready() -> void:
	_light()
	_hall()
	_table()
	_net()

func _light() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("17242f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eef5ff")
	env.ambient_light_energy = 0.41
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-51, -37, 0)
	key.light_energy = 0.88
	key.shadow_enabled = false
	add_child(key)

func material(color: Color, flat: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.82
	m.metallic_specular = 0.16
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if flat:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func mesh_at(parent: Node3D, mesh: PrimitiveMesh, mat: StandardMaterial3D, at: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	mesh.material = mat
	item.mesh = mesh
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Release the resource before the 4.2 dummy renderer tears down its mesh RID.
	if DisplayServer.get_name() == "headless":
		item.tree_exiting.connect(item.set.bind("mesh", null))
	parent.add_child(item)
	return item

func box(at: Vector3, size: Vector3, mat: StandardMaterial3D, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_at(parent, mesh, mat, at)

func disk(parent: Node3D, at: Vector3, r: float, h: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 48
	mesh.rings = 1
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	return mesh_at(parent, mesh, mat, at)

func _plane(parent: Node3D, at: Vector3, size: Vector2, mat: StandardMaterial3D) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	return mesh_at(parent, plane, mat, at)

# One small generated alpha map per decal, with mipmaps for stable distant edges.
func _decal(ring: bool) -> StandardMaterial3D:
	var pixels := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var d: float = Vector2(x - 63.5, y - 63.5).length() / 63.5
			var a: float = 1.0 - smoothstep(0.25, 1.0, d)
			if ring:
				a = maxf(a * 0.85, 1.0 - smoothstep(0.055, 0.12, absf(d - 0.84)))
			pixels.set_pixel(x, y, Color(1, 1, 1, a))
	pixels.generate_mipmaps()
	var mat := material(Color(0.004, 0.025, 0.07, 0.57), true)
	mat.albedo_texture = ImageTexture.create_from_image(pixels)
	return mat

# Bake soft falloff into static surfaces once. No shadow passes or shaders.
func _surface(color: Color, edge: float, grain: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = material(color)
	var data := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 257
	for y in range(256):
		for x in range(256):
			var uv := Vector2(x, y) / 255.0
			var d: float = uv.distance_to(Vector2(0.48, 0.26))
			var light: float = lerpf(1.0, edge, smoothstep(0.0, 0.9, d)) - rng.randf() * grain
			data.set_pixel(x, y, Color(light, light, light))
	data.generate_mipmaps()
	mat.albedo_texture = ImageTexture.create_from_image(data)
	return mat

# Repeated pools of light baked into the end wall. No per-pixel lights.
func _wall() -> void:
	var sheet := Image.create(256,128,false,Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(256):
			var uv := Vector2(x/255.0,y/127.0)
			var d: float = absf(uv.x-0.5)
			var cone: float = exp(-d*d/(0.003+0.15*uv.y))*exp(-2.1*uv.y)
			var v: float = 0.30+0.67*cone
			if x%9<2:
				v *= 0.64
			sheet.set_pixel(x,y,Color(v,v,v))
	sheet.generate_mipmaps()
	var wall: StandardMaterial3D = material(Color("718190"),true)
	wall.albedo_texture = ImageTexture.create_from_image(sheet)
	var beam: StandardMaterial3D = material(Color("1d2834"))
	var bulb: StandardMaterial3D = material(Color("d3e6ee"),true)
	var trim: StandardMaterial3D = material(Color("768898"))
	for i in range(-5,6):
		var x: float = 2.2*i
		var panel: MeshInstance3D = _plane(self,Vector3(x,1.74,-5.13),Vector2(2.19,1.91),wall)
		panel.rotation.x = PI/2
		box(Vector3(x,2.63,-5.01),Vector3(1.24,0.07,0.16),beam)
		box(Vector3(x,2.595,-4.92),Vector3(1.1,0.026,0.03),bulb)
		box(Vector3(x+1.1,1.76,-5.05),Vector3(0.042,1.94,0.09),beam)
	box(Vector3(0,0.79,-5.05),Vector3(22,0.028,0.09),trim)
	box(Vector3(0,2.72,-5.05),Vector3(22,0.15,0.28),beam)
	for side: float in [-1.0,1.0]:
		var barrier: StandardMaterial3D = _surface(Color("184460"),0.54,0.015)
		for i in range(3):
			var z: float = -3.95+2.13*i
			box(Vector3(side*2.65,0.36,z),Vector3(0.045,0.72,2.10),barrier)
			box(Vector3(side*2.65,0.722,z),Vector3(0.055,0.012,2.11),trim)

func _hall() -> void:
	_wall()
	_plane(self, Vector3.ZERO, Vector2(13, 13), _surface(Color("526271"), 0.15, 0.035))
	var line: StandardMaterial3D = material(Color("405466"))
	var dark: StandardMaterial3D = material(Color("111b28"))
	var seam: StandardMaterial3D = material(Color("192938"))
	var pad: StandardMaterial3D = _surface(Color("233749"), 0.52, 0.0)
	box(Vector3(0, 2, -5.3), Vector3(26, 4, 0.1), dark)
	for i in range(-6, 7):
		box(Vector3(i * 1.45, 0.385, -5.2), Vector3(1.438, 0.77, 0.09), pad)
		box(Vector3(i * 1.45, 2.3, -5.24), Vector3(0.015, 3, 0.01), seam)
	box(Vector3(0, 0.78, -5.19), Vector3(26, 0.016, 0.025), line)
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.82 * side, 0, 0), Vector3(0.032, 0.002, 7.3), line)
		box(Vector3(0, 0, 3.65 * side), Vector3(3.672, 0.002, 0.032), line)
		box(Vector3(2.16 * side, 0.1, -5.14), Vector3(1.75, 0.022, 0.018), material(Color("638187"), true))
	var shade: StandardMaterial3D = _decal(false)
	_plane(self, Vector3(0, 0.002, 0), Vector2(3.4, 5.0), shade)
	for x: float in [-0.62, 0.62]:
		for z: float in [-1.08, 1.08]:
			_plane(self, Vector3(x, 0.003, z), Vector2(0.36, 0.4), shade)

func _table() -> void:
	var steel: StandardMaterial3D = material(Color("192431"))
	var frame: StandardMaterial3D = material(Color("0d1724"))
	var stripe: StandardMaterial3D = material(Color("54cdfa"))
	var paint: StandardMaterial3D = material(WHITE)
	box(D.TOP_CENTER, D.TOP_HALF * 2, material(Color("104e85")))
	_plane(self, Vector3(0, D.HEIGHT + 0.0001, 0), Vector2(D.WIDTH, D.LENGTH), _surface(Color("2275a6"), 0.64, 0.017))
	# Coplanar markings share the edges without overlapping at the corners.
	var y: float = D.HEIGHT + 0.00055
	# Mipmapping preserves the 3 mm stripe when it projects below one pixel.
	var stripe_image := Image.create(64, 8, false, Image.FORMAT_RGBA8)
	stripe_image.fill(Color(1, 1, 1, 0))
	stripe_image.fill_rect(Rect2i(28, 0, 8, 8), Color.WHITE)
	stripe_image.generate_mipmaps()
	var center_line: StandardMaterial3D = material(Color(1, 1, 1, 0.98))
	center_line.albedo_texture = ImageTexture.create_from_image(stripe_image)
	center_line.render_priority = -2
	_plane(self, Vector3(0, y, 0), Vector2(0.024, D.LENGTH - 0.04), center_line)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * (D.WIDTH * 0.5 - 0.01), y, 0), Vector3(0.02, 0.0005, D.LENGTH - 0.04), paint)
		box(Vector3(0, y, side * 1.36), Vector3(D.WIDTH, 0.0005, 0.02), paint)
		box(Vector3(0, 0.695, side * 1.35), Vector3(1.51, 0.08, 0.03), frame)
		box(Vector3(0, 0.665, side * 1.366), Vector3(1.49, 0.004, 0.002), stripe)
		box(Vector3(0.737 * side, 0.695, 0), Vector3(0.03, 0.08, 2.67), frame)
		box(Vector3(0, 0.28, 1.08 * side), Vector3(1.25, 0.042, 0.042), steel)
		for z: float in [-1.08, 1.08]:
			var x: float = side * 0.62
			box(Vector3(x, 0.37, z), Vector3(0.067, 0.74, 0.067), steel)
			box(Vector3(x, 0.045, z), Vector3(0.076, 0.09, 0.076), frame)
			box(Vector3(x, 0.095, z), Vector3(0.072, 0.01, 0.072), stripe)
	# Small registration marks on the near apron.
	for i in range(3):
		var mark: MeshInstance3D = box(Vector3(-0.677 + i * 0.021, 0.702, 1.366), Vector3(0.013, 0.031, 0.002), material(LIME, true))
		mark.rotation.z = -0.42

func _net() -> void:
	var shade: StandardMaterial3D = _decal(false)
	shade.albedo_color.a = 0.36
	shade.render_priority = -1
	_plane(self, Vector3(0, D.HEIGHT + 0.0009, -0.016), Vector2(1.82, 0.18), shade)
	var thread: StandardMaterial3D = material(Color(0.035, 0.065, 0.105, 0.91), true)
	thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cells := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	cells.fill(Color(1, 1, 1, 0.2))
	cells.fill_rect(Rect2i(0, 0, 3, 16), Color.WHITE)
	cells.fill_rect(Rect2i(0, 0, 16, 3), Color.WHITE)
	cells.generate_mipmaps()
	thread.albedo_texture = ImageTexture.create_from_image(cells)
	thread.uv1_scale = Vector3(165, 14, 1)
	var fabric: MeshInstance3D = _plane(self, D.NET_CENTER, Vector2(D.SPAN, D.NET - D.CORD), thread)
	fabric.rotation.x = PI / 2.0
	var white: StandardMaterial3D = material(WHITE)
	box(D.CORD_CENTER - Vector3.UP * 0.003, Vector3(D.SPAN, 0.012, 0.005), white)
	var post: StandardMaterial3D = material(INK)
	for side: float in [-1.0, 1.0]:
		var x: float = (D.SPAN * 0.5) * side
		box(Vector3(x, 0.812, 0), Vector3(0.023, 0.204, 0.024), post)
		box(Vector3(x, 0.908, 0), Vector3(0.024, 0.013, 0.025), white)
		box(Vector3(side * 0.835, 0.717, 0), Vector3(0.185, 0.028, 0.046), post)

func build_paddle(parent: Node3D) -> Array[MeshInstance3D]:
	var wood: StandardMaterial3D = material(Color("ebb77f"))
	var grip: StandardMaterial3D = material(Color("273041"))
	var rubber: StandardMaterial3D = _surface(Color("bc2433"), 0.72, 0.07)
	disk(parent, Vector3.ZERO, D.BLADE_RADIUS, 0.008, wood).rotation.x = PI / 2.0
	var near_face: MeshInstance3D = disk(parent, Vector3(0, 0, 0.0055), D.BLADE_RADIUS, 0.003, rubber)
	near_face.rotation.x = PI / 2.0
	var far_face: MeshInstance3D = disk(parent, Vector3(0, 0, -0.0055), D.BLADE_RADIUS, 0.003, material(INK))
	far_face.rotation.x = PI / 2.0
	for i in range(3):
		var at := Vector3(-0.005 + i * 0.005, -0.05, 0.0072)
		box(at, Vector3(0.0032, 0.009, 0.0003), material(Color("a41e32")), parent).rotation.z = -0.4
	box(Vector3(0, -0.12, 0), Vector3(0.031, 0.116, 0.024), wood, parent)
	box(Vector3(0, -0.126, 0.002), Vector3(0.025, 0.111, 0.024), grip, parent)
	box(Vector3(0, -0.126, 0.014), Vector3(0.004, 0.109, 0.001), wood, parent)
	box(Vector3(0, -0.165, 0.002), Vector3(0.0315, 0.006, 0.026), material(LIME), parent)
	return [near_face,far_face]

func build_ball(parent: Node3D, skin: StandardMaterial3D) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = D.RADIUS
	sphere.height = D.RADIUS * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	return mesh_at(parent, sphere, skin, Vector3.ZERO)

func projection() -> MeshInstance3D:
	return _plane(self, Vector3.ZERO, Vector2.ONE, _decal(true))

func athlete_shadows(parent: Node3D) -> Array[MeshInstance3D]:
	var shade: StandardMaterial3D = _decal(false)
	var shadows: Array[MeshInstance3D] = []
	for i in range(2):
		shadows.append(_plane(parent, Vector3.ZERO, Vector2(0.38, 0.49), shade))
	var soft: StandardMaterial3D = shade.duplicate() as StandardMaterial3D
	soft.albedo_color.a = 0.37
	shadows.append(_plane(parent, Vector3.ZERO, Vector2(1.43, 1.04), soft))
	return shadows
