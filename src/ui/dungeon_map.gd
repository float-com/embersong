extends RefCounted

const Vault = preload("res://src/art/vault_art.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Type = preload("res://src/ui/ui_type.gd")
const SUN := Color("#ffd88d")
const JADE := Color("#8ee6d5")
const MIST := Color("#91a3b8")
const THREAT := Color("#ff7c71")

# Seven-pixel stamps stay legible at 1x on the compass and 3x in the atlas.
const STAMPS: Dictionary = {
	Gen.BAMBOO_HALL: [65,127,18,127,18,18,51],
	Gen.PAGODA_TOWER: [8,28,62,8,62,28,127],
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


static func room_size(room: Gen.Room, pitch: Vector2, large: bool) -> Vector2:
	if room.layout == Gen.SEAMLESS_V4:
		var fit := pitch - (Vector2(16,26) if large else Vector2(6,4))
		return (fit * Vector2(room.width/2880.0,room.height/600.0)).round().max(Vector2(7,6))
	var scaled := Vector2(float(room.width)/640.0,float(room.height)/288.0)
	var base: Vector2 = Vector2(minf(44,pitch.x*0.41),minf(25,(pitch.y-24)*0.44)) if large else Vector2(pitch.x*0.40,pitch.y*0.39)
	var max_size := Vector2(pitch.x-4,pitch.y-(21 if large else 3))
	return (base*scaled).round().max(Vector2(16,15) if large else Vector2(7,6)).min(max_size)


static func progress_point(box: Rect2, room: Gen.Room, world_x: float) -> Vector2:
	return Vector2(box.position.x + box.size.x * clampf(world_x / float(room.width),0.0,1.0),box.end.y).round()


static func paint(canvas: CanvasItem, run: Run, rect: Rect2, large: bool, live_clear: int = -1, live_x: float = INF) -> void:
	var open: Array[String] = revealed(run)
	var lo: Vector2i = run.room().cell
	var hi: Vector2i = lo
	for id: String in open:
		var grid: Vector2i = run.map.rooms[id].cell
		lo = lo.min(grid)
		hi = hi.max(grid)
	var pitch: Vector2 = Vector2(122,95) if large else Vector2(31,24)
	if run.map.layout == Gen.SEAMLESS_V4:
		pitch = Vector2(193,100) if large else Vector2(43,22)
	var space := Vector2(hi - lo)
	var padding := Vector2(106,82) if large else Vector2(26,24)
	if run.map.layout == Gen.SEAMLESS_V4:
		pitch = pitch.min((rect.size-Vector2(6,8))/(space+Vector2.ONE))
	else:
		pitch = pitch.min((rect.size-padding)/space.max(Vector2.ONE))
	var offset: Vector2 = rect.get_center()-Vector2(hi+lo)*pitch*0.5
	for id: String in run.visits:
		var room: Gen.Room = run.map.rooms[id]
		var at: Vector2 = (offset+Vector2(room.cell)*pitch).round()
		for dest: String in room.gates:
			if not open.has(dest):
				continue
			var end: Vector2 = (offset+Vector2(run.map.rooms[dest].cell)*pitch).round()
			if run.visits.has(dest):
				canvas.draw_line(at,end,Color("#82acaa"),2 if large else 1)
			else:
				canvas.draw_dashed_line(at,end,Color("#928582"),2 if large else 1,7 if large else 3)
	for id: String in open:
		var room: Gen.Room = run.map.rooms[id]
		var p: Vector2 = (offset+Vector2(room.cell)*pitch).round()
		var known: bool = run.visits.has(id)
		var active: bool = id == run.current
		var color: Color = SUN if active else (tint(room.kind) if known else MIST)
		var size := room_size(room,pitch,large)
		var box := Rect2((p-size*0.5).round(),size)
		canvas.draw_rect(box,Color("#693429") if active else (Color("#122d35") if known else Color("#151829")))
		canvas.draw_rect(box,color,false,2 if large else 1)
		if active:
			canvas.draw_rect(box.grow(3 if large else 1.5),Color(SUN,0.63),false,1)
		if known and room.is_wing():
			for edge: int in room.acts.slice(1):
				var notch := progress_point(box,room,edge)
				canvas.draw_line(notch,notch-Vector2(0,size.y),Color(color,0.25),1.0)
			if active:
				var marker := progress_point(box,room,live_x if is_finite(live_x) else run.position.x)
				canvas.draw_line(Vector2(box.position.x,marker.y),marker,JADE,3 if large else 1)
				canvas.draw_circle(marker,6 if large else 3,Color("#1c1b29"))
				canvas.draw_circle(marker,4 if large else 2,Color("#fffbe0"))
		if size.x >= 10 and size.y >= 9:
			var scale: int = maxi(1,mini(3,floori((minf(size.x,size.y)-3)/7.0)))
			_stamp(canvas,p,STAMPS[room.kind if known else "?"],scale,color)
		if known and not room.spawns.is_empty():
			var clear: bool = live_clear == 1 if active and live_clear >= 0 else run.cleared(id)
			var marker := box.position+Vector2(box.size.x,0)
			if large:
				canvas.draw_circle(marker,8,Color("#0d1323"))
				if clear:
					canvas.draw_polyline(PackedVector2Array([marker+Vector2(-4,0),marker+Vector2(-1,3),marker+Vector2(5,-4)]),JADE,2,true)
				else:
					canvas.draw_circle(marker,4,THREAT,true,-1,true)
			else:
				canvas.draw_rect(Rect2(marker-Vector2(2,1),Vector2(3,3)),JADE if clear else THREAT)
		if room.kind == Gen.BOSS_GATE and room.is_expanded():
			for n: int in 2:
				var center := p+Vector2((2*n-1)*(14 if large else 3),-size.y*0.5-(15 if large else 5))
				var unlocked: bool = run.speed_open() if n==0 else run.chain_open()
				if large:
					canvas.draw_texture_rect(Vault.icon(n==1),Rect2(center-Vector2(12,12),Vector2(24,24)),false,Color.WHITE if unlocked else Color("#ad917d"))
				else:
					canvas.draw_rect(Rect2(center,Vector2(3,4)),SUN if unlocked else Color("#be8050"))
		if large and known:
			var label: String = Gen.NAMES[room.kind]
			var face: Font = Type.font()
			var pixels: int = mini(16,floori((pitch.x-7)/label.length()))
			var width: float = face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
			var at := Vector2(p.x-width*0.5,box.end.y+17)
			canvas.draw_rect(Rect2(at-Vector2(4,16),Vector2(width+8,20)),Color("#151725"))
			canvas.draw_string(face,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)


static func _stamp(canvas: CanvasItem, p: Vector2, stamp: Array, scale: int, color: Color) -> void:
	for row: int in 7:
		for x: int in 7:
			if int(stamp[row]) & (1 << (6-x)):
				canvas.draw_rect(Rect2(p+Vector2((x-3)*scale,(row-3)*scale)-Vector2.ONE*(scale/2),Vector2.ONE*scale),color)
