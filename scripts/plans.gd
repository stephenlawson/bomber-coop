class_name Plans
extends RefCounted
## The missions the crew can fly. Those with several targets go from one to the
## next while there are bombs, and back to base for more.

const LIST := [
	{"key": "works", "title": "FIRST MISSION", "menu": "First mission: the engine works", "targets": ["works"]},
	{"key": "volcano", "title": "THE VOLCANO ISLAND", "menu": "Volcano island: airfield and harbor", "targets": ["airfield", "harbor"],
		"warn": "The mountain is 2,800 feet high, just west of the harbor. Do not come down near it."},
	{"key": "valley", "title": "THE RIVER VALLEY", "menu": "River valley: refinery and railway yard", "targets": ["refinery", "yard"],
		"warn": "The mountains on both sides of the valley reach 2,400 feet. With engines out, follow the river to the sea."},
	{"key": "long", "title": "THE LONG DAY", "menu": "The long day: four targets, reload at base", "targets": ["depot", "airfield", "harbor", "yard"],
		"warn": "This takes more than one load of bombs. The mountains reach 2,800 feet."},
	{"key": "high", "title": "HIGH MISSION", "menu": "High mission: one atomic bomb, 31,000 feet", "targets": []},
]


## Which one has this name, or the first.
static func named(key: String) -> int:
	for i in LIST.size():
		if LIST[i].key == key:
			return i
	return 0


static func is_high(which: int) -> bool:
	return LIST[which].key == "high"
