extends SceneTree
const Game := preload("res://scripts/game.gd")
var g := Game.new()
var hit: bool = false
var legal: bool = false

func _initialize() -> void:
	run.call_deferred()

func contact(kind: int, _speed: float) -> void:
	if kind == Game.Ball.Hit.PADDLE:
		hit = true
	elif hit and kind == Game.Ball.Hit.TABLE and g.ball.pos.z < 0:
		legal = true

func run() -> void:
	root.add_child(g)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		g.hud.assist = args[0].to_float()
		g.ball.assist = g.hud.assist
	print("Assist setting ",g.hud.assist)
	g._action(Game.Hud.Action.PLAY)
	g.ball.impact.connect(contact)
	for offset: float in [0.0, 0.06, 0.12, 0.18, 0.24, 0.36]:
		var n: int = 0
		var ok: int = 0
		for sample in range(40):
			g._action(Game.Hud.Action.RESTART)
			g.rules.state = Game.State.RALLY
			g.rules.hitter = 1
			g.rules.service = false
			var x: float = float(sample % 10 - 5) * 0.064
			var miss: float = float(offset) * (-1.0 if sample % 2 == 0 else 1.0)
			var mark: Vector2 = g.camera.unproject_position(Vector3(x+miss,1.0,1.4264))
			g._press(mark,0)
			for i in range(60):
				g._physics_process(1.0/240)
				if i%4==3: g._process(1.0/60)
			hit = false
			legal = false
			g.ball.launch(Vector3(x,1.015,-1.26), Vector3(0,1.89,5.1), Vector3(float(sample / 10)*20.0,0,0))
			for i in range(420):
				g._physics_process(1.0/240)
				if i%4==3: g._process(1.0/60)
				if legal or not g.ball.active: break
			n += int(hit)
			ok += int(legal)
			g._release(0)
		print(offset, " m   contacts ",n,"/40    landed ",ok,"/40")
	quit()
