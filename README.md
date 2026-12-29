# 疾风公路 · RideHD 2.1 世界巡回

2.1 版新增 15 条原创赛道，从东京湾岸的雨夜到冰岛的火山公路，都能在「街机快赛」里直接选。街机模式共提供 26 条路线和六辆摩托车，支持单人离线竞速。解压后即可运行，无需原版游戏数据、启动器或 Godot 编辑器。生涯模式保留 30 场比赛，兼容 2.0 的车库和比赛纪录。

本地游戏在 `发行包/世界巡回` 目录下，也可以从源码构建。以下下载链接指向 GitHub 上已发布的版本。

**[下载 Windows x64 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-Windows-x64.zip)　·　[下载 Apple 芯片 Mac 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)　·　[下载 Intel Mac 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-x86_64.zip)**

![东京湾岸夜赛，车手在霓虹路牌下与对手并排加速](docs/images/tokyo.png)

## 启动游戏

| 系统 | 解压后打开 |
| --- | --- |
| Windows 10 / 11，64 位 | 打开 `RideHD` 文件夹，双击 `RideHD.exe`。请把 `RideHD.pck` 留在同一目录。 |
| macOS 13 及以上 | 在「关于本机」确认芯片类型，下载对应版本，解压后打开 `RideHD.app`。两个 Mac 包均使用本地签名，未经 Apple 公证。[Mac 版说明](在Mac上运行.md) |

首次启动可能需要等待显卡编译着色器。「均衡」和「流畅」画质会根据帧率自动调整 3D 分辨率，菜单和仪表仍按屏幕分辨率显示。「超清」保持固定的画质设置。帧率上限默认为 60 FPS，高刷新率屏幕可选 120 FPS。

## 找到想跑的赛道

「街机快赛」默认是多车竞速。选中「比赛形式」可切换到单人计时，选中「难度」后用左右方向键切换新秀、精英和大师组。各组会显示当前比赛形式和难度下已跑完的赛道数。

| 入口 | 路线 | 新秀组里程 |
| --- | --- | --- |
| 全新赛道 | 霓港大道、冷杉垭口、晴湾小镇、金穗丘陵、潮汐长滩 | 2.10 至 3.40 公里 |
| 经典地区 | 城市、内华达山脉、半岛、纳帕谷、太平洋公路 | 4.10 至 5.60 公里 |
| 世界巡回 | 东京湾岸、拉斯维加斯大道、阿尔卑斯雪线、摩洛哥红峡、爱琴海风车湾 | 3.20 至 4.50 公里 |
| 中国巡回 | 上海浦江、重庆山城、张家界峰林、敦煌沙海、厦门环岛 | 3.15 至 4.85 公里 |
| 洲际挑战 | 伦敦河桥、迪拜天际线、京都红叶、冰岛极光、里约彩湾 | 3.60 至 5.05 公里 |
| 海岸试骑 | RideHD 1.0 的海岸短赛，多车竞速为六车同场，固定新秀难度 | 1.20 公里 |

在三组新赛道完赛后选「下一站」，可以沿用当前赛车和难度连续比赛。跑完厦门后前往伦敦，从里约再回到东京。

东京湾岸靠左通行，过桥后要连续换向。拉斯维加斯大道有适合氮气冲刺的长直道。阿尔卑斯雪线穿过雪林和隧道，摩洛哥红峡沿红岩和拱门起伏，爱琴海风车湾在海岸和村落间转弯。

中国巡回从上海的滨江夜路出发。重庆的轨道桥下有陡坡，张家界的山间隧道接着连续弯道。想跑长直道可以去敦煌，想沿海压弯可以选厦门。

洲际挑战从伦敦双塔桥开始。迪拜的长直道适合全速冲刺，京都红叶林里要连续转向。冰岛火山公路的坡顶会挡住视线，里约海湾的缆车下有连续下坡弯。伦敦和京都也靠左通行。

除海岸试骑外，精英组比新秀组多 550 米，大师组多 1,100 米，三组分别保存最佳用时。

