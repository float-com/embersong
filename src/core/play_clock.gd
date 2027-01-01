extends RefCounted
## Real time even during hitstop and bullet time. A fixed-FPS recording can
## substitute its output frame timestamps so encoding speed never stretches
## a freeze, the input buffer, or the chain of pickup sounds.
static var capture_fps: int = 0
## Opt in only for physics-step tests. Display callbacks can group several ticks.
static var capture_physics: bool = false


static func usec() -> int:
	if capture_fps > 0:
		var frames := Engine.get_physics_frames() if capture_physics else Engine.get_process_frames()
		return frames * 1000000 / capture_fps
	return Time.get_ticks_usec()
