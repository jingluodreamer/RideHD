extends RefCounted
## Distances in metres, speeds in m/s. Each stage has a different road profile.
const TRACKS := ["霓港大道","冷杉垭口","晴湾小镇","金穗丘陵","潮汐长滩",
	"城市","内华达山脉","半岛","纳帕谷","太平洋公路", "海岸试骑",
	"东京湾岸","拉斯维加斯大道","阿尔卑斯雪线","摩洛哥红峡","爱琴海风车湾",
	"上海浦江","重庆山城","张家界峰林","敦煌沙海","厦门环岛",
	"伦敦河桥","迪拜天际线","京都红叶","冰岛极光","里约彩湾"]
const TIPS := ["四车道穿过港城，留意慢车与路口。","连弯与隧道交替，入弯前松油门。","穿过坡顶后的居民区，注意迎面来车。","长直道接起伏弯，留一段氮气冲线。","悬崖外侧是大海，尽量贴弯心行驶。",
	"穿过市中心的连续路口，在长直道上加速。","密林深处有两段急弯，出隧道时收油。","坡道接连下探，注意路边驶来的慢车。",
	"沿山谷穿过乡间公路，起伏路段要留意来车。","沿着海岸线跑完全程，最后一公里有连续弯道。","六车短赛，沿用 RideHD 1.0 的海岸路线。",
	"左侧通行。过桥后是连续的反向弯，注意右侧来车。",
	"沿霓虹大道穿过酒店区，留一段氮气跑终点直道。",
	"雪山隧道外有急弯，出洞前先收油。",
	"穿过拱门后沿红岩峡谷下坡，提防弯后的慢车。",
	"沿海岸穿过风车村，最后一段连续弯道要提前转向。",
	"沿江向电视塔方向加速，穿过桥洞后留意变向的弯道。",
	"穿过轨道桥下的陡坡，接近坡顶时提前减速。",
	"石峰之间连续转弯，出隧道前先看下一道弯。",
	"沿沙丘翻过几道长坡，在烽火台前的直道上加速。",
	"沿海掠过灯塔和红瓦屋，进入弯道前留意慢车。",
	"左侧通行。穿过双塔桥后，留意钟楼前的连续弯。",
	"沿金色天际线加速，出城前有一道收紧的右弯。",
	"左侧通行。穿过红叶林和鸟居，入急弯前先减速。",
	"极光下的火山公路坡度多变，越过坡顶再加速。",
	"沿海湾绕过山脚，彩色街区后的下坡接着几个急弯。"]
const METRES := [2100,2400,2650,3000,3400,4100,4350,4650,5050,5600,1200,3850,4500,3200,4100,3650,4200,3650,3150,4850,3900,4650,5050,3600,4400,4100]
const LEVELS := ["新秀组","精英组","大师组"]
const BIKES := ["火花 400","游隼 450","野蜂 500","追风 600","星芒 750","极光 1000"]
const MODELS := [1,0,3,6,8,7]
const PRICE := [0,2200,4400,7200,11200,16800]
const TOP := [52.,54.,55.,58.,62.,66.]
const ACCEL := [10.2,11.2,12.6,12.2,13.1,14.4]
const GRIP := [1.,1.12,1.06,1.21,1.19,1.25]
const UPGRADES := ["发动机","轮胎","护甲"]
const PAINT := ["赤焰","琥珀","深蓝","松绿","霜白","橙光","暮紫","碧海"]
const RIDERS := ["你","小满","夜航","蓟风","白鲸","春雷","青木","岚","砂砾","巡警"]
const LEGS := 10
const STAGES := LEGS*3
const SPRINT := 10
const STEP := 4.88
const LATERAL := .0154
const TUNNEL_HALF := 333
const BRIDGE_FACE := 9.04
const BRIDGE_CENTER := BRIDGE_FACE+.27
const QUAY_OFFSET := 1.82
const RAIL_OFFSET := 67
const RAIL_FACE := RAIL_OFFSET*LATERAL-.183
enum { TOKYO = 11, VEGAS, ALPS, MOROCCO, AEGEAN, SHANGHAI, CHONGQING, ZHANGJIAJIE, DUNHUANG, XIAMEN, LONDON, DUBAI, KYOTO, ICELAND, RIO, TRACK_COUNT }
const WORLD := TOKYO
const CHINA := SHANGHAI
const CHALLENGE := LONDON
const GROUP_SIZE := 5
const GROUPS := [[0,1,2,3,4],[5,6,7,8,9],[TOKYO,VEGAS,ALPS,MOROCCO,AEGEAN],
	[SHANGHAI,CHONGQING,ZHANGJIAJIE,DUNHUANG,XIAMEN],[LONDON,DUBAI,KYOTO,ICELAND,RIO]]
