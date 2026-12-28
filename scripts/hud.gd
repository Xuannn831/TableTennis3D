extends Control

const LIME := Color("a9f87a")
const WHITE := Color("f3f8ff")
const SOFT := Color("a2b8cd")
const DARK := Color("0a141fee")
const Rules := preload("res://scripts/rules.gd")
const State := Rules.MatchState
const LEVELS: Array[String] = ["Easy","Medium","Hard"]
enum Action { NONE, PLAY, PAUSE, RESTART, MENU, COLOR, DEBUG, CONTROL, MUTE, QUICK_SERVE, MODE, GUIDES, BODY, PERFORMANCE, PRACTICE, LANGUAGE, FULLSCREEN }
const Chinese := preload("res://scripts/chinese.gd")
var chinese: bool = true
var rules: Rules
var level: int = 0
var muted: bool = false
var paused: bool = false
var orange: bool = false
var stats: bool = false
var tossed: bool = false
var quick_serve: bool = false
var sensitivity: float = 1.0
var assist: float = 0.72
var guides: bool = true
var relative: bool = false
var full_body: bool = true
var performance: bool = false
var angle: int = 0
var spin := Vector3.ZERO
var incoming: bool = false
var contact := Vector2.ZERO
var landing := Vector2.ZERO
var eta: float = 0.0
var rally_hits: int = 0
var shot: String = ""
var sliding: int = -1
var readout: String = ""
var _font: Font
var _bold: FontVariation
var _panels: Array[StyleBoxFlat] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_path: String = "res://fonts/RallySC.otf"
	if not FileAccess.file_exists(font_path):
		_font = load(font_path) as FontFile
	else:
		var raw := FontFile.new()
		raw.data = FileAccess.get_file_as_bytes(font_path)
		_font = raw
	var settings := ConfigFile.new()
	if settings.load("user://display.cfg") == OK:
		chinese = settings.get_value("ui","chinese",true) == true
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
	var label: String = Chinese.translate(value) if chinese else value
	var face: Font = _bold if bold else _font
	face.draw_string(get_canvas_item(),at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,_size(height),color)

func _size(height: int) -> int:
	return maxi(17,height+1) if chinese and height<=19 else height

func _center(at: Vector2, value: String, height: int, color: Color) -> void:
	var label: String = Chinese.translate(value) if chinese else value
	var width: float = _font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,_size(height)).x
	_text(at-Vector2(roundf(width*0.5),0),value,height,color)

func toggle_language() -> void:
	chinese = not chinese
	var settings := ConfigFile.new()
	settings.set_value("ui","chinese",chinese)
	settings.save("user://display.cfg")
	queue_redraw()

func _display_button(index: int) -> Rect2:
	return Rect2(_origin()+Vector2(index*172,397),Vector2(164,46))

