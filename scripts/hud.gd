extends Control

const LIME := Color("d4fe57")
const WHITE := Color("f3f8ff")
const SOFT := Color("a2b8cd")
const DARK := Color("0a141fee")
const Rules := preload("res://scripts/rules.gd")
const State := Rules.MatchState
const LEVELS: Array[String] = ["Easy","Medium","Hard"]
enum Action { NONE, PLAY, PAUSE, RESTART, MENU, COLOR, DEBUG, CONTROL, MUTE, QUICK_SERVE }
var rules: Rules
var level: int = 1
var muted: bool = false
var paused: bool = false
var orange: bool = false
var stats: bool = false
var tossed: bool = false
var quick_serve: bool = false
var sensitivity: float = 1.0
var assist: float = 0.32
var sliding: int = -1
var readout: String = ""
var _font: Font
var _bold: FontVariation
var _panels: Array[StyleBoxFlat] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.72

func _panel(rect: Rect2, color: Color, radius: int = 12) -> void:
	for cached in _panels:
		if cached.bg_color == color and cached.corner_radius_top_left == radius:
			draw_style_box(cached, rect)
			return
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = Color(1, 1, 1, 0.09)
	_panels.append(style)
	draw_style_box(style, rect)

func _text(at: Vector2, value: String, height: int, color: Color = WHITE, bold: bool = false) -> void:
	draw_string(_bold if bold else _font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func _center(at: Vector2, value: String, height: int, color: Color) -> void:
	var width: float = _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	_text(at - Vector2(roundf(width * 0.5), 0), value, height, color)

func _origin() -> Vector2:
	return Vector2(size.x - 382, roundf(size.y * 0.5 - 192))

func _serve_button() -> Rect2:
	return Rect2(size.x - 341, size.y - 81, 311, 51)

func _button(rect: Rect2, caption: String, selected: bool = false) -> void:
	_panel(rect, LIME if selected else Color("213347"), 9)
	_center(rect.get_center() + Vector2(0,6), caption, 17, DARK if selected else WHITE)

func _slider(p: Vector2, title: String, value: float, portion: float) -> void:
	_text(p, title, 15)
	_text(p + Vector2(251,0), "%.2f" % value, 15, LIME)
	var a: Vector2 = p + Vector2(0,18)
	draw_line(a, a + Vector2(288,0), Color("445567"), 5)
	draw_line(a, a + Vector2(288 * portion,0), LIME, 5)
	draw_circle(a + Vector2(288 * portion,0), 8, WHITE)

func _draw() -> void:
	var o: Vector2 = _origin()
	var p: Vector2 = o + Vector2(24,0)
	if paused or rules.state == State.MENU or rules.state == State.MATCH_OVER:
		_panel(Rect2(o, Vector2(336,384)), DARK, 20)
		for i in range(3):
			var a: Vector2 = p + Vector2(4 + i * 8, 45)
			draw_line(a, a + Vector2(9,-18), LIME, 5, true)
		_text(p + Vector2(44,42), "RALLY    /    TABLE TENNIS", 14, SOFT, true)
		if paused:
			_button(Rect2(p+Vector2(177,61),Vector2(111,42)), "Unmute" if muted else "Mute")
			_text(p + Vector2(0,94), "Paused", 32, WHITE, true)
			_slider(p + Vector2(0,134), "Mouse sensitivity", sensitivity, sensitivity - 0.5)
			_slider(p + Vector2(0,198), "Aim assist", assist, assist)
			_button(Rect2(p + Vector2(0,254),Vector2(288,50)), "Resume", true)
			_button(Rect2(p + Vector2(0,316),Vector2(139,44)), "Restart")
			_button(Rect2(p + Vector2(149,316),Vector2(139,44)), "Menu")
		elif rules.state == State.MENU:
			_text(p + Vector2(0,106), "Singles", 40, WHITE, true)
			_text(p + Vector2(0,139), "First to 11   /   Win by 2", 17, SOFT)
			_text(p + Vector2(0,194), "DIFFICULTY", 13, SOFT, true)
			for i in range(3):
				_button(Rect2(p + Vector2(i * 98,210), Vector2(92,46)), LEVELS[i], level == i)
			_button(Rect2(p + Vector2(0,294),Vector2(288,60)), "Play", true)
		else:
			_text(p + Vector2(0,106), "You win" if rules.winner == 0 else "AI wins", 38, WHITE, true)
			_text(p + Vector2(0,181), "%d  –  %d" % rules.scores, 52, LIME, true)
			_text(p + Vector2(0,218), LEVELS[level] + "    /    " + rules.callout, 16, SOFT)
			_button(Rect2(p + Vector2(0,254),Vector2(288,50)), "Rematch", true)
			_button(Rect2(p + Vector2(0,316),Vector2(288,44)), "Menu")
		return
	_panel(Rect2(24,24,364,60), DARK)
	draw_circle(Vector2(43 if rules.server == 0 else 179,54), 5, LIME)
	_text(Vector2(57,60),"YOU",16,Color("78caff"),true)
	_text(Vector2(111,64),str(rules.scores[0]),28,WHITE,true)
	_text(Vector2(192,60),"AI",16,Color("ff8486"),true)
	_text(Vector2(224,64),str(rules.scores[1]),28,WHITE,true)
	_text(Vector2(289,60),LEVELS[level],16,SOFT)
	_button(Rect2(size.x-257,24,108,44),"Unmute" if muted else "Mute")
	_button(Rect2(size.x-138,24,114,44),"Pause  II")
	if stats:
		_panel(Rect2(24,95,260,72), DARK)
		_text(Vector2(40,123),readout.get_slice("\n",0),16)
		_text(Vector2(40,150),readout.get_slice("\n",1),15,LIME)
	var hint: String = rules.callout
	if rules.state == State.SERVE_PLAYER:
		if not tossed:
			_panel(Rect2(size.x-341, size.y-137, 311, 50), DARK)
			_center(Vector2(size.x-186, size.y-106), "Tap the court to toss manually", 16, WHITE)
			_button(_serve_button(), "Quick serve    ·    Space", true)
			return
		hint = "Hold and drag to return" if quick_serve else "Drag through the falling ball"
	elif rules.state == State.RALLY and rules.service:
		hint = "Hold and drag to return"
	elif rules.state == State.SERVE_AI:
		hint = "AI serving"
	elif rules.state == State.POINT_OVER and rules.winner >= 0:
		hint = ("YOU   +1     " if rules.winner == 0 else "AI   +1     ") + hint
	if not hint.is_empty():
		_panel(Rect2(size.x-341,size.y-81,311,51), DARK)
		_center(Vector2(size.x-186,size.y-49),hint,17,LIME)

func slide(pixel: Vector2) -> void:
	if sliding < 0:
		return
	var value: float = clampf((pixel.x - _origin().x - 24) / 288.0,0,1)
	if sliding == 0:
		sensitivity = value + 0.5
	else:
		assist = value
	queue_redraw()

func action_at(pixel: Vector2) -> Action:
	var local: Vector2 = pixel - _origin() - Vector2(24,0)
	var inside: bool = local.x >= 0 and local.x <= 288
	if paused:
		if Rect2(177,61,111,42).has_point(local):
			return Action.MUTE
		if inside and absf(local.y-184) <= 58:
			sliding = 0 if local.y < 184 else 1
			slide(pixel)
		if inside and local.y >= 254 and local.y <= 304:
			return Action.PAUSE
		if inside and local.y >= 316 and local.y <= 360:
			return Action.RESTART if local.x < 144 else Action.MENU
		return Action.CONTROL
	if rules.state == State.MENU:
		if inside and local.y >= 210 and local.y <= 256:
			level = floori(local.x / 98.0)
			queue_redraw()
		if inside and local.y >= 294 and local.y <= 354:
			return Action.PLAY
		return Action.CONTROL
	if rules.state == State.MATCH_OVER:
		if inside and local.y >= 254 and local.y <= 304:
			return Action.RESTART
		if inside and local.y >= 316 and local.y <= 360:
			return Action.MENU
		return Action.CONTROL
	if Rect2(size.x-257,24,108,44).has_point(pixel):
		return Action.MUTE
	if Rect2(size.x-138,24,114,44).has_point(pixel):
		return Action.PAUSE
	if rules.state == State.SERVE_PLAYER and not tossed and _serve_button().has_point(pixel):
		return Action.QUICK_SERVE
	return Action.NONE