const RECORDS := STAGES+1+(TRACK_COUNT-WORLD)*3
const SHORT_ROW := (TRACK_COUNT-1)/GROUP_SIZE
const BIKE_ROW := SHORT_ROW+1
const MODE_ROW := BIKE_ROW+1
const LEVEL_ROW := MODE_ROW+1

# Signed curvature at successive control points. The spacing determines how
# rapidly a turn tightens. Extended routes have their own final sections.
const SPACING := [75.,100.,55.,80.,65.,85.,65.,50.,100.,75.,75.,100.,52.,84.,62.5]
const TURNS := [
	[0,0,5,5,-4,-7,0,0,0,0,0,7,-9,8,-4,0,4,6,1,-5,-7,0,0,3,6,-10,8,0,-3,-4,0,0,0,0,0,
	 6,-8,9,-6,0,0,5,7,0,-4,-6,-3,0,5,-5,0,0,0,-5,8,-6,0,0,4,0,-3,7,5,-9,0,0,0],
	[0,0,0,0,3,4,0,-5,-3,0,0,0,0,0,0,-4,0,6,-6,6,-3,0,0,0,3,5,0,-5,-2,0,0,0,0,0,0,
	 0,4,-7,5,0,-4,-2,0,0,0,0,5,-5,4,-4,0,2,5,-6,-4,0,0],
	[0,0,3,9,-5,-12,6,10,-5,-6,0,0,0,3,14,-12,4,-5,0,11,3,-13,0,6,-7,11,-9,0,0,0,5,12,-14,
	 0,-6,11,6,-10,-4,0,7,12,-13,5,-12,6,5,0,0,0,-7,13,-11,0,6,-5,0,0,0,8,-10,12,-12,3,
	 0,0,0,-4,-11,14,7,-10,-6,12,-8,4,0,0,0,0],
	[0,0,4,8,2,-8,-10,3,7,-7,0,0,0,5,11,2,-6,-10,0,4,6,-6,3,-5,0,0,0,-7,-9,1,10,7,-3,
	 -7,0,5,-11,7,0,0,0,4,6,3,-8,4,-10,0,3,0,0,0,7,-8,-3,7,0,-4,0,9,0,-8,-4,5,0,0],
	[0,0,-5,-8,1,6,7,0,-3,-5,5,-8,6,9,-2,-7,0,0,0,7,8,-3,-11,0,6,-6,7,-8,1,7,5,0,0,-6,-8,
	 0,0,4,5,0,-7,0,0,0,4,9,-9,10,-8,5,-7,9,-7,4,0,0,0,4,-7,6,-5,0,5,0,0,0,-5,-8,9,-7,8,-5,0,0,0],
	[0,0,0,-3,-4,0,0,0,4,6,-2,-7,0,0,-3,4,-6,4,0,0,0,0,-6,2,7,-4,0,-1,6,-4,0,0,0,0,0,
	 -3,-7,5,7,-4,0,0,4,-3,-7,6,3,0,0,0,0,6,1,-7,4,0,-4,1,5,-3,0,0,0,0],
	[0,0,4,7,-6,0,0,-8,-4,8,9,-6,0,3,-7,4,0,6,5,-4,-8,0,0,8,-5,6,-8,0,0,2,10,0,-11,1,
	 5,4,-3,-3,-4,0,0,9,-4,0,-10,6,-5,9,-6,0,0,5,-7,3,0,0,0,6,-6,0,-5,5,6,-7,0,0,-5,8,-5,0,0,0,0,0,0],
	[0,0,0,10,6,-12,-6,10,-7,11,-9,0,0,0,12,-5,-12,4,8,-9,11,-7,0,-10,12,9,-14,0,-4,0,8,0,0,0,
	 -5,-14,6,12,-4,10,-8,-7,1,11,-9,6,0,0,-8,0,13,-5,-10,10,-8,9,-6,5,0,-8,8,0,0,0,
	 -11,13,-10,4,2,-4,6,-5,0,7,-5,0,13,4,-11,3,-8,8,-3,0,0,0,0],
	[0,0,0,2,4,-3,-5,0,0,0,-4,7,-2,-4,0,0,0,0,0,6,5,-3,-7,-4,4,0,0,3,-6,8,-4,-3,0,0,0,
	 0,0,0,-6,2,5,-4,0,3,-6,5,0,0,0,0,7,-4,-6,4,-3,0,4,0,-5,0,0],
	[0,0,4,6,2,-7,-5,0,4,-6,7,-7,4,-3,0,0,0,-5,2,8,-3,-4,0,0,4,-6,3,9,-5,-6,4,-7,7,0,0,
	 2,-7,5,0,3,-9,1,10,-6,0,5,-3,-4,0,5,-4,0,0,7,0,-8,1,-3,5,-6,4,0,6,-8,4,0,0,0,0],
	[0,0,0,6,-4,0,0,0,0,0,-4,-7,9,-8,6,0,0,4,-9,0,2,7,-6,0,0,0,6,2,-4,-9,7,8,-3,0,
	 0,0,0,-5,2,9,-8,-6,0,0,0,4,8,-7,0,-4,2,0,0,5,-7,5,9,-6,-1,0,0,0,0,0,0,-3,-5,4,8,-6,
	 -4,7,3,-6,0,0,0,0,0,0],
	[0,0,0,0,-4,-3,6,1,0,0,0,0,0,2,6,10,-6,0,-7,2,5,0,0,0,0,0,-5,-5,3,6,-1,-4,0,0,0,0,
	 5,4,1,-6,-5,4,7,-3,0,0,0,0,0,0,0,-5,0,7,-9,4,0,3,7,-4,0,0,0,0],
	[0,0,4,10,-9,-6,0,0,9,13,-6,-10,-3,5,8,-12,9,0,0,0,-12,5,13,-8,-6,8,11,-12,4,0,0,
	 10,-13,-7,5,11,-6,-9,3,0,0,-6,-11,8,12,-8,0,11,5,-10,-13,0,4,13,-8,-10,6,-3,0,7,12,-9,
	 10,-12,5,0,0,0,0,0,0,-5,-11,13,-9,0,6,12,-8,3,-13,8,1,8,7,-8,-12,4,0,0,0,0,0,0],
	[0,0,0,-5,-8,0,6,4,-2,0,0,7,9,-8,-6,0,4,-4,0,0,-6,-8,3,9,-2,0,0,4,6,-10,4,0,0,0,5,9,
	 -4,-9,-3,7,10,-4,-8,8,-4,0,0,0,-3,3,0,0,0,0,9,4,-9,1,-6,0,8,4,-6,0,0,0,0,0],
	[0,0,3,7,3,-6,-8,0,0,4,11,-7,-8,3,0,9,4,-10,-6,3,7,-3,-8,7,0,0,0,-3,-10,12,6,-9,-6,
	 0,5,10,2,-7,4,8,-6,-8,3,0,0,0,7,10,-11,0,5,-6,-8,0,4,11,-8,5,-12,0,7,-4,0,0,0,0,0,
	 -6,-9,8,-3,0,11,-9,7,5,-10,-4,3,7,-5,0,0,0,0,0]
]

