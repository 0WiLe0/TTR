extends RefCounted
class_name FuelConfig

## Apply rates with OdmKernel.TICK_DT in the 20 Hz tick.

var gas_max := 100.0
var gas_boost_per_sec := 1.0
var winch_max := 100.0
var reel_one_per_sec := 0.4
var reel_dual_per_sec := 0.55
var winch_regen_cap := 25.0
var winch_regen_seconds := 35.0
var low_ratio := 0.2
var weight_ref_kg := 24.0
var weight_accel_min := 0.78
var weight_turn := 0.22
var weight_cost := 1.35


func reel_per_sec(dual: bool) -> float:
	return reel_dual_per_sec if dual else reel_one_per_sec


func winch_regen_per_sec() -> float:
	if winch_regen_seconds <= 0.001:
		return winch_regen_cap
	return winch_regen_cap / winch_regen_seconds


func burden(mass_kg: float) -> float:
	return mass_kg / (mass_kg + maxf(1.0, weight_ref_kg))


func accel_scale(mass_kg: float) -> float:
	return lerpf(1.0, weight_accel_min, burden(mass_kg))


func turn_stick(mass_kg: float) -> float:
	return lerpf(0.0, weight_turn, burden(mass_kg))


func cost_scale(mass_kg: float) -> float:
	return lerpf(1.0, weight_cost, burden(mass_kg))
