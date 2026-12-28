extends SceneTree
# Reproducible fixture. A ball after its bounce approaches at a known velocity.
# Aim via the camera, move the real blade and measure the first landing.
const Game := preload("res://scripts/game.gd")
const Hit := Game.Ball.Hit
const DT: float = 1.0/240
const NAMES: Array[String] = ["block","push","drive","loop","chop","left","right","side_top","side_cut","smash","lob"]
const SPEEDS: Array[Vector2] = [Vector2.ZERO,Vector2(0,-0.8),Vector2(0,1.2),Vector2(0,2.6),Vector2(0,-2.3),Vector2(-2.2,0),Vector2(2.2,0),Vector2(1.6,1.7),Vector2(-1.6,-1.7),Vector2(0,4.7),Vector2(0,1.55)]
var g := Game.new()
var b: Game.Ball
var p: Game.Paddle
var count: int = 0
var landed: int = 0
var departure := Vector3.ZERO
var spin := Vector3.ZERO
var speed := Vector3.ZERO
var ground := Vector3.ZERO
var bounce := Vector3.ZERO
var net: bool = false
var errors: int = 0
var file: FileAccess

func _initialize() -> void:
	_run.call_deferred()

func _event(kind: int, _v: float) -> void:
	if kind == Hit.PADDLE:
		b.paddle = null
		departure = b.pos
		spin = b.omega
		speed = b.vel
	elif kind == Hit.TABLE:
		ground = b.pos
		bounce = b.vel
	else:
		net = true

func _trial(k: int, i: int) -> void:
	var x: float = ((i%10)-4.5)*0.038
	var y: float = (1.26 if k==9 else 1.055)+float(i/10-5)*0.003
	var gesture: Vector2 = SPEEDS[k]
	p.trim = deg_to_rad(9.0) if k==10 else 0.0
	var z: float = 1.4 - (y-1.04)*0.66
	var approach: float = 3.75 + (i%5-2)*0.08
	var incoming := Vector3(0,0.82,approach)
	var start := Vector3(x,y-0.032,z-0.027-approach*0.099)
	departure = Vector3.ZERO
	ground = Vector3.ZERO
	spin = Vector3.ZERO
	speed = Vector3.ZERO
	bounce = Vector3.ZERO
	net = false
	for t in range(-55,44):
		if t == 0:
			b.launch(start,incoming,Vector3((i%4-1.5)*10,0,0))
			b.paddle = p
		if t%4 == 0:
			var stroke: Vector2 = gesture * (maxf(t-21,-16)*DT)
			var h: float = y+stroke.y
			var mark := Vector3(x+stroke.x,h,1.40-(h-1.04)*0.66)
			var motion := InputEventMouseMotion.new()
			motion.position = g.camera.unproject_position(mark)
			root.push_input(motion,true)
		p.advance(DT)
		if t>=0:
			b.advance(DT)
			if departure != Vector3.ZERO: break
	var peak: float = b.pos.y
	var net_height: float = 0.0
	var at_half: float = 0.0
	if departure != Vector3.ZERO:
		count += 1
		for tick in range(250):
			b.advance(DT)
			peak = maxf(b.pos.y,peak)
			if b.pos.z <= 0 and net_height == 0: net_height = b.pos.y
			if b.pos.z <= 0.6 and at_half == 0: at_half = b.pos.x
			if not b.active or ground != Vector3.ZERO: break
	var legal: bool = ground.z < 0.0 and speed.z < 0.0
	landed += int(legal)
	file.store_csv_line(PackedStringArray([NAMES[k],str(i),str(int(departure!=Vector3.ZERO)),str(int(legal)),str(speed.length()*3.6),str(spin.x*60/TAU),str(spin.y*60/TAU),str(ground.x),str(ground.z),str(peak),str(net_height),str(at_half),str(bounce.z),str(int(net))]))

func _run() -> void:
	root.add_child(g)
	g._action(Game.Hud.Action.PLAY)
	p = g.paddle
	b = Game.Ball.new()
	b.assist = g.hud.assist
	b.impact.connect(_event)
	file = FileAccess.open("user://strokes.csv",FileAccess.WRITE)
	print(file.get_path_absolute())
	file.store_line("stroke,trial,contact,landed,kmh,spin_x_rpm,spin_y_rpm,land_x,land_z,peak_y,net_y,x_at_z06,bounce_vz,net_touch")
	for k in range(NAMES.size()):
		count = 0
		landed = 0
		for i in range(100):
			_trial(k,i)
		print(NAMES[k]," contacts ",count,"  landed ",landed)
		if count<95 or landed<70: errors += 1
	file.close()
	b.free()
	quit(1 if errors else 0)
