extends RefCounted

# All geometry is local to its joint, in meters. Shared materials, opaque
# silhouettes and small radial counts keep the moving parts inexpensive.
var jersey: StandardMaterial3D
var panel: StandardMaterial3D
var accent: StandardMaterial3D
var skin: StandardMaterial3D
var hair: StandardMaterial3D
var shorts: StandardMaterial3D
var white: StandardMaterial3D
var red: bool

func _init(opponent: bool) -> void:
	red = opponent
	jersey = _material("c72c2f" if red else "1845a0")
	panel = _material("a8122d" if red else "092d93")
	accent = _material("ff744a" if red else "36d1fa")
	skin = _material("b77858" if red else "cb865e")
	hair = _material("271d27" if red else "35262b")
	shorts = _material("171a27" if red else "101c40")
	white = _material("f6faff")

func _material(hex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 0.87
	m.metallic_specular = 0.18
	return m

func _part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	mesh.material = mat
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() == "headless":
		part.tree_exiting.connect(part.set.bind("mesh", null))
	parent.add_child(part)
	return part

func _oval(parent: Node3D, at: Vector3, radii: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 10
	var part: MeshInstance3D = _part(parent, mesh, at, mat)
	part.scale = radii * 2.0
	return part

func _taper(parent: Node3D, y: float, h: float, top: float, bottom: float, mat: StandardMaterial3D, depth: float = 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 20
	mesh.rings = 0
	var part: MeshInstance3D = _part(parent, mesh, Vector3.UP * y, mat)
	part.scale.z = depth
	return part

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, at, mat)

func body(hips: Node3D, torso: Node3D, head: Node3D) -> void:
	_oval(hips, Vector3(0, 0.026, 0.012), Vector3(0.183, 0.138, 0.135), shorts)
	_taper(torso, 0.081, 0.091, 0.16, 0.179, shorts, 0.73)
	_taper(torso, 0.257, 0.37, 0.211, 0.161, jersey, 0.67)
	_taper(torso, 0.093, 0.021, 0.167, 0.165, panel, 0.68)
	_taper(torso, 0.114, 0.012, 0.17, 0.169, accent, 0.68)
	_oval(torso, Vector3(0, 0.431, 0), Vector3(0.228, 0.099, 0.142), jersey)
	if not red:
		return
	_taper(torso, 0.538, 0.131, 0.063, 0.072, skin)
	_taper(torso, 0.515, 0.025, 0.082, 0.097, white)
	# Sewn chest badge and angled back number.
	_box(torso, Vector3(-0.083, 0.395, -0.128), Vector3(0.047, 0.031, 0.012), white).rotation.y = 0.22
	_box(torso, Vector3(0, 0.401, 0.139), Vector3(0.123, 0.035, 0.012), white)
	var seven: MeshInstance3D = _box(torso, Vector3(0.003, 0.313, 0.131), Vector3(0.039, 0.184, 0.012), white)
	seven.rotation = Vector3(0.095, 0, -0.44)
	_face(head)

func _face(head: Node3D) -> void:
	_oval(head, Vector3.ZERO, Vector3(0.093, 0.129, 0.112), skin)
	_oval(head, Vector3(0, -0.051, -0.023), Vector3(0.078, 0.077, 0.088), skin)
	_oval(head, Vector3(0, 0.062, 0.016), Vector3(0.105, 0.088, 0.119), hair)
	_oval(head, Vector3(0, 0.012, 0.077), Vector3(0.092, 0.093, 0.051), hair)
	_oval(head, Vector3(0.015, 0.113, -0.028), Vector3(0.088, 0.042, 0.092), hair).rotation.z = 0.27
	_taper(head, 0.048, 0.034, 0.106, 0.105, white, 1.16).position.z = 0.016
	_taper(head, 0.045, 0.009, 0.107, 0.106, jersey, 1.16).position.z = 0.016
	_oval(head, Vector3(0, -0.028, -0.109), Vector3(0.012, 0.023, 0.016), skin)
	_box(head, Vector3(0, -0.062, -0.109), Vector3(0.037, 0.006, 0.006), hair)
	for side: float in [-1.0, 1.0]:
		_oval(head, Vector3(side * 0.093, -0.02, 0), Vector3(0.021, 0.034, 0.022), skin)
		_oval(head, Vector3(side * 0.034, -0.011, -0.103), Vector3(0.012, 0.005, 0.005), hair)
		_box(head, Vector3(side * 0.034, 0.005, -0.103), Vector3(0.034, 0.006, 0.006), hair).rotation.z = side * 0.16

func arm(upper: Node3D, lower: Node3D, hand: Node3D, a: float, b: float, holding: bool) -> void:
	_oval(upper, Vector3.ZERO, Vector3(0.087, 0.085, 0.086), panel)
	_taper(upper, -0.081, 0.17, 0.086, 0.073, jersey)
	_taper(upper, -0.138, 0.013, 0.079, 0.077, accent)
	_taper(upper, -0.164, 0.018, 0.076, 0.075, white)
	_taper(upper, -(a + 0.15) / 2, a - 0.15, 0.062, 0.046, skin)
	_oval(lower, Vector3.ZERO, Vector3.ONE * 0.05, skin)
	_taper(lower, -0.05, 0.10, 0.049, 0.056, skin)
	_taper(lower, -(b + 0.07) / 2, b - 0.13, 0.056, 0.033, skin)
	_taper(lower, -b + 0.07, 0.067, 0.045, 0.042, white)
	_taper(lower, -b + 0.065, 0.017, 0.046, 0.045, jersey)
	if holding:
		# Shakehand grip, three curled fingers around the wood, index on rubber.
		var crease: StandardMaterial3D = _material("96543b" if red else "b47250")
		_oval(hand,Vector3(0.026,-0.003,0.018),Vector3(0.037,0.048,0.031),skin)
		_oval(hand,Vector3(0.01,0.008,-0.022),Vector3(0.038,0.039,0.023),skin)
		for i in range(3):
			var y: float = 0.013-i*0.019
			_oval(hand,Vector3(-0.016,y,-0.004),Vector3(0.018,0.012,0.024),crease)
			_oval(hand,Vector3(-0.004,y,0.018),Vector3(0.027,0.011,0.011),skin).rotation.z = 0.15
		_oval(hand,Vector3(-0.008,0.054,0.018),Vector3(0.049,0.011,0.012),skin).rotation.z = -0.34
		_oval(hand,Vector3(0.003,0.036,-0.019),Vector3(0.016,0.036,0.014),skin).rotation.z = 0.58
		return
	var palm := CapsuleMesh.new()
	palm.radius = 0.047
	palm.height = 0.119
	palm.radial_segments = 10
	palm.rings = 3
	_part(hand, palm, Vector3.ZERO, skin).scale.z = 0.85
	_oval(hand, Vector3(-0.032, 0.01, -0.018), Vector3(0.025, 0.038, 0.023), skin)

func leg(thigh: Node3D, shin: Node3D, foot: Node3D, a: float, b: float) -> void:
	_taper(thigh, -0.083, 0.27, 0.106, 0.109, shorts)
	_taper(thigh, -0.209, 0.016, 0.11, 0.111, white)
	_taper(thigh, -0.191, 0.012, 0.111, 0.11, jersey)
	_taper(thigh, -(a + 0.19) * 0.5, a - 0.19, 0.092, 0.064, skin)
	_oval(shin, Vector3.ZERO, Vector3(0.066, 0.074, 0.071), skin)
	_taper(shin, -0.063, 0.126, 0.063, 0.071, skin)
	_taper(shin, -0.206, 0.16, 0.071, 0.047, skin)
	_taper(shin, -b + 0.085, 0.2, 0.052, 0.039, white)
	_taper(shin, -b + 0.159, 0.022, 0.054, 0.053, jersey)
	_oval(foot, Vector3(0, -0.039, -0.052), Vector3(0.072, 0.029, 0.151), panel)
	_oval(foot, Vector3(0, -0.013, -0.053), Vector3(0.07, 0.05, 0.148), white)
	_oval(foot, Vector3(0, 0.006, 0.022), Vector3(0.066, 0.052, 0.075), jersey)
	_box(foot, Vector3(0, 0.028, -0.081), Vector3(0.062, 0.018, 0.045), accent).rotation.x = -0.23