static func night(track: int) -> bool:
	return track in [TOKYO,VEGAS,SHANGHAI,LONDON,ICELAND]

static func left_traffic(track: int) -> bool:
	return track in [TOKYO,LONDON,KYOTO]

static func group_for(track: int) -> int:
	return 2+(track-WORLD)/GROUP_SIZE if track>=WORLD else track/GROUP_SIZE

# The first 31 slots match 2.0 saves, including the short ride at slot 30.
static func record_slot(track: int, league: int) -> int:
	if track==SPRINT:
		return STAGES
	if track>=WORLD:
		var group := group_for(track)-2
		return STAGES+1+(group*LEVELS.size()+league)*GROUP_SIZE+(track-WORLD)%GROUP_SIZE
	return league*LEGS+track

static func landscape(track: int) -> int:
	if track>=WORLD:
		return [0,0,1,3,4][(track-WORLD)%GROUP_SIZE]
	return 4 if track==SPRINT else track%5

static func length_m(track: int, league: int) -> int:
	return METRES[track]+(0 if track==SPRINT else league*550)

static func bend(track: int, m: float) -> int:
	if track>=WORLD:
		var id := track-WORLD
		var points: Array = TURNS[id]
		var pos := maxf(0.,m)/float(SPACING[id])
		var i := mini(floori(pos),points.size()-2)
		return roundi(lerpf(points[i],points[i+1],smoothstep(0.,1.,pos-i)))
	var k := 0.
	match track:
		0: k = 5.8*sin(m*.013)*sin(m*.037)+3.*cos(m*.023)
		1: k = 10.8*sin(m*.037)+5.*sin(m*.067+.8)
		2: k = 8.4*sin(m*.024-.7)+4.4*sin(m*.051)
		3: k = 6.3*cos(m*.017)*sin(m*.008)+5.5*sin(m*.042)
		4: k = 8.*sin(m*.020)+5.*sin(m*.041)
		5: k = 8.*sin(m*.019+.2)*pow(sin(m*.005),2.)+3.*cos(m*.031)
		6: k = 9.*cos(m*.030)+5.8*sin(m*.043+.4)+1.9*sin(m*.082)
		7: k = 8.6*cos(m*.017)+3.*sin(m*.071)+3.2*sin(m*.042)
		8: k = 8.*sin(m*.013+.7)*cos(m*.027)-5.2*sin(m*.029)
		9: k = 8.8*sin(m*.0185)+4.8*cos(m*.052)+1.8*sin(m*.031)
		SPRINT: return roundi((8.*sin(m*.020)+5.*sin(m*.041))*smoothstep(30.,110.,m))
	return roundi(k*smoothstep(48.,125.,m))

