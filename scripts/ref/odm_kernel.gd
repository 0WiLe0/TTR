extends RefCounted
class_name OdmKernel

## Discrete Danny's AOT 1.0.0 / Minecraft 1.20.1 rules.
## Velocities are blocks per tick. No dt scaling.

const BOOST_RISE := 1.0 / 17.0
const BOOST_DECAY := 1.0 / 80.0
const REACH := 250.0
const EYE_HEIGHT := 1.62
const WIDTH := 0.6
const HEIGHT := 1.8
const TICK_HZ := 20.0
const TICK_DT := 1.0 / 20.0


static func f32(value: float) -> float:
	var data := PackedByteArray()
	data.resize(4)
	data.encode_float(0, value)
	return data.decode_float(0)


static func mc_normalize(v: Vector3) -> Vector3:
	var len := v.length()
	if len < 1e-4:
		return Vector3.ZERO
	return v / len


static func clamp_length(v: Vector3, limit: float) -> Vector3:
	var len := v.length()
	if len <= limit or len < 1e-8:
		return v
	return v * (limit / len)


static func step_boost(b: float, pressed: bool) -> float:
	if pressed:
		return minf(1.0, b + BOOST_RISE)
	return maxf(0.0, b - BOOST_DECAY)


static func movement_input_to_velocity(input: Vector3, speed: float, yaw_deg: float) -> Vector3:
	var length_sq := input.length_squared()
	if length_sq < 1e-7:
		return Vector3.ZERO
	var vec := input.normalized() if length_sq > 1.0 else input
	vec *= speed
	var yaw := deg_to_rad(yaw_deg)
	var s := sin(yaw)
	var c := cos(yaw)
	return Vector3(vec.x * c - vec.z * s, vec.y, vec.z * c + vec.x * s)


static func vanilla_drag(v: Vector3, on_ground: bool, slipperiness: float) -> Vector3:
	var horizontal := f32(slipperiness) * f32(0.91) if on_ground else f32(0.91)
	var vertical := f32(0.98)
	return Vector3(v.x * horizontal, (v.y - 0.08) * vertical, v.z * horizontal)


static func hook_forces(d: Vector3, dual: bool, b: float, target_above: bool, key_a: bool, key_d: bool, gas_scale: float = 1.0, reel_scale: float = 1.0) -> Dictionary:
	var orbit_scale := 0.08 * (0.4 if dual else 1.0)
	if b > 0.01:
		orbit_scale *= 1.0 + 1.5 * b * gas_scale
	var orbit := (key_a or key_d) and not dual
	var pull := 0.12
	if orbit:
		pull = 1.8 * orbit_scale
	elif dual:
		pull *= 2.4
		if b > 0.01:
			pull *= 1.0 + 0.5 * b * gas_scale
	elif b > 0.01:
		pull *= 1.0 + 0.0 * b
	var lift := 0.05
	if b > 0.01:
		lift *= 1.0 + b * gas_scale
	var force := d * pull * reel_scale
	if target_above:
		force.y += lift * reel_scale
	var tangent := Vector3.ZERO
	if orbit:
		var radial := mc_normalize(d.cross(Vector3.UP))
		if radial.length_squared() < 0.01:
			radial = mc_normalize(d.cross(Vector3.RIGHT))
		if key_d:
			tangent = radial * orbit_scale
		if key_a:
			tangent = -radial * orbit_scale
	return {"F": force, "T": tangent, "O": orbit_scale, "P": pull}


static func apply_hook_velocity(u: Vector3, force: Vector3, tangent: Vector3, d: Vector3, dual: bool, just_released_one: bool, q: float, momentum: Vector3) -> Vector3:
	if just_released_one:
		return 0.98 * momentum + 0.3 * force + tangent
	if dual:
		var normal := 0.98 * u + force
		var toward := maxf(0.0, u.dot(d))
		var radial := d * toward
		var direct := 0.98 * radial + force
		return normal.lerp(direct, q)
	return 0.98 * u + force + tangent


static func momentum_feed(current: Vector3, momentum: Vector3, elapsed_ms: float) -> Vector3:
	var weight := clampf(1.0 - elapsed_ms / 4500.0, 0.0, 1.0)
	return Vector3(
		current.x + 0.02 * weight * momentum.x,
		current.y,
		current.z + 0.02 * weight * momentum.z
	)


static func wave_frequency(distance: float) -> float:
	if distance <= 65.0:
		return 4.0 * distance / 15.0
	var base := 4.0 * 65.0 / 15.0
	var steps: float = ceil((distance - 65.0) / 65.0)
	return base / pow(2.0, steps)


static func look_vector(yaw_deg: float, pitch_deg: float) -> Vector3:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var planar := cos(pitch)
	return Vector3(-sin(yaw) * planar, -sin(pitch), cos(yaw) * planar)


static func godot_yaw(mc_yaw_deg: float) -> float:
	return PI - deg_to_rad(mc_yaw_deg)
