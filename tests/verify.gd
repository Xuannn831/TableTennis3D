extends SceneTree

# Run from the project root with godot --headless --script res://tests/verify.gd
const Game := preload("res://scripts/game.gd")
const Ball := preload("res://scripts/ball.gd")
const Paddle := preload("res://scripts/paddle.gd")
const D := preload("res://scripts/dimensions.gd")
const DT: float = 1.0 / 240.0
var checks: int = 0
var failures: int = 0
var events: Array[int] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _record(kind: int, _speed: float) -> void:
	events.append(kind)

func _shot(b: Ball, origin: Vector3, v: Vector3, w: Vector3 = Vector3.ZERO) -> void:
	events.clear()
	b.launch(origin, v, w)
	b._physics_process(DT)

func _air(b: Ball) -> void:
	var origin := Vector3(0, 1.2, 0)
	var forward := Vector3(0, 0, 10)
	_shot(b, origin, forward)
	var flat: Vector3 = b.vel
	_check(absf(flat.y + 9.81 * DT) < 0.00001, "Gravity")
	_check(absf(flat.z - (10.0 - Ball.DRAG * 100 * DT)) < 0.00001, "Quadratic drag")
	_shot(b, origin, forward, Vector3(250, 0, 0))
	_check(b.vel.y < flat.y, "Topspin dips")
	_shot(b, origin, forward, Vector3(-250, 0, 0))
	_check(b.vel.y > flat.y, "Backspin floats")
	_shot(b, origin, forward, Vector3(0, 250, 0))
	_check(b.vel.x > 0, "Sidespin curves")

func _collisions(b: Ball, p: Paddle) -> void:
	# Travel in one tick exceeds each obstacle's thickness plus the ball diameter.
	_shot(b, Vector3(0, 0.86, 0.6), Vector3(0, -45, 0))
	_check(events == [Ball.Hit.TABLE] and b.vel.y > 0 and b.pos.y > 0.78, "Table CCD and remaining time")
	var incident: float = 45.0 + (9.81 - Ball.DRAG * 45 * 45) * DT
	_check(absf(b.vel.y / incident - 0.88) < 0.001, "Restitution")
	_shot(b, Vector3(0.79, 0.86, 0.6), Vector3(0, -45, 0))
	_check(events.is_empty(), "Outside table")
	_shot(b, Vector3(0.777, 0.86, 0.6), Vector3(0, -45, 0))
	_check(events == [Ball.Hit.TABLE] and b.vel.x > 0, "Grazing table edge")
	var drop := Vector3(0, 0.79, -0.4)
	var v := Vector3(0, -4, 3)
	_shot(b, drop, v, Vector3(300, 0, 0))
	_check(b.vel.z > 3, "Overspin kicks forward")
	_shot(b, drop, v, Vector3(-300, 0, 0))
	_check(b.vel.z < 3, "Backspin shortens rebound")
	_shot(b, Vector3(0, 0.84, 0.08), Vector3(0, 0, -45), Vector3(0, 80, 0))
	_check(events == [Ball.Hit.FABRIC] and b.vel.z > 0 and b.vel.length() < 8, "Net CCD and damping")
	_check(b.omega.length() < 80, "Net spin loss")
	_shot(b, Vector3(0, 0.931, 0.08), Vector3(0, 0, -25))
	_check(events == [Ball.Hit.CORD] and b.vel.y > 0 and b.vel.z < 0, "Cord trickle")
	_shot(b, Vector3(0.915, 0.85, 0.08), Vector3(0, 0, -45))
	_check(events == [Ball.Hit.POST], "Post CCD")
	p.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.04, 1.4))
	p.previous = p.transform
	b.paddle = p
	_shot(b, Vector3(0, 1.04, 1.30), Vector3(0, 0, 45))
	_check(events == [Ball.Hit.PADDLE] and b.vel.z < 0, "Paddle CCD")
	p.previous.origin.z = 1.435
	_shot(b, Vector3(0, 1.04, 1.38), Vector3.ZERO)
	_check(events == [Ball.Hit.PADDLE] and b.vel.z < -8, "Paddle sweeps a stationary ball")
	p.previous = p.transform
	for brush: Vector3 in [Vector3(0, 2, -1.32), Vector3(0, -2, 1.32), Vector3(2, 0, 0)]:
		p.swing = brush
		_shot(b, Vector3(0, 1.04, 1.37), Vector3(0, 0, 4))
		_check(b.omega.dot(Vector3(-brush.y, brush.x, 0)) > 100, "Brush spin " + str(brush))
		if brush.y > 0:
			_check(-b.vel.z > 7.0, "Forward stroke power")
	p.swing = Vector3.ZERO
	b.automatic = false
	_shot(b, Vector3(0, 1, -1.45), Vector3(0, 0, -15))
	_check(events.is_empty() and b.vel.z < 0, "Single feed bypasses wall")
	b.automatic = true
	_shot(b, Vector3(0, 1, -1.45), Vector3(0, 0, -15))
	_check(events == [Ball.Hit.RETURN] and b.vel.z > 0, "Return wall")

