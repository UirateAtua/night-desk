class_name Survival
extends RefCounted
# S1: one battery feeds the heater and the headlamp. Cold slows, then kills.
# It is never a dead end: the hand crank always gives a little charge back.

const HEATER := 1.0 / 150.0              # battery per second
const LAMP := [0.0, 1.0 / 400.0, 1.0 / 110.0]  # off, low, high
const CRANK := 1.0 / 45.0
const WARMING := 1.0 / 25.0              # warmth per second with the heater on
const COOLING := 1.0 / 80.0
const GRACE := 8.0                       # seconds at no warmth before you die

var battery := 1.0
var warmth := 1.0
var lamp := 2        # you go in with the lamp high and the heater off
var heater := false
var cranking := false
var numb := 0.0

func step(delta: float) -> void:
	if cranking:
		battery += CRANK * delta
	var draw: float = LAMP[lamp] + (HEATER if heater else 0.0)
	battery = clampf(battery - draw * delta, 0.0, 1.0)
	warmth = clampf(warmth + (WARMING if heating() else -COOLING) * delta, 0.0, 1.0)
	numb = numb + delta if warmth <= 0.0 else 0.0

func heating() -> bool:
	return heater and battery > 0.0

func shining() -> int:
	return lamp if battery > 0.0 else 0

func cold() -> float:
	return clampf((0.7 - warmth) / 0.7, 0.0, 1.0)

func pace() -> float:
	return lerpf(0.45, 1.0, clampf(warmth / 0.5, 0.0, 1.0))

func dead() -> bool:
	return numb > GRACE

# Always says what is wrong and what to do about it.
func warning() -> String:
	if warmth < 0.6 and battery <= 0.0: return "FREEZING: the battery is flat. Hold C to crank."
	if warmth < 0.6 and not heater: return "FREEZING: the heater is off. Press H."
	if battery <= 0.0: return "Battery flat. Hold C to crank."
	if battery < 0.25: return "Battery low. Turn the lamp down (F)."
	return ""

func cause() -> String:
	if battery <= 0.0: return "Your battery was flat, so the heater stopped."
	return "Your heater was off." if not heater else "You let yourself get too cold."
