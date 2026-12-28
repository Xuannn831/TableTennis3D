extends Node3D

const D := preload("res://scripts/dimensions.gd")
const Ball := preload("res://scripts/ball.gd")
const Paddle := preload("res://scripts/paddle.gd")
const Court := preload("res://scripts/court.gd")
const Hud := preload("res://scripts/hud.gd")
const Athlete := preload("res://scripts/AthleteCharacter.gd")
const Returner := preload("res://scripts/returner.gd")
const Impacts := preload("res://scripts/impacts.gd")
const Forecast := preload("res://scripts/forecast.gd")
var forecast := Forecast.new()
var cursor := Vector2.ZERO
var _was_incoming: bool = false
var _rally_hits: int = 0

@export_range(0.0, 1.0, 0.01) var aim_assist: float = 0.72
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
var feedback := preload("res://scripts/feedback.gd").new()
var _faces: Array[MeshInstance3D]
var _flipped: bool = false
var skin: StandardMaterial3D
var _near_skin: StandardMaterial3D
var _ball_mesh: MeshInstance3D
var ring: MeshInstance3D
var _shade: StandardMaterial3D
var _drag_id: int = -1
const Rules := preload("res://scripts/rules.gd")
const State := Rules.MatchState
var rules := Rules.new()
var elapsed: float = 0
var _anchor := Vector2.ZERO
var _swiped: bool = false
var _stats_time: float = 0.0

func _ready() -> void:
	add_child(court)
	add_child(paddle)
	# Only the physical paddle drives CCD. The hand carries a visual copy.
	player.name = "Player"
	opponent.name = "Opponent"
	opponent.opponent = true
	add_child(player)
	player.first_person(true)
	add_child(opponent)
	add_child(returner)
	_faces = court.build_paddle(player.grip_mount)
	court.build_paddle(opponent.grip_mount)
	_blue_shadows = court.athlete_shadows(player)
	_red_shadows = court.athlete_shadows(opponent)
	_pose_athletes(0.0)
	# Drive one solver tick here, after both paddles have advanced.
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
	camera.position = Vector3(0,1.61,2.13)
	camera.rotation_degrees = Vector3(-24.0, 0, 0)
	camera.near = 0.23
	camera.far = 24.0
	camera.current = true
	get_viewport().size_changed.connect(_frame_view)
	_frame_view()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.rules = rules
	hud.assist = aim_assist
	layer.add_child(hud)
	add_child(sounds)
	add_child(feedback)
	_project_shadow()

func _frame_view() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	# Preserve a playable horizontal field even on narrow touch displays.
	camera.fov = maxf(67.0, rad_to_deg(2.0 * atan(0.92 * size.y / size.x)))

func _physics_process(delta: float) -> void:
	if hud.paused or rules.state == State.MENU or rules.state == State.MATCH_OVER:
		return
	if feedback.freeze > 0:
		feedback.freeze -= 1
		return
	elapsed += delta
	if rules.state == State.POINT_OVER:
		if elapsed >= (0.58 if rules.practice else 1.15):
			_prepare()
		return
	if hud.quick_serve:
		# Follow the same swing plane and speed limit as a manual drag.
		var stroke: float = clampf((ball._age - 0.445) / 0.085, 0.0, 1.0)
		paddle.aim_on_plane(0.0, lerpf(0.87, 1.04, stroke))
		_swiped = stroke > 0.0
	var incoming: bool = rules.state == State.RALLY and rules.hitter == 1 and ball.active
	if incoming and not _was_incoming:
		forecast.compute(ball)
	_was_incoming = incoming
	if incoming:
		paddle.correction = forecast.correction(paddle._target,hud.assist)
		forecast.eta -= delta
	else:
		paddle.correction = Vector3.ZERO
	paddle.advance(delta)
	returner.drive(ball, delta)
	if rules.state == State.SERVE_AI and not hud.tossed and elapsed >= (0.6 if rules.practice else 1.1):
		_toss()
	if not ball.active:
		return
	if rules.state != State.RALLY and ball.pos.y < D.HEIGHT:
		rules.finish(1 - rules.server, "FAULT")
		_settle()
		return
	var falling: bool = ball.vel.y < 0
	var rally: bool = rules.state == State.RALLY
	ball.paddle = paddle if (rally and rules.hitter == 1) or (not rally and rules.server == 0 and falling and _swiped) else null
	ball.rival = returner if (rally and rules.hitter == 0) or (not rally and rules.server == 1 and falling) else null
	ball.advance(delta)
	if ball.active:
		feedback.record(ball.pos)
	if ball.active and rules.state == State.RALLY and not rules.received:
		var beyond: bool = ball.pos.z < -1.39 if rules.hitter == 0 else ball.pos.z > 1.39
		if beyond or ball.pos.y < D.HEIGHT - 0.02:
			rules.miss()
			_settle()

func _process(delta: float) -> void:
	if hud.paused:
		return
	if not hud.quick_serve:
		paddle.sample(camera)
	_coach()
	_pose_athletes(delta)
	feedback.draw_frame(ball,camera,delta)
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

