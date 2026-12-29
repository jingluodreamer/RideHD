extends RefCounted

# Rows follow g_CourseDataNames. Column bArtType is ANIM id minus one.
# In the supplied CARS/*.CAR archives, the first five G/C frames face along
# the main road, and the S/X frames are for the cross street. Keep even the
# last entry that SpawnTrafficVehicle excludes from its random selection.
const TRAFFIC_TYPES := 5
const COURSE_ART := [
	["hatch","taxi","small","fastback","sport_sedan",
	 "notchback","rotary","police","wedge","green_liftback","taxi","compact"],
	["pickup","van","fastback","blue_compact","rotary",
	 "wedge","van","small","notchback","police"],
	["liftback","green_small","roadster","wedge","cream_van",
	 "police","notchback","taxi","green_hatch","red_pickup","rotary"],
	["rotary","compact","van","pickup","hatch",
	 "notchback","red_pickup","convertible","van","police"],
	["green_notchback","roadster","van","red_sport_sedan","small",
	 "green_hatch","compact","red_pickup","police","convertible","rotary"]]

# The frame names in the archive identify silhouette and livery. Keep
# source paint families tied to their slot even as vehicle ids change.
const MODELS := {
	"hatch": ["hatch","a9946f"], "green_hatch": ["hatch","518740"], # GOLF
	"taxi": ["taxi","e7a627"], # TAXI
	"small": ["small","6985a8"], "green_small": ["small","497949"], # TERCL
	"fastback": ["fastback","b9babc"], # PORCH
	"sport_sedan": ["sport_sedan","1d497b"], "red_sport_sedan": ["sport_sedan","8f1e20"], # MAZDA
	"notchback": ["notchback","aaa6a1"], "green_notchback": ["notchback","476040"], # JETTA
	"rotary": ["rotary","d3d4ce"], # MZRX7
	"police": ["police","11151c"], # POLICE
	"wedge": ["wedge","ad1417"], # VETTE
	"liftback": ["liftback","3d5d8d"], "green_liftback": ["liftback","395236"], # SAAB
	"compact": ["compact","babcb4"], "blue_compact": ["compact","879fbd"], # HONDA
	"pickup": ["pickup","293e9d"], "red_pickup": ["pickup","b32727"], # PICKP
	"van": ["van","8794c0"], "cream_van": ["van","d1c29b"], # VAN
	"roadster": ["roadster","e2ded4"], # MIATA
	"convertible": ["convertible","87272b"], # MUSTX
}

# Shared body dimensions in metres for the standalone race and mesh builder.
# half width, half length, axle Zs, radius, waist, roof, glass Zs, roof Zs
const PROFILES := {
	"pickup":      [1.,2.66,-1.78,1.55,.39,1.14,1.79,-1.41,.29,-.81,.21],
	"van":         [1.004,2.615,-1.86,1.37,.36,1.11,2.014,-2.03,2.52,-1.48,2.46],
	"hatch":       [0.837,1.858,-1.158,1.141,0.289,0.881,1.417,-0.91,1.76,-0.316,1.36],
	"taxi":        [0.974,2.448,-1.554,1.42,0.348,0.962,1.471,-1.077,1.627,-0.441,0.98],
	"small":       [0.823,2.039,-1.207,1.201,0.284,0.871,1.397,-0.869,1.389,-0.209,0.875],
	"fastback":    [0.878,2.067,-1.109,1.158,0.314,0.803,1.293,-0.948,1.741,-0.311,0.533],
	"sport_sedan": [0.886,2.204,-1.301,1.299,0.308,0.884,1.375,-1.008,1.492,-0.282,0.848],
	"notchback":   [0.857,2.113,-1.254,1.229,0.302,0.878,1.415,-0.938,1.384,-0.342,0.947],
	"rotary":      [0.879,2.041,-1.219,1.202,0.305,0.771,1.231,-0.883,1.727,-0.137,0.481],
	"wedge":       [0.917,2.137,-1.324,1.253,0.307,0.776,1.202,-0.738,1.567,0.079,0.636],
	"liftback":    [0.879,2.273,-1.344,1.279,0.321,0.924,1.409,-1.064,1.889,-0.538,1.014],
	"compact":     [0.834,1.916,-1.194,1.172,0.29,0.829,1.317,-0.914,1.822,-0.203,1.153],
	"roadster":    [0.834,1.869,-1.137,1.112,0.298,0.803,1.206,-0.819,1.112,-0.191,0.588],
	"convertible": [0.899,2.158,-1.231,1.241,0.317,0.855,1.327,-0.992,1.398,-0.289,0.842]
}


static func kind(course: int, art: int) -> String:
	if course<0 or course>=COURSE_ART.size() or art<0 or art>=COURSE_ART[course].size():
		return "sedan"
	return COURSE_ART[course][art]

static func half_size(course: int, art: int) -> Vector2:
	var spec: Array = MODELS[kind(course,art)]
	var shape: Array = PROFILES[spec[0]]
	return Vector2(shape[0],shape[1])
