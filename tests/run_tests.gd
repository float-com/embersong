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
	quit(0 if failures.is_empty() else 1)
