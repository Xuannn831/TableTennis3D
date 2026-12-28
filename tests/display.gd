extends SceneTree
const Game := preload("res://scripts/game.gd")
var g := Game.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(g)
	var errors: int = 0
	for phrase: String in Game.Hud.Chinese.UI.values():
		for i in range(phrase.length()):
			if not g.hud._font.has_char(phrase.unicode_at(i)):
				push_error("Missing glyph in "+phrase)
				errors += 1
	for button in range(2):
		var choice: Game.Hud.Action = g.hud.action_at(g.hud._display_button(button).get_center())
		if choice != (Game.Hud.Action.LANGUAGE if button == 0 else Game.Hud.Action.FULLSCREEN):
			errors += 1
	if Game.Hud.Chinese.translate("YOU   +1     DOUBLE BOUNCE") != "你 +1    二次落台":
		errors += 1
	print("Display failures ",errors)
	quit(int(errors>0))
