extends RefCounted

# Keys follow the simulator's bike type, not the order on the showroom floor.
# MENUSCREENS.C TranslateControlId maps the sport range to 10..14 and the
# super range to 5..9. The last entry is the separate police motorcycle.
enum { SPORT_450, SWALLOW, ZYX_250, KILLER, PICO, SUPER_SPORT, RAVEN, VIPERA,
	ZYX_750_N, ASSASSINO, VAMPIRO, M10, ZYX_750, GRANDE, AGGRESSORE, COP }
enum { ROUND, RECTANGLE, ROUNDS, UNEQUAL, PROJECTORS, WEDGE, TWIN, OVAL }
enum { BAR, PAIR, CIRCLES, SINGLE, POD, BLADE }
enum { SINGLE_CAN, TWINS, HIGH, DOUBLE, LOW_PAIR, UNDERSEAT, SHORT, RACE_CAN }
enum { GRAPHITE, SILVER, GOLD, WHITE, COLOR }
enum { BARE, BIKINI, HALF, FULL, TOUR, BELLY }

# Tail rise and reach, plus screen height, are in metres. Volume scales the
# tank shoulders. All models share identical grips, pegs, seat and wheelbase.
const DATA := [
	# Banzai Sport 450
	{ "nose":RECTANGLE, "shell":BIKINI, "tail":PAIR, "exhaust":SINGLE_CAN, "rim":GRAPHITE, "arms":3,
	  "rise":-.009, "reach":.007, "screen":.018, "volume":.97, "cylinders":4 },
	# Corsair Swallow 400
	{ "nose":WEDGE, "shell":FULL, "tail":BLADE, "exhaust":RACE_CAN, "rim":GRAPHITE, "arms":5,
	  "rise":.0, "reach":.002, "screen":.012, "volume":1.02, "cylinders":2 },
	# Kamikaze ZYX 250
	{ "nose":RECTANGLE, "shell":BELLY, "tail":BAR, "exhaust":HIGH, "rim":GOLD, "arms":6,
	  "rise":.017, "reach":-.041, "screen":-.04, "volume":.91, "cylinders":2 },
	# Killer Rat 500
	{ "nose":UNEQUAL, "shell":BARE, "tail":CIRCLES, "exhaust":DOUBLE, "rim":COLOR, "arms":4,
	  "rise":.025, "reach":-.114, "screen":0., "volume":1.07, "cylinders":4 },
	# Perro Pico 125
	{ "nose":ROUND, "shell":BARE, "tail":POD, "exhaust":SHORT, "rim":SILVER, "arms":5,
	  "rise":-.035, "reach":-.026, "screen":0., "volume":.82, "cylinders":1 },
	# Banzai Super Sport 750/1100
	{ "nose":ROUNDS, "shell":FULL, "tail":CIRCLES, "exhaust":RACE_CAN, "rim":WHITE, "arms":3,
	  "rise":.041, "reach":.004, "screen":.014, "volume":1.055, "cylinders":4 },
	# Corsair Raven N 600
	{ "nose":PROJECTORS, "shell":FULL, "tail":BLADE, "exhaust":HIGH, "rim":SILVER, "arms":6,
	  "rise":.095, "reach":-.125, "screen":.066, "volume":.93, "cylinders":4 },
	# Diablo Vipera N 1000
	{ "nose":WEDGE, "shell":FULL, "tail":BAR, "exhaust":UNDERSEAT, "rim":GOLD, "arms":3,
	  "rise":.113, "reach":-.023, "screen":.004, "volume":1.07, "cylinders":2 },
	# Kamikaze ZYX 750N
	{ "nose":TWIN, "shell":FULL, "tail":PAIR, "exhaust":TWINS, "rim":COLOR, "arms":5,
	  "rise":.057, "reach":-.057, "screen":.084, "volume":1.08, "cylinders":4 },
	# Stiletto Assassino N 900
	{ "nose":OVAL, "shell":FULL, "tail":POD, "exhaust":DOUBLE, "rim":GOLD, "arms":5,
	  "rise":.082, "reach":-.126, "screen":-.032, "volume":.97, "cylinders":2 },
	# Diablo Vampiro 750
	{ "nose":TWIN, "shell":HALF, "tail":BLADE, "exhaust":TWINS, "rim":GOLD, "arms":3,
	  "rise":.021, "reach":-.052, "screen":.032, "volume":1.01, "cylinders":2 },
	# DMG M10 1000
	{ "nose":RECTANGLE, "shell":TOUR, "tail":BAR, "exhaust":LOW_PAIR, "rim":SILVER, "arms":7,
	  "rise":-.016, "reach":.057, "screen":.076, "volume":1.09, "cylinders":4 },
	# Kamikaze ZYX 750
	{ "nose":WEDGE, "shell":FULL, "tail":PAIR, "exhaust":SINGLE_CAN, "rim":GRAPHITE, "arms":5,
	  "rise":.008, "reach":-.004, "screen":.009, "volume":1.02, "cylinders":4 },
	# Perro Grande 250
	{ "nose":OVAL, "shell":HALF, "tail":POD, "exhaust":SHORT, "rim":WHITE, "arms":6,
	  "rise":.046, "reach":-.099, "screen":-.051, "volume":.88, "cylinders":2 },
	# Stiletto Aggressore 600
	{ "nose":ROUNDS, "shell":HALF, "tail":CIRCLES, "exhaust":RACE_CAN, "rim":COLOR, "arms":3,
	  "rise":.03, "reach":-.017, "screen":.041, "volume":.97, "cylinders":4 },
	# Patrol
	{ "nose":TWIN, "shell":TOUR, "tail":BAR, "exhaust":TWINS, "rim":GRAPHITE, "arms":5,
	  "rise":0., "reach":0., "screen":.081, "volume":1., "cylinders":4 }
]