func _coach() -> void:
	var incoming: bool = rules.state == State.RALLY and rules.hitter == 1 and ball.active
	if hud.incoming or incoming:
		hud.incoming = incoming
		hud.spin = ball.omega
		hud.contact = camera.unproject_position(forecast.contact) if forecast.valid else Vector2.ZERO
		hud.landing = camera.unproject_position(forecast.landing) if not rules.received and forecast.landing != Vector3.ZERO else Vector2.ZERO
		hud.eta = forecast.eta
		hud.queue_redraw()

func _pose_athletes(delta: float) -> void:
	player.update_pose_from_paddle(paddle.global_position, paddle.global_basis, paddle.swing, delta)
	var flipped: bool = player.pronation > PI/2
	if _flipped != flipped:
		_flipped = flipped
		_faces[0].material_override = _faces[1].mesh.surface_get_material(0) if flipped else null
		_faces[1].material_override = _faces[0].mesh.surface_get_material(0) if flipped else null
	opponent.update_pose_from_paddle(returner.global_position, returner.global_basis, returner.swing, delta)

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

func _prepare() -> void:
	feedback.clear()
	rules.prepare()
	forecast.clear()
	_was_incoming = false
	_rally_hits = 0
	hud.rally_hits = 0
	hud.shot = ""
	_sync_mouse()
	elapsed = 0
	hud.tossed = false
	hud.quick_serve = false
	_swiped = false
	_release(_drag_id)
	ball.reset_ball()
	ball.visible = true
	ball.pos = Vector3(0, 0.92, 1.405 if rules.server == 0 else -1.405)
	ball.position = ball.pos
	returner.reset()
	returner.serving = rules.server == 1
	hud.queue_redraw()

func _toss() -> void:
	if hud.tossed or rules.state not in [State.SERVE_PLAYER,State.SERVE_AI]:
		return
	hud.tossed = true
	ball.launch(ball.pos, Vector3.UP * 2.9, Vector3.ZERO)
	hud.queue_redraw()

func _service_stroke(side: int) -> void:
	var human: bool = side == 0
	var direction: float = -1.0 if human else 1.0
	var brush: Vector3 = paddle.swing if human else Vector3.ZERO
	var lateral: float = clampf(brush.x * 0.52,-2,2) if human else returner.rng.randf_range(-0.48,0.48)
	var pace: float = clampf(6.18 - brush.z * 0.24,5.75,7.25)
	ball.vel = Vector3(lateral,-1.94 + (ball.pos.y - 1.0)*2.5,direction * pace)
	ball.omega = Vector3(direction * (45 + brush.y * 23),brush.x * 27,0)
	if not human:
		returner.follow_through(false)

func _on_impact(kind: Ball.Hit, speed: float) -> void:
	if rules.state >= State.POINT_OVER:
		return
	var serving: bool = rules.state != State.RALLY
	match kind:
		Ball.Hit.PADDLE, Ball.Hit.RETURN:
			var side: int = 0 if kind == Ball.Hit.PADDLE else 1
			if not serving and not rules.received and absf(ball.pos.z) > D.LENGTH * 0.5 + D.RADIUS:
				rules.miss()
				_settle()
				return
			rules.strike(side)
			_rally_hits += 1
			hud.rally_hits = _rally_hits
			# Suppress another contact with this blade in the unused part of the tick.
			ball.paddle = null
			ball.rival = null
			if rules.state == State.RALLY:
				if serving:
					_service_stroke(side)
					if hud.quick_serve and hud.relative:
						cursor = camera.unproject_position(paddle.position)
					hud.quick_serve = false
				elif side == 1:
					returner.return_ball(ball, paddle.position.x)
				if side == 0:
					hud.report_shot(ball.vel,ball.omega)
					returner.anticipate(serving)
				var center: Vector3 = paddle.position if side == 0 else returner.position
				feedback.strike(ball,center,speed)
			hud.queue_redraw()
		Ball.Hit.TABLE:
			if ball._normal.y > 0.0:
				feedback.bounce(ball.pos - ball._normal * D.RADIUS,speed)
			if serving or ball._normal.y <= 0:
				rules.miss()
			else:
				rules.bounce(0 if ball.pos.z > 0 else 1)
				returner.observe_bounce()
		Ball.Hit.CORD, Ball.Hit.FABRIC, Ball.Hit.POST:
			rules.net = true
	sounds.play(kind,speed,ball.omega.length())
	_settle()

func _on_lost() -> void:
	rules.miss()
	_settle()

func _settle() -> void:
	if rules.state < State.POINT_OVER:
		return
	if rules.state == State.MATCH_OVER:
		_sync_mouse()
	if rules.winner >= 0 and not rules.practice:
		sounds.point(rules.winner == 0)
	elapsed = 0
	ball.active = false
	ball.visible = false
	returner.reset()
	hud.queue_redraw()

