extends SceneTree
# Exercise the real scheduler and viewport. Calling the match's physics method
# by hand would miss a second tick from an independently processing child.
const Game := preload("res://scripts/game.gd")
const Main := preload("res://main.tscn")
const State := Game.State
const Hit := Game.Ball.Hit
var game: Game
var hits: Array[int] = []
var errors: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)

func _button(pixel: Vector2, down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = pixel
	button.pressed = down
	root.push_input(button, true)

func _impact(kind: int, _speed: float) -> void:
	hits.append(kind)

func _ticks(count: int) -> void:
	for i in range(count):
		await physics_frame

func _quick_serve(level: int) -> void:
	game.hud.level = level
	game._action(Game.Hud.Action.RESTART)
	game.returner.rng.seed = 42
	hits.clear()
	if level == 0:
		var touch := InputEventScreenTouch.new()
		touch.position = game.hud._serve_button().get_center()
		touch.pressed = true
		root.push_input(touch, true)
		touch.pressed = false
		root.push_input(touch, true)
	else:
		_key(KEY_SPACE if level == 1 else KEY_ENTER)
	_check(game.hud.quick_serve and game.ball.active, "Quick serve starts at level %d" % level)
	await _ticks(310)
	_check(hits == [Hit.PADDLE, Hit.TABLE, Hit.TABLE, Hit.RETURN] and not game.hud.quick_serve,
		"Quick serve leads to an AI return at level %d" % level)
	if level == 1:
		# With this seed the AI returns to the left. Block the ball back.
		var aim: Vector2 = game.camera.unproject_position(Vector3(-0.37, 0.94, 1.466))
		_button(aim, true)
		await _ticks(260)
		_button(aim, false)
		_check(hits.count(Hit.PADDLE) == 2 and game.rules.received and game.rules.hitter == 0,
			"Mouse control resumes and the player's return lands on the opponent's half")

func _run() -> void:
	game = Main.instantiate() as Game
	root.add_child(game)
	game.returner.rng.seed = 42
	game.ball.impact.connect(_impact)
	await physics_frame
	_check(game.rules.state == State.MENU, "Launch at menu")
	var medium: Vector2 = game.hud._origin() + Vector2(166, 232)
	_button(medium,true)
	_button(medium,false)
	var play: Vector2 = game.hud._origin() + Vector2(86, 324)
	_button(play, true)
	_button(play, false)
	_check(game.rules.state == State.SERVE_PLAYER, "Play button starts match")
	await _ticks(40)
	_button(game.camera.unproject_position(Vector3(0, 0.87, 1.512)), true)
	await _ticks(24)
	_check(game.ball.active and is_equal_approx(game.ball._age, 0.1), "Toss advances 100 ms in 24 ticks")

	_key(KEY_ESCAPE)
	var frozen: Vector3 = game.ball.pos
	_button(game.camera.unproject_position(game.paddle.position), false)
	await _ticks(24)
	_check(game.hud.paused and game.ball.pos == frozen, "Pause holds the live ball still")
	_key(KEY_ESCAPE)
	_check(not game.hud.paused, "Escape resumes the match")
	# Pause releases the mouse. Grab the paddle again without re-tossing.
	_button(game.camera.unproject_position(Vector3(0, 0.87, 1.512)), true)
	# Brush through the descending ball about half a second into the toss.
	await _ticks(100)
	_check(game.ball.vel.y < 0 and game.rules.state == State.SERVE_PLAYER, "Toss descends before strike")
	var drag := InputEventMouseMotion.new()
	drag.position = game.camera.unproject_position(Vector3(0, 1.04, 1.4))
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	await _ticks(32)
	_button(drag.position, false)
	_check(game.rules.state == State.RALLY, "Mouse drag strikes the falling ball")
	for i in range(240):
		if hits.has(Hit.RETURN):
			break
		await physics_frame
	_check(hits == [Hit.PADDLE, Hit.TABLE, Hit.TABLE, Hit.RETURN], "Serve bounces on both halves before AI contact")
	_check(game.rules.state == State.RALLY and game.rules.hitter == 1 and game.ball.vel.z > 0, "AI returns a live ball")
	for level in range(3):
		await _quick_serve(level)
	print("Live game: %d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)