func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]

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
		_button(_display_button(0),"English" if chinese else "简体中文")
		_button(_display_button(1),"Windowed  F11" if is_fullscreen() else "Fullscreen  F11")
		_panel(Rect2(o, Vector2(336,384)), DARK, 20)
		for i in range(3):
			var a: Vector2 = p + Vector2(4 + i * 8, 45)
			draw_line(a, a + Vector2(9,-18), LIME, 5, true)
		_text(p + Vector2(44,42), "RALLY    /    TABLE TENNIS", 14, SOFT, true)
		if paused:
			_button(Rect2(p+Vector2(177,61),Vector2(111,42)), "Unmute" if muted else "Mute")
			_text(p + Vector2(0,94), "Paused", 32, WHITE, true)
			_slider(p + Vector2(0,134), "Relative sensitivity", sensitivity, sensitivity - 0.5)
			_slider(p + Vector2(0,198), "Assist  /  "+_level(), assist, assist)
			var q: Vector2 = Vector2(32,o.y+24)
			_panel(Rect2(q,Vector2(310,373)),DARK,18)
			_text(q+Vector2(20,36),"CONTROLS",14,SOFT,true)
			_button(Rect2(q+Vector2(20,54),Vector2(270,42)), "Mouse   /   "+("Relative" if relative else "Absolute")+"   [R]")
			_button(Rect2(q+Vector2(20,106),Vector2(270,42)), "Guides   /   "+("On" if guides else "Off")+"   [G]")
			_button(Rect2(q+Vector2(20,158),Vector2(270,42)), "View   /   "+("Full body" if full_body else "Arm only"))
			_button(Rect2(q+Vector2(20,210),Vector2(270,42)), "Render   /   "+("Fast" if performance else "Full")+"   [P]")
			_text(q+Vector2(20,283),"Wheel   /   Close or open blade",16,WHITE)
			_text(q+Vector2(20,313),"Middle click   /   Reset angle",16,WHITE)
			_text(q+Vector2(20,345),"Move to swing. No click needed.",16,LIME)
			_button(Rect2(p + Vector2(0,254),Vector2(288,50)), "Resume", true)
			_button(Rect2(p + Vector2(0,316),Vector2(139,44)), "Restart")
			_button(Rect2(p + Vector2(149,316),Vector2(139,44)), "Menu")
		elif rules.state == State.MENU:
			_text(p + Vector2(0,106), "First person", 35, WHITE, true)
			_text(p + Vector2(0,139), "Singles    /    First to 11", 17, SOFT)
			_text(p + Vector2(0,194), "DIFFICULTY", 13, SOFT, true)
			for i in range(3):
				_button(Rect2(p + Vector2(i * 98,210), Vector2(92,46)), LEVELS[i], level == i)
			_button(Rect2(p + Vector2(0,280),Vector2(137,72)), "Play", true)
			_button(Rect2(p + Vector2(147,280),Vector2(141,72)), "Free practice")
		else:
			_text(p + Vector2(0,106), "You win" if rules.winner == 0 else "AI wins", 38, WHITE, true)
			_text(p + Vector2(0,181), "%d  –  %d" % rules.scores, 52, LIME, true)
			_text(p + Vector2(0,218), LEVELS[level] + "    /    " + rules.callout, 16, SOFT)
			_button(Rect2(p + Vector2(0,254),Vector2(288,50)), "Rematch", true)
			_button(Rect2(p + Vector2(0,316),Vector2(288,44)), "Menu")
		return
	if rules.practice:
		_panel(Rect2(24,24,290,50), DARK)
		_text(Vector2(41,55),"FREE PRACTICE",16,LIME,true)
		_text(Vector2(198,55),"1 hit" if rally_hits==1 else "%d hits" % rally_hits,18,WHITE)
	else:
		_panel(Rect2(24,24,364,60), DARK)
		draw_circle(Vector2(43 if rules.server == 0 else 179,54), 5, LIME)
		_text(Vector2(57,60),"YOU",16,Color("78caff"),true)
		_text(Vector2(111,64),str(rules.scores[0]),28,WHITE,true)
		_text(Vector2(192,60),"AI",16,Color("ff8486"),true)
		_text(Vector2(237,64),str(rules.scores[1]),28,WHITE,true)
		_text(Vector2(297,60),LEVELS[level],16,SOFT)
	if relative:
		_panel(Rect2(size.x-257,24,233,44),DARK)
		_center(Vector2(size.x-140,52),"Relative   /   Esc to pause",16,WHITE)
	else:
		_button(Rect2(size.x-257,24,108,44),"Unmute" if muted else "Mute")
		_button(Rect2(size.x-138,24,114,44),"Pause  II")
	if guides and incoming and rules.state == State.RALLY:
		_guide()
	if guides and not shot.is_empty():
		_panel(Rect2(24,size.y-113,304,40),DARK)
		_text(Vector2(40,size.y-87),shot,15,LIME)
	if angle != 0 or guides:
		_panel(Rect2(24,size.y-64,220,38), DARK)
		_text(Vector2(40,size.y-39),"Blade    %s    /    %s" % ["Auto" if angle == 0 else "%+d°"%angle,"Rel" if relative else "Abs"],15,WHITE)
	if stats:
		_panel(Rect2(24,95,260,72), DARK)
		_text(Vector2(40,123),readout.get_slice("\n",0),16)
		_text(Vector2(40,150),readout.get_slice("\n",1),15,LIME)
	var hint: String = "Next ball" if rules.practice and rules.state == State.POINT_OVER else rules.callout
	if rules.state == State.SERVE_PLAYER:
		if not tossed:
			_panel(Rect2(size.x-341, size.y-137, 311, 50), DARK)
			_center(Vector2(size.x-186, size.y-106), "Click to toss   /   Swipe up to serve", 16, WHITE)
			if relative:
				_panel(_serve_button(),DARK)
				_center(_serve_button().get_center()+Vector2(0,6),"Press Space for quick serve",17,LIME)
			else:
				_button(_serve_button(), "Quick serve    ·    Space", true)
			return
		hint = "Move the mouse to return" if quick_serve else "Drag through the falling ball"
	elif rules.state == State.RALLY and rules.service:
		hint = "Move the mouse to return"
	elif rules.state == State.SERVE_AI:
		hint = "Move to hit   /   No click needed" if rules.practice else "AI serving"
	elif rules.state == State.POINT_OVER and rules.winner >= 0 and not rules.practice:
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
	if paused or rules.state in [State.MENU,State.MATCH_OVER]:
		if _display_button(0).has_point(pixel):
			return Action.LANGUAGE
		if _display_button(1).has_point(pixel):
			return Action.FULLSCREEN
	var local: Vector2 = pixel - _origin() - Vector2(24,0)
	var inside: bool = local.x >= 0 and local.x <= 288
	if paused:
		var q: Vector2 = pixel-Vector2(32,_origin().y+24)
		if Rect2(20,54,270,42).has_point(q):
			return Action.MODE
		if Rect2(20,106,270,42).has_point(q):
			return Action.GUIDES
		if Rect2(20,158,270,42).has_point(q):
			return Action.BODY
		if Rect2(20,210,270,42).has_point(q):
			return Action.PERFORMANCE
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
		if Rect2(0,280,137,72).has_point(local):
			return Action.PLAY
		if Rect2(147,280,141,72).has_point(local):
			return Action.PRACTICE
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

