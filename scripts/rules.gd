extends RefCounted

enum MatchState { MENU, SERVE_PLAYER, SERVE_AI, RALLY, POINT_OVER, MATCH_OVER }
const HUMAN: int = 0
const CPU: int = 1
var state: MatchState = MatchState.MENU
var practice: bool = false
var scores: Array[int] = [0, 0]
var server: int = HUMAN
var hitter: int = HUMAN
var service: bool = true
var own_bounce: bool = false
var received: bool = false
var net: bool = false
var callout: String = ""
var winner: int = -1

func start() -> void:
	scores = [0, 0]
	prepare()

func prepare() -> void:
	var total: int = scores[0] + scores[1]
	server = total % 2 if total >= 20 else (total / 2) % 2
	if practice:
		server = CPU
	state = MatchState.SERVE_PLAYER if server == HUMAN else MatchState.SERVE_AI
	hitter = server
	callout = ""
	winner = -1
	service = true
	_clear()

func _clear() -> void:
	own_bounce = false
	received = false
	net = false

func finish(side: int, reason: String) -> void:
	if state >= MatchState.POINT_OVER or state == MatchState.MENU:
		return
	callout = reason
	winner = side
	state = MatchState.POINT_OVER
	if side < 0 or practice:
		return
	scores[side] += 1
	if scores[side] >= 11 and scores[side] - scores[1-side] >= 2:
		state = MatchState.MATCH_OVER

func strike(side: int) -> void:
	if state != MatchState.RALLY:
		if side != server:
			finish(server, "FAULT")
			return
		state = MatchState.RALLY
	else:
		if side == hitter or not received:
			finish(1-side, "VOLLEY")
			return
		service = false
	hitter = side
	_clear()

func bounce(side: int) -> void:
	if received:
		finish(hitter, "DOUBLE BOUNCE")
	elif service and not own_bounce:
		if side != hitter or net:
			finish(1-hitter, "FAULT")
		else:
			own_bounce = true
	elif side == hitter:
		finish(1-hitter, "NET" if net else "OUT")
	elif service and net:
		finish(-1, "LET")
	else:
		received = true

func miss() -> void:
	if received:
		finish(hitter, "ACE" if service else "WINNER")
	else:
		finish(1-hitter, "NET" if net else "OUT")