func _practice(game: Game) -> void:
	var p: Paddle = game.paddle
	var b: Ball = game.ball
	var center: Vector2 = game.camera.unproject_position(Vector3(0, 1.04, 1.4))
	var press := InputEventMouseButton.new()
	press.position = center
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	game._input(press)
	_check(b.active and not game.hud.waiting, "Press to begin")
	for frame in range(360):
		for tick in range(4):
			game._physics_process(DT)
			b._physics_process(DT)
		game._process(4.0 * DT)
	_check(p.position.distance_to(Vector3(0, 1.04, 1.4)) < 0.01, "Ray projection")
	_check(game.hud.rally >= 3, "Sustained centered block rally")
	press.pressed = false
	game._input(press)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = center
	game._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.position = center + Vector2(80, -72)
	game._input(drag)
	for tick in range(4):
		game._physics_process(DT)
	game._process(4.0 * DT)
	_check(p.swing.y > 0 and p.swing.x > 0 and p.swing.z < 0, "Touch swing direction")
	touch.pressed = false
	game._input(touch)
	for frame in range(7):
		for tick in range(4):
			game._physics_process(DT)
		game._process(4.0 * DT)
	_check(p.swing.is_zero_approx(), "Ring buffer settles")
	game._action(Game.Hud.Action.COLOR)
	_check(game.skin.albedo_color.b < 0.3, "Orange option")
	game._action(Game.Hud.Action.DEBUG)
	_check(game.hud.stats and game.hud.readout.contains("RPM"), "Debug HUD")
	game._action(Game.Hud.Action.AUTO)
	b.launch(Vector3(0, 0.1, 1.7), Vector3.DOWN, Vector3.ZERO)
	b._physics_process(DT)
	_check(game.hud.waiting and not b.active, "Single feed stops on loss")
	game._action(Game.Hud.Action.AUTO)
	b.launch(Vector3(0, 0.1, 1.7), Vector3.DOWN, Vector3.ZERO)
	b._physics_process(DT)
	for tick in range(175):
		game._physics_process(DT)
	_check(b.active and b.visible, "Automatic refeed")
	b.pos = Vector3(0.2, 0.8, 0.1)
	game._project_shadow()
	var small: float = game.ring.scale.x
	var dark: float = game._shade.albedo_color.a
	b.pos.y = 1.3
	game._project_shadow()
	_check(game.ring.visible and game.ring.scale.x > small and game._shade.albedo_color.a < dark, "Projection size and alpha")

func _run() -> void:
	_check(Engine.physics_ticks_per_second == 240, "240 Hz physics")
	var ball := Ball.new()
	var paddle := Paddle.new()
	ball.impact.connect(_record)
	_air(ball)
	_collisions(ball, paddle)
	ball.free()
	paddle.free()
	var game: Game = (load("res://main.tscn") as PackedScene).instantiate() as Game
	root.add_child(game)
	_practice(game)
	game.free()
	print("Table Tennis: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
