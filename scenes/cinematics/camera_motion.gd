extends RefCounted
## Only the transient deviation from the authored dolly is attenuated.
static func strength(camera: Camera3D) -> float:
	var service := camera.get_node_or_null("/root/GameSettings")
	return 0.3 if not service or service.data.reduce_shake else 1.0

static func pulse(camera: Camera3D, time: float, start: float, amplitude: float, duration: float, interval: float, rotation := false) -> float:
	if time < start or duration <= 0: return 0
	var limit := deg_to_rad(1.0) if rotation else 0.15
	var length := minf(duration,0.4)
	var t := fmod(time-start,maxf(interval,length+1.0))
	if t >= length: return 0
	return clampf(amplitude,-limit,limit)*sin(PI*t/length)*strength(camera)