func _action(action: Hud.Action) -> void:
	match action:
		Hud.Action.PLAY, Hud.Action.RESTART, Hud.Action.PRACTICE:
			if action != Hud.Action.RESTART:
				rules.practice = action == Hud.Action.PRACTICE
			returner.practice = rules.practice
			returner.feeds = 0
			hud.paused = false
			returner.level = hud.level
			rules.start()
			_prepare()
		Hud.Action.QUICK_SERVE:
			if rules.state == State.SERVE_PLAYER and not hud.paused and not hud.tossed:
				paddle.release()
				hud.quick_serve = true
				_toss()
		Hud.Action.LANGUAGE:
			hud.toggle_language()
		Hud.Action.FULLSCREEN:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if hud.is_fullscreen() else Window.MODE_FULLSCREEN
		Hud.Action.MODE:
			hud.relative = not hud.relative
			_sync_mouse()
		Hud.Action.GUIDES:
			hud.guides = not hud.guides
		Hud.Action.BODY:
			hud.full_body = not hud.full_body
			player.first_person(hud.full_body)
		Hud.Action.PERFORMANCE:
			hud.performance = not hud.performance
			get_viewport().scaling_3d_scale = 0.60 if hud.performance else 1.0
		Hud.Action.MUTE:
			sounds.toggle()
			hud.muted = sounds.muted
		Hud.Action.MENU:
			feedback.clear()
			hud.paused = false
			rules.state = State.MENU
			_sync_mouse()
			ball.reset_ball()
			ball.visible = true
			returner.reset()
		Hud.Action.PAUSE:
			if rules.state not in [State.MENU, State.MATCH_OVER]:
				hud.paused = not hud.paused
				_release(_drag_id)
				ball.assist = hud.assist
				_sync_mouse()
		Hud.Action.COLOR:
			hud.orange = not hud.orange
			skin.albedo_color = Color("ff8721") if hud.orange else Color.WHITE
			_near_skin.albedo_color = skin.albedo_color
		Hud.Action.DEBUG:
			hud.stats = not hud.stats
			_update_stats()
	hud.queue_redraw()

func _playing() -> bool:
	return not hud.paused and rules.state not in [State.MENU,State.MATCH_OVER]

func _sync_mouse() -> void:
	var capture: bool = hud.relative and _playing()
	cursor = camera.unproject_position(paddle.position)
	paddle.release()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and _playing():
		_action(Hud.Action.PAUSE)

func _press(pixel: Vector2, id: int) -> void:
	var captured: bool = id == -2 and hud.relative and _playing()
	var choice: Hud.Action = Hud.Action.NONE if captured else hud.action_at(pixel)
	if choice != Hud.Action.NONE:
		_action(choice)
	elif _drag_id == -1:
		_drag_id = id
		_anchor = cursor if captured else pixel
		paddle.point(camera, _anchor)
		if rules.state == State.SERVE_PLAYER:
			_toss()

func _move(pixel: Vector2, id: int) -> void:
	if hud.paused:
		hud.slide(pixel)
	elif id == _drag_id:
		var offset: Vector2 = pixel - _anchor
		if offset.length() > 5:
			_swiped = true
		paddle.point(camera, _anchor + offset * hud.sensitivity)

func _mouse_motion(motion: InputEventMouseMotion) -> void:
	if not _playing():
		if hud.paused:
			hud.slide(motion.position)
		return
	if _drag_id >= 0 or hud.quick_serve:
		return
	if hud.relative:
		cursor += motion.relative * hud.sensitivity
		cursor = cursor.clamp(Vector2.ZERO,hud.size)
		# Stop the virtual pointer at reach limits so reversing feels immediate.
		paddle.point(camera,cursor)
		cursor = camera.unproject_position(paddle._target)
	else:
		cursor = motion.position
		paddle.point(camera,cursor)
	if hud.tossed and cursor.distance_to(_anchor)>5.0:
		_swiped = true

func _release(id: int) -> void:
	hud.sliding = -1
	if _drag_id == id:
		_drag_id = -1
		paddle.release()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_F11: _action(Hud.Action.FULLSCREEN)
			KEY_SPACE, KEY_ENTER:
				if rules.state == State.MENU:
					_action(Hud.Action.PLAY)
				else:
					_action(Hud.Action.QUICK_SERVE)
			KEY_R: _action(Hud.Action.MODE)
			KEY_P: _action(Hud.Action.PERFORMANCE)
			KEY_G: _action(Hud.Action.GUIDES)
			KEY_M: _action(Hud.Action.MUTE)
			KEY_C: _action(Hud.Action.COLOR)
			KEY_H, KEY_F3: _action(Hud.Action.DEBUG)
			KEY_ESCAPE: _action(Hud.Action.PAUSE)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_press(touch.position, touch.index)
		else:
			_release(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_move(drag.position, drag.index)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and _playing() and button.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_MIDDLE]:
			var step: float = -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			paddle.trim = 0.0 if button.button_index == MOUSE_BUTTON_MIDDLE else clampf(paddle.trim + deg_to_rad(step*2.0),-0.21,0.21)
			hud.angle = roundi(rad_to_deg(paddle.trim))
			hud.queue_redraw()
			return
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(button.position, -2)
		else:
			_release(-2)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_mouse_motion(motion)
