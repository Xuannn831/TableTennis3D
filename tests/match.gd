extends SceneTree
const Game := preload("res://scripts/game.gd")
const Rules := Game.Rules
const State := Rules.MatchState
var errors: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(valid: bool, label: String) -> void:
	checks += 1
	if not valid:
		push_error(label)
		errors += 1

func _scoring() -> void:
	var r := Rules.new()
	r.start()
	for i in range(20):
		_check(r.server == (i / 2) % 2, "Server before deuce")
		r.finish(i%2,"OUT")
		r.prepare()
	r.finish(0,"WINNER")
	_check(r.state == State.POINT_OVER, "11-10 continues")
	r.prepare()
	_check(r.server == 1, "Deuce rotation")
	r.finish(1,"ACE")
	r.prepare()
	_check(r.server == 0, "11-11")
	r.finish(1,"WINNER")
	r.prepare()
	r.finish(1,"WINNER")
	_check(r.state == State.MATCH_OVER and r.scores == [11,13], "Win by two")
	r.start()
	r.strike(0)
	r.bounce(0)
	r.net = true
	r.bounce(1)
	_check(r.callout == "LET" and r.scores == [0,0], "Valid let")
	r.prepare()
	r.strike(0)
	r.bounce(1)
	_check(r.winner == 1, "Missing first bounce")
	r.start()
	r.strike(0)
	r.bounce(0)
	r.net = true
	r.bounce(0)
	_check(r.callout == "NET" and r.winner == 1, "Serve net fault")
	r.start()
	r.strike(0)
	r.bounce(0)
	r.bounce(1)
	r.miss()
	_check(r.callout == "ACE" and r.winner == 0, "Ace")
	r.start()
	r.strike(0)
	r.bounce(0)
	r.bounce(1)
	r.strike(1)
	r.net = true
	r.bounce(0)
	r.bounce(0)
	_check(r.callout == "DOUBLE BOUNCE" and r.winner == 1, "Rally net clip in play")
	r.start()
	r.strike(0)
	r.bounce(0)
	r.strike(1)
	_check(r.winner == 0 and r.callout == "VOLLEY", "Early volley")
	r.start()
	r.strike(0)
	r.miss()
	r.miss()
	_check(r.callout == "OUT" and r.scores == [0,1], "One score per point")

func _live(level: int) -> void:
	var g := Game.new()
	root.add_child(g)
	g.hud.level = level
	g.returner.rng.seed = 42
	g._action(Game.Hud.Action.PLAY)
	g._press(g.camera.unproject_position(Vector3(0,0.87,1.512)),0)
	var capped: bool = true
	var legal: bool = false
	var read: bool = false
	for i in range(410):
		if i == 124:
			g._move(g.camera.unproject_position(Vector3(0,1.04,1.4)),0)
		var before: Vector3 = g.returner.swing
		g._physics_process(1./240)
		if i % 4 == 3:
			g._process(1./60)
		if g.returner.swing.length() > Game.Returner.SPEED[level]+0.001 or before.distance_to(g.returner.swing) > Game.Returner.ACCEL[level]/240.0+0.001:
			capped = false
		legal = legal or g.rules.received
		read = read or g.returner.arrival > 0
	_check(capped and read and legal, "Legal player serve, forecast and movement limits %d" % level)
	g._action(Game.Hud.Action.RESTART)
	g.rules.scores = [1,1]
	g._prepare()
	var served: bool = false
	for i in range(560):
		g._physics_process(1./240)
		if i%4 == 3:
			g._process(1./60)
		served = served or g.rules.received
	_check(served, "Legal AI serve %d" % level)
	g._action(Game.Hud.Action.PAUSE)
	var frozen: Vector3 = g.ball.pos
	g._physics_process(0.5)
	_check(g.ball.pos == frozen and g.hud.paused, "Freeze")
	g._action(Game.Hud.Action.RESTART)
	_check(not g.hud.paused and g.rules.scores == [0,0], "Restart")
	g.free()

func _placement() -> void:
	var g := Game.new()
	root.add_child(g)
	g.returner.level = 2
	g.returner.rng.seed = 12
	g.ball.pos = Vector3(0,1.2,-1.29)
	g.returner.return_ball(g.ball,0.45)
	_check(g.ball.vel.x < 0 and g.ball.omega.x > 0,"Hard attacks open left corner")
	g.returner.return_ball(g.ball,-0.45)
	_check(g.ball.vel.x > 0,"Hard attacks open right corner")
	g._action(Game.Hud.Action.PLAY)
	g._action(Game.Hud.Action.PAUSE)
	var origin: Vector2 = g.hud._origin() + Vector2(24,0)
	g._press(origin + Vector2(144,152),0)
	g._move(origin + Vector2(288,152),0)
	g._release(0)
	g._press(origin + Vector2(72,216),0)
	g._release(0)
	g._action(Game.Hud.Action.PAUSE)
	_check(g.ball.assist == 0.25 and g.hud.sensitivity == 1.5, "Pause sliders")
	g.free()

func _run() -> void:
	_scoring()
	_placement()
	for level in range(3):
		_live(level)
	print("Match: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)
