class_name Difficulty
extends RefCounted
## How hard the enemy makes it. The host picks it in the menu, and it changes
## nothing about our own guns or controls.

## many: how many fighters come, harm: what their hits and the flak
## do to wings, tail and tanks, engines: and to the engines, fires: how
## easily something burns, first: seconds until the first wave, pause: between waves,
## stays: attacks each one flies on top of the usual 3 to 5, still: the next wave comes
## while this many of the last one still attack, nicks: at most this part of a wave are Nicks, from: meters from home where they wait.
const LEVELS := [
	{"name": "easy", "many": 0.8, "nicks": 0.12, "harm": 0.8, "engines": 0.8, "fires": 1.0, "first": 20.0, "pause": 14.0, "stays": 0, "still": 1, "from": 8000.0},
	{"name": "normal", "many": 1.05, "nicks": 0.30, "harm": 1.0, "engines": 0.65, "fires": 2.2, "first": 9.0, "pause": 11.0, "stays": 1, "still": 1, "from": 5500.0},
	{"name": "hard", "many": 1.25, "nicks": 0.36, "harm": 1.1, "engines": 0.75, "fires": 3.2, "first": 6.0, "pause": 8.0, "stays": 2, "still": 2, "from": 4500.0},
	{"name": "brutal", "many": 1.5, "nicks": 0.45, "harm": 1.3, "engines": 0.95, "fires": 4.5, "first": 4.0, "pause": 4.0, "stays": 4, "still": 4, "from": 3500.0},
]

static var level := 1


static func now() -> Dictionary:
	return LEVELS[level]


static func pick(which: int) -> void:
	level = clampi(which, 0, LEVELS.size() - 1)


## Engines are few, so their fires grow less than those in the cabin.
static func engine_fires() -> float:
	return 1.0 + (float(now().fires) - 1.0) * 0.4
