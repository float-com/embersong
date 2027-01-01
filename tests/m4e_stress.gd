extends SceneTree
## Checks real floor intervals, sealed and open crypt paths and return routes.
## Use a separate process so the old 100k sweep still targets layout 3.
const Gen = preload("res://src/core/dungeon_generator.gd")
const SAMPLE := 4096


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x48454e4755
	var g := Gen.new()
	var distinct := {}
	var widths := {}
	var states := 0
	var count_min := 10000
	var count_max := 0
	var creatures := {}
	var starting := Time.get_ticks_msec()
	while distinct.size() < SAMPLE:
		var value := int(rng.randi()) - 2147483648
		if value in distinct:
			continue
		distinct[value] = true
		g.generate(value)
		if g.layout != Gen.SEAMLESS_V4 or not g.valid():
			printerr("Layout 4 validation failed, seed ",value," ",g.last_error)
			quit(1)
			return
		var count := 0
		var roster := {}
		for r: Gen.Room in g.rooms.values():
			if r.is_wing():
				widths[r.width] = true
			states += 1 + r.slabs.size() + int(r.slabs.size()>1)
			for p: Vector3i in r.spawns:
				roster[p.z] = true
				creatures[p.z] = int(creatures.get(p.z,0))+1
				count += 1
		if roster.size()!=Gen.MONSTERS.size() or count<50:
			printerr("Missing ecology, seed ",value)
			quit(1)
			return
		count_min = mini(count_min,count)
		count_max = maxi(count_max,count)
		if distinct.size()%512 == 0:
			print("layout=4 seeds=%d states=%d elapsed=%dms"%[distinct.size(),states,Time.get_ticks_msec()-starting])
	var spans := widths.keys()
	spans.sort()
	print("M4E double-jump routes + sealed/open crypts + return paths passed. seeds=%d states=%d widths=%s population=%d..%d roster=%s"%[distinct.size(),states,spans,count_min,count_max,creatures])
	quit(0 if spans.size()>=16 else 1)
