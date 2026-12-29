extends RefCounted

const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Type = preload("res://src/ui/ui_type.gd")
const SUN := Color("#ffd88d")
const JADE := Color("#8ee6d5")
const MIST := Color("#91a3b8")
const THREAT := Color("#ff7c71")

# Seven-pixel stamps stay legible at 1x on the compass and 3x in the atlas.
const STAMPS: Dictionary = {
	Gen.START: [8,28,62,127,34,42,42],
	Gen.BAMBOO: [17,18,52,8,22,41,65],
	Gen.SHAFT: [8,28,42,8,28,42,8],
	Gen.AMBUSH: [28,34,34,127,119,119,127],
	Gen.ALTAR: [8,28,54,99,54,28,8],
	Gen.SHOP: [62,62,127,85,34,42,62],
	Gen.BOSS_GATE: [65,127,34,127,34,34,34],
	Gen.CURSED_CHEST: [62,127,73,73,119,62,42],
	Gen.ELITE: [65,99,62,85,62,28,8],
	Gen.SECRET: [8,28,62,107,62,28,8],
	"?": [28,34,2,12,8,0,8]
}


static func tint(kind: String) -> Color:
	if kind in [Gen.ELITE,Gen.AMBUSH,Gen.CURSED_CHEST]:
		return THREAT
	if kind in [Gen.SHOP,Gen.ALTAR,Gen.BOSS_GATE]:
		return SUN
	return JADE


static func revealed(run: Run) -> Array[String]:
	var result: Array[String] = run.visits.keys()
	for id: String in run.visits:
		var room: Gen.Room = run.map.rooms[id]
		for dest: String in room.gates:
			if dest == room.hidden_exit and not run.visits[id].broken():
				continue
			if not result.has(dest):
				result.append(dest)
	return result


static func paint(canvas: CanvasItem, run: Run, rect: Rect2, large: bool) -> void:
	var open: Array[String] = revealed(run)
	var lo: Vector2i = run.room().cell
	var hi: Vector2i = lo
	for id: String in open:
		var grid: Vector2i = run.map.rooms[id].cell
		lo = lo.min(grid)
		hi = hi.max(grid)
	var pitch: Vector2 = Vector2(122,100) if large else Vector2(26,22)
	var space := Vector2(hi - lo)
	pitch = pitch.min((rect.size - (Vector2(92,68) if large else Vector2(26,22))) / space.max(Vector2.ONE))
	var offset: Vector2 = rect.get_center() - Vector2(hi+lo) * pitch * 0.5
	for id: String in run.visits:
		var room: Gen.Room = run.map.rooms[id]
		var at: Vector2 = (offset + Vector2(room.cell) * pitch).round()
		for dest: String in room.gates:
			if not open.has(dest):
				continue
			var end: Vector2 = (offset + Vector2(run.map.rooms[dest].cell) * pitch).round()
			if run.visits.has(dest):
				canvas.draw_line(at, end, Color("#9fcab6"), 3 if large else 2)
			else:
				canvas.draw_dashed_line(at, end, Color("#928582"), 2 if large else 1, 7 if large else 3)
	for id: String in open:
		var room: Gen.Room = run.map.rooms[id]
		var point: Vector2 = (offset + Vector2(room.cell) * pitch).round()
		var known: bool = run.visits.has(id)
		var active: bool = id == run.current
		var color: Color = SUN if active else (tint(room.kind) if known else MIST)
		var side: int = 40 if large else 15
		var box := Rect2(point - Vector2.ONE * floori(side * 0.5), Vector2.ONE * side)
		canvas.draw_rect(box, Color("#693429") if active else Color("#0d1628"))
		canvas.draw_rect(box, color, false, 2 if large else 1)
		if active:
			canvas.draw_rect(box.grow(3 if large else 2), Color(SUN,0.61), false,1)
		var stamp: Array = STAMPS[room.kind if known else "?"]
		var scale: int = 3 if large else 1
		for row: int in 7:
			for x: int in 7:
				if int(stamp[row]) & (1 << (6-x)):
					canvas.draw_rect(Rect2(point+Vector2((x-3)*scale,(row-3)*scale)-Vector2.ONE*(scale/2),Vector2.ONE*scale), color)
		if large and known:
			var name: String = Gen.NAMES[room.kind]
			var face: Font = Type.font()
			var width: float = face.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			var text_at: Vector2 = point + Vector2(-width*0.5,42)
			canvas.draw_rect(Rect2(text_at-Vector2(4,17),Vector2(width+8,22)),Color("#151725"))
			canvas.draw_string(face,text_at,name,HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)
