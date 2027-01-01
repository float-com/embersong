extends "res://tests/record_m4e.gd"
## Input-only defeat and settlement, shared by run_tests and Movie Maker.
## A new RUN_CAPTURE_DIR per case is required. Use --retained for a returning
## player's furnace upgrades, then --reopen in a separate engine process.
const Expedition = preload("res://src/core/dungeon_run.gd")
var _wounds := 0
var _deaths := 0
var _lost := 0.0
var _kept := false
var _before := 0
var _checks := 0


func _revision() -> String:
	return "M4G_DEFEAT"


func _require(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok: _error(message)
	return ok


func _record_json(at: String, data: Dictionary) -> void:
	var file := FileAccess.open(artifact.path_join(at),FileAccess.WRITE)
	if file==null:
		_error("Cannot write "+at)
		return
	file.store_string(JSON.stringify(data,"\t",true,true))
	file.close()


func _hurt(_at: Vector2, amount: float, kind: StringName) -> void:
	if kind==&"hurt" and amount>0.0:
		_wounds += 1
		_lost += amount


func _clean_slot() -> bool:
	return not SaveManager.has_run(1) and not SaveManager.has_layer_files(1,SaveManager.RUN) and SaveManager.peek_run(1).is_empty()


func _route() -> void:
	_kept = "--retained" in OS.get_cmdline_user_args()
	if not _require(not SaveManager.has_layer_files(1,SaveManager.META) and _clean_slot(),"Expected a blank test slot"): return
	if _kept:
		# A valid meta fixture, written before entering the hall. Everything in
		# the dungeon (including HP, drops, kills and coins) comes from play.
		var fixture := SaveManager.default_meta()
		fixture.meta_upgrades.starting_coins = 30
		fixture.meta_upgrades.retained_coin_fraction = .40
		fixture.soul_crystals = 19
		if SaveManager.save_meta(1,fixture)!=OK:
			_error("Could not create the furnace fixture")
			return
		app.title.reload_slot(1)
	_before = int(SaveManager.peek_meta(1).get("soul_crystals",0))
	_stamp("Retained 40%, starting coins 30, previous balance 19" if _kept else "New slot zero-kill run")
	await _tick(93)
	_press(KEY_ENTER)
	await _tick(64)
	if not await _depart_from_hub(0,false): return
	var checkpoint := SaveManager.peek_run(1)
	if not _require(checkpoint.get("run_id","")==game.run.run_id and game.run.map.layout==4,"Missing initial live checkpoint"): return
	_record_json("departure.json",checkpoint)
	GameEvents.damage_number.connect(_hurt)
	GameEvents.player_defeated.connect(func(): _deaths+=1)
	_allow_defeat = true
	if _kept:
		await _triple()
		if bad: return
		# Fight through the first encounter and walk over real dropped coins.
		_act(&"skill")
		for n: int in 1240:
			if game.ended or bad: break
			if game.run.kills>=3 and hero.state.coins>=game.run.starting_coins_granted+30: break
			_drive(1.0)
			if n%9==0: _act(&"attack")
			if n%103==3 and hero.state.gadget_cds[0]<=0: _act(&"gadget_1")
			if n%101==19 and hero.state.gadget_cds[1]<=0: _act(&"gadget_2")
			if n%41==17 and hero.state.flasks_remaining>0 and hero.state.hp<53: _act(&"use_flask")
			if n%47==7 and hero.state.energy>=100: _act(&"ultimate")
			await _tick()
		_stamp("Combat kills=%d coins=%d crystals=%d"%[game.run.kills,hero.state.coins,hero.state.crystals])
	if bad: return
	# Approach the next living melee group, allow the enemies to finish.
	var destination := hero.position.x+280.0 if _kept else 464.0
	_stamp("No more attacks. Walk into enemy range.")
	var before_approach := _wounds
	for n: int in 2400:
		if game.ended or bad: break
		_drive(1.0 if _wounds==before_approach and hero.position.x<destination else 0.0)
		await _tick()
	_drive(0)
	if bad: return
	await _tick(15)
	if not _require(game.ended and not game.cleared and hero.state.hp<=0 and _deaths==1 and _wounds>0 and _lost>0,
			"No genuine fatal enemy damage"): return
	if not _require(game.last_save==OK and game.menu.visible and game.menu.settlement.visible and not game.menu.settlement.warm,
			"Defeat did not reach the real result menu"): return
	var trip := game.run
	var paid := SaveManager.last_settlement_result
	var bill: Dictionary = paid.get("bill",{})
	var meta := SaveManager.peek_meta(1)
	var start := trip.starting_coins_granted
	var balance := trip.state.coins
	var eligible := maxi(0,balance-start)
	# Compute independently of the production settlement calculator.
	var kept := floori(eligible*.40/10.0) if _kept else 0
	var total := trip.state.crystals+kept
	if not _require((trip.kills>0 and start==30 and kept>0 and trip.state.crystals>0 and _before==19) if _kept
			else (trip.kills==0 and start==0 and total==0 and _before==0),"Wrong defeat scenario"): return
	if not _require(paid.get("run_id","")==trip.run_id and not paid.cleared and not paid.boss_defeated and
			meta.settled_run==trip.run_id and bill.retained==kept and bill.subtotal==trip.state.crystals and
			bill.total==total and bill.boss==0 and bill.heat_bonus==0 and bill.before==_before and bill.after==_before+total and
			meta.soul_crystals==bill.after,"Incorrect bill or permanent balance"): return
	if not _require(_clean_slot() and meta.lifetime_stats.runs==1 and meta.lifetime_stats.kills==trip.kills and
			meta.lifetime_stats.clears==0 and meta.boss_kills==0,"Residual save or wrong lifetime statistics"): return
	var text := game.menu.settlement.measured_labels()
	var empty := text.any(func(l: Dictionary)->bool: return l.value=="此行轻装探路 · 尚未斩敌")
	if not _require(empty!=_kept and not text.any(func(l: Dictionary)->bool: return l.value=="×0"),"Incorrect kill cards"): return
	var outcome := {"retained_case":_kept,"pid":OS.get_process_id(),"damage_events":_wounds,"hp_lost":_lost,
		"defeats":_deaths,"kills":trip.kills,"coins":balance,"start":start,"eligible":eligible,
		"fraction":trip.retained_fraction,"receipt":paid,"route":"hub" if _kept else "title"}
	_stamp("Defeat / HP 0 / wounds=%d / kills=%d / coins=%d / retained=%d / %d -> %d"%[
		_wounds,trip.kills,balance,kept,_before,meta.soul_crystals])
	await _tick(232)
	_press(KEY_1 if _kept else KEY_2)
	await _tick(108)
	if not _require((is_instance_valid(app.hub) if _kept else (app.title.visible and not app.title.can_continue()))
			and not is_instance_valid(app.dungeon),"Return destination mismatch"): return
	var reopened := SaveManager.peek_meta(1)
	if not _require(_clean_slot() and reopened.soul_crystals==bill.after and reopened.lifetime_stats.runs==1,
			"Return credited another award or left an active slot"): return
	outcome["checks"] = _checks
	outcome["clean"] = true
	_record_json("defeat.json",outcome)
	_stamp("Confirmed "+outcome.route+" and deleted checkpoint pair")
	goal_met = not bad


func _inspect_after_restart() -> void:
	await _tick(60)
	var root_path := artifact.get_base_dir()
	var prior: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path.path_join("defeat.json")))
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path.path_join("departure.json")))
	var meta := SaveManager.peek_meta(1)
	var paid: Dictionary = prior.receipt
	if not _require(OS.get_process_id()!=int(prior.pid) and app.title.visible and not app.title.can_continue() and _clean_slot(),
			"Cold title offers a stale checkpoint"): return
	if not _require(meta.settled_run==paid.run_id and meta.soul_crystals==paid.bill.after and
			meta.lifetime_stats.runs==1 and meta.lifetime_stats.kills==prior.kills and meta.lifetime_stats.clears==0,
			"Cold balance or lifetime counters changed"): return
	var same := Expedition.new()
	if not _require(same.restore(original) and same.run_id==paid.run_id,"Original departure fixture could not be read"): return
	var path := temp.path_join("slot_1_meta.json")
	var hashes := [FileAccess.get_sha256(path),FileAccess.get_sha256(path+".bak")]
	# Retry the same real run id after process exit, with no checkpoint on disk.
	if not _require(SaveManager.settle(1,same,false)==OK and SaveManager.last_settlement_result==paid and
			hashes==[FileAccess.get_sha256(path),FileAccess.get_sha256(path+".bak")] and _clean_slot(),
			"Repeated receipt changed disk"): return
	_stamp("Cold title: no continue, original receipt, retry left both meta files identical")
	_press(KEY_ENTER)
	await _tick(86)
	var current := SaveManager.peek_meta(1)
	if not _require(is_instance_valid(app.hub) and current.soul_crystals==paid.bill.after and
			current.lifetime_stats.runs==1 and _clean_slot(),"Cold hub credited twice"): return
	_record_json("cold.json",{"pid":OS.get_process_id(),"checks":_checks,"clean":true,"balance":current.soul_crystals,
		"meta_hashes_unchanged":true,"meta_hashes":hashes,"settled_run":current.settled_run,"runs":current.lifetime_stats.runs})
	_stamp("Cold hub / one run / settled balance %s"%current.soul_crystals)
	goal_met = not bad
