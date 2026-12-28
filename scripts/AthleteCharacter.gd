class_name AthleteCharacter
extends Node3D

const Kit := preload("res://scripts/athlete_kit.gd")
const GRIP := Vector3(0, -0.121, 0)
const UPPER: float = 0.327
const LOWER: float = 0.354 # Elbow to palm center, including the wrist.
const MAX_REACH: float = (UPPER + LOWER) * 0.98
const THIGH: float = 0.443
const SHIN: float = 0.428
const SOLE: float = 0.068
const MIN_DEPTH: float = 1.72

class Limb:
	var base: Node3D
	var joint: Node3D
	var tip: Node3D
	var a: float
	var b: float

var opponent: bool = false
var hips: Node3D
var torso: Node3D
var head: Node3D
var grip_mount: Node3D
var dominant := Limb.new()
var off := Limb.new()
var legs: Array[Limb] = []
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _stepping: int = -1
var _takeoff := Vector3.ZERO
var _phase: float = 0.0
var _clock: float = 0.0
var _moving := Vector3.ZERO
var _started: bool = false
var pronation: float = 0.0

func _node(parent: Node3D, label: String, offset: Vector3 = Vector3.ZERO) -> Node3D:
	var child := Node3D.new()
	child.name = label
	child.position = offset
	parent.add_child(child)
	return child

func _ready() -> void:
	# Anatomical right is always local +X. Both figures look along local -Z.
	rotation.y = PI if opponent else 0.0
	var kit := Kit.new(opponent)
	hips = _node(self, "Hips")
	torso = _node(hips, "Torso")
	head = _node(torso, "Head", Vector3(0, 0.651, -0.027))
	kit.body(hips, torso, head)
	_arm(kit, dominant, 1.0)
	_arm(kit, off, -1.0)
	grip_mount = _node(dominant.tip, "GripMount", -GRIP)
	for side: float in [-1.0, 1.0]:
		var leg := Limb.new()
		leg.a = THIGH
		leg.b = SHIN
		var root: Node3D = _node(hips, "LeftLeg" if side < 0 else "RightLeg")
		leg.base = _node(root, "Thigh", Vector3(side * 0.099, 0, 0))
		leg.joint = _node(leg.base, "KneePivot", Vector3.DOWN * THIGH)
		var shin: Node3D = _node(leg.joint, "Shin")
		leg.tip = _node(shin, "Sneaker", Vector3.DOWN * SHIN)
		kit.leg(leg.base, shin, leg.tip, THIGH, SHIN)
		legs.append(leg)

func _arm(kit: Kit, limb: Limb, side: float) -> void:
	limb.a = UPPER
	limb.b = LOWER
	var arm: Node3D = _node(torso, "DominantArm" if side > 0 else "OffArm")
	limb.base = _node(arm, "ShoulderPivot", Vector3(side * 0.201, 0.442, 0))
	var upper: Node3D = _node(limb.base, "UpperArm")
	limb.joint = _node(upper, "ElbowPivot", Vector3.DOWN * UPPER)
	var lower: Node3D = _node(limb.joint, "Forearm")
	limb.tip = _node(lower, "Hand", Vector3.DOWN * LOWER)
	kit.arm(upper, lower, limb.tip, UPPER, LOWER, side > 0.0)

# Bone primitives extend downward. Both pivot frames share the bend axis so
# no arbitrary roll is introduced when a limb crosses vertical.
func _bone(direction: Vector3, axis: Vector3) -> Basis:
	var y: Vector3 = -direction.normalized()
	return Basis(axis, y, axis.cross(y).normalized())

func _solve(limb: Limb, target: Vector3, pole: Vector3, end_basis: Basis) -> void:
	var start: Vector3 = to_local(limb.base.global_position)
	var reach: Vector3 = target - start
	var d: float = clampf(reach.length(), absf(limb.a - limb.b) + 0.001, (limb.a + limb.b) * 0.98)
	var line: Vector3 = reach.normalized()
	var outward: Vector3 = pole.slide(line).normalized()
	var axis: Vector3 = line.cross(outward).normalized()
	# Law of cosines, expressed as the elbow's distance along the reach line.
	var along: float = (limb.a * limb.a + d * d - limb.b * limb.b) / (2.0 * d)
	var height: float = sqrt(maxf(0.0, limb.a * limb.a - along * along))
	var first: Vector3 = line * along + outward * height
	var upper: Basis = _bone(first, axis)
	var lower: Basis = _bone(line * d - first, axis)
	# Rebuild local rotations rather than inheriting accumulated scale errors.
	var parent_frame: Basis = torso.basis if limb == dominant or limb == off else Basis.IDENTITY
	limb.base.basis = parent_frame.transposed() * upper
	limb.joint.basis = upper.transposed() * lower
	limb.tip.basis = lower.transposed() * end_basis

# C1 soft limit. Move the stance through the last few cm of reach instead
# of extending a bone or dragging the independently simulated paddle.
func _soft_limit(value: float, bound: float) -> float:
	var band: float = minf(0.065, bound * 0.25)
	var knee: float = bound - band
	if absf(value) <= knee:
		return value
	return signf(value) * (knee + band * (1.0 - exp(-(absf(value) - knee) / band)))

func _fit_reach(grip: Vector3) -> void:
	var shoulder: Vector3 = to_local(dominant.base.global_position)
	var gap: Vector3 = shoulder - grip
	var horizontal: float = sqrt(maxf(0.001, MAX_REACH * MAX_REACH - gap.y * gap.y))
	var depth: float = _soft_limit(gap.z, horizontal - 0.028)
	var dz: float = maxf(MIN_DEPTH - hips.position.z, maxf(0.24, depth) - gap.z)
	hips.position.z += dz
	var room: float = sqrt(maxf(0.001, horizontal * horizontal - (gap.z + dz) * (gap.z + dz)))
	hips.position.x += _soft_limit(gap.x, room) - gap.x

