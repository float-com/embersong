extends RefCounted
## Real time even during hitstop and bullet time. A fixed-FPS recording can
## substitute its output frame timestamps so encoding speed never stretches
## a freeze, the input buffer, or the chain of pickup sounds.
static var capture_fps: int = 0


static func usec() -> int:
	if capture_fps > 0:
		return Engine.get_process_frames() * 1000000 / capture_fps
	return Time.get_ticks_usec()