右侧小地图显示前方 175 米的路况。黄色箭头标出自己，白点代表对手，红色三角代表迎面来车，橙点代表同向慢车，蓝点代表巡警。与前车快速接近时，地图会在车标周围显示提示圈。高速接近急弯时，地图下方的箭头会提示转向和距离。可在设置中关闭小地图。

东京湾岸和伦敦河桥有夜雨，阿尔卑斯雪线有飘雪。可以在「设置与操作」中关闭「雨雪效果」，轮胎抓地力保持不变。

「经典地区」沿用旧版的五个地区名称和高清场景，弯道、坡度和里程均重新设计。下载包不含商业原版地图、音乐或过场。

![拉斯维加斯大道上的四车道竞速，右侧是亮起的摩天轮](docs/images/vegas.png)

## 单人计时和影子车手

26 条路线都可以单人计时。赛道上没有对手、车流和巡警，弯道、坡度和护栏与多车竞速相同。计时成绩和最佳走线单独保存。想和电脑车手同场比赛，去「街机快赛 → 比赛形式」选「多车竞速」。

首次完赛后，再跑相同赛道和难度时，青色的影子车手会重现你跑出个人最佳时的走线和速度。屏幕上方显示你领先或落后的距离。可以穿过影子车手，按 J 或手柄 X 隐藏，再按一次恢复。单场超过 30 分钟时仍记录用时、分段和走线，省略影子回放。

![东京湾岸单人计时，影子车手在前方八米处压弯](docs/images/ghost.png)

## 生涯与车库

在「生涯锦标赛」从新秀组出发，依次挑战精英组和大师组。每组有十场比赛，每场进入前三名即可晋级。第一次晋级有额外奖金，命中对手和甩开巡警也能增加完赛奖金。被捕会扣除罚款。

到「车库」选购六辆摩托车，换上八种涂装之一，或升级发动机、轮胎和护甲。每个零件有三级，升级会保留在对应车辆上。街机模式单独记录最佳用时，不影响生涯余额。

刷新个人最佳时会一起保存分段用时。再次挑战相同模式、路线和难度时，每 500 米会显示与个人最佳的时间差。距终点不足 100 米的计时点会跳过。完赛后选「分段成绩」，可以查看各段用时、均速，以及通过每个计时点时与此前最佳成绩的差距。2.0 的纪录在首次刷新前没有分段数据。

刷新个人最佳后，再跑同一场时按 G 或按下手柄右摇杆，路面会显示上次创纪录时的青色走线。再按一次即可隐藏。走线默认关闭，摔车和驶离路面时的轨迹会留空。

![车库内可以选车、升级零件和更换涂装](docs/images/shop.png)

游戏自动保存进度、车库和设置。Windows 存档在 `%APPDATA%\RideHD\career.cfg`，Mac 存档在 `~/Library/Application Support/RideHD/career.cfg`。上一次存档保存在旁边的 `career.cfg.bak`。2.1 沿用 2.0 存档，不会覆盖 1.0 的生涯。

## 操作

![疾风公路主菜单，提供街机快赛、生涯锦标赛、车库和设置](docs/images/home.png)

| 操作 | 按键 |
| --- | --- |
| 选择、确认、返回 | 方向键或 WASD 选择，回车确认，Esc 返回。鼠标左键选择，右键返回 |
| 加速、刹车 | W / ↑ 加速，S / ↓ 刹车 |
| 左右转向 | A、D 或 ←、→ |
| 氮气加速 | 加速时按住 Shift，松开后逐渐恢复 |
| 近身格斗 | 靠近对手后按 J 或 Insert 出拳，空格反手攻击，回车踢腿 |
| 暂停、继续 | Esc。暂停后可调整设置、重来，或按退格键退出本场 |
| 跟车视角 | C 切换标准和远景 |
| 最佳走线 | G 显示或隐藏个人最佳成绩对应的行车路线 |
| 帧率和全屏 | 比赛中按 F3 查看帧率和 3D 渲染比例，F11 切换全屏 |

![右侧踢腿命中对手，底部箭头标出目标方向](docs/images/combat.png)

