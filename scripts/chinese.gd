extends RefCounted

const UI := {
	"RALLY    /    TABLE TENNIS":"RALLY    /    乒乓球",
	"Easy":"简单","Medium":"中等","Hard":"困难","DIFFICULTY":"比赛难度",
	"First person":"第一人称","Singles    /    First to 11":"单打   /   11 分制",
	"Play":"开始比赛","Free practice":"自由训练","FREE PRACTICE":"自由训练",
	"Unmute":"开启声音","Mute":"静音","Paused":"已暂停","Pause  II":"暂停  II",
	"Relative sensitivity":"相对模式灵敏度","CONTROLS":"操作设置",
	"Mouse   /   Relative   [R]":"鼠标   /   相对移动   [R]",
	"Mouse   /   Absolute   [R]":"鼠标   /   绝对定位   [R]",
	"Guides   /   On   [G]":"辅助提示   /   开   [G]",
	"Guides   /   Off   [G]":"辅助提示   /   关   [G]",
	"View   /   Full body":"视角   /   全身","View   /   Arm only":"视角   /   仅手臂",
	"Render   /   Fast   [P]":"画质   /   流畅   [P]","Render   /   Full   [P]":"画质   /   清晰   [P]",
	"Wheel   /   Close or open blade":"滚轮   /   压拍或开拍",
	"Middle click   /   Reset angle":"按滚轮   /   复原拍面角度",
	"Move to swing. No click needed.":"移动鼠标挥拍，无需按键",
	"Assist  /  Off":"接球辅助  /  关","Assist  /  Light":"接球辅助  /  低",
	"Assist  /  Medium":"接球辅助  /  中","Assist  /  High":"接球辅助  /  高",
	"Resume":"继续游戏","Restart":"重新开始","Menu":"主菜单","Rematch":"再来一局",
	"You win":"你赢了","AI wins":"电脑获胜","YOU":"你","AI":"电脑",
	"Relative   /   Esc to pause":"相对移动   /   Esc 暂停",
	"Next ball":"准备下一球","Click to toss   /   Swipe up to serve":"点击抛球，球下落时向上挥拍",
	"Press Space for quick serve":"按空格键快速发球","Quick serve    ·    Space":"快速发球    ·    空格键",
	"Move the mouse to return":"移动鼠标接球","Drag through the falling ball":"球下落时，向上挥拍击球",
	"Move to hit   /   No click needed":"移动鼠标接球，无需按键","AI serving":"电脑发球",
	"Topspin":"上旋","Backspin":"下旋","Sidespin":"侧旋","Smash":"扣杀","Lob":"高吊球",
	"Block":"挡球","Flat":"平球","No spin":"无旋转","Corkscrew":"螺旋球",
	"Aim left":"瞄准左侧","Aim right":"瞄准右侧","Close blade":"压低拍面","Brush up":"向上摩擦",
	"ACE":"发球得分","DOUBLE BOUNCE":"二次落台","FAULT":"发球失误","LET":"擦网重发",
	"NET":"下网","OUT":"出界","VOLLEY":"拦截犯规","WINNER":"回球得分",
	"Fullscreen  F11":"全屏  F11","Windowed  F11":"退出全屏  F11"
}

static func translate(value: String) -> String:
	if UI.has(value):
		return str(UI[value])
	if value.ends_with(" hits") or value=="1 hit":
		return value.get_slice(" ",0)+" 拍"
	if value.begins_with("Blade    "):
		return value.replace("Blade","拍面").replace("Auto","自动").replace("Rel","相对").replace("Abs","绝对")
	if value.contains("   +1     "):
		return translate(value.get_slice("   +1     ",0))+" +1    "+translate(value.get_slice("   +1     ",1))
	if value.contains("    /    "):
		return translate(value.get_slice("    /    ",0))+"   /   "+translate(value.get_slice("    /    ",1))
	if value.ends_with("rpm") or value.ends_with("RPM"):
		var first: String = value.get_slice("     ",0)
		if UI.has(first):
			value = translate(first)+value.substr(first.length())
		return value.replace(" rpm"," 转/分").replace(" RPM"," 转/分")
	return value
