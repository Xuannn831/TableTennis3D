extends SceneTree

const Game := preload("res://scripts/game.gd")
var g := Game.new()
var errors: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)

func _key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press,true)
	press.pressed = false
	root.push_input(press,true)

func _motion(at: Vector2, delta: Vector2) -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = at
	pointer.relative = delta
	root.push_input(pointer,true)

func _click(code: MouseButton, at: Vector2 = Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.position = at
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _ticks(count: int) -> void:
	for i in range(count): await physics_frame

func _run() -> void:
	root.add_child(g)
	await _ticks(5)
	_key(KEY_ENTER)
	var worst: float = 0.0
	for x: float in [-0.54,0.48,-0.21,0.24]:
		var mark: Vector2 = g.camera.unproject_position(Vector3(x,1.04,1.40))
		_motion(mark, Vector2.ZERO)
		await _ticks(48)
		worst = maxf(worst,g.camera.unproject_position(g.paddle.position).distance_to(mark))
		_verify(g.paddle.backhand==(x<0.0) and g._flipped==g.paddle.backhand,"Hand and rubber switch")
	_verify(worst<0.01 and not g.hud.tossed,"Absolute input follows without click")
	_key(KEY_R)
	var at: Vector2 = g.cursor
	_motion(Vector2.ZERO, Vector2(-64,8))
	await _ticks(16)
	_verify(g.hud.relative and g.cursor.distance_to(at+Vector2(-64,8))<0.05,"Relative movement")
	_click(MOUSE_BUTTON_WHEEL_UP)
	_verify(g.hud.angle == -2 and g.paddle.trim<0,"Close blade")
	_click(MOUSE_BUTTON_MIDDLE)
	_verify(g.hud.angle == 0 and g.paddle.trim==0,"Reset blade")
	_click(MOUSE_BUTTON_WHEEL_DOWN)
	_verify(g.paddle.trim>0,"Open blade")
	_key(KEY_G)
	_verify(not g.hud.guides,"Guides off")
	_key(KEY_ESCAPE)
	var left: Vector2 = Vector2(32,g.hud._origin().y+24)
	_click(MOUSE_BUTTON_LEFT,left+Vector2(50,177))
	_verify(not g.hud.full_body and not g.player.legs[0].tip.is_visible_in_tree() and g.player.dominant.tip.is_visible_in_tree(),"Arm only")
	_click(MOUSE_BUTTON_LEFT,left+Vector2(50,225))
	_verify(g.hud.performance and is_equal_approx(root.scaling_3d_scale,0.60),"Performance mode")
	_click(MOUSE_BUTTON_LEFT,left+Vector2(50,75))
	_verify(not g.hud.relative,"Resume absolute")
	_click(MOUSE_BUTTON_LEFT,g.hud._origin()+Vector2(248,340))
	_click(MOUSE_BUTTON_LEFT,g.hud._origin()+Vector2(248,310))
	_motion(g.camera.unproject_position(Vector3(0.92,1.04,1.4)),Vector2.ZERO)
	await _ticks(680)
	_verify(g.rules.practice and g.rules.state==Game.State.SERVE_AI and g.rules.scores==[0,0],"Miss and auto-feed")
	print("First person ", checks," checks, failures ",errors,", absolute error (viewport px) ",worst)
	quit(1 if errors else 0)
