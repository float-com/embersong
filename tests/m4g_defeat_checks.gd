extends "res://tests/m2_suite.gd"
## Two real engine processes per case. The first one only drives the game's
## touch controls. The second must read the receipt after an actual shutdown.


func exercise() -> bool:
	for mode: String in ["zero","retained"]:
		var folder := temp.path_join(mode)
		var previous := OS.get_environment("RUN_CAPTURE_DIR")
		var existed := OS.has_environment("RUN_CAPTURE_DIR")
		OS.set_environment("RUN_CAPTURE_DIR",folder)
		if _boot(mode,false):
			var first := _data(folder.path_join("defeat.json"))
			if _check(first.get("checks",0)>=10 and first.get("clean",false),"all live settlement invariants "+mode):
				_read_bill(first,mode)
				if _boot(mode,true):
					var second := _data(folder.path_join("reopen/cold.json"))
					_check(second.get("checks",0)>=5 and second.get("clean",false) and second.get("pid",0)!=first.pid,
						"new process, no continue, no run backup "+mode)
					_check(second.get("runs",0)==1 and second.get("meta_hashes_unchanged",false) and
						second.get("settled_run","")==first.receipt.run_id and second.get("balance",-1)==first.receipt.bill.after,
						"cold retry kept both meta hashes, lifetime and balance "+mode)
		if existed: OS.set_environment("RUN_CAPTURE_DIR",previous)
		else: OS.unset_environment("RUN_CAPTURE_DIR")
		# Exactly the directories this isolated test created.
		for part: String in [folder.path_join("saves"),folder.path_join("reopen"),folder]:
			if not DirAccess.dir_exists_absolute(part): continue
			for name: String in DirAccess.get_files_at(part):
				DirAccess.remove_absolute(part.path_join(name))
			DirAccess.remove_absolute(part)
		_check(not DirAccess.dir_exists_absolute(folder),"cleaned isolated movie fixture "+mode)
	return true


func _boot(mode: String, cold: bool) -> bool:
	var args := PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),
		"--fixed-fps","60","--resolution","1600x720","--quit-after","6300",
		"res://tests/record_m4g.tscn","--","--seed=7728","--"+mode])
	if cold: args.append("--reopen")
	var log: Array = []
	var code := OS.execute(OS.get_executable_path(),args,log,true)
	var output := "\n".join(log)
	var complete := code==0 and "M4G_DEFEAT_RUN_COMPLETE success=true" in output
	for marker: String in ["ERROR","WARNING:","FATAL","leaked at exit","still in use at exit"]:
		if marker in output: complete = false
	if not complete: printerr(output)
	return _check(complete,"defeat child process "+mode+(" cold" if cold else " live"))


func _data(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return parsed if parsed is Dictionary else {}


func _read_bill(result: Dictionary, mode: String) -> void:
	var bill: Dictionary = result.receipt.bill
	_check(result.damage_events>0 and result.defeats==1 and result.hp_lost>=100 and not result.receipt.cleared,
		"enemy damage ended the run "+mode)
	if mode=="zero":
		_check(result.kills==0 and result.route=="title" and bill.total==0 and bill.retained==0 and bill.after==0,
			"zero kill, zero gain, return to title")
	else:
		_check(result.kills>0 and result.route=="hub" and result.start==30 and bill.retained>0 and
			bill.retained==floori((result.coins-30)/25.0) and bill.before==19,
			"nonzero retention excludes starting money, then returns to hall")
	_check(bill.after==bill.before+bill.total and bill.total==bill.subtotal+bill.retained and bill.boss==0,
		"defeat credits no boss rewards "+mode)
	print("M4G defeat %s damage=%d kills=%d coins=%d opening=%d retained=%d crystals %d->%d via %s"%[
		mode,result.damage_events,result.kills,result.coins,result.start,bill.retained,bill.before,bill.after,result.route])
