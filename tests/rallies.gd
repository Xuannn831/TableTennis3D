extends SceneTree

# Drive a real running match only via viewport input. Aim from the visible
# guide, with a reaction delay and finite hand speed. No edits to live shots.
const Game := preload("res://scripts/game.gd")
const State := Game.State
const Main := preload("res://main.tscn")
var game: Game
var run_max: int = 0
var points: int = 0
var completed: int = 0
var frames: int = 0
var last: int = -1
var age: float = 0
var stroke: int = 0
var last_time: int = 0
var intervals: Array[float] = []
var filming: bool = false
var bench: bool = false
var matches: bool = false
var seed_value: int = 46
var log_hits: bool = false

func _initialize() -> void:
	_start.call_deferred()

func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	root.push_input(k,true)
	k.pressed = false
	root.push_input(k,true)

func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _aim(at: Vector2, dt: float) -> void:
	var motion := InputEventMouseMotion.new()
	var before: Vector2 = game.camera.unproject_position(game.paddle._target)
	motion.position = before.move_toward(at,dt*1680.0)
	motion.relative = motion.position - before
	root.push_input(motion,true)

func _event(k: int, _speed: float) -> void:
	if k in [Game.Ball.Hit.RETURN,Game.Ball.Hit.PADDLE]:
		if log_hits:
			print(frames," ",game.hud.rally_hits," ",Game.Ball.Hit.keys()[k]," ",game.ball.pos," ",game.ball.vel," ",game.ball.omega)
		run_max = maxi(run_max,game.hud.rally_hits)
		if k == Game.Ball.Hit.PADDLE:
			stroke += 1
		age = 0

func _play(dt: float) -> void:
	var state: int = game.rules.state
	age += dt
	if state == State.SERVE_PLAYER and not game.hud.tossed:
		_key(KEY_SPACE)
	if state == State.RALLY and game.hud.incoming and game.hud.contact != Vector2.ZERO and age>0.145:
		# A predetermined gesture, not a correction calculated from spin.
		var stagger: float = clampf(0.02-game.hud.eta,-0.072,0.025)
		var swipe := Vector2.ZERO
		match stroke%6:
			1: swipe = Vector2(220,-650)
			2: swipe = Vector2(-790,0)
			3: swipe = Vector2(0,610)
			4: swipe = Vector2(750,-200)
			5: swipe = Vector2(0,-1030)
		if matches and (stroke+points)%7==4:
			swipe = Vector2(-2700,0)
		var offset := Vector2.ZERO
		if matches:
			# Imperfect placement, wide swings and late reactions.
			offset = Vector2(143*sin(stroke*2.11),81*cos(stroke*1.57))
			if game.hud.rally_hits>10 or (stroke+points)%7==4:
				offset.x += 158
		_aim(game.hud.contact+offset+swipe*stagger,dt)
	if state == State.POINT_OVER and state != last:
		points += 1
		if log_hits:
			print("point ",points,"  ",game.rules.callout," ",game.rules.scores)
	if state == State.MATCH_OVER:
		print("Match ",game.hud.level+1," score ",game.rules.scores," max streak ",run_max," frames ",frames)
		completed += 1
		if completed<3:
			_click(game.hud._origin()+Vector2(160,335))
			run_max = 0
			_menu(completed)
	last = state

func _menu(level: int) -> void:
	game.returner.rng.seed = seed_value+level
	_click(game.hud._origin()+Vector2(64+level*98,228))
	_click(game.hud._origin()+Vector2(86 if matches else 242,316))

func _start() -> void:
	game = Main.instantiate() as Game
	root.add_child(game)
	game.ball.impact.connect(_event)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	filming = args.has("film")
	bench = args.has("bench")
	matches = args.has("matches")
	log_hits = args.has("log")
	await process_frame
	_menu(0)
	if args.has("fast"): _key(KEY_P)
	if args.has("relative"): _key(KEY_R)
	while frames < 90000:
		await process_frame
		frames += 1
		var dt: float = game.get_process_delta_time()
		_play(dt)
		if bench:
			var now: int = Time.get_ticks_usec()
			if frames>25: intervals.append((now-last_time)*0.001)
			last_time = now
			if frames>=205:
				intervals.sort()
				var elapsed: float = 0.0
				for ms in intervals: elapsed += ms
				print("Rendered FPS ",1000*intervals.size()/elapsed, " median ms ",intervals[90]," p95 ms ",intervals[171]," worst ms ",intervals[-1])
				break
		elif filming:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("user://frame%04d.jpg"%frames,0.94)
			if frames==540: break
		elif matches:
			if completed>=3: break
		elif run_max>=24 or frames>5200: break
	print("Longest rally ",run_max,"  points ended ",points,"  frames ",frames,"  relative ",game.hud.relative,"  scores ",game.rules.scores)
	var ok: bool = bench or filming or (completed==3 if matches else run_max>=20 and game.rules.practice and game.rules.scores==[0,0])
	quit(0 if ok else 1)
