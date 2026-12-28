extends Node3D

const D := preload("res://scripts/dimensions.gd")
const Ball := preload("res://scripts/ball.gd")
const Paddle := preload("res://scripts/paddle.gd")
const Court := preload("res://scripts/court.gd")
const Hud := preload("res://scripts/hud.gd")
const Athlete := preload("res://scripts/AthleteCharacter.gd")
const Returner := preload("res://scripts/returner.gd")
const Impacts := preload("res://scripts/impacts.gd")
# Offset to the paddle side, leaving the normal return lane clear of the head.
const VIEW_X: float = 1.10

@export_range(0.0, 1.0, 0.01) var aim_assist: float = 0.32
var ball := Ball.new()
var paddle := Paddle.new()
var player := Athlete.new()
var opponent := Athlete.new()
var returner := Returner.new()
var _blue_shadows: Array[MeshInstance3D]
var _red_shadows: Array[MeshInstance3D]
var court := Court.new()
var camera := Camera3D.new()
var hud := Hud.new()
var sounds := Impacts.new()
var skin: StandardMaterial3D
var _near_skin: StandardMaterial3D
var _ball_mesh: MeshInstance3D
var ring: MeshInstance3D
var _shade: StandardMaterial3D
var _drag_id: int = -1
var _next_feed: float = -1.0
var _stats_time: float = 0.0
var _outgoing: bool = false
var _counted: bool = false

func _ready() -> void:
	add_child(court)
	add_child(paddle)
	# Only the physical paddle drives CCD. The hand carries a visual copy.
	player.name = "Player"
	opponent.name = "Opponent"
	opponent.opponent = true
	add_child(player)
	add_child(opponent)
	add_child(returner)
	court.build_paddle(player.grip_mount)
	court.build_paddle(opponent.grip_mount)
	_blue_shadows = court.athlete_shadows(player)
	_red_shadows = court.athlete_shadows(opponent)
	_pose_athletes(0.0)
	ball.paddle = paddle
	ball.assist = aim_assist
	ball.reset_ball()
	ball.impact.connect(_on_impact)
	ball.lost.connect(_on_lost)
	add_child(ball)
	skin = court.material(Color.WHITE)
	_ball_mesh = court.build_ball(ball, skin)
	# Render the same sphere last on the near approach. At full stretch a
	# solid shoulder can otherwise occlude a ball on the far side of the arm.
	_near_skin = skin.duplicate() as StandardMaterial3D
	_near_skin.no_depth_test = true
	_near_skin.render_priority = 2
	ring = court.projection()
	_shade = (ring.mesh as PlaneMesh).material as StandardMaterial3D
	add_child(camera)
	camera.position = Vector3(VIEW_X, 2.92, 3.27)
	camera.rotation_degrees = Vector3(-41.1, 17.92, 0.0)
	camera.near = 0.04
	camera.far = 24.0
	camera.current = true
	get_viewport().size_changed.connect(_frame_view)
	_frame_view()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	add_child(sounds)
	_project_shadow()

func _frame_view() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	# Preserve a playable horizontal field even on narrow touch displays.
	camera.fov = maxf(60.0, rad_to_deg(2.0 * atan(0.65 * size.y / size.x)))

func _physics_process(delta: float) -> void:
	paddle.advance(delta)
	if _next_feed > 0.0:
		_next_feed -= delta
		if _next_feed <= 0.0:
			_serve()

func _process(delta: float) -> void:
	camera.position.x = lerpf(camera.position.x, VIEW_X + paddle.position.x * 0.068, 1.0 - exp(-6.0 * delta))
	paddle.sample(camera)
	returner.track(ball, delta)
	_pose_athletes(delta)
	_project_shadow()
	var near_side: bool = ball.pos.z > 0.14 and ball.pos.z <= 1.52 and ball.pos.y >= D.HEIGHT
	var overlay: StandardMaterial3D = _near_skin if near_side else null
	if _ball_mesh.material_override != overlay:
		_ball_mesh.material_override = overlay
	if hud.stats:
		_stats_time -= delta
		if _stats_time <= 0.0:
			_stats_time = 0.10
			_update_stats()

func _pose_athletes(delta: float) -> void:
	player.update_pose_from_paddle(paddle.global_position, paddle.global_basis, paddle.swing, delta)
	opponent.update_pose_from_paddle(returner.global_position, returner.global_basis, returner.velocity, delta)

	_ground(player, _blue_shadows)
	_ground(opponent, _red_shadows)

