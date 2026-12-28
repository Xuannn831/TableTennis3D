extends "res://scripts/paddle.gd"

const Ball := preload("res://scripts/ball.gd")
const READY := Vector3(-0.18, 1.02, -1.54)
const DELAY: Array[float] = [0.26, 0.15, 0.075]
const SPEED: Array[float] = [2.0, 3.4, 5.2]
const ACCEL: Array[float] = [10.0, 19.0, 33.0]
const READING: Array[float] = [0.32, 0.74, 0.99]
const ERROR: Array[float] = [0.072, 0.034, 0.009]
const DT: float = 1.0 / 240.0
var practice: bool = false
var feeds: int = 0
var level: int = 1
var delay: float = -1.0
var arrival: float = -1.0
var intercept := READY
var recovery: float = 0.0
var serving: bool = false
var _follow := READY
var _bounces: int = 0
var _needed: int = 1
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	position = READY
	rotation = Vector3(0, PI, 0.48)
	previous = transform

func reset() -> void:
	delay = -1
	arrival = -1
	recovery = 0
	serving = false

func anticipate(is_serve: bool) -> void:
	reset()
	_needed = 2 if is_serve else 1
	delay = 0.08 if practice else DELAY[level]

func observe_bounce() -> void:
	# A quick first service bounce can happen during the reaction delay.
	if delay >= 0:
		_needed = maxi(0, _needed - 1)

func _count(kind: int, _speed: float) -> void:
	if kind == Ball.Hit.TABLE:
		_bounces += 1

func _predict(live: Ball) -> void:
	var probe := Ball.new()
	probe.launch(live.pos, live.vel, live.omega * (1.0 if practice else READING[level]))
	probe.impact.connect(_count)
	_bounces = 0
	for tick in range(1, 289):
		probe.advance(DT)
		if not probe.active or probe.vel.z >= 0 or _bounces > _needed:
			break
		if _bounces == _needed and probe.pos.z <= -1.29 and probe.pos.y > 0.83:
			var e: float = 0.006 if practice else ERROR[level]
			intercept = probe.pos + Vector3(rng.randf_range(-e,e), rng.randf_range(-e,e), -0.027)
			intercept.y = maxf(0.851, intercept.y)
			arrival = tick * DT
			break
	probe.free()

func drive(live: Ball, dt: float) -> void:
	previous = transform
	if delay >= 0:
		delay -= dt
		if delay < 0:
			_predict(live)
	var goal: Vector3 = READY
	if serving:
		goal = Vector3(0, 1.0, -1.50)
		if live.active and live.vel.y < -0.6:
			goal.z = -1.38
	elif arrival >= 0:
		arrival -= dt
		goal = intercept + Vector3.FORWARD * clampf(arrival - 0.055, -0.055, 0.11)
		if arrival < 0:
			_follow = intercept + Vector3.BACK * 0.07
			recovery = 0.105
	elif recovery > 0:
		recovery -= dt
		goal = _follow
	var offset: Vector3 = goal - position
	var rate: int = 2 if practice else level
	var cap: float = minf(SPEED[rate], sqrt(2.0 * ACCEL[rate] * offset.length()))
	swing = swing.move_toward((offset * 24.0).limit_length(cap), ACCEL[rate] * dt)
	position += swing * dt
	rotation.z = lerpf(rotation.z, 0.48 - swing.x * 0.1 - swing.y * 0.12, 1.0 - exp(-16 * dt))

func follow_through(chop: bool) -> void:
	reset()
	recovery = 0.16
	_follow = position + Vector3(0.07, -0.05 if chop else 0.13, 0.085)
	_follow.y = maxf(_follow.y, 0.86)

func return_ball(live: Ball, player_x: float) -> void:
	var high: bool = live.pos.y > 1.06
	var chop: bool = not high and rng.randf() < 0.38
	var spin: float = (-95.0 if chop else 145.0) if level == 2 else (-44.0 if chop else 42.0)
	var pace: float = 4.48 + 0.53 * level + clampf((live.vel.length()-3.5)*0.18,-0.15,0.72)
	var aim: float = rng.randf_range(-0.32,0.32) * (0.90 + 0.16*level)
	if level == 2 and high:
		pace = 7.65
		aim = -0.55 if player_x >= 0 else 0.55
	if practice:
		pace = 4.65
		spin = -50.0 if chop else 54.0
		aim = rng.randf_range(-0.26,0.26)
		feeds += 1
	var t: float = (0.86 - live.pos.z) * 1.106 / pace
	var lift: float = 9.81 + Ball.MAGNUS * spin * pace
	var vy: float = (0.78 - live.pos.y) / t + 0.49 * lift * t
	var error: float = 0.003 if practice else ERROR[level]
	live.vel = Vector3((aim - live.pos.x) * 1.13 / t, vy + rng.randf_range(-error,error)*5, pace)
	live.omega = Vector3(spin, rng.randf_range(-22,22), 0)
	if practice and feeds%4==0:
		live.omega.y = 82.0 if feeds%8==0 else -82.0
		live.vel.x -= live.omega.y*0.0035*1.09
	follow_through(chop)
