extends RefCounted
## One set of design coordinates for drawing, touch targets and bounds checks.
## Scale only after reflow. All baselines share the same safe-area origin.
const HEIGHT := 660.0
var frame: Rect2
var unit := 1.0
var width: float
var spine: float
var x: float
var w: float
var stats: Array[Rect2] = []
var roster: Dictionary[int, Rect2] = {}
var rows := 0
var bill: Rect2
var chips: Array[Rect2] = []
var honors: Rect2
var buttons: Array[Rect2] = []
var portrait: Rect2
var seal: Rect2
var hero_title: Rect2
var quote: Rect2


func _init(safe: Rect2, kills: Array, two_actions: bool) -> void:
	unit = minf(1.0,minf((safe.size.y-30.0)/HEIGHT,(safe.size.x-32.0)/812.0))
	unit = maxf(.01,unit)
	width = floorf(minf(1232.0,(safe.size.x-32.0)/unit))
	frame.size = Vector2(width,HEIGHT)*unit
	frame.position = (safe.get_center()-frame.size*.5).round()
	spine = floorf(width*.306)
	x = spine + 21
	w = width-x-30
	var d := minf(spine-65,256)
	portrait = Rect2((spine-d)*.5+3,241.0-d*.5,d,d)
	var stamp := clampf(d*.42,82,111)
	seal = Rect2(portrait.end - Vector2(.79,.68)*stamp, Vector2.ONE*stamp)
	hero_title = Rect2(31,404,spine-56,47)
	quote = Rect2(29,488,spine-51,92)
	for i: int in 5:
		var sw := (w-32)/5.0
		stats.append(Rect2(x+i*(sw+8),38,sw,84))
	var ids: Array[int] = []
	for i: int in kills.size():
		if kills[i]>0: ids.append(i)
	rows = 0 if ids.is_empty() else (1 if ids.size()<=6 else 2)
	if rows > 0:
		var cols := ceili(float(ids.size())/rows)
		var card_width := minf(157.0,(w-(cols-1)*7.0)/cols)
		for n: int in ids.size():
			var row := n/cols
			var cells := mini(cols,ids.size()-row*cols)
			var offset := (w-cells*card_width-(cells-1)*7.0)*.5
			var left := x+offset+(n%cols)*(card_width+7)
			roster[ids[n]] = Rect2(left,171+row*79,card_width,73 if rows==2 else 152)
	bill = Rect2(x,339,w,130)
	var across := 3 if w<670 else 6
	var inset := 14
	var cw := (w-inset*2-(across-1)*6)/across
	for i: int in 6:
		chips.append(Rect2(x+inset+(cw+6)*(i%across),bill.position.y+(60+(i/across)*31 if across==3 else 76),
			cw,26 if across==3 else 33))
	honors = Rect2(x,481,w,62)
	if two_actions:
		var primary := floorf(w*.61)
		buttons.append(Rect2(x+1,563,primary,65))
		buttons.append(Rect2(x+primary+17,563,w-primary-18,65))
	else:
		buttons.append(Rect2(x+floorf(w*.17),563,floorf(w*.66),65))


func world(box: Rect2) -> Rect2:
	return Rect2(frame.position+box.position*unit,box.size*unit)
