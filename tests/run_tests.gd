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
	for name: String in ["dungeon", "armory", "expedition", "m3a_core", "m3a_combat", "m3a_field"]:
		var scope: String = "M3A" if name.begins_with("m3a_") else "M2"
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
		print("%s %s: %d/%d" % [scope,name.trim_prefix("m3a_"),int(report.assertions)-report.failures.size(),report.assertions])
		total += int(report.assertions)
		if name == "expedition":
			original = total
			print("Embersong M2: %d/%d assertions passed (%d M1-M1.6, %d M2)." % [
				original-failures.size(),original,legacy,original-legacy])
	if legacy < 604 or original-legacy < 435 or total-original < 150:
		push_error("Missing milestone tests")
		quit(1)
		return
	print("Embersong M3A: %d/%d assertions passed (%d M1-M2, %d M3A)." % [
		total-failures.size(),total,original,total-original])
	quit(0 if failures.is_empty() else 1)