手柄可用方向键或左摇杆选择，A 确认，B 返回。比赛中左摇杆转向，RT 加速，LT 刹车，按住 RT 和 RB 使用氮气。X 出拳，Y 反手，A 踢腿，LB 切换视角，Start 暂停或继续。

「设置与操作」里的「稳定镜头」和「自动加速」默认关闭。开启稳定镜头后，视角不随压弯侧倾，碰撞时镜头也不会震动。打开自动加速后，按住 S 或手柄 LT 刹车，松开即可恢复加速。

按 Esc 暂停后，可以从「设置与操作」调整画质、视角或小地图。切换到其他应用时，比赛会自动暂停。回到游戏后按 Esc 继续。

接近对手时，屏幕下方的箭头指向对手，亮起的按键代表当前距离能用的招式。上一击收招前 0.12 秒内可以提前按下一招。对手离开攻击范围后，该连招会取消。

弯道上冲出白线会掉速。压弯时要给肩膝留出空间。低速追尾会减速，向旁边打方向才能绕过前车。擦到车身、护栏或隧道壁也会减速，正面撞车可能摔倒。扶车期间，被捕进度不会增加。巡警接近时，尽量保留氮气拉开距离。

## 从源码运行与打包

用 Godot 4.8 标准版打开 [godot/project.godot](godot/project.godot)，按 F5 即可运行独立版。打包前安装同版本的目标平台导出模板。以下命令在仓库根目录执行。

Windows x64 需要 Python 3.11 或更高版本。可将 `--godot` 后的值换成编辑器路径。

```powershell
python scripts/package_windows_hd.py RideHD-Windows-x64.zip --godot godot
```

在 Mac 上安装 Xcode 命令行工具。脚本默认使用 Apple 芯片模板，最后一个参数也可设为 `x86_64`。详见[构建步骤](在Mac上运行.md)。

```sh
sh mac/build.sh --hd ../RideHD.app arm64
```

在 macOS 或 Linux 上可以用以下命令运行比赛逻辑、存档和车库测试。

```sh
godot --headless --path godot --script "$PWD/tests/standalone.gd"
```

## 项目与许可

RideHD 2.0 在 1.0 高清渲染器的基础上加入独立比赛系统。历史版所用的 [rr95](https://github.com/xzyxzy/rr95) 移植代码和构建资料仍保留在仓库中，独立版只需要 Godot 工程。需要旧版外接数据功能的玩家可以下载 [RideHD 1.0.0](https://github.com/jingluodreamer/RideHD/releases/tag/v1.0.0)。

项目代码沿用 [AGPL-3.0](LICENSE)。原移植由 [xzy](https://github.com/xzyxzy) 和 [peemosa](https://github.com/peemosa) 等人开发，源自 [rr95decomp](https://github.com/xzyxzy/rr95decomp)。Road Rash 是 Electronic Arts 的商标，本项目与 Electronic Arts 无隶属关系。

- [Godot](mac/GODOT_LICENSE.txt) 和[第三方声明](mac/GODOT_COPYRIGHT.txt)、[SDL](mac/SDL-LICENSE.txt)、[Independent JPEG Group](src/game/jpeg/README)、[dr_mp3](third_party/dr_mp3/LICENSE.txt)、[Liberation 字体](assets/rr95data/FONTS/LICENSE-Liberation.txt)。
- 道路、地形与天空使用 Poly Haven 的 [Asphalt 02](https://polyhaven.com/a/asphalt_02)、[Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02)、[Withered Grass](https://polyhaven.com/a/withered_grass)、[Concrete Pavement](https://polyhaven.com/a/concrete_pavement)、[Cliff Side](https://polyhaven.com/a/cliff_side) 和 [Kloppenheim 06 Pure Sky](https://polyhaven.com/a/kloppenheim_06_puresky)，采用 [CC0](https://polyhaven.com/license)。
- 中文备用字体 Ride Sans 由 [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 提取界面所需字符并固定字重，采用 [SIL Open Font License 1.1](godot/fonts/OFL.txt)。
