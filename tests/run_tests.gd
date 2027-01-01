extends SceneTree

const SaveService = preload("res://src/autoload/save_manager.gd")
const CoreChecks = preload("res://tests/core_checks.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saves: SaveService = root.get_node("SaveManager") as SaveService
	var core: Dictionary = CoreChecks.new().run(saves)
	var suite: Script = load("res://tests/scene_checks.gd") as Script
	if suite == null or not suite.can_instantiate():
		push_error("Scene integration tests could not load.")
		quit(1)
		return
	var integration: Node = suite.new() as Node
	root.add_child(integration)
	var gameplay: Dictionary = await integration.call(&"run", saves)
	root.remove_child(integration)
	integration.free()
	var failures: Array = core["failures"] + gameplay["failures"]
	var total: int = int(core["assertions"]) + int(gameplay["assertions"])
	for failure: String in failures:
		printerr("FAIL " + failure)
	print("Embersong M1.6: %d/%d assertions passed (%d core/save, %d M1 scene/input/art, %d M1.5, %d M1.6)." % [
		total - failures.size(), total, core["assertions"], gameplay["m1_count"],
		gameplay["m15_count"], int(gameplay["assertions"]) - int(gameplay["m1_count"]) - int(gameplay["m15_count"])
	])
	var legacy: int = total
	var original: int = 0
	var m3a_total: int = 0
	var m35_total: int = 0
	var m351_total: int = 0
	var m352_total: int = 0
	var m3b_total: int = 0
	var m3b2_total: int = 0
	var m3b3_total: int = 0
	var m3b4_total: int = 0
	var m4b_total := 0
	var m4c_suites := 0
	for name: String in ["dungeon", "armory", "expedition", "m3a_core", "m3a_combat", "m3a_field", "m35_core", "m35_combat", "m35_field", "m351_save", "m351_crypt_input", "m351_synergy", "m352", "m3b_core", "m3b_boss", "m3b_hub_ach", "m3b2", "m3b3", "m3b4", "m4b_export",
		"m4c_polish", "m4c_outfit", "m4c_boss", "m4c_audio"]:
		var scope: String = "M4B" if name == "m4b_export" else ("M3B.4" if name == "m3b4" else ("M3B.3" if name == "m3b3" else ("M3B.2" if name == "m3b2" else ("M3B" if name.begins_with("m3b_") else ("M3.5.2" if name.begins_with("m352") else ("M3.5.1" if name.begins_with("m351_") else ("M3.5" if name.begins_with("m35_") else ("M3A" if name.begins_with("m3a_") else "M2"))))))))
		if name.begins_with("m4c_"):
			scope = "M4C"
			m4c_suites += 1
		var script := load("res://tests/%s_checks.gd" % name) as Script
		if script == null or not script.can_instantiate():
			push_error(scope+" suite could not load " + name)
			quit(1)
			return
		var verifier := script.new() as Node
		root.add_child(verifier)
		var report: Variant = await verifier.call(&"run", saves)
		verifier.free()
		if not report is Dictionary or not report.has("assertions") or not report.has("failures"):
			push_error(scope+" suite stopped early " + name)
			quit(1)
			return
		for failure: String in report.failures:
			printerr("FAIL %s: %s" % [name, failure])
			failures.append(failure)
		var label: String = "export" if name == "m4b_export" else ("fixes" if name in ["m352", "m3b2", "m3b3", "m3b4"] else name.trim_prefix("m3a_").trim_prefix("m351_").trim_prefix("m35_").trim_prefix("m3b_"))
		print("%s %s: %d/%d" % [scope,label.trim_prefix("m4c_"),int(report.assertions)-report.failures.size(),report.assertions])
		total += int(report.assertions)
		if name == "expedition":
			original = total
			print("Embersong M2: %d/%d assertions passed (%d M1-M1.6, %d M2)." % [
				original-failures.size(),original,legacy,original-legacy])
		elif name == "m3a_field":
			m3a_total = total
			print("Embersong M3A: %d/%d assertions passed (%d M1-M2, %d M3A)." % [
				m3a_total-failures.size(),m3a_total,original,m3a_total-original])
		elif name == "m35_field":
			m35_total = total
			print("Embersong M3.5: %d/%d assertions passed (%d M1-M3A, %d M3.5)." % [
				m35_total-failures.size(),m35_total,m3a_total,m35_total-m3a_total])
		elif name == "m351_synergy":
			m351_total = total
			print("Embersong M3.5.1: %d/%d assertions passed (%d M1-M3A, %d M3.5, %d M3.5.1)." % [
				m351_total-failures.size(),m351_total,m3a_total,m35_total-m3a_total,m351_total-m35_total])
		elif name == "m352":
			m352_total = total
			print("Embersong M3.5.2: %d/%d assertions passed (%d M1-M3A, %d M3.5, %d M3.5.1, %d M3.5.2)." % [
				m352_total-failures.size(),m352_total,m3a_total,m35_total-m3a_total,m351_total-m35_total,m352_total-m351_total])
		elif name == "m3b_hub_ach":
			m3b_total = total
			print("Embersong M3B: %d/%d assertions passed (%d M1-M3.5.2, %d M3B)." % [
				m3b_total-failures.size(),m3b_total,m352_total,m3b_total-m352_total])
		elif name == "m3b2":
			m3b2_total = total
			print("Embersong M3B.2: %d/%d assertions passed (%d M1-M3B.1, %d M3B.2)." % [
				m3b2_total-failures.size(),m3b2_total,m3b_total,m3b2_total-m3b_total])
		elif name == "m3b3":
			m3b3_total = total
			print("Embersong M3B.3: %d/%d assertions passed (%d M1-M3B.2, %d M3B.3)." % [
				m3b3_total-failures.size(),m3b3_total,m3b2_total,m3b3_total-m3b2_total])
		elif name == "m3b4":
			m3b4_total = total
			print("Embersong M3B.4: %d/%d assertions passed (%d M1-M3B.3, %d M3B.4)." % [
				m3b4_total-failures.size(),m3b4_total,m3b3_total,m3b4_total-m3b3_total])
		elif name == "m4b_export":
			m4b_total = total
			print("Embersong M4B: %d/%d assertions passed (%d M1-M3B.4, %d M4B)." % [
				total-failures.size(),total,m3b4_total,total-m3b4_total])
	if legacy < 604 or original-legacy < 435 or m3a_total-original < 150 or m35_total-m3a_total < 150 or m351_total-m35_total < 80 or m352_total-m351_total < 60 or m3b_total-m352_total < 190 or m3b2_total-m3b_total < 20 or m3b3_total-m3b2_total < 15 or m3b4_total-m3b3_total < 6 or m4b_total-m3b4_total < 9 or m4b_total < 2425 or m4c_suites != 4 or total-m4b_total < 100:
		push_error("Missing milestone tests")
		quit(1)
		return
	print("Embersong M4C: %d/%d assertions passed (%d M1-M4B, %d M4C)." % [
		total-failures.size(),total,m4b_total,total-m4b_total])
	var mobile := load("res://tests/m4d_mobile_ux_checks.gd") as Script
	if mobile == null or not mobile.can_instantiate():
		push_error("M4D mobile UX suite could not load")
		quit(1)
		return
	var mobile_suite := mobile.new() as Node
	root.add_child(mobile_suite)
	var result: Variant = await mobile_suite.call(&"run",saves)
	mobile_suite.free()
	if not result is Dictionary or not result.has("failures") or int(result.get("assertions",0)) < 533:
		push_error("M4D mobile UX suite stopped early")
		quit(1)
		return
	for failure: String in result.failures:
		printerr("FAIL m4d_mobile_ux: "+failure)
		failures.append(failure)
	print("M4D mobile UX: %d/%d" % [result.assertions-result.failures.size(),result.assertions])
	var m4c_total := total
	total += result.assertions
	print("Embersong M4D: %d/%d assertions passed (%d M1-M4C, %d M4D)." % [
		total-failures.size(),total,m4c_total,total-m4c_total])
	var master := load("res://tests/m4e_master_checks.gd") as Script
	if master == null or not master.can_instantiate():
		push_error("M4E master suite could not load")
		quit(1)
		return
	var master_suite := master.new() as Node
	root.add_child(master_suite)
	var tested: Variant = await master_suite.call(&"run",saves)
	master_suite.free()
	if total < 3126 or not tested is Dictionary or not tested.has("failures") or int(tested.get("assertions",0)) < 430:
		push_error("Incomplete M4D / M4E coverage")
		quit(1)
		return
	for failure: String in tested.failures:
		printerr("FAIL m4e: "+failure)
		failures.append(failure)
	var m4d_total := total
	total += tested.assertions
	print("Embersong M4E: %d/%d assertions passed (%d M1-M4D, %d M4E)." % [
		total-failures.size(),total,m4d_total,total-m4d_total])
	var m4e_total := total
	var m4f_total := 0
	var suites := [["m4f_polish_checks",419],["m4f_arsenal_checks",101],["m4f_combat_checks",102],["m4f_climb_checks",16],["m4f_settlement_checks",260],
		["m4g_polish_checks",65],["m4g_defeat_checks",20]]
	for spec: Array in suites:
		if spec[0]=="m4g_polish_checks":
			m4f_total = total
			print("Embersong M4F: %d/%d assertions passed (%d M1-M4E, %d M4F)." % [
				total-failures.size(),total,m4e_total,total-m4e_total])
			if m4f_total<4454:
				push_error("M4F coverage incomplete")
				quit(1)
				return
		var polish := load("res://tests/%s.gd" % spec[0]) as Script
		if polish == null or not polish.can_instantiate():
			push_error("Polish suite could not load: %s" % spec[0])
			quit(1)
			return
		var extra := polish.new() as Node
		root.add_child(extra)
		var report: Variant = await extra.call(&"run", saves)
		extra.free()
		if m4e_total < 3556 or not report is Dictionary or not report.has("failures") or int(report.get("assertions",0)) < spec[1]:
			push_error("Incomplete coverage: %s" % spec[0])
			quit(1)
			return
		for failure: String in report.failures:
			printerr("FAIL %s: %s" % [spec[0],failure])
			failures.append(failure)
		total += report.assertions
		print("%s: %d/%d" % [spec[0],report.assertions - report.failures.size(),report.assertions])
	print("Embersong M4G: %d/%d assertions passed (%d M1-M4F, %d M4G)." % [
		total-failures.size(),total,m4f_total,total-m4f_total])
	quit(0 if failures.is_empty() else 1)
