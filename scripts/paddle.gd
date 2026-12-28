extends Node3D

const REST := Vector3(0.30, 1.04, 1.40)
# Raising the paddle advances it towards the net.
const SLOPE: float = 0.66
const MAX_SPEED: float = 9.0
const SAMPLE_COUNT: int = 4

var previous: Transform3D
var swing := Vector3.ZERO
var _target := REST
var _samples: Array[Vector3] = []
var _cursor: int = 0
var _manual := REST
var _last_sample := REST
var correction := Vector3.ZERO
var trim: float = 0.0
var backhand: bool = false
var _sample_time: float = 0.0
var _last_pointer := Vector2.ZERO
var _tracking: bool = false

func _ready() -> void:
	position = REST
	rotation = Vector3(0.115, 0, -0.65)
	previous = transform
	_samples.resize(SAMPLE_COUNT)
	_samples.fill(Vector3.ZERO)

func point(camera: Camera3D, pixel: Vector2) -> void:
	_last_pointer = pixel
	_tracking = true
	var ray: Vector3 = camera.project_ray_normal(pixel)
	var origin: Vector3 = camera.project_ray_origin(pixel)
	var normal := Vector3(0, SLOPE, 1)
	var depth: float = normal.dot(REST - origin) / minf(-0.01, normal.dot(ray))
	var hit: Vector3 = origin + ray * depth
	aim_on_plane(hit.x, hit.y)

func aim_on_plane(x: float, height: float) -> void:
	var y: float = clampf(height, 0.866, 1.53)
	_target = Vector3(clampf(x, -1.03, 1.03), y, REST.z - SLOPE * (y - REST.y))

func release() -> void:
	_tracking = false

# Four 1/60 s windows keep the stroke length independent of monitor Hz.
# Measure only player movement. Contact assistance cannot add spin or power.
func sample(camera: Camera3D) -> void:
	if _tracking:
		point(camera, _last_pointer)

func advance(dt: float) -> void:
	previous = transform
	_manual = _manual.move_toward(_target, MAX_SPEED * dt)
	position = position.move_toward(_manual + correction, MAX_SPEED * dt)
	_sample_time += dt
	var span: float = 1.0/60
	# Include the newest partial window and the rest of the oldest window.
	var current: Vector3 = (_manual - _last_sample)/span
	swing = Vector3.ZERO
	for v in _samples:
		swing += v / float(SAMPLE_COUNT)
	swing += (current - _samples[_cursor]*(_sample_time/span))/float(SAMPLE_COUNT)
	if _sample_time >= span-0.00001:
		_samples[_cursor] = current
		_cursor = (_cursor+1)%SAMPLE_COUNT
		_last_sample = _manual
		_sample_time = 0.0
	if absf(position.x)>0.062:
		backhand = position.x < 0.0
	var pitch: float = clampf(0.115 - swing.y * 0.043 + trim, -0.28, 0.39)
	var yaw: float = clampf(position.x * 0.23 - swing.x * 0.052, -0.37, 0.37)
	var roll: float = (0.88 if backhand else -0.70) - swing.x * 0.042
	rotation = rotation.lerp(Vector3(pitch, yaw, roll), 1.0 - exp(-33.0 * dt))
