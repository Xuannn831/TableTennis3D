extends RefCounted

# SI units. The origin is on the floor under the middle of the net.
const WIDTH: float = 1.525
const LENGTH: float = 2.74
const HEIGHT: float = 0.76
const THICKNESS: float = 0.025
const NET: float = 0.1525
const SPAN: float = WIDTH + NET * 2.0
const CORD: float = 0.003
const RADIUS: float = 0.02
const BLADE_RADIUS: float = 0.083
const BLADE_HALF: float = 0.007
const TOP_CENTER := Vector3(0, HEIGHT - THICKNESS * 0.5, 0)
const TOP_HALF := Vector3(WIDTH, THICKNESS, LENGTH) * 0.5
const NET_CENTER := Vector3(0, HEIGHT + (NET - CORD) * 0.5, 0)
const NET_HALF := Vector3(SPAN, NET - CORD, 0.001) * 0.5
const CORD_CENTER := Vector3(0, HEIGHT + NET - CORD, 0)