static func rise(track: int, m: float) -> int:
	match track:
		LONDON: return roundi(6.*sin(m*.014)+3.*cos(m*.045))
		DUBAI: return roundi(5.*sin(m*.016)-2.*cos(m*.022))
		KYOTO: return roundi(15.*sin((m-80.)*.018)+12.*cos(m*.041)+5.*sin(m*.008))
		ICELAND: return roundi(19.*cos(m*.017)+9.*sin(m*.027)-5.*cos(m*.049))
		RIO: return roundi(12.*sin(m*.012)+9.*cos(m*.039))
		TOKYO: return roundi(3.*sin(m*.023)+10.*sin((m-420.)*.015)*pow(maxf(0.,cos((m-565.)*.00315)),4.))
		VEGAS: return roundi(2.*sin(m*.021)-3.*sin(m*.009))
		ALPS: return roundi(18.*cos(m*.007)+11.*sin(m*.029)+6.*sin(m*.043))
		MOROCCO: return roundi(14.*cos(m*.014)+7.*sin(m*.028))
		AEGEAN: return roundi(10.*sin(m*.011)+7.*cos(m*.029))
		SHANGHAI: return roundi(2.*sin(m*.021)+7.*sin(m*.012)*sin(m*.006))
		CHONGQING: return roundi(21.*sin(m*.012+.21)+12.*sin(m*.037)+4.*sin(m*.051))
		ZHANGJIAJIE: return roundi(19.*sin(m*.024)+13.*cos(m*.007))
		DUNHUANG: return roundi(12.*sin(m*.009-.9)+8.*cos(m*.021))
		XIAMEN: return roundi(7.*cos(m*.014)+6.*sin(m*.032))
		0: return roundi(4.*sin(m*.027))
		1: return roundi(14.*cos(m*.015)+12.*sin(m*.033))
		2: return roundi(16.*sin(m*.023)+5.*cos(m*.011))
		3: return roundi(11.*cos(m*.031)+8.*sin(m*.017))
		5: return roundi(6.*cos(m*.016)+3.*sin(m*.043))
		6: return roundi(18.*cos(m*.018)+11.*sin(m*.029))
		7: return roundi(15.*sin(m*.031)-8.*cos(m*.019))
		8: return roundi(13.*cos(m*.018)+9.*sin(m*.041))
		9: return roundi(12.*sin(m*.021)+6.*cos(m*.052))
	return roundi(8.*cos(m*.026)+5.*sin(m*.042))

static func tunnel(track: int, section: int) -> bool:
	if track==KYOTO:
		return section%213>=146 and section%213<=165
	if track==ZHANGJIAJIE:
		return section%167>=38 and section%167<57
	if track==ALPS:
		# The first short gallery is in view from the starting grid. Its
		# exit opens into the first switchback before the longer bores.
		return (section>=34 and section<=48) or (section%190>=101 and section%190<133)
	return landscape(track)==1 and (section+13*track)%162>=134

static func bay_bridge(section: int) -> bool:
	var tile := posmod(section,420)
	return (tile>=86 and tile<=150) or (tile>=330 and tile<=377)

static func city_bridge(track: int, section: int) -> bool:
	if track==LONDON:
		var tile := posmod(section,298)
		return tile>=65 and tile<=129
	return track==TOKYO and bay_bridge(section)

static func quay(track: int, section: int) -> bool:
	if track!=TOKYO:
		return track==SHANGHAI
	var bay := posmod(section,420)
	return bay>=184 and bay<=258

static func has_roadside(track: int, section: int, length: int) -> bool:
	var m := section*STEP
	return track!=SPRINT and m>=60. and m<=length-63.

# Returns the same side code used by the roadside mesh. A whole run of
# guardrail stays on one side, even where the road bends back on itself.
static func rail(track: int, section: int, length: int) -> int:
	if not has_roadside(track,section,length) or landscape(track)==0 or section%76<47 or tunnel(track,section):
		return 0
	var middle := (section-section%76+61)*STEP
	return 1 if landscape(track)==4 or bend(track,middle)>0 else 2

static func half_width(track: int) -> float:
	return 7.70 if landscape(track)==0 else 3.85

static func time_text(t: float) -> String:
	if t<=0.:
		return "—"
	var cs := roundi(t*100.)
	return "%02d:%02d.%02d"%[cs/6000,cs/100%60,cs%100]

static func stats(model: int, upgrades: Array) -> PackedFloat32Array:
	return PackedFloat32Array([TOP[model]+2.*upgrades[0],ACCEL[model]+.83*upgrades[0],
		GRIP[model]+.085*upgrades[1],1.-.17*upgrades[2]])
