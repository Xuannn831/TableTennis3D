extends Node3D

const Ball := preload("res://scripts/ball.gd")
const D := preload("res://scripts/dimensions.gd")
const READY := Vector3(-0.24, 1.04, -1.56)
const DT: float = 1.0 / 240.0
var velocity := Vector3.ZERO
var _contact := READY
var _windup := READY
var _follow: float = 1.0
var _clock: float = 0.0
var _approaching: bool = false
var _forecast: bool = false
var _roll: float = 0.48

func _ready() -> void:
	position = READY
	_face()

func _face() -> void:
	basis = Basis(Vector3.UP, PI) * Basis(Vector3.BACK, _roll)

func anticipate() -> void:
	_forecast = true

func reset() -> void:
	_approaching = false
	_forecast = false
	_follow = 1.0

func _intercept(ball_center: Vector3) -> Vector3:
	return ball_center + Vector3.FORWARD * (D.RADIUS + D.BLADE_HALF)

func strike(ball_center: Vector3) -> void:
	reset()
	_contact = _intercept(ball_center)
	position = _contact
	_follow = 0.0
	_roll = 0.57
	_face()

# Predict once per outgoing shot with a detached copy of the Phase 1 solver.
# Only the live RETURN signal may start the follow-through.
func _predict(live: Ball) -> void:
	_forecast = false
	_approaching = false
	if not live.active or not live.automatic or live.vel.z >= 0.0:
		return
	var probe := Ball.new()
	probe.launch(live.pos, live.vel, live.omega)
	probe.impact.connect(_predicted_hit.bind(probe))
	for tick in range(288):
		probe._physics_process(DT)
		if _approaching or not probe.active or probe.vel.z >= 0.0:
			break
	probe.free()

func _predicted_hit(kind: int, _speed: float, probe: Ball) -> void:
	if kind == Ball.Hit.RETURN:
		_contact = _intercept(probe.pos)
		_approaching = true
		_windup = position

func track(live: Ball, dt: float) -> void:
	_clock += dt
	var before: Vector3 = position
	if _forecast:
		_predict(live)
	if not live.active or not live.automatic:
		_approaching = false
	if _approaching:
		var eta: float = maxf(0.0, (live.pos.z - Ball.WALL_Z) / maxf(0.01, -live.vel.z))
		var load: float = smoothstep(0.0, 0.16, eta)
		var back: Vector3 = _contact + Vector3(-0.105, -0.027, -0.16) * load
		_windup = _windup.lerp(back, 1.0 - exp(-14.0 * dt))
		position = _contact.lerp(_windup, load)
		_roll = lerpf(0.57, 0.93, load)
	elif _follow < 0.42:
		var stroke: float = sin(PI * minf(1.0, _follow / 0.42))
		var recover: float = smoothstep(0.13, 0.42, _follow)
		position = _contact.lerp(READY, recover) + Vector3(0.11, 0.14, 0.105) * stroke
		_roll = 0.57 - 0.31 * stroke
		_follow += dt
	else:
		var target: Vector3 = READY + Vector3(0.035 * sin(_clock * 2.0), 0.018 * sin(_clock * 3.0), 0)
		if live.active:
			target.x += live.pos.x * 0.29
		position = position.lerp(target, 1.0 - exp(-8.0 * dt))
		_roll = lerpf(_roll, 0.48, 1.0 - exp(-9.0 * dt))
	velocity = ((position - before) / maxf(0.001, dt)).limit_length(7.0)
	_face()
