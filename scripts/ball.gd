extends Node3D

const D := preload("res://scripts/dimensions.gd")
const Paddle := preload("res://scripts/paddle.gd")

signal impact(kind: int, speed: float)
signal lost
enum Hit { NONE, TABLE, FABRIC, CORD, POST, PADDLE, RETURN }
const GRAVITY := Vector3(0, -9.81, 0)
const DRAG: float = 0.107
const MAGNUS: float = 0.0035
const COR: float = 0.88
const FEED := Vector3(0, 1.10, -1.36)
const STANDBY := Vector3(0, 1.18, 1.05)
const WALL_Z: float = -1.49
const SEPARATION: float = 0.000025
const POST_HALF := Vector3(0.0115, 0.102, 0.012)

var pos: Vector3 = STANDBY
var vel: Vector3 = Vector3.ZERO
var omega: Vector3 = Vector3.ZERO
var paddle: Paddle
var automatic: bool = true
var assist: float = 0.32
var active: bool = false
var _age: float = 0.0
var _fraction: float
var _hit: Hit
var _normal: Vector3
var _blade_speed := Vector3.ZERO
var _bounces: int = 0
var _last_net: float = -1.0

func reset_ball() -> void:
	active = false
	pos = STANDBY
	position = pos
	vel = Vector3.ZERO
	omega = Vector3.ZERO

func launch(start: Vector3, velocity: Vector3, spin: Vector3) -> void:
	pos = start
	position = pos
	vel = velocity
	omega = spin
	active = true
	_age = 0.0
	_bounces = 0
	_last_net = -1.0

func feed() -> void:
	launch(FEED, Vector3(0, 1.79, 4.6), Vector3(26, 0, 0))

func _physics_process(delta: float) -> void:
	if not active:
		return
	_age += delta
	var accel: Vector3 = GRAVITY - DRAG * vel.length() * vel + MAGNUS * omega.cross(vel)
	vel += accel * delta
	omega *= exp(-0.33 * delta)
	_step(delta)
	position = pos
	if pos.y < 0.12 or absf(pos.x) > 2.3 or absf(pos.z) > 1.95 or _age > 6.0 or _bounces >= 2:
		active = false
		lost.emit()

# Resolve the earliest contact, then sweep the unused portion of the tick again.
func _step(dt: float) -> void:
	var remaining: float = dt
	for contact in range(6):
		if remaining < 0.0000001:
			break
		_fraction = 1.0
		_hit = Hit.NONE
		var travel: Vector3 = vel * remaining
		var end: Vector3 = pos + travel
		var low_y: float = minf(pos.y, end.y) - D.RADIUS
		if low_y <= D.HEIGHT and maxf(pos.y, end.y) + D.RADIUS >= D.HEIGHT - D.THICKNESS:
			_sweep(pos - D.TOP_CENTER, travel, D.TOP_HALF, D.RADIUS, Hit.TABLE)
		if low_y <= D.HEIGHT + D.NET + 0.003 and minf(pos.z, end.z) <= 0.033 and maxf(pos.z, end.z) >= -0.033:
			_sweep(pos - D.NET_CENTER, travel, D.NET_HALF, D.RADIUS, Hit.FABRIC)
			_sweep(pos - D.CORD_CENTER, travel, Vector3(D.SPAN * 0.5, 0, 0), D.RADIUS + D.CORD, Hit.CORD)
			for sign_x: float in [-1.0, 1.0]:
				var center := Vector3(sign_x * D.SPAN * 0.5, 0.812, 0)
				_sweep(pos - center, travel, POST_HALF, D.RADIUS, Hit.POST)
		if automatic and travel.z < 0.0 and pos.z >= WALL_Z and end.z <= WALL_Z:
			var t: float = (WALL_Z - pos.z) / travel.z
			var crossing: Vector3 = pos + t * travel
			if t < _fraction and absf(crossing.x) < 0.91 and crossing.y >= 0.73 and crossing.y <= 1.68:
				_record(t, Vector3.BACK, Hit.RETURN)
		if paddle != null and maxf(pos.z, end.z) > 0.94:
			# In blade space, the ball sweeps relative to BOTH paddle poses.
			var start_pose: Transform3D = paddle.previous.interpolate_with(paddle.transform, 1.0 - remaining / dt)
			var a: Vector3 = start_pose.affine_inverse() * pos
			var b: Vector3 = paddle.transform.affine_inverse() * end
			_sweep(a, b - a, Vector3.ZERO, D.RADIUS, Hit.PADDLE)
			if _hit == Hit.PADDLE:
				var basis_at_hit: Basis = start_pose.basis.slerp(paddle.basis, _fraction)
				_normal = basis_at_hit * _normal
				# Instantaneous relative speed prevents a moving rim passing through
				# the ball before the four-frame swing average has caught up.
				_blade_speed = vel - basis_at_hit * (b - a) / remaining
		pos += travel * _fraction
		if _hit == Hit.NONE:
			break
		remaining *= 1.0 - _fraction
		pos += _normal * SEPARATION
		_respond()

