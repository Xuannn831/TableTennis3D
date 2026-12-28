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
var _last_sample := REST
var _sample_time: float = 0.0
var _last_pointer := Vector2.ZERO
var _tracking: bool = false

func _ready() -> void:
	position = REST
	rotation = Vector3(0.115, 0, 0.48)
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

# Sample displacement once per rendered frame, including frames with no input.
# Reproject while dragging to account for camera motion.
func sample(camera: Camera3D) -> void:
	if _tracking:
		point(camera, _last_pointer)
	if _sample_time <= 0.0:
		return
	_samples[_cursor] = ((position - _last_sample) / _sample_time).limit_length(MAX_SPEED)
	_cursor = (_cursor + 1) % SAMPLE_COUNT
	_last_sample = position
	_sample_time = 0.0
	swing = Vector3.ZERO
	for v in _samples:
		swing += v / float(SAMPLE_COUNT)

func advance(dt: float) -> void:
	previous = transform
	_sample_time += dt
	position = position.move_toward(_target, MAX_SPEED * dt)
	# Face points down the -Z axis. Close the blade on a fast upward brush.
	var pitch: float = clampf(0.115 - swing.y * 0.043, -0.17, 0.29)
	var yaw: float = clampf(position.x * 0.14 - swing.x * 0.026, -0.30, 0.30)
	var roll: float = 0.48 - swing.x * 0.034
	rotation = rotation.lerp(Vector3(pitch, yaw, roll), 1.0 - exp(-39.0 * dt))