func update_pose_from_paddle(paddle_pos: Vector3, paddle_basis: Basis, paddle_vel: Vector3, delta: float) -> void:
	var local_blade: Basis = global_basis.transposed() * paddle_basis
	var grip: Vector3 = to_local(paddle_pos) + local_blade * GRIP
	var follow: float = 1.0 - exp(-11.0 * delta) if _started else 1.0
	_moving = _moving.lerp((global_basis.transposed() * paddle_vel).limit_length(7.0), follow)
	_clock += delta
	var effort: float = minf(_moving.length() / 4.0, 1.0)
	var breath: float = sin(_clock * 2.7 + (1.8 if opponent else 0.0))
	var last: Vector3 = hips.position
	var ready := Vector3(grip.x - (0.55 if opponent else 0.29), 0.738 + 0.007 * breath, clampf(grip.z + (0.61 if opponent else 0.78), MIN_DEPTH, 2.13))
	# Keep the feet nearer the center for a true across-body backhand.
	if opponent:
		ready.x += maxf(0.0, -grip.x) * 0.78
	else:
		# A first-person right shoulder remains to the right of the eyes
		# during central strokes. Step sideways only for the wider balls.
		ready.x = grip.x-clampf(grip.x,-0.31,0.38)
	ready.y += clampf((grip.y - 0.94) * 0.25, -0.072, 0.055) - 0.071 * effort
	hips.position = hips.position.lerp(ready, follow)
	var lateral: float = grip.x - hips.position.x - (0.48 if opponent else 0.28)
	var twist: float = clampf(0.455 - lateral * 0.88 - 0.036 * _moving.x, -0.42, 0.64)
	var lean: float = clampf(0.086 - lateral * 0.39 - 0.022 * _moving.x, -0.26, 0.26)
	var pitch: float = -0.26 - 0.10 * effort - 0.25 * maxf(0.0, 1.34 - grip.z)
	torso.basis = Basis.from_euler(torso.rotation.lerp(Vector3(pitch, twist, lean), follow))
	head.basis = Basis.from_euler(Vector3(-pitch - 0.18, -twist * 0.84, -lean * 0.75))
	_fit_reach(grip)
	var cross_body: float = smoothstep(-0.06,0.3,-grip.x)
	var elbow_pole := Vector3(0.95,-0.74,0.82-0.64*cross_body)
	# Turn the hand around the handle as it goes across the chest. The
	# contact plane remains double-sided through this visual grip change.
	if not opponent:
		var roll: float = paddle_basis.get_euler().z
		pronation = lerpf(pronation,PI*smoothstep(-0.42,0.52,roll),1.0-exp(-32.0*delta))
		var turn := Basis(Vector3.UP,pronation)
		_solve(dominant, grip, elbow_pole, local_blade*turn)
		grip_mount.basis = turn.transposed()
	else:
		_solve(dominant, grip, elbow_pole, local_blade)
	var counter := Vector3(-0.515 - _moving.x * 0.024, 0.426 - _moving.y * 0.021, -0.385 - _moving.z * 0.022)
	_solve(off, torso.transform * counter + hips.position, Vector3(-1, -1, 0.65), Basis(Vector3.RIGHT, -1.0))
	var speed: float = hips.position.distance_to(last) / maxf(delta, 0.001) if _started else 0.0
	_footwork(speed, delta)
	_started = true

func _stance(i: int) -> Vector3:
	var side: float = float(i * 2 - 1)
	return Vector3(hips.position.x + side * 0.354, SOLE, hips.position.z + side * 0.082)

func _footwork(speed: float, dt: float) -> void:
	if not _started:
		_feet[0] = _stance(0)
		_feet[1] = _stance(1)
	if _stepping < 0:
		var left: float = _feet[0].distance_to(_stance(0))
		var right: float = _feet[1].distance_to(_stance(1))
		if maxf(left, right) > 0.058:
			_stepping = 0 if left > right else 1
			_takeoff = _feet[_stepping]
			_phase = 0.0
	if _stepping >= 0:
		_phase = minf(1.0, _phase + dt * (5.6 + minf(8.0, speed * 2.3)))
		var step: Vector3 = _takeoff.lerp(_stance(_stepping), smoothstep(0, 1, _phase))
		step.y += sin(PI * _phase) * clampf(0.026 + speed * 0.01, 0.026, 0.075)
		_feet[_stepping] = step
		if _phase >= 1.0:
			_stepping = -1
	for i in range(2):
		var side: float = float(i * 2 - 1)
		var hip: Vector3 = to_local(legs[i].base.global_position)
		var diff: Vector3 = _feet[i] - hip
		# A rapid mouse sweep can outpace a full step. Recover on the
		# floor before the leg reaches extension, keeping the stance wide.
		var radius: float = sqrt(maxf(0.001, pow(0.977 * (THIGH + SHIN), 2) - diff.y * diff.y))
		var flat := Vector2(side * maxf(0.126, side * diff.x), diff.z)
		flat = flat.limit_length(radius)
		_feet[i].x = hip.x + flat.x
		_feet[i].z = hip.z + flat.y
		_solve(legs[i], _feet[i], Vector3(side * 0.29, 0, -1), Basis(Vector3.UP, -side * 0.21))

# Cull the local head. The lighter view also hides the torso and legs.
# Keep the entire IK chain active in both modes.
func first_person(full: bool) -> void:
	head.hide()
	for node: Node in hips.get_children():
		if node != torso:
			(node as Node3D).visible = full
	for node: Node in torso.get_children():
		if node is MeshInstance3D or node.name == "OffArm":
			(node as Node3D).visible = full
