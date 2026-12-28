extends SceneTree

const Game := preload("res://scripts/game.gd")
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var g := Game.new()
	root.add_child(g)
	g._action(Game.Hud.Action.PLAY)
	g._toss()
	var fx := g.feedback
	var b := g.ball
	var count: int = fx.get_child_count()
	b.vel = Vector3(0,0,-5)
	fx.strike(b,b.pos,3)
	_check(fx.freeze == 0,"Normal stroke")
	b.vel.z = -11
	fx.strike(b,b.pos,7)
	_check(fx.freeze >= 6 and fx.freeze <= 9,"Smash duration")
	var start: Vector3 = b.pos
	for i in range(fx.freeze):
		g._physics_process(1.0/240)
	_check(start == b.pos and fx.freeze == 0,"Freeze and release")
	g._physics_process(1.0/240)
	_check(start != b.pos,"Motion resumes")
	for i in range(40):
		fx.record(b.pos)
		fx.bounce(Vector3(0.758,0.76,0.4),4)
		fx.strike(b,b.pos,7)
	_check(fx.get_child_count() == count and fx.used == fx.COUNT,"Pool reuse")
	fx.draw_frame(b,g.camera,0.016)
	_check(fx.sparks[0].visible and fx.rings[0].visible,"Feedback shown")
	fx.draw_frame(b,g.camera,0.3)
	_check(not fx.sparks[0].visible and not fx.rings[0].visible,"Feedback expires")
	for voice in g.sounds.players:
		var clip := voice.stream as AudioStreamWAV
		_check(clip.data.size() > 1000 and clip.data.decode_s16(40) != 0,"Populated WAV")
	g._press(Vector2(g.hud.size.x-210,44),0)
	_check(g.hud.muted and g.sounds.muted,"HUD mute")
	g._action(Game.Hud.Action.PAUSE)
	g._press(g.hud._origin()+Vector2(240,80),0)
	_check(not g.hud.muted and not g.sounds.muted,"Pause unmute")
	g.free()
	print("Feedback failures: ", failures)
	quit(1 if failures else 0)
