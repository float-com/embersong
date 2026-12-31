extends RefCounted
## One non-blocking ripple per viewport. A scene swap can immediately hide or
## free the clicked panel without swallowing the visual or replaying the click.

const DURATION := 0.12


static func play(control: Control, rect: Rect2, cue: StringName = &"ui_confirm") -> void:
	if not control.is_inside_tree():
		return
	SfxSynth.play(cue)
	var viewport := control.get_viewport()
	var layer := viewport.get_node_or_null("MenuFeedback") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "MenuFeedback"
		layer.layer = 90
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		viewport.add_child(layer)
		var pulse := Press.new()
		pulse.name = "Press"
		pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(pulse)
	var flash := layer.get_node("Press") as Press
	flash.begin(control.get_global_transform_with_canvas()*rect,cue)


class Press extends Control:
	var left := 0.0
	var tone: Color
	var intensity: float

	func begin(rect: Rect2, cue: StringName) -> void:
		position = rect.position
		size = rect.size
		left = DURATION
		tone = Color("#b8e8de") if cue == &"ui_cancel" else Color("#ffe3a0")
		intensity = 0.42 if cue == &"ui_hover" else 1.0
		show()
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		left = maxf(0.0,left-delta)
		if left <= 0.0:
			hide()
			set_process(false)
		else:
			queue_redraw()

	func _draw() -> void:
		var t := left/DURATION
		var a := intensity*t
		var box := Rect2(Vector2.ZERO,size).grow(-2.0-2.5*t)
		draw_rect(box,Color(tone,0.23*a))
		draw_rect(box,Color(tone,0.82*a),false,2.0,true)
		var radius := minf(59.0,size.y*0.6)*(1.0-t*t)+4.0
		draw_arc(size*0.5,radius,0,TAU,40,Color(tone,0.85*a),2.2,true)
