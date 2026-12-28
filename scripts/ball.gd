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
const STANDBY := Vector3(0, 1.18, 1.05)
const SEPARATION: float = 0.000025
const POST_HALF := Vector3(0.0115, 0.102, 0.012)

var pos: Vector3 = STANDBY
var vel: Vector3 = Vector3.ZERO
var omega: Vector3 = Vector3.ZERO
var paddle: Paddle
var rival: Paddle
var assist: float = 0.32
var active: bool = false
var _age: float = 0.0
var _fraction: float
var _hit: Hit
var _normal: Vector3
var _blade_speed := Vector3.ZERO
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
	_last_net = -1.0

# The match advances this once per tick. A Godot callback here would double-step live play.
func advance(delta: float) -> void:
	if not active:
		return
	_age += delta
	var accel: Vector3 = GRAVITY - DRAG * vel.length() * vel + MAGNUS * omega.cross(vel)
	vel += accel * delta
	omega *= exp(-0.33 * delta)
	_step(delta)
	position = pos
	if pos.y < 0.12 or absf(pos.x) > 2.3 or absf(pos.z) > 1.95 or _age > 6.0:
		active = false
		lost.emit()

# Resolve the earliest contact, then sweep the unused portion of the tick again.
func _step(dt: float) -> void:
	var remaining: float = dt
	for contact in range(6):
		if not active or remaining < 0.0000001:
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
		if rival != null and minf(pos.z, end.z) < -0.94:
			var prior: Transform3D = rival.previous.interpolate_with(rival.transform, 1.0 - remaining / dt)
			var first: Vector3 = prior.affine_inverse() * pos
			var last: Vector3 = rival.transform.affine_inverse() * end
			_sweep(first, last - first, Vector3.ZERO, D.RADIUS, Hit.RETURN)
			if _hit == Hit.RETURN:
				_normal = prior.basis.slerp(rival.basis, _fraction) * _normal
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
		if kind == Hit.PADDLE or kind == Hit.RETURN:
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
			_age = 0.0
			speed = absf((vel - _blade_speed).dot(_normal))
			_strike()
		Hit.RETURN:
			_age = 0.0
			_bounce(_normal, 0.86, 0.80, rival.swing)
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
	var incoming: Vector3 = vel
	var in_spin: Vector3 = omega
	var approach: float = maxf(brush.dot(_normal), _blade_speed.dot(_normal))
	_bounce(_normal, 0.86, 0.80, brush.slide(_normal) + _normal * approach)
	if _normal.z > -0.55:
		return
	# Semi-simulation. Blend the rubber contact impulse with the wrist brush.
	# A vertical brush adds X rotation. Lateral slip adds Y rotation.
	var up: float = clampf(brush.y,-5.5,5.5)
	var across: float = clampf(brush.x,-6.0,6.0)
	var topspin: float = clampf(-up*62.0 + omega.x*0.20, -410,410)
	# Above shoulder-height drives the blade hits through the ball.
	var smash: float = smoothstep(1.11,1.26,pos.y)*smoothstep(2.5,4.35,up)
	topspin *= 1.0 - 0.77*smash
	var sidespin: float = clampf(across*49.0 + omega.y*0.25,-350,350)
	omega = Vector3(topspin,sidespin,omega.z*0.24)
	var base: float = 3.72 + minf(absf(incoming.z),9.0)*0.35
	var forward: float = maxf(0.0, -brush.z)
	var punch: float = maxf(0.0,approach-forward) if brush.is_zero_approx() and paddle.correction.is_zero_approx() else 0.0
	var power: float = clampf(base + forward*1.97 + absf(across)*0.48 + punch*1.1,3.4,14.8)
	# Slow negative strokes absorb pace for a short push. A brisk slice
	# accelerates the ball again, with a more open blade and stronger cut.
	if up < 0.0:
		power = clampf(base - minf(-up,0.85)*1.0 + maxf(-up-0.85,0.0)*0.86,3.55,10.0)
	var short_touch: float = smoothstep(0.0,0.9,-up)*(1.0-smoothstep(1.0,2.3,-up))
	var lob: float = smoothstep(0.09,0.148,paddle.trim)*smoothstep(0.65,1.35,up)
	power = lerpf(power+1.9*smash,3.18,lob)
	var depth: float = 0.88 - 0.35*short_touch - 0.16*lob
	var distance: float = pos.z+depth
	# Approximate the drag-corrected launch angle in distance coordinates.
	# The ball is free after contact, including all spin, drag and net tests.
	var loft: float = (0.78-pos.y)*power/distance
	loft += 4.905*distance*(1.0+0.076*distance)/power - 0.5*MAGNUS*topspin*distance
	var spin_lift: float = clampf(in_spin.x*0.0028,-0.68,0.68)
	var pitch_delta: float = _normal.y - sin(0.115 - brush.y*0.043)
	var error: float = vel.y - loft
	var control: float = 1.0-assist
	vel.y = loft + (error*0.19*control + pitch_delta*power*0.68)*(1.0-lob)
	vel.y += spin_lift*(0.30+0.50*control)
	var outgoing: float = _normal.x*power*0.90 + across*0.45 + vel.x*0.15 + in_spin.y*0.0016
	vel.x = lerpf(outgoing,-pos.x*power/distance,assist*0.29)
	vel.z = -power
