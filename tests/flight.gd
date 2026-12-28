extends SceneTree

# Same initial speed and launch angle. Only the spin vector changes.
const Ball := preload("res://scripts/ball.gd")
const Paddle := preload("res://scripts/paddle.gd")
const DT: float = 1.0/240
const Hit := Ball.Hit
var b := Ball.new()
var p := Paddle.new()
var contacts: Array[int] = []
var bounce := Vector3.ZERO
var after := Vector3.ZERO
var errors: int = 0

func _impact(kind: int, _speed: float) -> void:
	contacts.append(kind)
	if kind == Hit.TABLE:
		bounce = b.pos
		after = b.vel

func _sweep(start: Vector3, v: Vector3, kind: int) -> void:
	contacts.clear()
	b.launch(start,v,Vector3.ZERO)
	b.advance(DT)
	if contacts.is_empty() or contacts[0]!=kind:
		errors += 1

func _initialize() -> void:
	b.impact.connect(_impact)
	p.position = Vector3(0,1.06,1.4)
	p.previous = p.transform
	for i in range(600):
		var speed: float = 20.0+float(i%41)
		var x: float = float(i%101-50)*0.012
		var distance: float = 0.032+float(i%16)*0.002
		_sweep(Vector3(x,0.76+distance,0.56),Vector3.DOWN*speed,Hit.TABLE)
		_sweep(Vector3(x,0.843,distance),Vector3.FORWARD*speed,Hit.FABRIC)
		b.paddle = p
		_sweep(Vector3(x*0.12,1.06,1.4-distance),Vector3.BACK*speed,Hit.PADDLE)
		b.paddle = null
	print("CCD misses ",errors," / 1800")
	var file := FileAccess.open("user://flight.csv",FileAccess.WRITE)
	file.store_line("spin_x,spin_y,t,x,y,z")
	var landings: Array[Vector3] = []
	for spin: Vector3 in [Vector3.ZERO,Vector3(-150,0,0),Vector3(150,0,0),Vector3(0,150,0),Vector3(0,-150,0)]:
		b.launch(Vector3(0,1.12,1.37),Vector3(0,1.32,-5.6),spin)
		bounce = Vector3.ZERO
		for i in range(200):
			file.store_csv_line(PackedStringArray([str(spin.x),str(spin.y),str(i*DT),str(b.pos.x),str(b.pos.y),str(b.pos.z)]))
			b.advance(DT)
			if bounce != Vector3.ZERO:
				break
		if bounce==Vector3.ZERO: errors+=1
		landings.append(bounce)
		print("omega ",spin,"  landing ",bounce,"  velocity after bounce ",after)
	if not (landings[1].z>landings[0].z and landings[2].z<landings[0].z and landings[3].x<0 and landings[4].x>0):
		errors += 1
	file.close()
	p.free()
	b.free()
	quit(1 if errors else 0)
