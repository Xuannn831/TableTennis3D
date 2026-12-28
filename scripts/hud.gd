extends Control

const LIME := Color("d4fe57")
const WHITE := Color("f3f8ff")
const SOFT := Color("a2b8cd")
const DARK := Color("0a141fee")
enum Action { NONE, SERVE, AUTO, COLOR, DEBUG }
var rally: int = 0
var best: int = 0
var automatic: bool = true
var orange: bool = false
var stats: bool = false
var waiting: bool = true
var readout: String = ""
var _hover: Action = Action.NONE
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

func _rect(action: Action) -> Rect2:
	match action:
		Action.AUTO:
			return Rect2(size.x - 411, 24, 167, 44)
		Action.COLOR:
			return Rect2(size.x - 235, 24, 101, 44)
		Action.DEBUG:
			return Rect2(size.x - 125, 24, 101, 44)
		Action.SERVE:
			return Rect2(size.x * 0.5 - 91, size.y - 103, 182, 50)
	return Rect2()

func action_at(pixel: Vector2) -> Action:
	if waiting and _rect(Action.SERVE).has_point(pixel):
		return Action.SERVE
	if _rect(Action.AUTO).has_point(pixel):
		return Action.AUTO
	if _rect(Action.DEBUG).has_point(pixel):
		return Action.DEBUG
	if _rect(Action.COLOR).has_point(pixel):
		return Action.COLOR
	return Action.NONE

func hover(pixel: Vector2) -> void:
	var hit: Action = action_at(pixel)
	if hit != _hover:
		_hover = hit
		queue_redraw()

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

func _key(at: Vector2, letter: String) -> void:
	_panel(Rect2(at, Vector2(22, 22)), Color("253341"), 5)
	_center(at + Vector2(11, 16), letter, 13, SOFT)

func _draw() -> void:
	_panel(Rect2(24, 24, 224, 54), DARK)
	for i in range(3):
		var x: float = 40.0 + i * 7
		draw_line(Vector2(x, 59), Vector2(x + 9, 42), LIME, 4, true)
	_text(Vector2(77, 56), "RALLY", 14, WHITE, true)
	_text(Vector2(132, 60), "%02d" % rally, 25, LIME, true)
	draw_line(Vector2(175, 38), Vector2(175, 64), Color("374654"), 1)
	_center(Vector2(211, 46), "BEST", 11, SOFT)
	_center(Vector2(211, 66), "%02d" % best, 17, WHITE)
	for action: Action in [Action.AUTO, Action.COLOR, Action.DEBUG]:
		_panel(_rect(action), Color("203343") if _hover == action else DARK)
	var a: Vector2 = _rect(Action.AUTO).position
	draw_circle(a + Vector2(17, 22), 4, LIME if automatic else SOFT)
	_text(a + Vector2(30, 27), "Auto return" if automatic else "Single feed", 15, WHITE, true)
	_key(a + Vector2(133, 11), "A")
	a = _rect(Action.COLOR).position
	draw_circle(a + Vector2(18, 22), 7, Color("ff922b") if orange else WHITE)
	_text(a + Vector2(32, 27), "Ball", 15)
	_key(a + Vector2(67, 11), "C")
	a = _rect(Action.DEBUG).position
	_text(a + Vector2(15, 27), "Stats", 15, LIME if stats else WHITE)
	_key(a + Vector2(66, 11), "H")
	if stats:
		_panel(Rect2(size.x - 292, 78, 268, 70), DARK)
		_text(Vector2(size.x - 276, 105), readout.get_slice("\n", 0), 16, WHITE, true)
		_text(Vector2(size.x - 276, 131), readout.get_slice("\n", 1), 15, LIME)
	if waiting:
		var serve: Rect2 = _rect(Action.SERVE)
		a = serve.position
		_panel(serve.grow(4), Color("08121bba"), 16)
		_panel(serve, Color("e5ff97") if _hover == Action.SERVE else LIME)
		draw_colored_polygon(PackedVector2Array([a + Vector2(22, 17), a + Vector2(22, 33), a + Vector2(35, 25)]), DARK)
		_text(a + Vector2(46, 32), "Serve", 20, DARK, true)
		_panel(Rect2(a + Vector2(113, 13), Vector2(54, 24)), Color("171f2625"), 5)
		_center(a + Vector2(140, 30), "SPACE", 12, DARK)
		var hint := Vector2(size.x * 0.5, size.y - 21)
		_panel(Rect2(hint - Vector2(77, 20), Vector2(154, 29)), Color("08121bcb"), 10)
		_center(hint, "Drag to swing", 15, WHITE)
