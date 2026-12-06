class_name FogStyle
extends RefCounted
## The fog look: one named setting, changed in one place (DEFAULT, or `current`
## at run time, e.g. from a capture arg). Fog stays fully opaque; only colour
## and the subtle mist texture differ.

enum Kind { MIST, CHART, STORM }

## Style used when nothing else is chosen. Change this one line to switch the game.
const DEFAULT: Kind = Kind.MIST

const NAMES: Dictionary = {"mist": Kind.MIST, "chart": Kind.CHART, "storm": Kind.STORM}
const COLORS: Dictionary = {
	Kind.MIST: Color("8fa3b3"),   # Sea mist: soft blue-grey
	Kind.CHART: Color("d9c9a3"),  # Old chart: parchment
	Kind.STORM: Color("2e3b4e"),  # Dark storm: deep blue-slate
}
## Strength of the cheap brightness noise in the shader (0 = flat colour).
const NOISE: Dictionary = {Kind.MIST: 0.04, Kind.CHART: 0.05, Kind.STORM: 0.03}

static var current: Kind = DEFAULT


static func color_of(kind: Kind) -> Color:
	return COLORS[kind]


static func noise_of(kind: Kind) -> float:
	return NOISE[kind]


## Style for "mist", "chart" or "storm" (any case); -1 if unknown.
static func parse(text: String) -> int:
	return NAMES.get(text.to_lower(), -1)