func _ground(athlete: Athlete, shadows: Array[MeshInstance3D]) -> void:
	for i in range(2):
		var foot: Vector3 = athlete.to_local(athlete.legs[i].tip.global_position)
		shadows[i].position = Vector3(foot.x, 0.005, foot.z - 0.05)
		shadows[i].scale = Vector3.ONE * clampf(1.0 - (foot.y - Athlete.SOLE) * 5.0, 0.6, 1.0)
	var base: Vector3 = athlete.hips.position
	shadows[2].position = Vector3(base.x, 0.004, base.z)

func _project_shadow() -> void:
	var h: float = maxf(0.0, ball.pos.y - D.HEIGHT - D.RADIUS)
	var scale_factor: float = 0.051 + 0.054 * minf(h, 0.85)
	ring.visible = ball.visible and ball.pos.y >= D.HEIGHT and absf(ball.pos.x) <= D.WIDTH * 0.5 and absf(ball.pos.z) <= D.LENGTH * 0.5
	ring.position = Vector3(ball.pos.x, D.HEIGHT + 0.001, ball.pos.z)
	ring.scale = Vector3(scale_factor, 1, scale_factor)
	_shade.albedo_color.a = clampf(0.82 - h * 0.84, 0.15, 0.82)

func _update_stats() -> void:
	var spin: Vector3 = ball.omega
	var rpm: int = roundi(spin.length() * 60.0 / TAU)
	var label: String = "No spin"
	if rpm > 25:
		if absf(spin.y) > maxf(absf(spin.x), absf(spin.z)):
			label = "Sidespin"
		elif absf(spin.z) > absf(spin.x):
			label = "Corkscrew"
		else:
			label = "Topspin" if spin.x * ball.vel.z > 0 else "Backspin"
	hud.readout = "%d FPS      %.1f km/h\n%s      %d RPM" % [Engine.get_frames_per_second(), ball.vel.length() * 3.6, label, rpm]
	hud.queue_redraw()

func _serve() -> void:
	ball.visible = true
	_next_feed = -1.0
	_outgoing = false
	_counted = false
	hud.waiting = false
	hud.rally = 0
	hud.queue_redraw()
	ball.feed()
	returner.strike(ball.pos)

func _on_impact(kind: Ball.Hit, speed: float) -> void:
	sounds.play(kind, speed)
	if kind == Ball.Hit.PADDLE:
		returner.anticipate()
		_outgoing = true
		_counted = false
	elif kind == Ball.Hit.RETURN:
		returner.strike(ball.pos)
		_outgoing = false
	elif kind == Ball.Hit.TABLE and _outgoing and not _counted:
		_counted = true
		if ball.pos.z < 0 and ball.vel.y > 0:
			hud.rally += 1
			hud.best = maxi(hud.best, hud.rally)
			hud.queue_redraw()

func _on_lost() -> void:
	if ball.automatic:
		_next_feed = 0.70
		ball.visible = false
		ring.visible = false
		ball.vel = Vector3.ZERO
		ball.omega = Vector3.ZERO
	else:
		_wait_for_serve()

func _wait_for_serve() -> void:
	returner.reset()
	_next_feed = -1.0
	ball.visible = true
	ball.reset_ball()
	hud.waiting = true
	hud.queue_redraw()

func _action(action: Hud.Action) -> void:
	match action:
		Hud.Action.SERVE:
			_serve()
		Hud.Action.AUTO:
			ball.automatic = not ball.automatic
			hud.automatic = ball.automatic
			if not ball.automatic and _next_feed > 0.0:
				_wait_for_serve()
		Hud.Action.COLOR:
			hud.orange = not hud.orange
			skin.albedo_color = Color("ff8721") if hud.orange else Color.WHITE
			_near_skin.albedo_color = skin.albedo_color
		Hud.Action.DEBUG:
			hud.stats = not hud.stats
			_update_stats()
	hud.queue_redraw()

func _press(pixel: Vector2, id: int) -> void:
	var choice: Hud.Action = hud.action_at(pixel)
	if choice != Hud.Action.NONE:
		_action(choice)
	elif _drag_id == -1:
		_drag_id = id
		paddle.point(camera, pixel)
		if hud.waiting:
			_serve()

func _release(id: int) -> void:
	if _drag_id == id:
		_drag_id = -1
		paddle.release()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_SPACE: _action(Hud.Action.SERVE)
			KEY_A: _action(Hud.Action.AUTO)
			KEY_C: _action(Hud.Action.COLOR)
			KEY_H, KEY_F3: _action(Hud.Action.DEBUG)
			KEY_ESCAPE: _wait_for_serve()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_press(touch.position, touch.index)
		else:
			_release(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _drag_id:
			paddle.point(camera, drag.position)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(button.position, -2)
		else:
			_release(-2)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		hud.hover(motion.position)
		if _drag_id == -2:
			paddle.point(camera, motion.position)
