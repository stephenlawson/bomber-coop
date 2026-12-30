class_name Sites
extends RefCounted
## What there is to bomb. Every place is measured from its own middle, x east and
## z south, and stands on level ground.
##
## works: the buildings: middle x and z, width, height, length, what it is.
## guns: the anti-aircraft batteries. strips: what is paved, as in Land.strips().
## base: half the size of the ground around it, look: how that ground looks (see
## ground.gdshaderinc). aim: where the bombardier wants the bombs, along: how far
## before that the first and the second drop leave, in meters.
## piers and things: see ScenerySite.
## enough: how many buildings put it out of action, two half wrecked ones count
## as one. key: one of these alone is enough.

const RUNWAY := Land.CORAL
const YARD := Land.CONCRETE
const ROAD := Land.ROAD
const RAIL := Land.RAIL

static var _all: Dictionary = {}


static func of(which: String) -> Dictionary:
	if _all.is_empty():
		_fill()
	return _all[which]


static func _fill() -> void:
	_all["works"] = {
		"name": "engine works", "place": Land.TARGET, "works": Land.WORKS, "guns": Land.BATTERIES, "strips": Land.works_strips(),
		"middle": Vector2(0.0, 80.0), "base": Vector2(480.0, 420.0), "look": 1, "aim": Vector2(60.0, -60.0), "along": Vector2(90.0, -60.0), "enough": 1.7,
		"mark": "middle of the works", "tell": "Aircraft engine works on the coast. Long shop roofs beside the harbor and its piers",
	}
	_all["airfield"] = {
		"name": "airfield", "place": Vector2(-21700.0, -13000.0), "middle": Vector2(0.0, -150.0), "base": Vector2(900.0, 420.0), "look": 2,
		"aim": Vector2(-230.0, -290.0), "along": Vector2(20.0, 20.0), "enough": 2.4,
		"mark": "hangars", "tell": "Fighter field on the south plain of the volcano island. Hangars and parked planes north of the runway",
		"works": [
			[-390.0, -345.0, 60.0, 13.7, 45.0, "hangar"], [-318.0, -345.0, 60.0, 13.7, 45.0, "hangar"], [-246.0, -345.0, 60.0, 13.7, 45.0, "hangar"],
			[-150.0, -345.0, 70.0, 10.0, 44.0, "shed"], [-55.0, -345.0, 70.0, 10.0, 44.0, "shed"], [38.0, -340.0, 24.0, 9.0, 14.0, "office"],
			[420.0, -395.0, 18.0, 8.0, 18.0, "tank"], [448.0, -395.0, 18.0, 8.0, 18.0, "tank"], [434.0, -366.0, 18.0, 8.0, 18.0, "tank"],
			[-640.0, -400.0, 12.0, 6.0, 38.0, "shed"], [-612.0, -400.0, 12.0, 6.0, 38.0, "shed"], [-584.0, -400.0, 12.0, 6.0, 38.0, "shed"], [-556.0, -400.0, 12.0, 6.0, 38.0, "shed"],
			[-420.0, -240.0, 12.0, 3.5, 9.2, "plane"], [-392.0, -240.0, 12.0, 3.5, 9.2, "plane"], [-364.0, -240.0, 12.0, 3.5, 9.2, "plane"], [-336.0, -240.0, 12.0, 3.5, 9.2, "plane"],
			[-250.0, -236.0, 12.0, 3.5, 9.2, "plane"], [-222.0, -236.0, 12.0, 3.5, 9.2, "plane"], [-120.0, -240.0, 12.0, 3.5, 9.2, "plane"], [-92.0, -240.0, 12.0, 3.5, 9.2, "plane"],
			[60.0, -238.0, 12.0, 3.5, 9.2, "plane"]],
		"things": [["tower", 95.0, -300.0, PI], ["sock", -500.0, 60.0, 1.1], ["sock", 640.0, 60.0, 1.1], ["water", 160.0, -350.0, 0.0], ["fuel", -300.0, -262.0, 1.5], ["fuel", 400.0, -330.0, 0.1], ["truck", 70.0, -290.0, 0.4], ["truck", 82.0, -290.0, 0.4], ["truck", -160.0, -285.0, 1.57],
			["tent", 230.0, -370.0, 0.0], ["tent", 242.0, -370.0, 0.0], ["tent", 254.0, -370.0, 0.0], ["tent", 266.0, -370.0, 0.0], ["tent", 278.0, -370.0, 0.0], ["tent", 290.0, -370.0, 0.0], ["tent", 230.0, -385.0, 0.0], ["tent", 242.0, -385.0, 0.0], ["tent", 254.0, -385.0, 0.0], ["tent", 266.0, -385.0, 0.0], ["tent", 278.0, -385.0, 0.0], ["tent", 290.0, -385.0, 0.0]],
		"guns": [Vector2(-880.0, -300.0), Vector2(790.0, -330.0), Vector2(-640.0, 330.0), Vector2(620.0, 300.0)],
		"strips": [[0.0, 0.0, 750.0, 21.0, RUNWAY], [0.0, -150.0, 700.0, 8.0, RUNWAY], [-692.0, -75.0, 9.0, 80.0, RUNWAY], [0.0, -75.0, 9.0, 80.0, RUNWAY], [692.0, -75.0, 9.0, 80.0, RUNWAY],
			[-180.0, -240.0, 300.0, 72.0, YARD], [0.0, -430.0, 860.0, 4.0, ROAD], [480.0, -290.0, 4.0, 140.0, ROAD], [-500.0, -290.0, 4.0, 140.0, ROAD]],
	}
	_all["harbor"] = {
		"name": "harbor", "place": Vector2(-20300.0, -18700.0), "middle": Vector2(0.0, 60.0), "base": Vector2(560.0, 330.0), "look": 1,
		"aim": Vector2(155.0, 185.0), "along": Vector2(30.0, -30.0), "enough": 2.4,
		"mark": "four tanks behind the piers", "tell": "Supply harbor in the cove north-east of the volcano. Ships at three piers, warehouses and fuel tanks behind them",
		"works": [
			[-272.0, -222.0, 15.0, 14.0, 104.0, "ship"], [28.0, -226.0, 15.0, 14.0, 104.0, "ship"], [272.0, -218.0, 15.0, 14.0, 104.0, "ship"],
			[-420.0, 40.0, 120.0, 13.0, 40.0, "shed"], [-285.0, 40.0, 120.0, 13.0, 40.0, "shed"], [-150.0, 40.0, 120.0, 13.0, 40.0, "shed"], [150.0, 40.0, 120.0, 13.0, 40.0, "shed"], [285.0, 40.0, 120.0, 13.0, 40.0, "shed"],
			[-300.0, 180.0, 130.0, 19.0, 110.0, "hall"], [-150.0, 180.0, 110.0, 15.0, 100.0, "shop"], [-10.0, 190.0, 60.0, 24.0, 44.0, "power"],
			[130.0, 160.0, 34.0, 13.0, 34.0, "tank"], [180.0, 160.0, 34.0, 13.0, 34.0, "tank"], [130.0, 210.0, 34.0, 13.0, 34.0, "tank"], [180.0, 210.0, 34.0, 13.0, 34.0, "tank"],
			[320.0, 170.0, 60.0, 9.0, 16.0, "office"], [-180.0, -640.0, 15.0, 14.0, 104.0, "ship"], [330.0, -700.0, 15.0, 14.0, 104.0, "ship"]],
		"piers": [[-300.0, 16.0, -108.0, -330.0, true], [0.0, 16.0, -108.0, -330.0, true], [300.0, 16.0, -108.0, -330.0, true]],
		"things": [["water", 390.0, 190.0, 0.0], ["crane", -170.0, -92.0, 0.0], ["crane", 150.0, -92.0, 0.0]],
		"guns": [Vector2(-760.0, 250.0), Vector2(700.0, 260.0), Vector2(-420.0, 480.0), Vector2(440.0, 520.0)],
		"strips": [[0.0, -36.0, 520.0, 72.0, YARD], [-300.0, -215.0, 16.0, 115.0, YARD], [0.0, -215.0, 16.0, 115.0, YARD], [300.0, -215.0, 16.0, 115.0, YARD], [0.0, 92.0, 600.0, 6.0, ROAD], [0.0, 270.0, 520.0, 5.0, ROAD],
			[-80.0, 220.0, 5.0, 190.0, ROAD], [60.0, 250.0, 5.0, 220.0, ROAD], [250.0, 180.0, 5.0, 100.0, ROAD]],
	}
	_all["depot"] = {
		"name": "fuel depot", "place": Vector2(23000.0, -8750.0), "middle": Vector2(-40.0, 0.0), "base": Vector2(760.0, 260.0), "look": 3,
		"aim": Vector2(-220.0, -10.0), "along": Vector2(30.0, 30.0), "enough": 2.4,
		"mark": "tanks", "tell": "Fuel depot on the long southern islet of the atoll. Two rows of tanks, tankers at the jetties in the lagoon",
		"works": [
			[-420.0, -45.0, 34.0, 13.0, 34.0, "tank"], [-360.0, -45.0, 34.0, 13.0, 34.0, "tank"], [-300.0, -45.0, 34.0, 13.0, 34.0, "tank"], [-240.0, -45.0, 34.0, 13.0, 34.0, "tank"], [-180.0, -45.0, 34.0, 13.0, 34.0, "tank"], [-120.0, -45.0, 34.0, 13.0, 34.0, "tank"],
			[-390.0, 25.0, 34.0, 13.0, 34.0, "tank"], [-330.0, 25.0, 34.0, 13.0, 34.0, "tank"], [-270.0, 25.0, 34.0, 13.0, 34.0, "tank"], [-210.0, 25.0, 34.0, 13.0, 34.0, "tank"], [-150.0, 25.0, 34.0, 13.0, 34.0, "tank"], [-90.0, 25.0, 34.0, 13.0, 34.0, "tank"],
			[20.0, -30.0, 70.0, 10.0, 34.0, "shed"], [20.0, 25.0, 70.0, 10.0, 34.0, "shed"], [120.0, -30.0, 70.0, 10.0, 34.0, "shed"], [220.0, -20.0, 36.0, 9.0, 16.0, "office"],
			[330.0, -40.0, 12.0, 6.0, 38.0, "shed"], [360.0, -40.0, 12.0, 6.0, 38.0, "shed"], [390.0, -40.0, 12.0, 6.0, 38.0, "shed"],
			[-226.0, -590.0, 15.0, 14.0, 104.0, "ship"], [226.0, -590.0, 15.0, 14.0, 104.0, "ship"]],
		"piers": [[-200.0, 14.0, -404.0, -690.0, false], [200.0, 14.0, -404.0, -690.0, false]],
		"things": [["water", 260.0, 30.0, 0.0], ["truck", 160.0, 60.0, 1.5], ["truck", 172.0, 60.0, 1.5], ["fuel", -40.0, 60.0, 1.5], ["fuel", -40.0, 66.0, 1.5]],
		"guns": [Vector2(-980.0, -10.0), Vector2(900.0, 20.0), Vector2(-520.0, 230.0), Vector2(520.0, 230.0)],
		"strips": [[-255.0, -10.0, 215.0, 78.0, RUNWAY], [90.0, -5.0, 120.0, 52.0, RUNWAY], [0.0, 85.0, 1050.0, 4.0, ROAD], [-200.0, -540.0, 14.0, 150.0, YARD], [200.0, -540.0, 14.0, 150.0, YARD], [-200.0, -240.0, 4.0, 150.0, ROAD], [200.0, -240.0, 4.0, 150.0, ROAD]],
	}
	_all["refinery"] = {
		"name": "oil refinery", "place": Vector2(-10800.0, -30300.0), "middle": Vector2(0.0, 60.0), "base": Vector2(420.0, 400.0), "look": 1,
		"aim": Vector2(-60.0, -20.0), "along": Vector2(40.0, 10.0), "enough": 2.2,
		"mark": "tall stills", "tell": "Oil refinery on the coast, west of the river mouth. Tall stills and chimneys, tanks to the south",
		"works": [
			[-210.0, -90.0, 80.0, 34.0, 36.0, "stills"], [-90.0, -90.0, 80.0, 34.0, 36.0, "stills"], [30.0, -90.0, 60.0, 24.0, 44.0, "power"], [170.0, -90.0, 110.0, 15.0, 90.0, "shop"],
			[-250.0, 40.0, 34.0, 13.0, 34.0, "tank"], [-195.0, 40.0, 34.0, 13.0, 34.0, "tank"], [-140.0, 40.0, 34.0, 13.0, 34.0, "tank"], [-85.0, 40.0, 34.0, 13.0, 34.0, "tank"],
			[-250.0, 100.0, 34.0, 13.0, 34.0, "tank"], [-195.0, 100.0, 34.0, 13.0, 34.0, "tank"], [-140.0, 100.0, 34.0, 13.0, 34.0, "tank"], [-85.0, 100.0, 34.0, 13.0, 34.0, "tank"],
			[50.0, 40.0, 110.0, 12.0, 34.0, "shed"], [50.0, 100.0, 110.0, 12.0, 34.0, "shed"], [200.0, 40.0, 100.0, 12.0, 40.0, "shed"], [200.0, 110.0, 60.0, 9.0, 16.0, "office"], [24.0, 610.0, 15.0, 14.0, 104.0, "ship"]],
		"piers": [[0.0, 14.0, 484.0, 720.0, false]],
		"things": [["water", 250.0, 160.0, 0.0], ["crane", -40.0, 482.0, PI]],
		"guns": [Vector2(-680.0, -260.0), Vector2(640.0, -300.0), Vector2(-600.0, 240.0), Vector2(620.0, 220.0)],
		"strips": [[-30.0, 0.0, 300.0, 180.0, YARD], [0.0, 500.0, 60.0, 26.0, YARD], [0.0, 590.0, 14.0, 130.0, YARD], [0.0, 330.0, 5.0, 170.0, ROAD], [0.0, 0.0, 900.0, 5.0, ROAD], [0.0, -190.0, 420.0, 5.0, ROAD], [320.0, 0.0, 5.0, 420.0, ROAD],
			[-360.0, -150.0, 2.4, 440.0, RAIL], [-369.0, -150.0, 2.4, 440.0, RAIL]],
	}
	_all["yard"] = {
		"name": "railway yard", "place": Vector2(-12000.0, -37200.0), "middle": Vector2(0.0, 30.0), "base": Vector2(330.0, 480.0), "look": 1,
		"line": Vector4(30.0, -375.0, 110.0, 1580.0), "line_strips": 4,
		"aim": Vector2(150.0, 20.0), "along": Vector2(60.0, -60.0), "enough": 2.4, "key": "bridge",
		"mark": "sheds east of the tracks", "tell": "Railway yard in the valley, and the two bridges over the river north of it. One bridge down closes the line",
		"works": [
			[-60.0, -800.0, 11.0, 16.0, 190.0, "bridge"], [120.0, -795.0, 10.0, 14.0, 190.0, "bridge"],
			[-200.0, -90.0, 130.0, 19.0, 160.0, "hall"], [-190.0, 110.0, 110.0, 15.0, 100.0, "shop"], [-200.0, 260.0, 60.0, 24.0, 44.0, "power"],
			[80.0, -120.0, 36.0, 11.0, 170.0, "shed"], [80.0, 90.0, 36.0, 11.0, 170.0, "shed"], [190.0, -120.0, 60.0, 12.0, 110.0, "shed"], [190.0, 30.0, 60.0, 12.0, 110.0, "shed"],
			[190.0, 150.0, 34.0, 13.0, 34.0, "tank"], [80.0, 250.0, 40.0, 9.0, 16.0, "office"]],
		"things": [["water", 36.0, -180.0, 0.0], ["water", 36.0, 200.0, 0.0], ["crane", 150.0, 215.0, 0.0]],
		"guns": [Vector2(-500.0, -330.0), Vector2(520.0, -400.0), Vector2(-440.0, 400.0), Vector2(480.0, 380.0)],
		"strips": [[-60.0, -1422.0, 2.4, 528.0, RAIL], [-60.0, 247.0, 2.4, 953.0, RAIL], [120.0, -1420.0, 4.5, 530.0, ROAD], [120.0, 250.0, 4.5, 950.0, ROAD], [-51.0, 0.0, 2.4, 600.0, RAIL],
			[-110.0, 0.0, 14.0, 330.0, YARD], [150.0, 20.0, 22.0, 220.0, YARD], [0.0, 320.0, 420.0, 5.0, ROAD], [0.0, -260.0, 420.0, 5.0, ROAD],
			[-42.0, 20.0, 2.4, 420.0, RAIL], [-33.0, 20.0, 2.4, 420.0, RAIL], [-24.0, 20.0, 2.4, 420.0, RAIL], [-15.0, 20.0, 2.4, 420.0, RAIL], [-6.0, 20.0, 2.4, 420.0, RAIL], [3.0, 20.0, 2.4, 420.0, RAIL], [12.0, 20.0, 2.4, 420.0, RAIL], [21.0, 20.0, 2.4, 420.0, RAIL], [48.0, 0.0, 2.4, 300.0, RAIL]],
	}
