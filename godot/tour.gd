extends RefCounted
## Distances in metres, speeds in m/s. Each stage has a different road profile.
const TRACKS := ["霓港大道","冷杉垭口","晴湾小镇","金穗丘陵","潮汐长滩",
	"城市","内华达山脉","半岛","纳帕谷","太平洋公路","海岸试骑"]
const TIPS := ["四车道穿过港城，留意慢车与路口。","连弯与隧道交替，入弯前松油门。","穿过坡顶后的居民区，注意迎面来车。","长直道接起伏弯，留一段氮气冲线。","悬崖外侧是大海，尽量贴弯心行驶。",
	"穿过市中心的连续路口，在长直道上加速。","密林深处有两段急弯，出隧道时收油。","坡道接连下探，注意路边驶来的慢车。",
	"沿山谷穿过乡间公路，起伏路段要留意来车。","沿着海岸线跑完全程，最后一公里有连续弯道。","六车短赛，沿用 RideHD 1.0 的海岸路线。"]
const METRES := [2100,2400,2650,3000,3400,4100,4350,4650,5050,5600,1200]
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

static func landscape(track: int) -> int:
	return 4 if track==SPRINT else track%5

static func length_m(track: int, league: int) -> int:
	return METRES[track]+(0 if track==SPRINT else league*550)

static func bend(track: int, m: float) -> int:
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