func _record(t: float, n: Vector3, kind: Hit) -> void:
	_fraction = t
	_normal = n
	_hit = kind

# Sweep a sphere against a box, a line segment (cord) or a finite blade cylinder.
# At the nearest point of the convex shape, the tangent plane gives a lower
# bound on time of impact. Recompute at that time for rounded edges and rims.
func _sweep(start: Vector3, motion: Vector3, half_size: Vector3, radius: float, kind: Hit) -> void:
	var t: float = 0.0
	for iteration in range(12):
		var p: Vector3 = start + motion * t
		var closest: Vector3
		if kind == Hit.PADDLE:
			var xy: Vector2 = Vector2(p.x, p.y).limit_length(D.BLADE_RADIUS)
			closest = Vector3(xy.x, xy.y, clampf(p.z, -D.BLADE_HALF, D.BLADE_HALF))
		else:
			closest = p.clamp(-half_size, half_size)
		var offset: Vector3 = p - closest
		var dist: float = offset.length()
		var n: Vector3 = offset / maxf(dist, 0.0000001)
		var closing: float = -n.dot(motion)
		if closing <= 0.00000001:
			return
		if dist <= radius + 0.000002:
			_record(t, n, kind)
			return
		t += (dist - radius) / closing
		if t > _fraction:
			return

func _respond() -> void:
	var speed: float = absf(vel.dot(_normal))
	match _hit:
		Hit.TABLE:
			if _normal.y > 0.5:
				_bounces += 1
			_bounce(_normal, COR, 0.235, Vector3.ZERO)
		Hit.POST:
			_bounce(_normal, 0.42, 0.25, Vector3.ZERO)
		Hit.FABRIC, Hit.CORD:
			if _hit == Hit.CORD:
				_bounce(_normal, 0.36, 0.12, Vector3.ZERO)
				vel *= 0.77
			else:
				_bounce(_normal, 0.13, 0.24, Vector3.ZERO)
				vel *= 0.53
			omega *= 0.44
			if _age - _last_net < 0.04:
				return
			_last_net = _age
		Hit.PADDLE:
			_bounces = 0
			speed = absf((vel - _blade_speed).dot(_normal))
			_strike()
		Hit.RETURN:
			_bounces = 0
			_return_shot()
	impact.emit(_hit, speed)

# Thin spherical shell I = 2 m r² / 3. A tangential impulse of 2/5 the
# contact slip brings it to rolling, subject to the Coulomb friction limit.
func _bounce(n: Vector3, restitution: float, friction: float, surface: Vector3) -> void:
	var relative: Vector3 = vel - surface
	var impulse: float = maxf(0.0, -(1.0 + restitution) * relative.dot(n))
	var slip: Vector3 = relative.slide(n) + omega.cross(-D.RADIUS * n)
	var tangent: Vector3 = (-0.4 * slip).limit_length(friction * impulse)
	vel += n * impulse + tangent
	omega -= (1.5 / D.RADIUS) * n.cross(tangent)

func _strike() -> void:
	var brush: Vector3 = paddle.swing
	var approach: float = maxf(brush.dot(_normal), _blade_speed.dot(_normal))
	_bounce(_normal, 0.86, 0.80, brush.slide(_normal) + _normal * approach)
	if _normal.z > -0.6:
		return
	# An upward brush on the back of an outgoing (-Z) ball creates -X spin.
	omega += Vector3(-brush.y, brush.x, 0) * 38.0
	omega = omega.limit_length(620.0)
	var forward: float = maxf(0.0, -brush.z)
	var power: float = clampf(-vel.z + 2.4 + forward * 0.43, 4.6, 16.0)
	vel.z = -power
	# Bias elevation towards a deep landing and soften lateral errors.
	var flight: float = (pos.z + 1.0) * 1.14 / power
	var lift: float = 9.81 - MAGNUS * omega.x * power
	var elevation: float = (D.HEIGHT + D.RADIUS - pos.y) / flight + 0.49 * lift * flight
	var cut_lift: float = clampf((-brush.y - 0.8) * 0.62, 0.0, 2.55)
	vel.y = lerpf(vel.y + 0.68 + cut_lift, elevation, assist)
	vel.x = lerpf(vel.x, -pos.x / flight, assist * 0.52)

func _return_shot() -> void:
	# The launcher takes pace off smashes and aims for a bounce on the near half.
	var speed: float = clampf(vel.length() * 0.65 + 1.9, 4.55, 5.55)
	var flight: float = 2.45 / speed
	var target_x: float = clampf(-pos.x * 0.34, -0.23, 0.23)
	var rise: float = (D.HEIGHT + D.RADIUS - pos.y) * 1.12 / flight + 5.35 * flight
	vel = Vector3((target_x - pos.x) * speed / 2.15, rise, speed)
	omega = Vector3(26, 0, 0)
	_age = 0.0
