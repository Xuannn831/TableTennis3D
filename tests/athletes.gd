extends SceneTree

const Game := preload("res://scripts/game.gd")
const Athlete := Game.Athlete
const Ball := Game.Ball
const D := Game.D
const DT: float = 1.0 / 240.0

var game := Game.new()
var checks: int = 0
var failures: int = 0
var contacts: int = 0
var contact_error: float = 0.0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _frame() -> void:
	for tick in range(4):
		game._physics_process(DT)
		game.ball._physics_process(DT)
	game._process(4.0 * DT)

func _impact(kind: int, _speed: float) -> void:
	if kind == Ball.Hit.RETURN:
		contacts += 1
		var surface: Vector3 = game.returner.position + Vector3.BACK * (D.RADIUS + D.BLADE_HALF)
		contact_error = maxf(contact_error, surface.distance_to(game.ball.pos))

func _limb_ok(a: Athlete, blade: Node3D) -> bool:
	var limb := a.dominant
	var shoulder: Vector3 = limb.base.global_position
	var elbow: Vector3 = limb.joint.global_position
	var wrist: Vector3 = limb.tip.global_position
	var reach: Vector3 = wrist - shoulder
	var axis: Vector3 = reach.normalized()
	var pole: Vector3 = a.global_basis * Vector3(0.95, -0.74, 0.82)
	return (
		absf(shoulder.distance_to(elbow) - Athlete.UPPER) < 0.0001
		and absf(elbow.distance_to(wrist) - Athlete.LOWER) < 0.0001
		and reach.length() <= Athlete.MAX_REACH + 0.0001
		and (elbow - shoulder).slide(axis).dot(pole) > 0.0
		and a.grip_mount.global_position.distance_to(blade.global_position) < 0.0001
		and a.grip_mount.global_basis.is_equal_approx(blade.global_basis)
		and a.hips.position.z >= Athlete.MIN_DEPTH - 0.0001
	)

func _framing() -> void:
	var camera: Camera3D = game.camera
	var bounds: Rect2 = root.get_visible_rect()
	for a: Athlete in [game.player, game.opponent]:
		_check(a.is_node_ready() and a.legs.size() == 2 and a.grip_mount.get_child_count() > 0, a.name + " rig")
		var crown: Vector3 = a.head.global_position + Vector3.UP * 0.17
		_check(bounds.has_point(camera.unproject_position(crown)), a.name + " head visible")
		for leg in a.legs:
			var heel: Vector3 = leg.tip.global_position - Vector3.UP * Athlete.SOLE
			_check(bounds.has_point(camera.unproject_position(heel)), a.name + " shoe in frame")
	for x: float in [-0.7625, 0.7625]:
		for z: float in [-1.37, 1.37]:
			_check(bounds.has_point(camera.unproject_position(Vector3(x, D.HEIGHT, z))), "Table corner in frame")

func _swings() -> void:
	var locked: bool = true
	var planted: bool = true
	var stepped: bool = false
	var error: float = 0.0
	var previous: Vector3 = game.player.dominant.joint.global_position
	var max_change: float = 0.0
	for x: float in [-1.03, 0.0, 1.03, 0.0]:
		for y: float in [1.53, 0.866, 1.04]:
			var expected := Vector3(x, y, 1.40 - Game.Paddle.SLOPE * (y - 1.04))
			for frame in range(30):
				var screen: Vector2 = game.camera.unproject_position(expected)
				game.paddle.point(game.camera, screen)
				error = maxf(error, game.paddle._target.distance_to(expected))
				_frame()
				locked = locked and _limb_ok(game.player, game.paddle)
				var current: Vector3 = game.player.dominant.joint.global_position
				max_change = maxf(max_change, previous.distance_to(current))
				previous = current
				var left: float = game.player.legs[0].tip.global_position.y
				var right: float = game.player.legs[1].tip.global_position.y
				stepped = stepped or maxf(left, right) > Athlete.SOLE + 0.02
				planted = planted and absf(minf(left, right) - Athlete.SOLE) < 0.0001
	game.paddle.release()
	_check(error < 0.0001, "Elevated camera projects to the full swing plane")
	_check(locked, "Blue grip, arm lengths, reach and elbow pole across swings")
	_check(max_change < 0.24, "Elbow stays continuous through direction changes")
	_check(planted and stepped, "One foot stays planted during side steps")
	for leg in game.player.legs:
		_check(absf(leg.tip.global_position.y - Athlete.SOLE) < 0.0001, "Both shoes settle")

func _rally() -> void:
	game.ball.impact.connect(_impact)
	game._serve()
	var locked: bool = true
	var visible: bool = true
	var approached: bool = false
	var clear: bool = true
	for frame in range(360):
		_frame()
		locked = locked and _limb_ok(game.opponent, game.returner)
		approached = approached or game.returner._approaching
		var ball: Vector3 = game.ball.pos
		visible = visible and root.get_visible_rect().has_point(game.camera.unproject_position(ball))
		if ball.z > 0.14 and ball.z < 1.37 and game.ball.vel.z > 0:
			var head: Vector3 = game.player.head.global_position
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(head, game.camera.global_position, ball)
			clear = clear and nearest.distance_to(head) > 0.18 and game._ball_mesh.material_override == game._near_skin
	_check(contacts >= 2 and contact_error < 0.0001, "Red paddle meets the actual return plane")
	_check(approached and locked, "Opponent anticipation, IK and recovery")
	_check(clear and visible, "Incoming ball sightline and rally framing")
	_check(game.hud.rally >= 3, "Practice still playable")
	game._action(Game.Hud.Action.AUTO)
	game._serve()
	var start: int = contacts
	for frame in range(140):
		_frame()
	_check(contacts == start and not game.returner._approaching, "Single feed disables return strokes")

func _run() -> void:
	root.add_child(game)
	_framing()
	_swings()
	_rally()
	game.free()
	print("Athletes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