func _level() -> String:
	if assist < 0.01:
		return "Off"
	if assist < 0.40:
		return "Light"
	return "Medium" if assist < 0.80 else "High"

func report_shot(v: Vector3, w: Vector3) -> void:
	var kind: String = "Block"
	if absf(w.y)>maxf(42,absf(w.x)):
		kind = "Sidespin"
	elif absf(w.x)>42:
		kind = "Topspin" if w.x*v.z>0 else "Backspin"
	if v.length()>10.0 and absf(w.x)<135:
		kind = "Smash"
	elif v.y>3.55 and absf(v.z)<3.7:
		kind = "Lob"
	shot = "%s     %.1f km/h     %d rpm" % [kind,v.length()*3.6,roundi(w.length()*60/TAU)]

func _guide() -> void:
	var color: Color = WHITE
	var label: String = "Flat"
	var tip: String = "Block"
	if absf(spin.y) > maxf(36,absf(spin.x)):
		label = "Sidespin"
		tip = "Aim left" if spin.y > 0 else "Aim right"
		color = Color("cdabff")
	elif absf(spin.x) > 35:
		label = "Topspin" if spin.x>0 else "Backspin"
		tip = "Close blade" if spin.x>0 else "Brush up"
		color = Color("ffab77") if spin.x>0 else Color("69edff")
	var q := Vector2(size.x-237,92)
	_panel(Rect2(q,Vector2(213,78)),DARK)
	_text(q+Vector2(16,30),label,19,color,true)
	_text(q+Vector2(16,58),tip,15,WHITE)
	_text(q+Vector2(110,57),"%d rpm"%roundi(spin.length()*60/TAU),15,SOFT)
	var axis := Vector2(signf(spin.y),0) if label=="Sidespin" else Vector2(0,signf(spin.x))
	var mid: Vector2 = q+Vector2(178,24)
	if label!="Flat":
		draw_line(mid-axis*10,mid+axis*10,color,2,true)
		for side: float in [-1.0,1.0]:
			draw_line(mid+axis*10,mid+axis*3+axis.orthogonal()*6*side,color,2,true)
	if landing != Vector2.ZERO:
		draw_set_transform(landing,0,Vector2(1,0.43))
		draw_arc(Vector2.ZERO,17,0,TAU,44,color,2.5,true)
		draw_set_transform(Vector2.ZERO)
	if contact != Vector2.ZERO and eta > -0.03:
		var r: float = 35.0 + clampf(eta*72.0,0.0,39.0)
		var mark: Color = LIME if eta<0.14 else WHITE
		mark.a = 0.85
		for i in range(4):
			draw_arc(contact,r,PI*0.5*i+0.45,PI*0.5*i+1.12,14,mark,2.5,true)
		draw_circle(contact,3.0,mark)
