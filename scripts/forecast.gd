extends RefCounted

# Read-only preview of the actual 240 Hz simulation. No second collision path.
const Ball := preload("res://scripts/ball.gd")
const Paddle := preload("res://scripts/paddle.gd")
const DT: float = 1.0/240.0
var landing := Vector3.ZERO
var contact := Vector3.ZERO
var valid: bool = false
var eta: float = 0.0
var _probe: Ball

func clear() -> void:
	valid = false
	landing = Vector3.ZERO
	eta = 0.0

func _note(kind: int, _speed: float) -> void:
	if kind == Ball.Hit.TABLE and _probe.pos.z > 0 and _probe._normal.y > 0.0:
		landing = _probe.pos

func compute(ball: Ball) -> void:
	clear()
	_probe = Ball.new()
	_probe.launch(ball.pos,ball.vel,ball.omega)
	_probe.impact.connect(_note)
	for i in range(400):
		_probe.advance(DT)
		eta += DT
		if not _probe.active or _probe.vel.z <= 0.0:
			break
		var p: Vector3 = _probe.pos
		var h: float = clampf(p.y,0.866,1.53)
		if p.z >= Paddle.REST.z - Paddle.SLOPE*(h-Paddle.REST.y)-0.027:
			contact = Vector3(p.x,h,Paddle.REST.z - Paddle.SLOPE*(h-Paddle.REST.y))
			valid = landing != Vector3.ZERO and absf(p.y-h)<0.093
			break
	_probe.free()

# Move the real paddle only within a finite capture range. Fade at both ends
# so a fast stroke can enter and leave the zone without a discontinuity.
func correction(at: Vector3, strength: float) -> Vector3:
	if not valid or strength <= 0 or eta > 0.27 or eta < -0.048:
		return Vector3.ZERO
	var diff: Vector3 = contact - at
	var radius: float = 0.212*strength
	var distance: float = Vector2(diff.x, diff.y).length()
	var capture: float = 1.0 - smoothstep(radius+0.042,radius+0.108,distance)
	var approach: float = 1.0-smoothstep(0.045,0.27,eta)
	# Leave the first few centimetres under direct control for brushes.
	var amount: float = minf(radius,maxf(0.0,diff.length()-0.039))
	return diff.limit_length(amount) * capture * approach
